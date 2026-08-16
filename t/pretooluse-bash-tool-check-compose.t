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
use JSON::PP;

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $SRC  = "$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check";

plan skip_all => 'git not available' if system('git --version >/dev/null 2>&1') != 0;

sub mkrepo {
    my $tmp = tempdir(CLEANUP => 1);
    system("git -C '$tmp' init -q") == 0 or die 'git init failed';
    make_path("$tmp/.cwf/scripts/hooks", "$tmp/home", "$tmp/state");
    open(my $in, '<:raw', $SRC) or die "open $SRC: $!";
    my $body = do { local $/; <$in> }; close $in;
    my $hook = "$tmp/.cwf/scripts/hooks/pretooluse-bash-tool-check";
    open(my $out, '>:raw', $hook) or die "write $hook: $!";
    print $out $body; close $out;
    chmod 0700, $hook;
    return ($tmp, $hook);
}

# Write a layer file. %body is merged into { rules => [...] } so a caller can add
# `activation` or `active` alongside the rules.
sub write_layer {
    my ($path, $rules, %body) = @_;
    make_path(dirname($path));
    open(my $fh, '>:raw', $path) or die "write $path: $!";
    print $fh JSON::PP->new->encode({ rules => $rules, %body });
    close $fh;
}

sub run_hook {
    my ($tmp, $hook, $stdin, %opt) = @_;
    my $i = "$tmp/.in"; my $so = "$tmp/.out"; my $se = "$tmp/.err";
    open(my $fh, '>:raw', $i) or die $!; print $fh (defined $stdin ? $stdin : ''); close $fh;
    local $ENV{PERL5LIB} =
        "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
    local $ENV{HOME}   = "$tmp/home";
    local $ENV{TMPDIR} = "$tmp/state";
    my $args = $opt{args} ? " $opt{args}" : '';
    my $pre  = $opt{timeout} ? "timeout $opt{timeout} " : '';
    my $rc = system("cd '$tmp' && $pre'$hook'$args <'$i' >'$so' 2>'$se'");
    my $out = do { open(my $o,'<:raw',$so) or die $!; local $/; <$o> } // '';
    my $err = do { open(my $e,'<:raw',$se) or die $!; local $/; <$e> } // '';
    return ($rc >> 8, $out, $err);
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
        $p{agent_type} = 'general-purpose';
    }
    return JSON::PP->new->encode(\%p);
}

my $SED_RULE = { id => 'sed', regex => 'sed\s+-n',
                 guidance => 'Use Read with offset/limit, not `sed -n`.' };
my $ALLOW_LS = { id => 'allow-ls', regex => '\Als\b', guidance => 'listing is allowed' };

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
    # A `perl` rule from a trusted layer whose BEGIN{} blocks. This is the case
    # that pins `load` INSIDE the alarmed region: compiling runs BEGIN{} at
    # compile time, so a split would let this run to the harness SIGKILL.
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

subtest 'TC-20: the alarm does not leak into the next call' => sub {
    plan tests => 1;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
        [ { id => 'hang', perl => 'sub { 1 while 1 }', guidance => 'g' } ]);
    enable_agent_scope($tmp);
    run_hook($tmp, $hook, payload(command => "curl x", session_id => "c20", agent => 1), timeout => 10);
    # A permitted command on the SAME configuration must now be allowed: if an
    # armed alarm leaked, agent-scope would be misattributed as budget-exhausted
    # and, being fail-closed, would deny.
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => "ls -l", session_id => "c20b", agent => 1), timeout => 10);
    is($o, '', 'a permitted command is allowed — no leaked alarm, no spurious deny');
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

    # (a) checked-in tries `enforce` -> clamped to `observe` -> evaluates, but
    #     downgrades its deny to abstain, so the call is allowed.
    #     The RULES come from the trusted layer (a checked-in layer can only
    #     narrow, so a checked-in-only allowlist is empty and would abstain for
    #     an unrelated reason — that would not test the clamp).
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json", [$ALLOW_LS]);
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.json",
                [$ALLOW_LS], activation => 'enforce');
    my (undef, $o) = run_hook($tmp, $hook, payload(command => "curl x", session_id => "s2a", agent => 1));
    is($o, '', 'a checked-in `enforce` cannot deny — it clamps to observe');

    # (b) the observe downgrade is RECORDED, so the operator can see what it
    #     would have blocked. The record must carry no command text.
    my ($dir) = glob("$tmp/state/*-tool-check");
    my $log = "$dir/observe.log";
    my $body = -f $log ? do { open(my $fh, '<:raw', $log) or die $!; local $/; <$fh> } : '';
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

# ----- TC-11 at the hook level: an empty allowlist is not a lockout ---------
subtest 'TC-11 (hook): agent-scope enforcing an EMPTY allowlist allows everything' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [], activation => 'enforce');
    my ($e, $o) = run_hook($tmp, $hook, payload(command => "anything at all", session_id => "e0", agent => 1));
    is($e, 0, 'exit 0');
    is($o, '', 'an empty allowlist abstains — never a total in-scope outage');
};

# ----- --check reports both plugins and flags the empty allowlist -----------
subtest '--check: per-plugin dispositions, activation source, empty-allowlist flag' => sub {
    plan tests => 6;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", [$SED_RULE]);
    write_layer("$tmp/.cwf/tool-check/agent-scope/settings.local.json",
                [], activation => 'enforce');
    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');
    is($e, 0, '--check exits 0 when every layer parses');
    like($o, qr/\[bash-rules\]/,  'reports bash-rules');
    like($o, qr/\[agent-scope\]/, 'reports agent-scope');
    like($o, qr/match: allow-on-match\s+failure: closed/,
         'reports both dispositions for the fail-closed plugin');
    like($o, qr/activation: enforce\s+\(from project-local\)/,
         'activation names its RESOLVING layer, not just its value');
    like($o, qr/EMPTY allowlist/, 'flags active-with-empty-allowlist');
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

# ----- FR3: a fail-closed plugin acts on $err even when $state is usable ----
# `load` returns ($state, $err) rather than throwing, so nothing forces the
# caller to notice $err — and it hands back a USABLE $state alongside it. A
# caller that used $state and dropped $err would get "completed, no match",
# which under a fail-closed disposition is deny-becomes-allow: the exact
# conflation FR3 exists to prevent, reintroduced one layer above where the
# guarded region closed it. The trusted user-global layer is the unreadable
# one here; the project-local layer still arms the plugin and yields rules, so
# $state is genuinely truthy and only $err distinguishes the two outcomes.
subtest 'FR3: an unparseable TRUSTED layer denies on a fail-closed plugin' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    enable_agent_scope($tmp);                       # project-local: arms + allows `ls`
    make_path("$tmp/home/.cwf/tool-check/agent-scope");
    open(my $cf, '>:raw', "$tmp/home/.cwf/tool-check/agent-scope/settings.json") or die $!;
    print $cf '{ not json'; close $cf;

    # `ls` is on the allowlist, so a working agent-scope would ALLOW it. Only
    # the load error can turn this into a deny.
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => 'ls -l', session_id => 'fr3', agent => 1));
    my $d = decision_of($o);
    is($d->{permissionDecision}, 'deny',
       'a trusted-layer load failure denies, despite an allowlisted command');
    unlike($o, qr/not json/, 'the malformed layer content is never reflected back');

    # Positive control: with the trusted layer repaired, the same command allows.
    unlink("$tmp/home/.cwf/tool-check/agent-scope/settings.json");
    my (undef, $o2) = run_hook($tmp, $hook,
        payload(command => 'ls -l', session_id => 'fr3b', agent => 1));
    is($o2, '', 'the same call allows once the trusted layer loads');
};

# ----- a misconfigured active plugin exits non-zero -------------------------
subtest 'NFR2: --check names plugin, layer and failure, and exits non-zero' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    enable_agent_scope($tmp);
    make_path("$tmp/.cwf/tool-check/agent-scope");
    open(my $cf, '>:raw', "$tmp/.cwf/tool-check/agent-scope/settings.json") or die $!;
    print $cf '{ not json'; close $cf;
    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');
    isnt($e, 0, 'exits non-zero on a misconfigured active plugin');
    like($o, qr/\[agent-scope\]/, 'names the plugin');
    like($o, qr/unparseable/, 'names the failure kind, not a generic "error"');
};

done_testing();
