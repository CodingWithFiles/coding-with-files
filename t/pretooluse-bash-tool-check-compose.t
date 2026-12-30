#!/usr/bin/env perl
#
# pretooluse-bash-tool-check-compose.t — hook-level tests for the multi-plugin
# composition (Task 241).
#
# A NEW file, deliberately: t/pretooluse-bash-tool-check.t is frozen by FR6 and
# pins the single-plugin behaviour, so everything here is about what happens when
# a SECOND plugin is live alongside it. The two shipped plugins disagree on both
# axes — bash-rules is deny-on-match/fail-open/bypass-allowing, agent-scope is
# allow-on-match/fail-closed/no-bypass — which is what makes the composition
# testable rather than merely exercised.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp  qw(tempdir);
use File::Path  qw(make_path);
use File::Basename qw(dirname);
use File::Spec;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use JSON::PP;

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $SRC  = "$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check";

CWFTest::Fixtures::tap_utf8();

plan skip_all => 'git not available'
    unless CWFTest::Fixtures::have_git();

sub mkrepo {
    my $tmp = tempdir(CLEANUP => 1);
    (CWFTest::Fixtures::run_cmd({ chdir => $tmp }, 'git', 'init', '-q'))[0] == 0 or die 'git init failed';
    make_path("$tmp/.cwf/scripts/hooks", "$tmp/home", "$tmp/state");
    my $hook = "$tmp/.cwf/scripts/hooks/pretooluse-bash-tool-check";
    # Bytes: the hook is copied byte-for-byte.
    CWFTest::Fixtures::write_file_bytes($hook, CWFTest::Fixtures::must_read_bytes($SRC), 0700);
    return ($tmp, $hook);
}

# Write a layer file. %body is merged into { rules => [...] } so a caller can add
# `activation` or `active` alongside the rules.
sub write_layer {
    my ($path, $rules, %body) = @_;
    make_path(dirname($path));
    CWFTest::Fixtures::write_file($path, JSON::PP->new->encode({ rules => $rules, %body }), 0600);
}

sub run_hook {
    my ($tmp, $hook, $stdin, %opt) = @_;
    local $ENV{PERL5LIB} =
        "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
    local $ENV{HOME}   = "$tmp/home";
    local $ENV{TMPDIR} = "$tmp/state";
    my @pre = $opt{timeout} ? ('timeout', $opt{timeout}) : ();
    my @args = $opt{args} ? split(' ', $opt{args}) : ();
    return CWFTest::Fixtures::run_cmd({ chdir => $tmp, stdin => $stdin // '' }, @pre, $hook, @args);
}

# %o: tool, command, session_id, and `agent` — set agent => 1 for a SUBAGENT
# payload. A live build supplies agent_id/agent_type on a subagent's Bash call
# and neither on the main agent's (measured in Task 241, not assumed), and
# AgentScope is scoped to subagent calls so the main agent's repair path is never
# denied. Most cases below therefore need agent => 1 to reach AgentScope at all.
sub payload {
    my (%o) = @_;
    my $tool = exists $o{tool} ? $o{tool} : 'Bash';
    my %ti;
    $ti{command} = $o{command} if exists $o{command};
    my %p = (hook_event_name => 'PreToolUse', tool_name => $tool, tool_input => \%ti);
    $p{session_id} = $o{session_id} if exists $o{session_id};
    if ($o{agent}) {
        $p{agent_id}   = 'probe-agent-1';
        $p{agent_type} = $o{agent} eq '1' ? 'cwf-plan-reviewer-security' : $o{agent};
    }
    return JSON::PP->new->encode(\%p);
}

my $SED_RULE = { id => 'sed', regex => 'sed\s+-n',
                 guidance => 'Use Read with offset/limit, not `sed -n`.' };
my $ALLOW_LS = { id => 'allow-ls', regex => 'ls[^\n\r]*+', guidance => 'listing is allowed' };

# Enable agent-scope from a TRUSTED (project-local) layer with a narrow
# allowlist. Only `ls ...` is permitted; everything else is denied on non-match.
sub enable_agent_scope {
    my ($tmp, @rules) = @_;
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [ @rules ? @rules : ($ALLOW_LS) ], activation => 'enforce');
}

sub decision_of {
    my ($out) = @_;
    return undef unless length $out;
    my $d = eval { JSON::PP->new->decode($out) } or return undef;
    return $d->{hookSpecificOutput};
}

# ----- TC-15: one plugin is indistinguishable from today --------------------
subtest 'TC-15: with only bash-rules live, the reason is guidance verbatim' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' f", session_id => 'c15'));
    my $d = decision_of($o);
    is($d->{permissionDecision}, 'deny', 'denies');
    is($d->{permissionDecisionReason}, $SED_RULE->{guidance},
       'no plugin label at N == 1 — byte-identical to the single-plugin hook');
};

# ----- TC-16: a slow BEGIN{} yields budget-exhausted, not a hang ------------
subtest 'TC-16: a trusted-layer BEGIN{} sleep is bounded by the plugin share' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    # A `perl` rule from a trusted layer whose BEGIN{} blocks: compiling runs it,
    # so compiling has to happen in the child too.
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
        [ { id => 'slow-begin', perl => 'BEGIN { sleep 30 } sub { 1 }', guidance => 'g' } ]);
    my $t0 = time;
    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => 'echo hi', session_id => 'c16'), timeout => 10);
    my $elapsed = time - $t0;
    cmp_ok($elapsed, '<', 8, 'returned well inside the harness timeout, not at SIGKILL');
    is($o, '', 'fail-open plugin: budget-exhausted -> abstain -> allow');
};

# ----- TC-17/TC-20: a stalled plugin does not starve the next one -----------
subtest 'TC-17/TC-20: a timing-out first plugin still lets the second decide' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
        [ { id => 'hang', perl => 'sub { 1 while 1 }', guidance => 'g' } ]);
    enable_agent_scope($tmp);

    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => "curl http://x", session_id => "c17", agent => 1), timeout => 10);
    is($e, 0, 'exit 0');
    my $d = decision_of($o);
    is($d && $d->{permissionDecision}, 'deny',
       'agent-scope reached a verdict despite bash-rules exhausting its share');
    like($d->{permissionDecisionReason}, qr/allowlist/,
         'the deny is agent-scope\'s, not a misattributed bash-rules one');
};

subtest 'TC-20: a timing-out plugin costs the next one nothing' => sub {
    plan tests => 1;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
        [ { id => 'hang', perl => 'sub { 1 while 1 }', guidance => 'g' } ]);
    enable_agent_scope($tmp);
    # Were agent-scope cut short too it would, being fail-closed, deny.
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => "ls -l", session_id => "c20b", agent => 1), timeout => 10);
    is($o, '', 'a permitted command is allowed');
};

# ----- TC-18: a bypass survives another plugin's deny -----------------------
subtest 'TC-18: bash-rules keeps its repeat state when agent-scope denies' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    my $X = "sed -n '1,5p' f";

    # Call 1: both plugins deny. State is written for bash-rules.
    my (undef, $o1) = run_hook($tmp, $hook, payload(command => $X, session_id => "c18", agent => 1));
    like($o1, qr/"permissionDecision":"deny"/, 'call 1 denies (bash-rules alone)');
    my ($dir) = glob("$tmp/state/*-tool-check");
    ok(-f "$dir/c18.last", 'bash-rules state written');

    # Now enable agent-scope, which denies X too (X is not `ls`).
    enable_agent_scope($tmp);

    # Call 2: bash-rules BYPASSES (same command), agent-scope denies. The
    # composed decision is deny — but bash-rules' hatch must not be spent, or the
    # user would face a second bash-rules deny for a command that never ran.
    my (undef, $o2) = run_hook($tmp, $hook, payload(command => $X, session_id => "c18", agent => 1));
    like($o2, qr/"permissionDecision":"deny"/, 'call 2 still denies (agent-scope)');
    ok(-f "$dir/c18.last", 'bash-rules state SURVIVES a deny it did not produce');
};

# ----- DD7 at the hook level: the repair path is always open ----------------
subtest 'DD7: an enforcing agent-scope never denies the MAIN agent' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    enable_agent_scope($tmp);   # allowlist permits `ls` only, activation enforce

    # Same command, twice, differing ONLY in whether the payload carries a
    # caller identity. This is the whole of DD7: a fail-closed plugin with no
    # bypass hatch is safe precisely because the means of repairing its own
    # configuration lies outside what it can deny.
    my (undef, $sub) = run_hook($tmp, $hook,
        payload(command => 'curl http://x', session_id => 'dd7', agent => 1));
    like($sub, qr/"permissionDecision":"deny"/, 'the subagent is denied');

    my (undef, $main) = run_hook($tmp, $hook,
        payload(command => 'curl http://x', session_id => 'dd7b'));
    is($main, '', 'the main agent running the SAME command is allowed');

    # And the editor path an operator would use to fix the allowlist is not even
    # in scope — agent-scope covers Bash only.
    my (undef, $edit) = run_hook($tmp, $hook,
        payload(command => 'x', tool => 'Edit', session_id => 'dd7c', agent => 1));
    is($edit, '', 'a non-Bash tool is out of SCOPE entirely');
};

# ----- TC-19: the frozen state filename is untouched ------------------------
subtest 'TC-19: repeat state is <sid>.last, with no plugin-id component' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    enable_agent_scope($tmp);
    run_hook($tmp, $hook, payload(command => "sed -n '1p' f", session_id => "c19", agent => 1));
    my ($dir) = glob("$tmp/state/*-tool-check");
    ok(-f "$dir/c19.last", 'the state file is exactly <sid>.last');
    my @suffixed = glob("$dir/c19.*.last");
    is(scalar @suffixed, 0, 'no <sid>.<plugin-id>.last file is created');
};

# ----- NFR1: the allow path does no state I/O -------------------------------
# The hook runs on EVERY Bash call, so a state write on the allow path is a
# per-call disk write for every command the user ever runs. TC-19 pins the
# filename when a deny DOES write; this pins that a non-matching command
# writes nothing at all.
subtest 'NFR1: a command no plugin denies leaves no state behind' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    enable_agent_scope($tmp);
    # A MAIN-agent call: AgentScope abstains (DD7), and `echo` matches no
    # bash-rules rule — so every plugin abstains and the fold allows.
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => 'echo hello', session_id => "nfr1"));
    is($o, '', 'a non-matching command allows silently');
    my ($dir) = glob("$tmp/state/*-tool-check");
    my @state = defined $dir ? glob("$dir/nfr1*") : ();
    is(scalar @state, 0, 'no state file is written when nothing denies');
};

# ----- TC-21: malformed and absent input still allow ------------------------
subtest 'TC-21: every malformed input shape allows' => sub {
    plan tests => 5;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    enable_agent_scope($tmp);   # fail-closed plugin live: it must STILL allow

    for my $case (['empty stdin', ''],
                  ['non-JSON',    'not json at all'],
                  ['JSON array',  '[1,2,3]'],
                  ['no tool_name', '{"tool_input":{"command":"x"}}']) {
        my ($name, $in) = @$case;
        my (undef, $o) = run_hook($tmp, $hook, $in);
        is($o, '', "$name -> empty stdout");
    }
    my (undef, $o) = run_hook($tmp, $hook, payload(command => 'x', tool => 'Read'));
    is($o, '', 'an out-of-SCOPE tool sails through');
};

# ----- TC-S2: a checked-in layer cannot arm or disarm a fail-closed plugin ---
subtest 'TC-S2: checked-in activation clamps to observe and cannot set off' => sub {
    plan tests => 3;

    # (a) checked-in tries `enforce` and cannot raise the trusted layer's
    #     `observe` — so the plugin evaluates, downgrades its deny to abstain,
    #     and the call is allowed.
    #     The RULES come from the trusted layer (a checked-in layer can only
    #     narrow).
    #
    #     THE TRUSTED LAYER MUST SAY `observe` EXPLICITLY (Task 253). It used to
    #     say nothing, and the clamp was observable against a plugin defaulting
    #     to `off`. ACTIVATION_DEFAULT is now `enforce`, which already exceeds
    #     the checked-in cap, so an absent trusted key would leave the deny
    #     standing and this subtest would be asserting the default rather than
    #     the clamp. Pinning `observe` keeps the trust asymmetry under test.
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [$ALLOW_LS], activation => 'observe');
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.json",
                [$ALLOW_LS], activation => 'enforce');
    my (undef, $o) = run_hook($tmp, $hook, payload(command => "curl x", session_id => "s2a", agent => 1));
    is($o, '', 'a checked-in `enforce` cannot raise a trusted `observe`');

    # (b) the observe downgrade is RECORDED, so the operator can see what it
    #     would have blocked. The record must carry no command text.
    my ($dir) = glob("$tmp/state/*-tool-check");
    my $log = "$dir/observe.log";
    my $body = -f $log ? CWFTest::Fixtures::must_read_text($log) : '';
    like($body, qr/"plugin":"agent-scope"/, 'the would-be decision is recorded');
    unlike($body, qr/curl/, 'the record carries no tool_input — plugin/outcome/kind/layer only');
};

subtest 'TC-S2b: a checked-in `off` cannot disarm a trusted-layer enforce' => sub {
    plan tests => 1;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [$ALLOW_LS], activation => 'enforce');
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.json",
                [$ALLOW_LS], activation => 'off');
    my (undef, $o) = run_hook($tmp, $hook, payload(command => "curl x", session_id => "s2b", agent => 1));
    like($o, qr/"permissionDecision":"deny"/,
         'the trusted layer still governs — a hostile repo cannot silently disarm');
};

# ----- Task 353: which list decides -------------------------------------------
my $UG = 'home/.cwf/tool-check/agent-scope/settings.json';
my $CI = '.cwf/tool-check/agent-scope/settings.json';
my $PL = '.cwf/tool-check/agent-scope/settings.local.json';
my $ON_LIST = '.cwf/scripts/command-helpers/cwf-markdown-reader sections README.md';

# bounded($tmp, $hook, $command) — 'deny' or 'allow' for a reviewer's call.
sub bounded {
    my ($tmp, $hook, $command) = @_;
    my ($e, $o) = run_hook($tmp, $hook, payload(command => $command, session_id => 's353', agent => 1));
    return $e ? "exit $e" : length $o ? decision_of($o)->{permissionDecision} : 'allow';
}

subtest 'TC-1 (353): with no file at all a reviewer has the shipped list' => sub {
    my ($tmp, $hook) = mkrepo();
    is(bounded($tmp, $hook, 'touch x'), 'deny', 'a call off the list is refused');
    is(bounded($tmp, $hook, $ON_LIST), 'allow', 'one on it is not');
    is((run_hook($tmp, $hook, payload(command => 'touch x', session_id => 'm')))[1], '', 'the main agent is not judged');
    delete local $ENV{HOME};
    local $ENV{PERL5LIB} = "$REPO/.cwf/lib";
    local $ENV{TMPDIR}   = "$tmp/state";
    my (undef, $o) = CWFTest::Fixtures::run_cmd({ chdir => $tmp, stdin => payload(command => 'touch x', session_id => 'n', agent => 1) }, $hook);
    like($o, qr/"deny"/, 'HOME unset: refused');
};

subtest 'TC-2, TC-3 (353): activation and a tracked file, with the shipped list' => sub {
    for my $file ($UG, $PL) {
        for my $c ([off => 'allow'], [observe => 'allow'], [enforce => 'deny'], [undef, 'deny']) {
            my ($act, $want) = @$c;
            my ($tmp, $hook) = mkrepo();
            make_path(dirname("$tmp/$file"));
            CWFTest::Fixtures::write_file("$tmp/$file", JSON::PP->new->encode({ $act ? (activation => $act) : () }), 0600);
            my $name = "$file, activation " . ($act // 'absent');
            is(bounded($tmp, $hook, 'touch x'), $want, "$name: a call off the list: $want");
            is(bounded($tmp, $hook, $ON_LIST), 'allow', '... one on it is not refused');
            my ($log) = glob("$tmp/state/*-tool-check/observe.log");
            is(defined $log ? 1 : 0, ($act // '') eq 'observe' ? 1 : 0, '... recorded only under observe');
        }
    }
    for my $c (['one shipped permit', [{ id => 'wc-lines', regex => 'x', guidance => 'g' }], 'deny'],
               ['one of its own', [$ALLOW_LS], 'allow'], ['nothing', [], 'allow']) {
        my ($name, $rules, $want) = @$c;
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/$CI", $rules);
        is(bounded($tmp, $hook, $ON_LIST), $want, "a tracked file with $name: another shipped permit: $want");
        is(bounded($tmp, $hook, 'wc -l f'), 'allow', '... the named one stays');
        is(bounded($tmp, $hook, 'ls -l'), 'deny', '... and nothing is added');
    }
};

subtest 'TC-4 (353): a list of the user\'s own, and the project\'s on top' => sub {
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/$UG", [$ALLOW_LS]);
    is(bounded($tmp, $hook, 'ls -l'), 'allow', 'the user\'s permit');
    is(bounded($tmp, $hook, $ON_LIST), 'deny', 'and no shipped one');

    my $mdr  = { id => 'mdr-sections', regex => '\.cwf/scripts/command-helpers/cwf-markdown-reader sections README\.md', guidance => 'g' };
    my $wc   = { id => 'wc-lines', regex => 'wc -l f', guidance => 'g' };
    my @project = ({ id => 'pwd', regex => 'pwd', guidance => 'g' }, { %$wc, regex => 'wc -l other' },
                   { id => 'mdr-sections', enabled => JSON::PP::false });
    for my $base (['the user\'s list', [$wc, $mdr, $ALLOW_LS]], ['the shipped list', undef]) {
        my ($t, $h) = mkrepo();
        write_layer("$t/$UG", $base->[1]) if $base->[1];
        write_layer("$t/$PL", \@project);
        my @got = map { bounded($t, $h, $_) } 'pwd', 'wc -l other', 'wc -l f', $ON_LIST;
        is_deeply(\@got, [qw(allow allow deny deny)], "over $base->[0]: one added, one replaced, one disabled");
        is(bounded($t, $h, $base->[1] ? 'ls -l' : '.cwf/scripts/command-helpers/cwf-markdown-reader frontmatter f'),
           'allow', '... the rest stays');
    }
};

subtest 'TC-5, TC-6 (353): whatever the file, only a CwF reviewer is judged' => sub {
    for my $c (['no file'], ['an empty list', '{"rules":[]}'], ['a disabled one', '{"rules":[{"id":"wc-lines","enabled":false}]}'],
               ['a bad pattern', '{"rules":[{"id":"a","regex":"wc.*","guidance":"g"}]}'],
               ['not JSON', '{ nope'], ['exposed', '{"rules":[]}', 0620]) {
        my ($name, $text, $mode) = @$c;
        my ($tmp, $hook) = mkrepo();
        if (defined $text) {
            make_path(dirname("$tmp/$UG"));
            CWFTest::Fixtures::write_file("$tmp/$UG", $text, $mode // 0600);
        }
        is(bounded($tmp, $hook, 'wc -l f'), defined $text ? 'deny' : 'allow', "$name: a reviewer's call on the shipped list");
        for my $agent (undef, 'general-purpose') {
            my (undef, $o) = run_hook($tmp, $hook, payload(command => 'touch x', session_id => 'o', agent => $agent));
            is($o, '', '... ' . ($agent // 'the main agent') . ' is not judged');
        }
    }
};

subtest 'TC-9 (353): a shipped permit renamed beside its disabled id' => sub {
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/$UG", [ { id => 'my-wc', regex => 'wc -c f', guidance => 'g' }, { id => 'wc-lines', enabled => JSON::PP::false } ]);
    is(bounded($tmp, $hook, 'wc -c f'), 'allow', 'the renamed one admits its call');
    is(bounded($tmp, $hook, 'wc -l f'), 'deny', 'the shipped one does not');
};

subtest 'TC-7 (353): --check shows the shipped list, and says when nothing is enabled' => sub {
    my $off = JSON::PP::false;
    my ($tmp, $hook) = mkrepo();
    my ($e, $o, $err) = run_hook($tmp, $hook, '', args => '--check');
    is("$e|$err", '0|', 'no file: exit 0, nothing on standard error');
    like($o, qr{shipped\s+ok\s+active=-\s+\.cwf/lib/CWF/ToolCheck/Plugin/AgentScope\.pm}, '... the shipped layer with its path');
    is(scalar(() = $o =~ /^    \[regex\] \S+\s+shipped$/mg), 5, '... and its five permits');

    write_layer("$tmp/$PL", [ { id => 'wc-lines', enabled => $off }, { id => 'no-such', enabled => $off } ]);
    (undef, $o) = run_hook($tmp, $hook, '', args => '--check');
    is_deeply([ $o =~ /STALE DISABLE: (\S+)/g ], ['no-such'], 'only a disabled unknown id is stale');

    # The last: the user's list has a good permit A and a bad B, and the tracked file has only B.
    my @bad = ({ id => 'b', regex => 'ls.*', guidance => 'g' });
    for my $c (['an empty list', [], undef], ['all disabled', [{ id => 'a', enabled => $off }], undef],
               ['a bad pattern', \@bad, undef], ['the tracked file leaves a bad one', [$ALLOW_LS, @bad], \@bad]) {
        my ($name, $ug, $ci) = @$c;
        for my $act (qw(enforce observe off)) {
            my ($t, $h) = mkrepo();
            write_layer("$t/$UG", $ug, activation => $act);
            write_layer("$t/$CI", $ci) if $ci;
            my ($ce, $co) = run_hook($t, $h, '', args => '--check');
            my ($part) = $co =~ /^\[agent-scope\]\n(.*?)^\[/ms;
            is($ce, $act eq 'off' ? 0 : 1, "$name, $act: exit " . ($act eq 'off' ? 0 : 1));
            if ($act eq 'off') { unlike($part, qr/NOTHING ENABLED/, '... no block'); next }
            like($part, $act eq 'enforce' ? qr/NOTHING ENABLED: .* is refused/ : qr/NOTHING ENABLED: .* would be refused/, '... the block');
            like($part, qr{^    \Q$t/$UG\E$}m, '... names the user\'s file');
            like($part, qr{^    \Q$t/$CI\E   \(a permit that it does not list}m, '... and the tracked one') if $ci;
            unlike($part, qr/to change this, set/, '... and the other advice is not given');
            is(bounded($t, $h, 'ls -l'), $act eq 'enforce' ? 'deny' : 'allow', '... as the hook judges');
        }
    }
};

# ----- --check reports both plugins -------------------------------------------
subtest '--check: per-plugin dispositions and activation source' => sub {
    plan tests => 5;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    write_layer("$tmp/$PL", [], activation => 'enforce');
    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');
    is($e, 0, '--check exits 0 when every layer parses');
    like($o, qr/\[bash-rules\]/,  'reports bash-rules');
    like($o, qr/\[agent-scope\]/, 'reports agent-scope');
    like($o, qr/match: allow-on-match\s+failure: closed/,
         'reports both dispositions for the fail-closed plugin');
    like($o, qr/activation: enforce\s+\(from project-local\)/,
         'activation names its RESOLVING layer, not just its value');
};

# ----- Task 253: the diagnostic is the ONLY detector this plugin has ---------
#
# The operative permitted set lives in an untracked, unrecorded file that
# `cwf-manage validate` cannot see (it is allowlist-based and checks only
# recorded paths). So every property below is a compensating control, not a
# convenience, and each is asserted rather than assumed.
#
# TC-D1's constraint binds HERE: these assertions are made by a test harness
# reading the output. --check's own header forbids piping it into agent context,
# and it now carries rule text from a repo-authored layer — a test that asked an
# agent to judge the output would violate the property it verifies.
subtest 'TC-D2/D3/D5: --check prints pattern text, lint drops, and its warning' => sub {
    plan tests => 5;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json", [
        $ALLOW_LS,
        # Fails L4 (\s), so it must be dropped AND reported.
        { id => 'broken', regex => 'ls\s++', guidance => 'g' },
    ], activation => 'enforce');
    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');

    # TC-D2: the AUTHORED string, wrapped — never a stringified qr//. If this
    # printed `(?^u:…)` the sole compensating control would be degraded.
    like($o, qr/\\A\(\?\^aa:ls\[\^\\n\\r\]\*\+\)\\z/,
         'TC-D2: prints the effective pattern as readable text');
    unlike($o, qr/\(\?\^u:/, 'TC-D2: and never a stringified qr//');

    # TC-D3: the drop is reported in the shape the existing checked-in-perl
    # drop line uses, and it names the rule that was broken.
    like($o, qr/dropped: broken \(project-local layer, failed pattern lint: L4\)/,
         'TC-D3: a dropped entry is reported, with the rule it broke');

    # TC-D5: pattern text makes this pre-declared hazard larger, so it matters
    # more, not less.
    like($o, qr/NEVER pipe it back into agent context/,
         'TC-D5: the never-pipe warning survives');

    is($e, 0, 'exits 0 — a dropped rule is reported, not a failure of the check');
};

subtest 'TC-D1: --check distinguishes enforce, observe and off' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();

    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [$ALLOW_LS], activation => 'enforce');
    my (undef, $o1) = run_hook($tmp, $hook, '', args => '--check');
    like($o1, qr/activation: enforce/, 'enforce');

    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [$ALLOW_LS], activation => 'observe');
    my (undef, $o2) = run_hook($tmp, $hook, '', args => '--check');
    like($o2, qr/activation: observe/, 'observe');

    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [$ALLOW_LS], activation => 'off');
    my (undef, $o4) = run_hook($tmp, $hook, '', args => '--check');
    like($o4, qr/activation: off/, 'not loaded');
};

subtest 'TC-D7/D8: shadowing and stale disables are visible' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    # TC-D7: the same id in two layers. Asserted through the EXISTING
    # `Overridden ids` output rather than a bespoke line — with the permitted
    # set in a real layer file, that loop already sees it, so a test expecting a
    # new line would pin the wrong implementation.
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.json", [$ALLOW_LS]);
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json", [
        { id => 'allow-ls', regex => 'ls[^\n\r]*+', guidance => 'shadowing copy' },
        # TC-D8: disables an id no layer defines. It narrows nothing, and today
        # a stale disable and a working one look identical.
        { id => 'no-such-rule', enabled => JSON::PP::false },
    ], activation => 'enforce');
    my (undef, $o) = run_hook($tmp, $hook, '', args => '--check');

    like($o, qr/Overridden ids.*\n(?:.*\n)*?\s+allow-ls\n/,
         'TC-D7: a shadowed id appears under the existing Overridden heading');
    like($o, qr/higher layer's rule BODY wins permanently/,
         'TC-D7: with the clause saying why that matters for an ALLOW-list');
    like($o, qr/STALE DISABLE: no-such-rule/,
         'TC-D8: a disable naming no defined id is flagged');
};

# ----- TC-S5: --check never emits tool_input or payload content -------------
subtest 'TC-S5: --check emits no tool_input and no captured payload content' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    enable_agent_scope($tmp);
    # Drive a real (denied) call first, so a payload exists to leak.
    run_hook($tmp, $hook, payload(command => "curl http://secret.example", session_id => "s5", agent => 1));
    my (undef, $o) = run_hook($tmp, $hook, '', args => '--check');
    unlike($o, qr/secret\.example/, 'no command text from any prior call');
    unlike($o, qr/tool_input/,      'the string tool_input never appears');
};

# ----- a misconfigured active plugin exits non-zero -------------------------
subtest 'NFR2: --check names plugin, layer and failure, and exits non-zero' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    enable_agent_scope($tmp);
    CWFTest::Fixtures::write_file("$tmp/.cwf/tool-check/agent-scope/settings.json", '{ not json');
    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');
    isnt($e, 0, 'exits non-zero on a misconfigured active plugin');
    like($o, qr/\[agent-scope\]/, 'names the plugin');
    like($o, qr/unparseable/, 'names the failure kind, not a generic "error"');
};

done_testing();
