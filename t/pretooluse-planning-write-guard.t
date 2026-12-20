#!/usr/bin/env perl
#
# pretooluse-planning-write-guard.t — I/O behaviour of the R1 fail-closed
# PreToolUse guard hook (Task 180).
#
# The hook is impure (reads stdin, shells out via TCI + git, reads the knob,
# emits a Claude Code decision), so each test builds a hermetic git repo under a
# tempdir: a crafted implementation-guide/cwf-project.json (the knob the hook
# reads, root-anchored), the hook installed as a COPY under the tempdir's
# .cwf/scripts/hooks/ (its FindBin-anchored observe log then lands in the
# tempdir), and the real .cwf/lib on PERL5LIB. The hook runs with cwd at a repo
# SUBDIR (implementation-guide/) so cwd ≠ hook-dir ≠ nothing-relative — proving
# the log is FindBin-anchored, not cwd-relative.
#
# The pure policy matrix (classify_path / decide) is covered exhaustively in
# planning-guard.t; here we bind the wiring: tool gate, target:unresolved,
# deny envelope shape, observe-vs-enforce, knob off/absent/invalid, no leak.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();
use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use JSON::PP;

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $SRC  = "$REPO/.cwf/scripts/hooks/pretooluse-planning-write-guard";

CWFTest::Fixtures::tap_utf8();

plan skip_all => 'git not available'
    unless CWFTest::Fixtures::have_git();

# Build a hermetic git repo. %o: knob => off|observe|enforce|'bogus' (string) or
# undef (knob absent), no_config => 1 (omit cwf-project.json entirely).
# Returns ($tmp, $hook).
sub mkrepo {
    my (%o) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    # nonascii => 1: the checkout path holds a non-ASCII byte sequence (é).
    if ($o{nonascii}) { $tmp .= "/r\xc3\xa9po"; make_path($tmp) }
    (CWFTest::Fixtures::run_cmd({ chdir => $tmp }, 'git', 'init', '-q'))[0] == 0 or die "git init failed";

    make_path("$tmp/.cwf/scripts/hooks");
    make_path("$tmp/.claude/skills");
    make_path("$tmp/implementation-guide");

    # Install a runnable copy of the hook, byte-for-byte.
    my $hook = "$tmp/.cwf/scripts/hooks/pretooluse-planning-write-guard";
    CWFTest::Fixtures::write_file_bytes($hook, CWFTest::Fixtures::must_read_bytes($SRC), 0700);

    unless ($o{no_config}) {
        my %sandbox = (enabled => JSON::PP::true);
        $sandbox{'planning-write-guard'} = $o{knob} if exists $o{knob} && defined $o{knob};
        my %cfg = (
            'supported-task-types' => [qw(feature bugfix hotfix chore discovery)],
            sandbox                => \%sandbox,
        );
        CWFTest::Fixtures::write_file("$tmp/implementation-guide/cwf-project.json",
            JSON::PP->new->pretty->canonical->encode(\%cfg));
    }
    return ($tmp, $hook);
}

# Run the hook with cwd at the repo subdir implementation-guide/. Returns
# ($exit, $stdout, $stderr). bytes => 1: $stdin is bytes (a payload that is
# not UTF-8), and the output comes back as bytes.
sub run_guard {
    my ($tmp, $hook, $stdin, %opt) = @_;
    local $ENV{PERL5LIB} =
        "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
    my $run = $opt{bytes} ? \&CWFTest::Fixtures::run_cmd_bytes : \&CWFTest::Fixtures::run_cmd;
    return $run->({ chdir => "$tmp/implementation-guide", stdin => $stdin }, $hook);
}

sub payload {
    my ($tool, $file_path) = @_;
    my %ti;
    $ti{file_path} = $file_path if defined $file_path;
    return JSON::PP->new->encode({
        hook_event_name => 'PreToolUse',
        tool_name       => $tool,
        tool_input      => \%ti,
    });
}

# The guard's decision on an Edit under .cwf/: 'deny' or 'allow'.
sub crown_decision {
    my ($tmp, $hook) = @_;
    my (undef, $out) = run_guard($tmp, $hook, payload('Edit', "$tmp/.cwf/scripts/x"));
    my $d = eval { JSON::PP->new->decode($out) } // {};
    return $d->{hookSpecificOutput}{permissionDecision} // 'allow';
}

sub read_log {
    my ($tmp) = @_;
    my $p = "$tmp/.cwf/sandbox-violations.log";
    return undef unless -e $p;
    return CWFTest::Fixtures::must_read_text($p);
}

# ----- TC-10(hook): tool-name gate first ------------------------------------
subtest 'tool-name gate: non-Edit/Write → allow (exit 0, no decision)' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    for my $tool (qw(Read Bash)) {
        my ($exit, $out) = run_guard($tmp, $hook, payload($tool, "$tmp/.cwf/x"));
        is($exit, 0, "$tool → exit 0");
        is($out, '', "$tool → empty stdout (no decision), even at enforce + crown path");
    }
};

# ----- target:unresolved ----------------------------------------------------
subtest 'missing file_path / malformed stdin under enforce → deny target:unresolved' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');

    my ($e1, $o1) = run_guard($tmp, $hook, payload('Edit', undef));   # no file_path
    is($e1, 0, 'exit 0 (decision emitted via JSON, not exit code)');
    my $d1 = eval { JSON::PP->new->decode($o1) };
    like(($d1->{hookSpecificOutput}{permissionDecisionReason} // ''), qr/\Qtarget:unresolved\E/,
         'missing file_path → target:unresolved deny');

    my ($e2, $o2) = run_guard($tmp, $hook, '{ not json');           # malformed
    my $d2 = eval { JSON::PP->new->decode($o2) };
    is($d2->{hookSpecificOutput}{permissionDecision} // '', 'deny', 'malformed stdin → deny');
    like(($d2->{hookSpecificOutput}{permissionDecisionReason} // ''), qr/\Qtarget:unresolved\E/,
         'malformed stdin → target:unresolved');
};

# ----- TC-9: enforce deny on a crown-jewel Edit, real envelope, no path echo -
subtest 'enforce + crown-jewel Edit → deny JSON (verified envelope, no path echo)' => sub {
    plan tests => 6;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    my $target = "$tmp/.cwf/scripts/cwf-claude-settings-merge";
    my ($exit, $out, $err) = run_guard($tmp, $hook, payload('Edit', $target));
    is($exit, 0, 'exit 0');
    my $d = eval { JSON::PP->new->decode($out) };
    ok($d, 'stdout is valid JSON (no STDERR leak corrupting it)') or diag $out;
    is($d->{hookSpecificOutput}{hookEventName}, 'PreToolUse', 'hookEventName PreToolUse');
    is($d->{hookSpecificOutput}{permissionDecision}, 'deny', 'permissionDecision deny');
    like($d->{hookSpecificOutput}{permissionDecisionReason},
         qr/\Qcrown-jewel:.cwf|.claude\E/, 'reason carries the fixed crown token');
    unlike($out, qr/\Qcwf-claude-settings-merge\E/, 'target path NOT echoed into output');
};

# ----- non-crown write short-circuits to allow (no TCI, no knob action) ------
subtest 'enforce + non-crown task file → allow (crown-jewel-first short-circuit)' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    make_path("$tmp/implementation-guide/180-feature-x");
    my $target = "$tmp/implementation-guide/180-feature-x/a-task-plan.md";
    my ($exit, $out) = run_guard($tmp, $hook, payload('Write', $target));
    is($exit, 0, 'exit 0');
    is($out, '', 'non-crown write permitted — never bricks task-own files');
};

# ----- TC-11: observe mode logs (FindBin-anchored) + permits -----------------
subtest 'observe + crown → logs fixed-key record (no raw path) + permits' => sub {
    plan tests => 6;
    my ($tmp, $hook) = mkrepo(knob => 'observe');
    my $target = "$tmp/.claude/skills/secret-skill";
    my ($exit, $out) = run_guard($tmp, $hook, payload('Edit', $target));
    is($exit, 0, 'exit 0');
    is($out, '', 'observe permits (empty stdout — no deny decision)');
    my $log = read_log($tmp);
    ok(defined $log && length $log, 'a record was written to the FindBin-anchored log');
    my @lines = grep { length } split /\n/, ($log // '');
    is(scalar @lines, 1, 'exactly one JSON record');
    my $rec = eval { JSON::PP->new->decode($lines[0]) };
    is(($rec->{event} // ''), 'planning-guard-observe', 'record event tag present');
    unlike($log, qr/\Qsecret-skill\E/, 'raw target path never recorded');
};

# ----- observe log-write failure is swallowed (still permits) ---------------
subtest 'observe + unwritable log → swallowed, still permits' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(knob => 'observe');
    make_path("$tmp/.cwf/sandbox-violations.log");   # pre-create as a DIR → append fails
    my ($exit, $out) = run_guard($tmp, $hook, payload('Edit', "$tmp/.cwf/x"));
    is($exit, 0, 'exit 0 despite unwritable log');
    is($out, '', 'still permits');
};

# ----- TC-12: knob off / absent → allow; invalid → enforce (fail-closed) -----
subtest 'knob off/absent → allow passthrough; invalid → enforce' => sub {
    plan tests => 5;
    # off
    my ($t1, $h1) = mkrepo(knob => 'off');
    my ($e1, $o1) = run_guard($t1, $h1, payload('Edit', "$t1/.cwf/x"));
    is($o1, '', 'knob off → allow even for a crown-jewel Edit');

    # knob absent (sandbox block present, no planning-write-guard key)
    my ($t2, $h2) = mkrepo();           # knob not set
    my ($e2, $o2) = run_guard($t2, $h2, payload('Edit', "$t2/.cwf/x"));
    is($o2, '', 'knob absent → allow (defaults off)');

    # config file absent entirely → allow (back-compat)
    my ($t3, $h3) = mkrepo(no_config => 1);
    my ($e3, $o3) = run_guard($t3, $h3, payload('Edit', "$t3/.cwf/x"));
    is($o3, '', 'config absent → allow (feature off)');

    # invalid knob value → enforce (fail-closed)
    my ($t4, $h4) = mkrepo(knob => 'bogus');
    my ($e4, $o4) = run_guard($t4, $h4, payload('Edit', "$t4/.cwf/x"));
    my $d4 = eval { JSON::PP->new->decode($o4) };
    is(($d4->{hookSpecificOutput}{permissionDecision} // ''), 'deny',
       'invalid knob value → enforce → deny');
    like(($d4->{hookSpecificOutput}{permissionDecisionReason} // ''),
         qr/\Qcrown-jewel\E/, 'fail-closed deny carries the crown token');
};

# ----- D14 / b- AC7 (Task 303.1.2): input that does not decode takes the path a
# malformed input takes: a deny under `enforce`, a pass under `off`. A config
# that is not valid UTF-8 reads `enforce`, whatever it says.
subtest 'D14: undecodable payload, surrogate file_path, undecodable config' => sub {
    plan tests => 6;
    my $deny = sub {
        my ($out) = @_;
        my $d = eval { JSON::PP->new->decode($out) };
        return ($d->{hookSpecificOutput}{permissionDecision} // '') eq 'deny';
    };
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    my (undef, $o1) = run_guard($tmp, $hook,
        qq({"tool_name":"Edit","tool_input":{"file_path":"$tmp/.cwf/x\xff"}}),
        bytes => 1);   # the payload is deliberately not UTF-8
    ok($deny->($o1), 'a payload that is not valid UTF-8 is denied under enforce');
    my (undef, $o2) = run_guard($tmp, $hook,
        qq({"tool_name":"Edit","tool_input":{"file_path":"$tmp/.cwf/\\ud800x"}}));
    ok($deny->($o2), 'a file_path holding a lone surrogate is denied');

    my ($t3, $h3) = mkrepo(no_config => 1);
    # Bytes: the config is deliberately not UTF-8.
    CWFTest::Fixtures::write_file_bytes("$t3/implementation-guide/cwf-project.json",
        qq({"sandbox":{"planning-write-guard":"off"},"x":"\xff"}));
    my (undef, $o3) = run_guard($t3, $h3, payload('Edit', "$t3/.cwf/x"));
    ok($deny->($o3), 'an undecodable config that sets off still denies (reads enforce)');
    CWFTest::Fixtures::write_file_bytes("$t3/implementation-guide/cwf-project.json", qq({"x":"\xff"}));   # not UTF-8
    my (undef, $o4) = run_guard($t3, $h3, payload('Edit', "$t3/.cwf/x"));
    ok($deny->($o4), 'an undecodable config with no knob denies too');

    my ($t5, $h5) = mkrepo(knob => 'off');
    my ($e5, $o5) = run_guard($t5, $h5,
        qq({"tool_name":"Edit","tool_input":{"file_path":"$t5/.cwf/x\xff"}}),
        bytes => 1);   # the payload is deliberately not UTF-8
    is($o5, '', 'the same invalid payload under a valid off passes');
    is($e5, 0, 'exit 0');
};

# D3 / 303.1 AC4a: a crown-jewel target under a non-ASCII root, in each
# environment: a byte/character mismatch would classify it non-crown and pass.
subtest 'D3: a crown write under a non-ASCII root is denied in every environment' => sub {
    my ($tmp, $hook) = mkrepo(knob => 'enforce', nonascii => 1);
    for my $env ([PERL5OPT => '-CDSLA', LC_ALL => 'C.UTF-8'], [PERL5OPT => undef],
                 [PERL5OPT => undef, LC_ALL => 'C']) {
        local %ENV = %ENV;
        my %e = @$env;
        for (keys %e) { defined $e{$_} ? ($ENV{$_} = $e{$_}) : delete $ENV{$_} }
        my $p = JSON::PP->new->encode({ tool_name => 'Edit',
            tool_input => { file_path => CWF::IO::decode_text("$tmp/.cwf/x") } });
        my (undef, $out) = run_guard($tmp, $hook, $p);
        my $d = eval { JSON::PP->new->decode($out) };
        is(($d->{hookSpecificOutput}{permissionDecision} // ''), 'deny',
           'denied (' . join(' ', map { $_ // '(unset)' } @$env) . ')');
    }
    done_testing;
};

# ----- TC-13: TCI/git STDERR contained — never on the decision stream --------
subtest 'no STDERR leak into the decision (stdout is clean JSON)' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    my ($exit, $out, $err) = run_guard($tmp, $hook, payload('Edit', "$tmp/.cwf/x"));
    my $d = eval { JSON::PP->new->decode($out) };
    ok($d && $d->{hookSpecificOutput}, 'stdout decodes to exactly the decision envelope');
    unlike($out, qr/TaskContextInference|fatal:|warning:/i,
           'no TCI warning / git stderr text on stdout');
};

# ----- Task 283.2: a corrupt task stack denies, and its repair allows --------
subtest 'a corrupt task stack denies a crown write; the repaired stack allows it' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    require lib;
    lib->import("$REPO/.cwf/lib");
    require CWF::WorkflowFiles::V21;
    my $dir = "$tmp/implementation-guide/9-feature-guarded";
    make_path($dir);
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files('feature') }) {
        my $status = $f =~ /\A[a-e]-/ ? 'Finished' : $f =~ /\Af-/ ? 'In Progress' : 'Backlog';
        CWFTest::Fixtures::write_file("$dir/$f", "# x\n\n## Status\n**Status**: $status\n");
    }
    system('git', '-C', $tmp, 'checkout', '-q', '-b', 'feature/9-guarded') == 0 or die;
    my $write_stack = sub {
        CWFTest::Fixtures::write_file("$tmp/.cwf/task-stack", $_[0]);
    };
    my $decision = sub { crown_decision($tmp, $hook) };
    $write_stack->("9-feature-guarded\n\n");
    is($decision->(), 'deny', 'corrupt stack: the crown write is denied');
    $write_stack->("9-feature-guarded\n");
    is($decision->(), 'allow', 'repaired: allowed again in the exec phase');
};

# ----- Task 308: a v2.0 task beside, or on the stack ------------------------
subtest 'a v2.0 sibling does not stop a v2.2 write; a v2.0 stack top still denies' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    require lib;
    lib->import("$REPO/.cwf/lib");
    require CWF::WorkflowFiles::V21;
    my $dir = "$tmp/implementation-guide/9-feature-guarded";
    make_path($dir);
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files('feature') }) {
        my $status = $f =~ /\A[a-e]-/ ? 'Finished' : $f =~ /\Af-/ ? 'In Progress' : 'Backlog';
        CWFTest::Fixtures::write_file("$dir/$f", "# x\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
                                               . "## Status\n**Status**: $status\n");
    }
    CWFTest::Fixtures::create_v20_task("$tmp/implementation-guide/8-feature-old", 'In Progress');
    system('git', '-C', $tmp, 'checkout', '-q', '-b', 'feature/9-guarded') == 0 or die;
    my $decision = sub { crown_decision($tmp, $hook) };
    CWFTest::Fixtures::write_file("$tmp/.cwf/task-stack", "9-feature-guarded\n");
    is($decision->(), 'allow', 'v2.0 sibling: the v2.2 exec-phase crown write is allowed');
    CWFTest::Fixtures::write_file("$tmp/.cwf/task-stack", "8-feature-old\n");
    is($decision->(), 'deny', 'v2.0 task on the stack: the crown write is denied');
};

# ----- Task 330: an unrelated task denies, unless it is cancelled -----------
subtest 'a started unrelated task denies a crown write; a cancelled one does not' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(knob => 'enforce');
    my $ig = "$tmp/implementation-guide";
    my ($dir) = CWFTest::Fixtures::create_task_chain($ig, ['9-feature-guarded', 'Finished']);
    CWFTest::Fixtures::write_file("$dir/f-implementation-exec.md", "# x\n\n## Status\n**Status**: In Progress\n");
    utime time() - 600, time() - 600, glob("$dir/*.md");   # so task 3 wins recency
    my ($other) = CWFTest::Fixtures::create_task_chain($ig, '3-feature-other');
    system('git', '-C', $tmp, 'checkout', '-q', '-b', 'feature/9-guarded') == 0 or die;
    CWFTest::Fixtures::write_file("$tmp/.cwf/task-stack", "9-feature-guarded\n");
    is(crown_decision($tmp, $hook), 'deny', 'a started unrelated task: denied');
    unlink glob("$other/*.md");
    CWFTest::Fixtures::write_file("$other/a-task-plan.md", "# x\n\n## Status\n**Status**: Cancelled\n");
    is(crown_decision($tmp, $hook), 'allow', 'the same task cancelled: allowed');
};

done_testing();
