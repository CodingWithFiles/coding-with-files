#!/usr/bin/env perl
# checkpoints-branch-manager: the pre-squash guard over the task directory
# (Task 302.3, b- FR3, c- D3; e- TC-L4, TC-L5).
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Fcntl qw(S_IFCHR S_IFBLK S_IFREG);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::Common qw(status_records status_record_class);
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git run_cmd write_file commit_all
                         baseline_line waive_seed);
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/checkpoints-branch-manager";

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

sub git { my ($repo, @a) = @_; my ($rc, $out, $err) = run_cmd({ chdir => $repo }, 'git', @a);
          die "git @a: $err" if $rc; return $out }

# A repository on branch feature/1-a holding task 1 and its finished subtask
# 1.1, everything committed: ($repo, $task_dir, $sub_dir).
sub fixture {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or die 'create_git_repo';
    my ($task, $sub) = create_task_chain("$repo/implementation-guide",
                                         ['1-feature-a', 'Finished'], ['1.1-chore-b', 'Finished']);
    write_file("$task/a-task-plan.md", "# Test Workflow File\n**Task**: 1 (feature)\n\n## Task Reference\n"
                                     . "- **Template Version**: 2.2\n"
                                     . baseline_line($repo) . "\n## Status\n**Status**: Finished\n");
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'task');
    git($repo, 'checkout', '-q', '-b', 'feature/1-a');
    waive($repo);
    return ($repo, $task, $sub);
}

# A waiver seal over the exec chain at HEAD: nothing committed is unreviewed.
sub waive { waive_seed($_[0], 'implementation-guide/1-feature-a') }

sub guard { my ($repo, $cmd) = @_; return run_cmd({ chdir => $repo }, $HELPER, $cmd) }

subtest 'TC-18: verify <num> checks another task\'s squash (Task 326 D6)' => sub {
    my ($repo) = fixture();
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, $HELPER, 'verify', '900');
    is($rc, 0, 'the fixture squash verifies') or diag $err;
    like($out, qr/task 900: squash [0-9a-f]{40} verified/, '...saying so');
    git($repo, 'branch', '-D', '-q', 'chore/900-fixture-checkpoints');
    ($rc, undef, $err) = run_cmd({ chdir => $repo }, $HELPER, 'verify', '900');
    is($rc, 1, 'without its checkpoints branch it does not');
    like($err, qr/does not verify .*no local checkpoints branch/, '...naming the cause');
    ($rc, undef, $err) = run_cmd({ chdir => $repo }, $HELPER, 'verify', '7');
    is($rc, 1, 'a task with no squash exits 1');
    like($err, qr/task 7: no squash commit/, '...saying so');
    ($rc) = run_cmd({ chdir => $repo, stderr => 'merge' }, $HELPER, 'verify', '1;x');
    isnt($rc, 0, 'a crafted number is refused');
};

subtest 'TC-L4: status_records keeps a rename as one record' => sub {
    my ($repo, $task) = fixture();
    write_file("$task/old.md", "x\n");
    git($repo, 'add', '--', "$task/old.md");
    git($repo, 'commit', '-q', '-m', 'old');
    git($repo, 'mv', "$task/old.md", "$task/new.md");
    write_file("$task/z-untracked.md", "z\n");
    my ($recs, $why) = status_records({ chdir => $repo }, [], 'implementation-guide/1-feature-a');
    ok($recs, 'read') or diag $why;
    is_deeply($recs, ["R  implementation-guide/1-feature-a/new.md\0implementation-guide/1-feature-a/old.md",
                      '?? implementation-guide/1-feature-a/z-untracked.md'],
              'the rename carries both paths, and the record after it still parses');
    my ($none, $fail) = status_records({ chdir => tempdir(CLEANUP => 1) }, [], '.');
    ok(!$none && $fail =~ /git status exited/, 'git failing is a reason, not an empty list');

    # A file whose times changed but not its content is what makes status rewrite the index.
    utime 1, 1, "$task/a-task-plan.md" or die "utime: $!";
    my $index = sub { CWFTest::Fixtures::must_read_bytes("$repo/.git/index") };
    my $before = $index->();
    status_records({ chdir => $repo }, [], 'implementation-guide/1-feature-a');
    ok($index->() eq $before, 'reading the status leaves the index alone');
    git($repo, 'status');
    ok($index->() ne $before, '...which a plain status rewrites');
};

subtest 'TC-L5: the device class is taken from lstat, through the seam' => sub {
    is(status_record_class('?? a', S_IFCHR | 0644), 'device', 'a character device is skipped');
    is(status_record_class('?? a', S_IFBLK | 0644), 'device', 'a block device too');
    is(status_record_class('?? a', S_IFREG | 0644), 'refuse', 'a file is refused');
    is(status_record_class(' M a', S_IFCHR | 0644), 'refuse', 'only an untracked entry');
    is(status_record_class('!! a', undef), 'ignored', 'ignored is reported');
    is(status_record_class('warning: could not open directory', undef), 'refuse',
       'a merged warning is refused');
};

subtest 'TC-L5: everything committed passes; create then verify' => sub {
    my ($repo) = fixture();
    my ($rc, $out, $err) = guard($repo, 'create');
    is($rc, 0, 'create') or diag $err;
    like($out, qr/created branch feature\/1-a-checkpoints/, 'and makes the branch');
    ($rc, undef, $err) = guard($repo, 'verify');
    is($rc, 0, 'verify') or diag $err;
};

my @refused = (
    ['an untracked file', sub { write_file("$_[1]/stray.md", "x\n") }, qr/\?\? \S*1-feature-a\/stray\.md/],
    ['an untracked file in the subtask', sub { write_file("$_[2]/stray.md", "x\n") },
     qr/1\.1-chore-b\/stray\.md/],
    ['an uncommitted change', sub { write_file("$_[1]/b-requirements-plan.md", "edited\n") },
     qr/ M \S*b-requirements-plan\.md/],
    ['a staged rename, naming both paths', sub {
        git($_[0], 'mv', "$_[1]/b-requirements-plan.md", "$_[1]/renamed.md") },
     qr/renamed\.md.*b-requirements-plan\.md/],
    ['an untracked nested repository', sub {
        make_path("$_[1]/nested"); git("$_[1]/nested", 'init', '-q');
        write_file("$_[1]/nested/f", "x\n") }, qr/nested/],
    ['an untracked symlink to /dev/null', sub { symlink('/dev/null', "$_[1]/null") or die $! },
     qr/1-feature-a\/null/],
    ['a name with a control character', sub { write_file("$_[1]/a\tb.md", "x\n") },
     qr/a\\x\{9\}b\.md/],
);
for my $c (@refused) {
    my ($what, $make, $names) = @$c;
    subtest "TC-L5: $what is refused by create and verify" => sub {
        my ($repo, $task, $sub) = fixture();
        $make->($repo, $task, $sub);
        for my $cmd ('create', 'verify') {
            my ($rc, $out, $err) = guard($repo, $cmd);
            is($rc, 1, "$cmd refuses") or diag $err;
            like($err, qr/not committed in task 1: /, "$cmd: says what");
            like($err, $names, "$cmd: names it");
            like($err, qr/commit it or remove it/, "$cmd: and the action");
        }
        is((run_cmd({ chdir => $repo }, 'git', 'rev-parse', '--verify', '-q',
                   'feature/1-a-checkpoints'))[0], 1, 'no checkpoints branch was made');
    };
}

subtest 'TC-L5: an unreadable directory hiding an untracked file is refused' => sub {
    plan skip_all => 'root reads a mode-000 directory' if $> == 0;
    my ($repo, $task) = fixture();
    write_file("$task/locked/hidden.md", "x\n");
    chmod 0000, "$task/locked" or die $!;
    my ($rc, undef, $err) = guard($repo, 'create');
    chmod 0700, "$task/locked";
    is($rc, 1, 'refused, though git exits 0') or diag $err;
    like($err, qr/locked/, 'naming the directory git could not read');
};

subtest 'TC-L5: an ignored file is reported, not refused' => sub {
    my ($repo, $task) = fixture();
    write_file("$task/.gitignore", "*.log\n");
    git($repo, 'add', '--', "$task/.gitignore");
    git($repo, 'commit', '-q', '-m', 'ignore');
    waive($repo);
    write_file("$task/x.log", "x\n");
    my ($rc, undef, $err) = guard($repo, 'create');
    is($rc, 0, 'create passes') or diag $err;
    like($err, qr/ignored in task 1: \S*x\.log/, 'and reports it');
};

# Task 324 (owner): untracked work below the top level is work a commit leaves
# out, whichever task directory holds it, so the squash refuses it.
subtest 'TC-L5: untracked work anywhere below the top refuses the squash' => sub {
    my ($repo) = fixture();
    write_file("$repo/implementation-guide/2-feature-c/stray.md", "x\n");
    my ($rc, undef, $err) = guard($repo, 'create');
    is($rc, 1, 'refuses');
    like($err, qr{2-feature-c/stray\.md}, 'naming the file');
};

subtest 'TC-L5: a symlinked task directory is refused' => sub {
    my ($repo) = fixture();
    my $away = tempdir(CLEANUP => 1) . '/moved';
    rename("$repo/implementation-guide/1-feature-a", $away) or die $!;
    symlink($away, "$repo/implementation-guide/1-feature-a") or die $!;
    # The task-tree resolver refuses a task-shaped link before the guard runs;
    # either way nothing is created.
    my ($rc, undef, $err) = guard($repo, 'create');
    isnt($rc, 0, 'refused') or diag $err;
    like($err, qr/symlink/, 'naming why');
};

subtest 'TC-L5: a symlinked level above the task directory is refused' => sub {
    my ($repo) = fixture();
    my $away = tempdir(CLEANUP => 1) . '/ig';
    rename("$repo/implementation-guide", $away) or die $!;
    symlink($away, "$repo/implementation-guide") or die $!;
    my ($rc, undef, $err) = guard($repo, 'create');
    isnt($rc, 0, 'refused') or diag $err;
};

subtest 'TC-L5: git that cannot be read is refused' => sub {
    my ($repo) = fixture();
    write_file("$repo/.git/index", "not an index\n");
    my ($rc, undef, $err) = guard($repo, 'create');
    is($rc, 1, 'refused') or diag $err;
    like($err, qr/cannot read the task directory's state/, 'naming why');
};

subtest 'TC-L5: a task number with no directory is refused' => sub {
    my ($repo) = fixture();
    git($repo, 'checkout', '-q', '-b', 'feature/9-nope');
    for my $cmd ('create', 'verify') {
        my ($rc, undef, $err) = guard($repo, $cmd);
        isnt($rc, 0, "$cmd refuses") or diag $err;
        like($err, qr/task:? 9/, "$cmd names the task");
    }
};

subtest 'TC-L5: a branch naming no task passes as before' => sub {
    my ($repo) = fixture();
    git($repo, 'checkout', '-q', '-b', 'scratch');
    write_file("$repo/implementation-guide/1-feature-a/stray.md", "x\n");
    my ($rc, undef, $err) = guard($repo, 'create');
    is($rc, 0, 'passes') or diag $err;
};

# ===========================================================================
# Task 302.5 TC-S4: the keepalive-ref sweep.
# ===========================================================================

my $K = 'abcdef012345-1791790075';
my $DECLINE = "keepalive refs kept: task 1: retrospective not Finished\n";

sub refs { my ($repo) = @_; return [sort split /\n/, git($repo, 'for-each-ref', '--format=%(refname)', 'refs/cwf/')] }
sub put_refs { my ($repo, @r) = @_; git($repo, 'update-ref', $_, 'HEAD') for @r }

# A git wrapper first on PATH that fails one subcommand; returns the PATH to use.
sub failing_git {
    my ($sub) = @_;
    my $bin = tempdir(CLEANUP => 1);
    my $real = (grep { -x "$_/git" } split /:/, $ENV{PATH})[0] . '/git';
    write_file("$bin/git", "#!/bin/sh\nfor a in \"\$\@\"; do [ \"\$a\" = $sub ] && exit 1; done\n"
                         . "exec '$real' \"\$\@\"\n");
    chmod 0700, "$bin/git" or die;
    return "$bin:$ENV{PATH}";
}

my @MINE = map { "refs/cwf/$_" } "1/$K", "1.1/$K", "1.1.1/$K", '1/not-a-key', '1.1/a/b';
my @THEIRS = map { "refs/cwf/$_" } "10/$K", '1.backup', "1.x/k";

subtest 'TC-S4: create sweeps the task\'s and its descendants\' refs, no one else\'s' => sub {
    my ($repo) = fixture();
    put_refs($repo, @MINE, @THEIRS);
    my $walk = "$FindBin::Bin/../.cwf/scripts/command-helpers/status-aggregator-v2.1";
    my (undef, $view) = run_cmd({ chdir => $repo }, $walk, '1', '--workflow');
    like($view, qr/^  keepalive refs: 5 kept$/m, 'the walk counts what the sweep will delete');
    my ($rc, $out, $err) = guard($repo, 'create');
    is($rc, 0, 'create') or diag $err;
    like($out, qr/^swept 5 keepalive refs$/m, 'says how many');
    is_deeply(refs($repo), [sort @THEIRS], 'only refs outside task 1 remain');
    ($rc, $out) = guard($repo, 'create');
    isnt($rc, 0, 'a re-run fails at git branch...');
    like($out, qr/^swept 0 keepalive refs$/m, '...having swept first');
};

my %decline = (
    'open'     => sub { write_file("$_[1]/j-retrospective.md", "## Status\n**Status**: In Progress\n") },
    'Skipped'  => sub { write_file("$_[1]/j-retrospective.md", "## Status\n**Status**: Skipped\n") },
    'Cancelled' => sub { write_file("$_[1]/j-retrospective.md", "## Status\n**Status**: Cancelled\n") },
    'absent'   => sub { git($_[0], 'rm', '-q', "$_[1]/j-retrospective.md") },
    'a symlink to a Finished file' => sub {
        rename("$_[1]/j-retrospective.md", "$_[1]/other.md") or die;
        symlink('other.md', "$_[1]/j-retrospective.md") or die },
);
for my $name (sort keys %decline) {
    subtest "TC-S4: j- $name: nothing is swept" => sub {
        my ($repo, $task) = fixture();
        put_refs($repo, @MINE);
        $decline{$name}->($repo, $task);
        commit_all($repo, $name);
        waive($repo);
        my ($rc, $out, $err) = guard($repo, 'create');
        is($rc, 0, 'create still exits 0') or diag $err;
        like($out, qr/^\Q$DECLINE\E/m, 'the one fixed line');
        is_deeply(refs($repo), [sort @MINE], 'nothing deleted');
        git($repo, 'branch', '-D', 'feature/1-a-checkpoints');
        ($rc, $out) = guard($repo, 'sweep');
        is($rc, 1, 'sweep exits non-zero on the decline');
    };
}

subtest 'TC-S4: an unreadable j-: nothing is swept' => sub {
    plan skip_all => 'root reads a mode-000 file' if $> == 0;
    my ($repo, $task) = fixture();
    put_refs($repo, @MINE);
    chmod 0000, "$task/j-retrospective.md" or die;
    my ($rc, $out, $err) = guard($repo, 'sweep');
    chmod 0600, "$task/j-retrospective.md";
    # git cannot hash it, so it reads as modified: the record-gap gate refuses
    # before the j- check is reached. Fails closed either way.
    is($rc, 1, 'sweep refuses');
    like($err, qr/not committed in task 1: .*j-retrospective\.md/, '...at the record-gap gate');
    is_deeply(refs($repo), [sort @MINE], 'nothing deleted');
};

for my $c (['install', 'not in the phase set'], ['spike', 'the phase set undetermined']) {
    my ($type, $what) = @$c;
    subtest "TC-S4: $what: nothing is swept" => sub {
        my $repo = create_git_repo(tempdir(CLEANUP => 1)) or die;
        my $dir = "$repo/implementation-guide/1-$type-a";
        write_file("$dir/j-retrospective.md", "## Status\n**Status**: Finished\n");
        write_file("$dir/a-task-plan.md", "## Task Reference\n- **Template Version**: 2.2\n" . baseline_line($repo)
                                        . "\n## Status\n**Status**: Finished\n");
        commit_all($repo, 'task');
        git($repo, 'checkout', '-q', '-b', "$type/1-a");
        waive_seed($repo, "implementation-guide/1-$type-a");
        put_refs($repo, "refs/cwf/1/$K");
        my ($rc, $out, $err) = guard($repo, 'sweep');
        is($rc, 1, 'sweep declines') or diag $err;
        is($out, $DECLINE, 'the one fixed line');
        is_deeply(refs($repo), ["refs/cwf/1/$K"], 'nothing deleted');
    };
}

subtest 'TC-S4: an open grandchild under a Cancelled child loses its refs (stated limit)' => sub {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or die;
    create_task_chain("$repo/implementation-guide", ['1-feature-a', 'Finished'],
                      ['1.1-chore-b', 'Cancelled'], ['1.1.1-chore-c', 'In Progress']);
    write_file("$repo/implementation-guide/1-feature-a/a-task-plan.md", "## Task Reference\n"
               . "- **Template Version**: 2.2\n" . baseline_line($repo) . "\n## Status\n**Status**: Finished\n");
    commit_all($repo, 'tasks');
    git($repo, 'checkout', '-q', '-b', 'feature/1-a');
    waive($repo);
    put_refs($repo, "refs/cwf/1.1.1/$K");
    my ($rc, undef, $err) = guard($repo, 'sweep');
    is($rc, 0, 'the gate checks direct children only') or diag $err;
    is_deeply(refs($repo), [], 'the grandchild\'s refs are gone');
};

subtest 'TC-S4: symbolic refs are deleted themselves, never their targets' => sub {
    my ($repo) = fixture();
    git($repo, 'branch', 'x');
    put_refs($repo, "refs/cwf/1/b");
    git($repo, 'symbolic-ref', 'refs/cwf/1/s', 'refs/heads/x');
    git($repo, 'symbolic-ref', 'refs/cwf/1/z', 'refs/cwf/1/b');
    my ($rc, $out, $err) = guard($repo, 'sweep');
    is($rc, 0, 'sweep') or diag $err;
    is_deeply(refs($repo), [], 'symrefs and their in-prefix target all gone');
    ok(eval { git($repo, 'rev-parse', '--verify', '-q', 'refs/heads/x'); 1 }, 'the branch stays');
    ($rc, $out) = guard($repo, 'sweep');
    is($out, "swept 0 keepalive refs\n", 'a later sweep lists none');
};

subtest 'TC-S4: a listing failure sweeps nothing; create still branches' => sub {
    my ($repo) = fixture();
    put_refs($repo, @MINE);
    local $ENV{PATH} = failing_git('for-each-ref');
    my ($rc, $out, $err) = guard($repo, 'create');
    is($rc, 0, 'create exits 0') or diag $err;
    like($err, qr/cannot list keepalive refs .*; none swept$/m, 'warns none swept');
    like($out, qr/created branch/, 'and branches');
    unlike($out, qr/swept 0/, 'never prints swept 0');
    ($rc) = guard($repo, 'sweep');
    is($rc, 1, 'sweep exits non-zero');
    local $ENV{PATH} = $ENV{PATH} =~ s/\A[^:]+://r;
    is_deeply(refs($repo), [sort @MINE], 'nothing deleted');
};

subtest 'TC-S4: a delete failure names the refs left, printable; create exits 0' => sub {
    my ($repo) = fixture();
    my $odd = "refs/cwf/1/\x{200b}odd";
    my $bytes = CWF::IO::encode_text($odd);
    put_refs($repo, "refs/cwf/1/$K", $bytes);
    my $gitdir = "$repo/.git";
    write_file("$gitdir/$bytes.lock", '');
    my ($rc, $out, $err) = guard($repo, 'create');
    is($rc, 0, 'create exits 0') or diag $err;
    like($err, qr/keepalive refs not swept: refs\/cwf\/1\/\\x\{[0-9a-f]+\}.*odd; run checkpoints-branch-manager sweep/,
         'names the ref left, escaped');
    unlike($err, qr/\x{200b}/, 'no raw format character');   # $err is text
    git($repo, 'branch', '-D', 'feature/1-a-checkpoints');
    ($rc) = guard($repo, 'sweep');
    is($rc, 1, 'sweep exits non-zero while it stands');
    unlink "$gitdir/$bytes.lock" or die;
    ($rc, $out) = guard($repo, 'sweep');
    is($rc, 0, 'sweep exits 0 once it can delete it');
    is_deeply(refs($repo), [], 'all gone');
};

subtest 'TC-S4: sweep is gated as create is' => sub {
    my ($repo, $task, $sub) = fixture();
    put_refs($repo, @MINE);
    write_file("$sub/a-task-plan.md", "## Status\n**Status**: In Progress\n");
    commit_all($repo, 'open child');
    my ($rc, undef, $err) = guard($repo, 'sweep');
    isnt($rc, 0, 'an open child refuses') or diag $err;
    is_deeply(refs($repo), [sort @MINE], 'nothing deleted');

    git($repo, 'checkout', '-q', '-b', 'scratch');
    ($rc, undef, $err) = guard($repo, 'sweep');
    is($rc, 1, 'a branch naming no task: non-zero');
    like($err, qr/branch names no task/, '...saying so');
};

subtest 'TC-S4: from <branch>-checkpoints after the task branch is gone' => sub {
    my ($repo) = fixture();
    my ($rc, undef, $err) = guard($repo, 'create');
    is($rc, 0, 'create') or diag $err;
    put_refs($repo, @MINE);
    git($repo, 'checkout', '-q', 'feature/1-a-checkpoints');
    git($repo, 'branch', '-D', 'feature/1-a');
    my $out;
    ($rc, $out, $err) = guard($repo, 'sweep');
    is($rc, 0, 'every gate passes') or diag $err;
    is_deeply(refs($repo), [], 'swept');
};

subtest 'TC-S4: a linked worktree decides from its own tree' => sub {
    my ($repo, $task) = fixture();
    # The main checkout's j- is open; the worktree's (the task branch) is Finished.
    git($repo, 'checkout', '-q', '-b', 'main-side');
    write_file("$task/j-retrospective.md", "## Status\n**Status**: In Progress\n");
    commit_all($repo, 'main side open');
    my $wt = tempdir(CLEANUP => 1) . '/wt';
    git($repo, 'worktree', 'add', '-q', $wt, 'feature/1-a');
    put_refs($repo, @MINE);
    my ($rc, $out, $err) = guard($wt, 'sweep');
    is($rc, 0, 'the worktree\'s own j- decides') or diag $err;
    is_deeply(refs($repo), [], 'swept');

    # A child, and then a task, that exist only on the worktree's branch.
    create_task_chain("$wt/implementation-guide/1-feature-a", ['1.2-chore-open', 'In Progress']);
    commit_all($wt, 'open child in worktree');
    ($rc, undef, $err) = guard($wt, 'sweep');
    isnt($rc, 0, 'an open child only on the task branch blocks the gate') or diag $err;
    git($wt, 'reset', '-q', '--hard', 'HEAD~1');

    # Task 1 is not squashed on this branch: task 5 starts after a closure of its own (Task 326).
    baseline_line($wt);
    create_task_chain("$wt/implementation-guide", ['5-feature-wt', 'Finished']);
    my (undef, $wbase) = run_cmd({ chdir => $wt }, 'git', 'rev-parse', 'HEAD');
    chomp $wbase;
    write_file("$wt/implementation-guide/5-feature-wt/a-task-plan.md",
               "# Plan\n\n## Task Reference\n- **Template Version**: 2.2\n- **Baseline Commit**: $wbase\n\n"
             . "## Status\n**Status**: Finished\n");
    commit_all($wt, 'worktree-only task');
    waive_seed($wt, "$wt/implementation-guide/5-feature-wt");
    git($wt, 'checkout', '-q', '-b', 'feature/5-wt');
    put_refs($wt, "refs/cwf/5/$K");
    ($rc, $out, $err) = guard($wt, 'create');
    is($rc, 0, 'a worktree-only task passes create') or diag $err;
    like($out, qr/swept 1 keepalive refs/, '...and sweeps');
    ($rc, undef, $err) = guard($wt, 'verify');
    is($rc, 0, '...and verify') or diag $err;
};

done_testing;
