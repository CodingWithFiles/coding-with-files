#!/usr/bin/env perl
#
# pretooluse-bash-tool-check.t — I/O behaviour of the fail-OPEN Bash tool-check
# hook (Task 201).
#
# The hook is impure (reads stdin, locates + reads the three layer files, shells
# out via find_git_root, reads/writes repeat-state, emits a Claude Code
# decision), so each test builds a hermetic git repo under a tempdir: a runnable
# COPY of the hook under the tempdir's .cwf/scripts/hooks/, the real .cwf/lib on
# PERL5LIB, $HOME pointed at a tempdir (so the user-global layer is controllable
# and the real ~/.cwf is never touched), and $TMPDIR pointed at a tempdir (so
# the repeat-state dir lands there). The hook runs with cwd at the repo root.
#
# The pure policy (merge / drop / match / decide_repeat) is covered exhaustively
# in tool-check.t; here we bind the wiring: tool gate, deny envelope + verbatim
# guidance, allow-on-no-match, the repeat-bypass state machine, malformed
# session_id, no-config no-op, the fail-open matrix, symlink-safe state writes,
# the ReDoS bound under an external timeout, and --check.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Basename qw(dirname);
use JSON::PP;

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $SRC  = "$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check";

CWFTest::Fixtures::tap_utf8();

plan skip_all => 'git not available'
    unless CWFTest::Fixtures::have_git();

# Build a hermetic git repo with a runnable hook copy. Returns ($tmp, $hook).
sub mkrepo {
    my $tmp = tempdir(CLEANUP => 1);
    (CWFTest::Fixtures::run_cmd({ chdir => $tmp }, 'git', 'init', '-q'))[0] == 0 or die 'git init failed';
    make_path("$tmp/.cwf/scripts/hooks", "$tmp/.cwf/tool-check/bash",
              "$tmp/home", "$tmp/state");

    my $hook = "$tmp/.cwf/scripts/hooks/pretooluse-bash-tool-check";
    # Bytes: the hook is copied byte-for-byte.
    CWFTest::Fixtures::write_file_bytes($hook, CWFTest::Fixtures::must_read_bytes($SRC), 0700);
    return ($tmp, $hook);
}

# Write a rules file ({rules=>[...]}) at $path.
sub write_layer {
    my ($path, @rules) = @_;
    make_path(dirname($path));
    CWFTest::Fixtures::write_file($path, JSON::PP->new->encode({ rules => [ @rules ] }));
    # Explicit rather than umask-inherited, so a fixture's mode is a property of
    # the test rather than of whoever runs it. The hook does not gate on it (see
    # TC-U10), but a mode that varies by host is still the wrong thing to inherit.
    chmod 0600, $path or die "chmod $path: $!";
}

# Write a settings file with an optional top-level `active` plus rules. $active:
# undef -> omit the key; a JSON::PP boolean -> real JSON true/false; any other
# scalar (e.g. the string 'false') -> encoded as-is (to exercise DK2 coercion).
sub write_settings {
    my ($path, $active, @rules) = @_;
    make_path(dirname($path));
    my %s = (rules => [ @rules ]);
    $s{active} = $active if defined $active;
    CWFTest::Fixtures::write_file($path, JSON::PP->new->encode(\%s));
    chmod 0600, $path or die "chmod $path: $!";     # see write_layer
}

# Run the hook with cwd at the repo root, $HOME + $TMPDIR pinned into the
# tempdir. Returns ($exit, $stdout, $stderr). %opt: timeout => N wraps the call
# in an external `timeout N`; args => '--check' passes argv; bytes => 1 sends
# $stdin as bytes and returns bytes (a payload that is not UTF-8).
sub run_hook {
    my ($tmp, $hook, $stdin, %opt) = @_;
    local $ENV{PERL5LIB} =
        "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
    local $ENV{HOME}   = "$tmp/home";
    local $ENV{TMPDIR} = "$tmp/state";
    my @pre  = $opt{timeout} ? ('timeout', $opt{timeout}) : ();
    my @args = $opt{args} ? split(' ', $opt{args}) : ();
    my $run  = $opt{bytes} ? \&CWFTest::Fixtures::run_cmd_bytes : \&CWFTest::Fixtures::run_cmd;
    return $run->({ chdir => $tmp, stdin => $stdin // '' }, @pre, $hook, @args);
}

sub payload {
    my (%o) = @_;
    my $tool = exists $o{tool} ? $o{tool} : 'Bash';
    my %ti;
    $ti{command} = $o{command} if exists $o{command};
    my %p = (hook_event_name => 'PreToolUse', tool_name => $tool, tool_input => \%ti);
    $p{session_id} = $o{session_id} if exists $o{session_id};
    $p{cwd}        = $o{cwd} if exists $o{cwd};
    return JSON::PP->new->encode(\%p);
}

my $SED_RULE = { id => 'sed', regex => '(?:^|[|;&]\s*)sed\s+-n',
                 guidance => 'Use Read with offset/limit, not `sed -n`.' };

# ----- TC-7: deny with verbatim guidance; reason excludes the command -------
subtest 'TC-7: match -> deny JSON, guidance verbatim, no command echo' => sub {
    plan tests => 5;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);
    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' file", session_id => 'sess-7'));
    is($e, 0, 'exit 0');
    my $d = eval { JSON::PP->new->decode($o) };
    ok($d, 'stdout is valid JSON') or diag $o;
    is($d->{hookSpecificOutput}{permissionDecision}, 'deny', 'deny');
    is($d->{hookSpecificOutput}{permissionDecisionReason},
       'Use Read with offset/limit, not `sed -n`.', 'guidance verbatim');
    unlike($o, qr/1,5p/, 'the matched command is never echoed into the reason');
};

# ----- TC-8: allow on no match ----------------------------------------------
subtest 'TC-8: no match -> empty stdout, exit 0' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);
    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => 'grep foo file', session_id => 'sess-8'));
    is($e, 0, 'exit 0');
    is($o, '', 'empty stdout on no match');
};

# ----- TC-9: repeat-bypass state machine (FR4 / AC3) ------------------------
subtest 'TC-9: X deny, X bypass, intervening Y resets, X deny again' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);
    my $X = "sed -n '1,5p' file";
    my $Y = "sed -n '9,9p' other";          # also matches, different hash

    my (undef, $o1) = run_hook($tmp, $hook, payload(command => $X, session_id => 's9'));
    ok($o1 =~ /"permissionDecision":"deny"/, 'call 1 (X) denies');

    my (undef, $o2) = run_hook($tmp, $hook, payload(command => $X, session_id => 's9'));
    is($o2, '', 'call 2 (X again) bypasses -> empty stdout');

    my (undef, $o3) = run_hook($tmp, $hook, payload(command => $Y, session_id => 's9'));
    ok($o3 =~ /"permissionDecision":"deny"/, 'call 3 (Y) denies (resets the streak)');

    my (undef, $o4) = run_hook($tmp, $hook, payload(command => $X, session_id => 's9'));
    ok($o4 =~ /"permissionDecision":"deny"/, 'call 4 (X) denies again — no stale bypass');
};

# ----- TC-10: malformed session_id never bypasses, writes no state ----------
subtest 'TC-10: session_id with ../ -> denies both times, no state file' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);
    my $X = "sed -n '1,5p' file";
    my (undef, $o1) = run_hook($tmp, $hook, payload(command => $X, session_id => '../evil'));
    my (undef, $o2) = run_hook($tmp, $hook, payload(command => $X, session_id => '../evil'));
    ok($o1 =~ /"permissionDecision":"deny"/, 'first call denies');
    ok($o2 =~ /"permissionDecision":"deny"/, 'second identical call STILL denies (no bypass)');
    my @last = glob("$tmp/state/*-tool-check/*.last");
    is(scalar(@last), 0, 'no .last state file written for an unsafe session_id');
};

# ----- TC-11: no config anywhere -> strict no-op ----------------------------
subtest 'TC-11: no rule files -> empty stdout, exit 0 (no-op)' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();           # no layer files created
    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' file", session_id => 's11'));
    is($e, 0, 'exit 0');
    is($o, '', 'identical to the hook being absent');
};

# ----- TC-12: state-file symlink safety -------------------------------------
subtest 'TC-12: a pre-planted <sid>.last symlink is not followed' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);

    # Call 1 (X) denies and creates the state dir + <sid>.last.
    run_hook($tmp, $hook, payload(command => "sed -n '1,5p' a", session_id => 'sym'));
    my ($dir) = glob("$tmp/state/*-tool-check");
    ok($dir && -d $dir, 'state dir created');

    # Replace <sid>.last with a symlink to an outside sentinel, then deny a
    # DIFFERENT command (writes state again). The write must NOT clobber the
    # sentinel — it goes to a temp file + atomic rename over the symlink.
    my $sentinel = "$tmp/sentinel";
    CWFTest::Fixtures::write_file($sentinel, "PRECIOUS\n");
    my $last = "$dir/sym.last";
    unlink($last); symlink($sentinel, $last) or do { ok(1,'symlink unsupported'); ok(1); return };

    run_hook($tmp, $hook, payload(command => "sed -n '2,2p' b", session_id => 'sym'));
    my $kept = CWFTest::Fixtures::must_read_text($sentinel);
    is($kept, "PRECIOUS\n", 'sentinel pointed-to by the symlink is untouched');
    ok(!-l $last, '<sid>.last is now a regular file (symlink replaced atomically)');
};

# ----- TC-13: fail-open matrix ----------------------------------------------
subtest 'TC-13: every failure mode -> empty stdout, exit 0 (allow)' => sub {
    plan tests => 8;

    # bad-JSON stdin
    {
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);
        my ($e, $o) = run_hook($tmp, $hook, '{ not json');
        is("$e/$o", '0/', 'bad-JSON stdin -> allow');
    }
    # stdin that is not valid UTF-8 (Task 303.1.2 D14): fail-open like bad JSON
    {
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/.cwf/tool-check/bash/settings.local.json", $SED_RULE);
        my ($e, $o) = run_hook($tmp, $hook,
            qq({"tool_name":"Bash","session_id":"s","tool_input":{"command":"sed -n '1p' \xff"}}),
            bytes => 1);   # the payload is deliberately not UTF-8
        is("$e/$o", '0/', 'undecodable stdin -> allow');
    }
    # unreadable layer file (chmod 000)
    {
        my ($tmp, $hook) = mkrepo();
        my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
        write_layer($p, $SED_RULE); chmod 0000, $p;
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => "sed -n '1,5p' f", session_id => 's'));
        chmod 0600, $p;
        is("$e/$o", '0/', 'unreadable layer -> contributes nothing -> allow');
    }
    # symlinked layer file
    {
        my ($tmp, $hook) = mkrepo();
        my $real = "$tmp/real.json"; write_layer($real, $SED_RULE);
        my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
        make_path(dirname($p)); symlink($real, $p);
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => "sed -n '1,5p' f", session_id => 's'));
        is("$e/$o", '0/', 'symlinked layer -> ignored -> allow');
    }
    # invalid regex
    {
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
            { id => 'bad', regex => '(unterminated', guidance => 'g' });
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => 'anything', session_id => 's'));
        is("$e/$o", '0/', 'invalid regex -> no match -> allow');
    }
    # dying perl rule (user-global layer; checked-in perl would be dropped)
    {
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/home/.cwf/tool-check/bash/settings.json",
            { id => 'die', perl => 'sub { die "boom" }', guidance => 'g' });
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => 'anything', session_id => 's'));
        is("$e/$o", '0/', 'dying perl rule -> caught -> allow');
    }
    # over-cap command
    {
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
            { id => 'x', regex => 'x', guidance => 'g' });
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => ('x' x (64*1024+1)), session_id => 's'));
        is("$e/$o", '0/', 'over-cap command -> no match -> allow');
    }
    # hanging perl at runtime (bounded by the alarm -> die -> allow)
    {
        my ($tmp, $hook) = mkrepo();
        write_layer("$tmp/home/.cwf/tool-check/bash/settings.json",
            { id => 'hang', perl => 'sub { 1 while 1 }', guidance => 'g' });
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => 'anything', session_id => 's'), timeout => 8);
        is("$e/$o", '0/', 'runtime-hanging perl -> alarm-bounded -> allow');
    }
};

# ----- TC-14: ReDoS bound under an external timeout -------------------------
subtest 'TC-14: pathological regex stays bounded and fails open' => sub {
    plan tests => 1;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
        { id => 'redos', regex => '(a+)+$', guidance => 'g' });
    # Classic catastrophic input: many 'a' then a non-matching char.
    my $cmd = ('a' x 40) . '!';
    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => $cmd, session_id => 's'), timeout => 5);
    # Either the in-process alarm pre-empts (exit 0, empty) or the external
    # SIGKILL bounds it (timeout's 124/137). BOTH are fail-open: a deny is never
    # emitted. The assertion: no deny decision on stdout, and we returned within
    # the external bound (the subtest itself completing proves boundedness).
    is($o, '', 'no deny emitted — bounded and fails open under the harness timeout');
};

# ----- TC-15: --check diagnostic --------------------------------------------
subtest 'TC-15: --check lists dropped checked-in perl, overrides, effective set' => sub {
    plan tests => 5;
    my ($tmp, $hook) = mkrepo();
    # user-global defines `dup`; project-local overrides it. checked-in carries a
    # perl rule (must be reported as dropped).
    write_layer("$tmp/home/.cwf/tool-check/bash/settings.json",
        { id => 'dup', regex => 'old', guidance => 'g' });
    write_layer("$tmp/.cwf/tool-check/bash/settings.json",
        { id => 'ci-perl', perl => 'sub { 1 }', guidance => 'g' });
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json",
        { id => 'dup', regex => 'new', guidance => 'g' });

    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');
    is($e, 0, '--check exits 0 when all layers parse');
    like($o, qr/ci-perl .*dropped/, 'reports the dropped checked-in perl rule');
    like($o, qr/Overridden ids.*\n.*\bdup\b/s, 'reports the overridden id');
    like($o, qr/\[regex\]\s+dup\s+project-local/, 'effective list shows the override winner');

    # A malformed layer -> non-zero exit (scriptable detection).
    write_layer("$tmp/.cwf/tool-check/bash/settings.local.json"); # placeholder, then corrupt:
    CWFTest::Fixtures::write_file("$tmp/.cwf/tool-check/bash/settings.local.json", '{ not json');
    my ($e2) = run_hook($tmp, $hook, '', args => '--check');
    isnt($e2, 0, '--check exits non-zero when a layer fails to parse');
};

# ----- TC-H1: live active toggle (AC1) --------------------------------------
subtest 'TC-H1: active:false allows a would-deny cmd; flip to true -> deny' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
    my $cmd = "sed -n '1,5p' file";

    write_settings($p, JSON::PP::false, $SED_RULE);
    my (undef, $off) = run_hook($tmp, $hook, payload(command => $cmd, session_id => 'h1'));
    is($off, '', 'active:false -> the matching command is allowed (empty stdout)');

    # Flip the file only; no process/hook restart — the next call re-reads it.
    write_settings($p, JSON::PP::true, $SED_RULE);
    my (undef, $on) = run_hook($tmp, $hook, payload(command => $cmd, session_id => 'h1b'));
    like($on, qr/"permissionDecision":"deny"/, 'active:true -> denies, no restart needed');
};

# ----- TC-H2: active:true with zero rules -> allow --------------------------
subtest 'TC-H2: active:true but no rules -> strict no-op allow' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_settings("$tmp/.cwf/tool-check/bash/settings.local.json", JSON::PP::true);
    my ($e, $o) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' file", session_id => 'h2'));
    is($e, 0, 'exit 0');
    is($o, '', 'no rules -> allow even with active:true');
};

# ----- TC-H3: fail-open still holds with an active key present (AC2) ---------
subtest 'TC-H3: active-bearing settings that are empty/symlinked -> allow' => sub {
    plan tests => 2;
    # {} with no rules -> allow (nothing to match).
    {
        my ($tmp, $hook) = mkrepo();
        my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
        make_path(dirname($p));
        CWFTest::Fixtures::write_file($p, '{}');
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => "sed -n '1,5p' f", session_id => 'h3a'));
        is("$e/$o", '0/', 'empty-object settings -> allow');
    }
    # A symlinked project-local layer -> error state -> contributes nothing.
    {
        my ($tmp, $hook) = mkrepo();
        my $real = "$tmp/real.json"; write_settings($real, JSON::PP::true, $SED_RULE);
        my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
        make_path(dirname($p)); symlink($real, $p);
        my ($e, $o) = run_hook($tmp, $hook,
            payload(command => "sed -n '1,5p' f", session_id => 'h3b'));
        is("$e/$o", '0/', 'symlinked active-bearing layer -> ignored -> allow');
    }
};

# ----- TC-H4: trusted precedence — project-local off beats user-global (AC7) -
subtest 'TC-H4: user-global active:true+rules, project-local active:false -> off' => sub {
    plan tests => 1;
    my ($tmp, $hook) = mkrepo();
    write_settings("$tmp/home/.cwf/tool-check/bash/settings.json", JSON::PP::true, $SED_RULE);
    write_settings("$tmp/.cwf/tool-check/bash/settings.local.json", JSON::PP::false);
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' f", session_id => 'h4'));
    is($o, '', 'project-local active:false overrides user-global active:true -> allow');
};

# ----- TC-H5: checked-in active:false is IGNORED (DK1 clone-suppression) -----
subtest 'TC-H5: user-global rules active; a checked-in active:false -> still deny' => sub {
    plan tests => 1;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/home/.cwf/tool-check/bash/settings.json", $SED_RULE);  # active default true
    write_settings("$tmp/.cwf/tool-check/bash/settings.json", JSON::PP::false, $SED_RULE);
    my (undef, $o) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' f", session_id => 'h5'));
    like($o, qr/"permissionDecision":"deny"/,
        'a cloned checked-in active:false cannot silence the user-global rule');
};

# ----- TC-H6: F2 documented degradation -------------------------------------
subtest 'TC-H6: an active:false project-local corrupted -> falls through to deny' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/home/.cwf/tool-check/bash/settings.json", $SED_RULE);  # active rule source
    my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
    write_settings($p, JSON::PP::false);
    my (undef, $off) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' f", session_id => 'h6a'));
    is($off, '', 'while valid, active:false suppresses the deny');

    CWFTest::Fixtures::write_file($p, '{ not json');
    my (undef, $on) = run_hook($tmp, $hook,
        payload(command => "sed -n '1,5p' f", session_id => 'h6b'));
    like($on, qr/"permissionDecision":"deny"/,
        'corrupted kill-switch -> error layer skipped -> default true -> deny (deny-safe)');
};

# ----- TC-H7: kill-switch short-circuits BEFORE any perl compile (NFR1) ------
subtest 'TC-H7: active:false -> a would-compile perl rule is never compiled' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    my $p = "$tmp/.cwf/tool-check/bash/settings.local.json";
    my $sentinel = "$tmp/compiled.d";
    # A perl rule whose BEGIN{} makes a sentinel dir AT COMPILE TIME (mkdir is
    # unambiguous inside a JSON-embedded string). If the match loop is ever
    # reached, compile_perl runs the BEGIN and the sentinel appears.
    my $body = 'sub { BEGIN { mkdir "' . $sentinel . '" } 1 }';
    my $rule = { id => 'compile-probe', perl => $body, guidance => 'g' };

    write_settings($p, JSON::PP::false, $rule);   # project-local (perl honoured), but OFF
    run_hook($tmp, $hook, payload(command => 'anything', session_id => 'h7a'));
    ok(!-d $sentinel, 'active:false short-circuits before compile -> BEGIN never ran');

    write_settings($p, JSON::PP::true, $rule);     # positive control: now it compiles
    run_hook($tmp, $hook, payload(command => 'anything', session_id => 'h7b'));
    ok(-d $sentinel, 'active:true -> the rule IS compiled (sentinel proves the probe works)');
    ok(1, 'short-circuit ordering confirmed against a live positive control');
};

# ----- TC-H8: --check "Effective active" matches; checked-in active shown ----
subtest 'TC-H8: --check reports effective active and ignores checked-in active' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo();
    write_layer("$tmp/home/.cwf/tool-check/bash/settings.json", $SED_RULE); # user-global, no active key
    write_settings("$tmp/.cwf/tool-check/bash/settings.json", JSON::PP::false, $SED_RULE); # checked-in false
    my ($e, $o) = run_hook($tmp, $hook, '', args => '--check');
    is($e, 0, '--check exits 0');
    like($o, qr/Effective active:\s+yes/,
        'checked-in active:false is ignored; user-global default keeps it effective-yes');
    like($o, qr/checked-in\s+\S+\s+active=false\s+.*\(active ignored\)/,
        'per-layer line shows the checked-in active value and marks it ignored');
};

# ----- Task 256 -------------------------------------------------------------

# DD6: the seeder encodes with ->utf8 (OCTETS) and the hook read them back as
# CHARACTERS, mojibaking every non-ASCII byte. The shipped agent-scope guidance
# strings are em-dashed, so this was live, not hypothetical.
subtest 'TC-U8: non-ASCII guidance round-trips through the layer file' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    my $dash = "Use Read \x{2014} not `sed -n`.";
    write_layer("$tmp/home/.cwf/tool-check/bash/settings.json",
                { id => 'sed', regex => '(?:^|[|;&]\s*)sed\s+-n', guidance => $dash });

    my ($e, $out) = run_hook($tmp, $hook, payload(command => 'sed -n 1,2p f'));
    is($e, 0, 'hook exits 0');
    my $decoded = eval { JSON::PP->new->decode($out) };
    like($decoded->{hookSpecificOutput}{permissionDecisionReason} // '',
         qr/\x{2014}/, 'the em-dash survives the round trip (no mojibake)');
};

# DD10: the two off switches, named as intended controls.
subtest 'TC-U9: --check names both scopes, observe first, and only when enforcing' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo();

    # No rules anywhere -> bash-rules is inert -> nothing to change.
    my (undef, $bare) = run_hook($tmp, $hook, '', args => '--check');
    unlike($bare, qr/to change this, set/, 'an inert plugin prints no control clause');

    write_settings("$tmp/home/.cwf/tool-check/bash/settings.json",
                   JSON::PP::true, $SED_RULE);
    my (undef, $armed) = run_hook($tmp, $hook, '', args => '--check');
    like($armed, qr/set "activation" to "observe" .* or "off"/s,
         'an enforcing non-inert plugin offers observe before off');
    like($armed, qr{\Q$tmp\E/\.cwf/tool-check/bash/settings\.local\.json\s+\(this project only},
         'naming the per-project scope first');
    like($armed, qr{\Q$tmp/home/.cwf/tool-check/bash/settings.json\E\s+\(this host, every project\)},
         'and the host-wide one');
};

# Task 256 briefly dropped a trusted layer that failed an ownership predicate,
# and reversed it: for agent-scope the ONLY layer is the user-global one, so
# dropping it empties the allowlist, which the lockout guard turns into abstain
# — a silent full disarm, not the narrowing the change claimed. This asserts the
# reversal, so a future re-introduction has to argue with a test rather than
# with a comment.
subtest 'TC-U10: a group-readable layer is still READ (the drop was reversed)' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo();
    my $ug = "$tmp/home/.cwf/tool-check/bash/settings.json";
    write_settings($ug, JSON::PP::true, $SED_RULE);

    # Match the DECISION, not merely that something was printed. `length $out`
    # is true for an allow payload, an error payload or a diagnostic, so a
    # re-introduced predicate that made the hook emit anything at all would
    # leave this green — and this subtest exists precisely so that a
    # re-introduction has to argue with a test.
    my (undef, $out1) = run_hook($tmp, $hook, payload(command => 'sed -n 1,2p f'));
    like($out1, qr/"permissionDecision":"deny"/, 'precondition: the layer denies');

    chmod 0644, $ug or die $!;
    my (undef, $out2) = run_hook($tmp, $hook, payload(command => 'sed -n 1,2p f'));
    like($out2, qr/"permissionDecision":"deny"/,
         'a 0644 layer STILL denies — its rules are in force, the mode is not a gate here');
};

done_testing();
