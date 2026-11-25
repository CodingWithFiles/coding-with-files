#!/usr/bin/env perl
#
# unsupported-layout.t - the v2.0 refusal (Task 308, D4): the class, the raise
# site, refuse_if_unsupported, and the lookups that must not raise.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Basename ();
use File::Path qw(make_path);
use FindBin;
use Cwd ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

use CWFTest::Fixtures qw(write_file run_cmd create_task_chain create_v20_task tap_utf8);
use CWF::TaskPath ();
use CWF::TaskLayout ();

tap_utf8();

my $ROOT = Cwd::abs_path("$FindBin::Bin/..");

my $tmp  = tempdir(CLEANUP => 1);
my $base = "$tmp/implementation-guide";
my $v20  = create_v20_task("$base/31-feature-v20");
my ($v21) = create_task_chain($base, '32-feature-v21');
my $orig = Cwd::getcwd();
chdir $tmp or die "chdir $tmp: $!";

subtest 'trapped: dies with the class, not a broken tree' => sub {
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    my $ok = eval { CWF::TaskPath::unsupported_layout($v20); 1 };
    my $err = $@;
    ok(!$ok, 'dies');
    ok(CWF::TaskPath::is_unsupported_layout($err), 'is_unsupported_layout accepts it');
    ok(!CWF::TaskPath::is_broken_tree($err), 'is_broken_tree rejects it');
    my $msg = "$err";
    like($msg, qr/Task `31-feature-v20`/, 'names the task by its task-path');
    like($msg, qr/v1\.1\.307/, 'names the last release that reads it');
    like($msg, qr/Keep it as history/, 'the keep option');
    like($msg, qr/read it with CwF/, 'the read option');
    like($msg, qr/`git rm -r`/, 'the remove option');
};

subtest 'a hostile dirname is withheld' => sub {
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { CWF::TaskPath::unsupported_layout("$tmp/elsewhere/33-feature-a\e[31mb") };
    my $msg = "$@";
    like($msg, qr/Task `\(withheld\)`/, 'withheld');
    unlike($msg, qr/\e/, 'no control byte printed');
};

subtest 'untrapped: stderr and exit 66' => sub {
    my ($exit, $out, $err) = run_cmd({ chdir => $tmp },
        "$ROOT/.cwf/scripts/command-helpers/context-manager", 'hierarchy', '31');
    is($exit, 66, 'exit 66');
    like($err, qr/uses the old v2\.0 phase-file names/, 'the message on stderr');
};

subtest 'refuse_if_unsupported' => sub {
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    my $rec20 = CWF::TaskPath::resolve_num('31');
    my $rec21 = CWF::TaskPath::resolve_num('32');
    ok(eval { CWF::TaskPath::refuse_if_unsupported($rec21); 1 }, 'a v2.1 record passes');
    ok(eval { CWF::TaskPath::refuse_if_unsupported($v21); 1 }, 'a v2.1 directory passes');
    ok(!eval { CWF::TaskPath::refuse_if_unsupported($rec20); 1 }
       && CWF::TaskPath::is_unsupported_layout($@), 'a v2.0 record raises');
    ok(!eval { CWF::TaskPath::refuse_if_unsupported($v20); 1 }
       && CWF::TaskPath::is_unsupported_layout($@), 'a v2.0 directory raises');
    my ($brief) = grep { $_->{num} eq '31' } CWF::TaskPath::enumerate_tasks($base);
    ok(!eval { CWF::TaskPath::refuse_if_unsupported($brief); 1 }
       && !CWF::TaskPath::is_unsupported_layout($@), 'a brief record dies as misuse');
    my $layout = CWF::TaskLayout::resolve($v20);
    ok(!eval { CWF::TaskPath::refuse_if_unsupported($layout); 1 }
       && !CWF::TaskPath::is_unsupported_layout($@), 'a TaskLayout hash dies as misuse');
};

subtest 'lookups return the record and do not raise' => sub {
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    my $r = CWF::TaskPath::resolve_num('31');
    is($r->{format}, '2.0', 'resolve_num');
    my ($a) = CWF::TaskPath::resolve_any('31');
    is($a->{format}, '2.0', 'resolve_any');
    my ($c) = grep { $_->{num} eq '31' } CWF::TaskPath::find_siblings('32');
    is($c && $c->{format}, '2.0', 'find_siblings');
};

subtest 'the named task raises through resolve_arg / resolve_num_first' => sub {
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    ok(!eval { CWF::TaskPath::resolve_arg('31'); 1 }
       && CWF::TaskPath::is_unsupported_layout($@), 'resolve_arg');
    ok(!eval { CWF::TaskPath::resolve_num_first('31'); 1 }
       && CWF::TaskPath::is_unsupported_layout($@), 'resolve_num_first');
    my ($t) = CWF::TaskPath::resolve_arg('32');
    is($t && $t->{num}, '32', 'a v2.1 task resolves');
};

# TC-1 (B1): F2 refuses like F1; F9, and the v2.2 half of each mixed hierarchy
# (F10a, F11b), do not; the v2.0 half (F10b, F11a) does.
subtest 'TC-1: the B1 shapes, both directions' => sub {
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    local $CWFTest::Fixtures::CHAIN_VERSION = '2.2';
    my $refuses = sub { !eval { CWF::TaskPath::refuse_if_unsupported($_[0]); 1 }
                        && CWF::TaskPath::is_unsupported_layout($@) };
    my $f2 = "$base/41-feature-hdr";
    make_path($f2);
    write_file("$f2/$_", "# x\n\n## Task Reference\n- **Template Version**: 2.0\n\n"
                       . "## Status\n**Status**: Backlog\n")
        for qw(a-plan.md b-requirements.md c-design.md d-implementation.md);
    my ($f9)  = create_task_chain($base, '42-feature-new');
    my ($f10a) = create_task_chain($base, '43-feature-parent');
    my $f10b  = create_v20_task("$f10a/43.1-feature-oldchild");
    my $f11a  = create_v20_task("$base/44-feature-oldparent");
    my ($f11b) = create_task_chain($f11a, '44.1-feature-newchild');
    ok($refuses->($f2),    'F2: v2.0 names with a 2.0 header refuse');
    ok(!$refuses->($f9),   'F9: a v2.2 task passes');
    ok(!$refuses->($f10a), 'F10a: a v2.2 parent of a v2.0 child passes');
    ok($refuses->($f10b),  'F10b: the v2.0 child refuses');
    ok($refuses->($f11a),  'F11a: a v2.0 parent refuses');
    ok(!$refuses->($f11b), 'F11b: its v2.2 child passes');
};

chdir $orig;

# AC3(b): every single-task helper refuses a named v2.0 task with exit 66 and
# the message, through a raise site (c- D5 single-task tier, d- Step 2).
subtest 'AC3(b): each single-task helper refuses the v2.0 task' => sub {
    my $repo = CWFTest::Fixtures::create_git_repo(tempdir(CLEANUP => 1))
        or plan skip_all => 'git unavailable';
    my $ig  = "$repo/implementation-guide";
    my $old = create_v20_task("$ig/31-feature-v20");
    create_task_chain($ig, '32-feature-v21');
    my $msg = CWFTest::Fixtures::scratch_leaf($repo, 31) . '/why.txt';
    write_file($msg, "subject\n");
    # checkpoints-branch-manager takes its task from the branch.
    run_cmd({ chdir => $repo }, 'git', 'checkout', '-q', '-b', 'feature/31-v20');
    my $H = "$ROOT/.cwf/scripts/command-helpers";
    my @cases = (
        ["$H/context-manager", 'hierarchy', '31'],
        ["$H/context-manager", 'inheritance', '31'],
        ["$H/context-inheritance-v2.1", '31'],
        ["$H/status-aggregator-v2.1", '31'],
        ["$H/workflow-manager", 'control', '--current-phase=a-plan', '--task-num=31'],
        ["$H/workflow-manager", 'status', '31'],
        ["$H/workflow-manager", 'gate', '--task-num=31', '--phase=f'],
        ["$H/task-stack", 'push', '31'],
        ["$H/cwf-set-status", "$old/a-plan.md", 'Finished'],
        ["$H/cwf-checkpoint-commit", '31', 'a', "--message-file=$msg",
            '--co-developed-by=Model model-id'],
        ["$H/plan-round-resolve", '--task-num=31', '--plan-type=design'],
        ["$H/plan-mechanical-check", '--task-num=31', '--plan-type=design'],
        # review-report-preserve: t/review-report-preserve.t (it needs a marker).
        ["$H/security-review-changeset", '--phase-stem=design-plan', '--task-num=31'],
        ["$H/cwf-record-code-review-disposition", '--halt', "--file=$old/d-implementation.md"],
        ["$H/cwf-record-finding-resolution", '--task-num=31', '--phase=c',
            '--run-key=bcbdd4156173-1794685123', '--lens=robustness', '--finding=robustness-1',
            '--resolution=applied'],
        ["$H/task-workflow", 'delete', '31'],
        ["$H/cwf-active-hours", '31'],
        ["$H/cwf-exec-size", '--task-num=31'],
        ["$H/checkpoints-branch-manager", 'verify', '31'],
        ["$ROOT/.cwf/scripts/migrations/migrate-v2.1-file-order", '31'],
    );
    my $before = CWFTest::Fixtures::must_read_text("$old/a-plan.md");
    for my $c (@cases) {
        my $name = join ' ', (File::Basename::basename($c->[0]), @$c[1 .. $#$c]);
        $name =~ s/\Q$repo\E/<repo>/g;
        my ($prog, @argv) = @$c;
        my ($exit, $out, $err) = run_cmd({ chdir => $repo }, $prog, @argv);
        is($exit, 66, "$name: exit 66") or diag $err;
        like($err, qr/uses the old v2\.0 phase-file names/, "$name: the message");
    }
    is(CWFTest::Fixtures::must_read_text("$old/a-plan.md"), $before,
       'cwf-set-status left the phase file byte-identical');
    my $plain = "$repo/notes.md";
    write_file($plain, "## Status\n**Status**: Backlog\n");
    my ($exit) = run_cmd({ chdir => $repo }, "$H/cwf-set-status", $plain, 'Finished');
    is($exit, 0, 'cwf-set-status still updates a non-phase file');
};

done_testing();
