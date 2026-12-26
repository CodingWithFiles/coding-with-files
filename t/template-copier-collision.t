#!/usr/bin/env perl
#
# template-copier-collision.t - Task 295, FR4-FR8: task creation refuses a
# task-num or slug already in use, refuses when the task tree cannot be read,
# lets a re-run of the same task through, and a refusal writes nothing.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path ();
use FindBin;
use Cwd qw(abs_path);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file run_cmd);

CWFTest::Fixtures::tap_utf8();

my $LIVE = abs_path("$FindBin::Bin/..");
# Task chains at the pool's version: a subtask is refused under any other (Task 302.6).
require CWF::WorkflowFiles;
my $POOL = CWF::WorkflowFiles::pool_version();
$CWFTest::Fixtures::CHAIN_VERSION = $POOL;
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

# A fresh repo per case holding the given task chains, with an empty stack.
sub fixture {
    my (@chains) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or plan skip_all => 'git unavailable';
    system('cp', '-a', "$LIVE/.cwf", "$repo/.cwf") == 0 or die "cp .cwf: $?";
    system('chmod', '-R', 'u+w', "$repo/.cwf") == 0 or die "chmod: $?";
    unlink "$repo/.cwf/task-stack", "$repo/.cwf/task-stack.lock";
    my $ig = "$repo/implementation-guide";
    File::Path::make_path($ig);
    system('cp', "$LIVE/implementation-guide/cwf-project.json", "$ig/cwf-project.json") == 0
        or die "cp config: $?";
    create_task_chain($ig, @$_) for @chains;
    return ($repo, $ig);
}

sub stack { my ($repo, @t) = @_; write_file("$repo/.cwf/task-stack", join '', map { "$_\n" } @t) }

sub create {
    my ($repo, $num, $desc, $type) = @_;
    return run_cmd({ chdir => $repo }, "$repo/.cwf/scripts/command-helpers/template-copier-v2.1",
                   '--task-type=' . ($type // 'chore'), "--task-num=$num", "--description=$desc");
}

# grep -e: glob returns a wildcard-free pattern whether or not it exists.
sub dirs_matching { my @d = grep { -e } glob($_[0]); return scalar @d }

subtest 'TC-C1: a task-num already in use is refused' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha']);
    my ($rc, undef, $err) = create($repo, '5', 'beta');
    is($rc, 2, 'exit 2');
    like($err, qr/^\[CWF\] ERROR: task-num 5 is already used by .*5-chore-alpha/m, 'names the existing task');
    ok(!dirs_matching("$ig/5-chore-beta"), 'nothing created');
};

subtest 'TC-C2: a slug already in use at the top level is refused' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha']);
    my ($rc, undef, $err) = create($repo, '6', 'alpha');
    is($rc, 2, 'exit 2');
    like($err, qr/^\[CWF\] ERROR: slug 'alpha' is already used by .*5-chore-alpha/m, 'names the existing task');
    ok(!dirs_matching("$ig/6-*"), 'nothing created');
};

subtest 'TC-C3: a slug already used by a subtask is refused' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha', '5.1-bugfix-gamma']);
    my ($rc, undef, $err) = create($repo, '6', 'gamma');
    is($rc, 2, 'exit 2');
    like($err, qr/slug 'gamma' is already used by .*5\.1-bugfix-gamma/, 'names the subtask');
    ok(!dirs_matching("$ig/6-*"), 'nothing created');
};

subtest 'TC-C4: a subtask task-num already in use is refused' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha', '5.1-bugfix-gamma']);
    stack($repo, '5-chore-alpha');
    my ($rc, undef, $err) = create($repo, '5.1', 'delta');
    is($rc, 2, 'exit 2');
    like($err, qr/task-num 5\.1 is already used by .*5\.1-bugfix-gamma/, 'names the existing subtask');
    ok(!dirs_matching("$ig/5-chore-alpha/5.1-chore-delta"), 'nothing created');
};

# Task 302.6 (D9): a subtask is created at the pool's version, so its parent
# must be at it; one whose version cannot be read is refused too.
subtest 'TC-C11: a subtask under a parent of another version is refused' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha']);
    stack($repo, '5-chore-alpha');
    my $hdr = sub { "# x\n\n## Task Reference\n- **Template Version**: $_[0]\n" };
    my $other = $POOL eq '2.2' ? '2.1' : '2.2';
    write_file("$ig/5-chore-alpha/$_", $hdr->($other))
        for grep { /\A[a-j]-/ } map { File::Basename::basename($_) } glob("$ig/5-chore-alpha/*.md");
    my ($rc, undef, $err) = create($repo, '5.1', 'delta');
    is($rc, 2, 'exit 2');
    like($err, qr/parent-version-not-current: parent task 5 is v\Q$other\E, and new tasks are v\Q$POOL\E/,
         'naming both versions');
    ok(!dirs_matching("$ig/5-chore-alpha/5.1-*"), 'nothing created');

    write_file("$ig/5-chore-alpha/a-task-plan.md", $hdr->($POOL));
    ($rc, undef, $err) = create($repo, '5.1', 'delta');
    is($rc, 2, 'a parent whose version cannot be read: exit 2');
    like($err, qr/parent task 5 is unreadable \(format-version-mixed\)/, 'naming why');
};

subtest 'a new task, and a subtask of it, are at the pool version' => sub {
    my ($repo, $ig) = fixture();
    my ($rc, undef, $err) = create($repo, '7', 'fresh', 'feature');
    is($rc, 0, 'top-level task created') or diag $err;
    is(CWF::TaskPath::detect_format("$ig/7-feature-fresh"), $POOL, "top-level task is v$POOL");
    stack($repo, '7-feature-fresh');
    CWFTest::Fixtures::close_planning("$ig/7-feature-fresh");
    ($rc, undef, $err) = create($repo, '7.1', 'child', 'feature');
    is($rc, 0, 'subtask created') or diag $err;
    is(CWF::TaskPath::detect_format("$ig/7-feature-fresh/7.1-feature-child"), $POOL, "subtask is v$POOL");
};

SKIP: {
    skip 'directory modes do not bind as root', 3 if $> == 0;

    subtest 'TC-C5: an unreadable task directory refuses creation' => sub {
        my ($repo, $ig) = fixture(['5-chore-alpha']);
        chmod 0000, "$ig/5-chore-alpha" or die;
        my ($rc, undef, $err) = create($repo, '6', 'beta');
        chmod 0700, "$ig/5-chore-alpha";
        is($rc, 2, 'exit 2');
        like($err, qr/^\[CWF\] ERROR: .*5-chore-alpha.*could not be read/m, 'names the unreadable path');
        ok(!dirs_matching("$ig/6-*"), 'nothing created');
    };

    # 0300: the config file inside stays reachable by name, the listing does not.
    subtest 'TC-C6a: an unreadable task root refuses a top-level task' => sub {
        my ($repo, $ig) = fixture(['5-chore-alpha']);
        chmod 0300, $ig or die;
        my ($rc, undef, $err) = create($repo, '6', 'beta');
        chmod 0700, $ig;
        is($rc, 2, 'exit 2, not an uncaught die') or diag $err;
        like($err, qr/^\[CWF\] ERROR: .*cannot read/m, 'names what could not be read');
        ok(!dirs_matching("$ig/6-*"), 'nothing created');
    };

    subtest 'TC-C6b: an unreadable task root refuses a subtask' => sub {
        my ($repo, $ig) = fixture(['5-chore-alpha']);
        stack($repo, '5-chore-alpha');
        chmod 0300, $ig or die;
        my ($rc, undef, $err) = create($repo, '5.1', 'beta');
        chmod 0700, $ig;
        is($rc, 2, 'exit 2, not an uncaught die') or diag $err;
        like($err, qr/^\[CWF\] ERROR: .*cannot read/m, 'names what could not be read');
        ok(!dirs_matching("$ig/5-chore-alpha/5.1-*"), 'nothing created');
    };
}

subtest 'TC-C7: re-running creation of the same task is not a collision' => sub {
    my ($repo, $ig) = fixture();
    my ($rc1, undef, $err1) = create($repo, '6', 'beta');
    is($rc1, 0, 'first create succeeds') or diag $err1;
    my ($rc2, $out2, $err2) = create($repo, '6', 'beta');
    is($rc2, 0, 'the re-run succeeds') or diag $err2;
    like($out2, qr/^Branch: chore\/6-beta$/m, 'and prints its branch');
};

subtest 'TC-C10: a walk that dies with a false value is not a collision-free tree' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha']);
    my $tp = "$repo/.cwf/lib/CWF/TaskPath.pm";
    chmod 0600, $tp;
    my $text = CWFTest::Fixtures::read_file($tp);
    $text =~ s/^(sub enumerate_tasks \{)/$1 die bless({}, 'T295::Empty');/m or die 'no enumerate_tasks';
    write_file($tp, $text . qq{\npackage T295::Empty;\nuse overload '""' => sub { '' }, 'bool' => sub { 0 }, fallback => 1;\n1;\n});
    my ($rc) = create($repo, '6', 'beta');
    isnt($rc, 0, 'creation does not succeed');
    ok(!dirs_matching("$ig/6-*"), 'nothing created');
};

# Task 308: no phase file is created in a v2.0 task directory.
subtest 'Task 308: a v2.0 task directory is refused, nothing written' => sub {
    my ($repo, $ig) = fixture();
    my $old = CWFTest::Fixtures::create_v20_task("$ig/6-chore-beta");
    my @before = sort glob("$old/*");
    my ($rc, undef, $err) = create($repo, '6', 'beta');
    is($rc, 66, 'exit 66') or diag $err;
    like($err, qr/uses the old v2\.0 phase-file names/, 'the refusal');
    is_deeply([ sort glob("$old/*") ], \@before, 'no phase file created');
};

subtest 'TC-C9: an unused identifier still creates' => sub {
    my ($repo, $ig) = fixture(['5-chore-alpha']);
    my ($rc, undef, $err) = create($repo, '6', 'beta');
    is($rc, 0, 'created') or diag $err;
    ok(dirs_matching("$ig/6-chore-beta"), 'on disk');
};

done_testing();
