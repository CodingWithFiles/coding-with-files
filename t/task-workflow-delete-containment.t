#!/usr/bin/env perl
#
# t/task-workflow-delete-containment.t - Task 289.2, Step 1: delete removes only a
# task directory it has checked, and refuses before changing anything when the
# directory holds a link, a nested task, an unreadable directory or a dot-named
# entry. TC numbers are 289.2's e-testing-plan.md.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd mode_guard permissions_enforced install_cwf);

my $DELETE = "$FindBin::Bin/../.cwf/scripts/command-helpers/task-workflow.d/delete";
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $TASK   = '5-feature-p';
my $BRANCH = 'feature/5-p';

sub git { my ($repo, @a) = @_; my ($x, $o, $e) = run_cmd({ cwd => $repo }, 'git', @a); die "git @a: $e" if $x; chomp $o; return $o }

# A repo on main with the task tree committed, checked out on the task's branch,
# the task directory untracked and on top of the task stack.
sub fixture {
    my (%o) = @_;
    my $repo = create_git_repo($o{parent} // tempdir(CLEANUP => 1)) or return;
    install_cwf($repo) if $o{cwf};   # a copy of this checkout's .cwf/, run from there
    git($repo, 'branch', '-M', 'main');
    write_file("$repo/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n");
    make_path("$repo/.cwf");
    write_file("$repo/implementation-guide/cwf-project.json", "{}\n");
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'base');
    my $base = git($repo, 'rev-parse', 'HEAD');
    git($repo, 'checkout', '-q', '-b', $BRANCH);
    my ($dir) = create_task_chain("$repo/implementation-guide", $TASK);
    write_file("$dir/a-task-plan.md",
               read_file("$dir/a-task-plan.md") . "- **Baseline Commit**: $base\n");
    write_file("$repo/.cwf/task-stack", "$TASK\n");
    return ($repo, $dir);
}

# Everything a refusal must leave as it was.
sub snapshot {
    my ($repo, $dir) = @_;
    my @st = lstat $dir;
    my @names;
    if (opendir my $dh, $dir) { @names = sort grep { $_ ne '.' && $_ ne '..' } readdir $dh }
    return {
        target   => @st ? join(':', @st[0, 1, 2]) : 'absent',
        entries  => join(',', @names),
        branches => git($repo, 'for-each-ref', '--format=%(refname) %(objectname)', 'refs/heads'),
        head     => git($repo, 'rev-parse', 'HEAD') . ' ' . (eval { git($repo, 'symbolic-ref', '-q', 'HEAD') } // 'detached'),
        stack    => read_file("$repo/.cwf/task-stack") // '',
    };
}

sub delete_task {
    my ($repo, %o) = @_;
    $o{shim} //= 'DeleteSwap' if defined $o{swap};
    local $ENV{CWF_TEST_SWAP} = $o{swap} if defined $o{swap};
    local @ENV{ keys %{ $o{env} // {} } } = values %{ $o{env} // {} };
    local $ENV{PERL5LIB} = join ':', grep { defined && length } "$FindBin::Bin/lib", $ENV{PERL5LIB}
        if defined $o{shim};
    local $ENV{PERL5OPT} = join ' ', grep { defined && length } $ENV{PERL5OPT}, "-MCWFTestShim::$o{shim}"
        if defined $o{shim};
    return run_cmd({ cwd => $repo }, $o{script} // $DELETE, $o{id} // '5');
}

# Assert a refusal that changed nothing.
sub refused_unchanged {
    my ($what, $repo, $dir, $before, $rc, $err, $names, $want_rc) = @_;
    $want_rc //= 1;
    is($rc, $want_rc, "$what: refused (exit $want_rc)") or diag $err;
    like($err, $names, "$what: names the blocker") if $names;
    unlike($err, qr/\e/, "$what: no ESC byte in the refusal");
    is_deeply(snapshot($repo, $dir), $before, "$what: tree, branches, HEAD and stack unchanged");
}

my $PERMS;   # undef until probed: permission cases skip as root
sub perms_ok {
    $PERMS //= permissions_enforced(tempdir(CLEANUP => 1));
    return $PERMS;
}

subtest 'TC-1.1: a blocker beneath the target refuses before anything changes' => sub {
    my @cases = (
        [ 'symlinked file', sub { symlink "$_[1]/elsewhere.md", "$_[0]/z-link.md" or die }, qr/symlink: .*z-link\.md/ ],
        [ 'symlinked directory', sub { mkdir "$_[1]/other" or die; symlink "$_[1]/other", "$_[0]/linkdir" or die }, qr/symlink: .*linkdir/ ],
        [ 'nested task under plan-reviews', sub { make_path("$_[0]/plan-reviews/5.1-feature-z") }, qr/nested task: .*plan-reviews\/5\.1-feature-z/ ],
        [ 'dot-named symlink', sub { symlink '/nonexistent', "$_[0]/.lnk" or die }, qr/dot-named entry: .*\.lnk/ ],
        [ 'dot-named directory holding a task', sub { make_path("$_[0]/.hid/5.1-feature-z") }, qr/dot-named entry: .*\.hid/ ],
        [ '000 subdirectory', sub { mkdir "$_[0]/sub" or die; chmod 0000, "$_[0]/sub" or die }, qr/unreadable directory: .*sub/, 'perm', 'sub' ],
        [ 'r-- subdirectory', sub { mkdir "$_[0]/sub" or die; write_file("$_[0]/sub/f", "x\n"); chmod 0400, "$_[0]/sub" or die }, qr/unreadable directory: .*sub/, 'perm', 'sub' ],
        [ 'dot-named 000 directory', sub { mkdir "$_[0]/.hid" or die; chmod 0000, "$_[0]/.hid" or die }, qr/dot-named entry: .*\.hid/, 'perm', '.hid' ],
    );
    for my $c (@cases) {
        my ($what, $plant, $names, $perm, $guarded) = @$c;
        SKIP: {
            skip "$what: permission bits not enforced (root?)", 4 if $perm && !perms_ok();
            my ($repo, $dir) = fixture() or skip 'git unavailable', 4;
            my $guard = $guarded ? mode_guard("$dir/$guarded", 0700) : undef;
            $plant->($dir, $repo);
            my $before = snapshot($repo, $dir);
            my ($rc, undef, $err) = delete_task($repo);
            refused_unchanged($what, $repo, $dir, $before, $rc, $err, $names);
        }
    }
};

subtest 'TC-1.2: the target itself is not a plain, readable directory' => sub {
    {
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        my $real = "$repo/real-task";
        rename $dir, $real or die;
        symlink $real, $dir or die;
        my $before = snapshot($repo, $dir);
        my ($rc, undef, $err) = delete_task($repo);
        # Named like a task, the link is a broken tree: exit 65 at resolution.
        refused_unchanged('symlinked target', $repo, $dir, $before, $rc, $err,
                          qr/task-shaped-link: [^\n]*5-feature-p/, 65);
        ok(-d $real, 'symlinked target: what it points to is untouched');
    }
    for my $c ([ '000 target', 0000 ], [ 'r-- target', 0400 ]) {
        my ($what, $mode) = @$c;
        SKIP: {
            skip "$what: permission bits not enforced (root?)", 4 unless perms_ok();
            my ($repo, $dir) = fixture() or skip 'git unavailable', 4;
            my $guard = mode_guard($dir, 0700);
            chmod $mode, $dir or die;
            my $before = snapshot($repo, $dir);
            my ($rc, undef, $err) = delete_task($repo);
            # Refused at resolution: an unreadable target cannot be named.
            refused_unchanged($what, $repo, $dir, $before, $rc, $err,
                              qr/part of the task tree is unreadable/);
        }
    }
    {
        # Missing, with the stack not naming it: no rerun to finish, so a refusal.
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        File::Path::remove_tree($dir);
        write_file("$repo/.cwf/task-stack", '');
        my $before = snapshot($repo, $dir);
        my ($rc, undef, $err) = delete_task($repo);
        refused_unchanged('missing target', $repo, $dir, $before, $rc, $err,
                          qr/no task matches|cannot enumerate tasks/);
    }
    {
        # A file is not a task, so it does not resolve. With the stack naming it,
        # the rerun path pops the stack instead (task-workflow-delete-stack.t E3).
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        File::Path::remove_tree($dir);
        write_file($dir, "not a directory\n");
        write_file("$repo/.cwf/task-stack", '');
        my $before = snapshot($repo, $dir);
        my ($rc, undef, $err) = delete_task($repo);
        refused_unchanged('target not a directory', $repo, $dir, $before, $rc, $err,
                          qr/no task matches|cannot enumerate tasks/);
    }
};

subtest 'a write-protected subdirectory is removed, not silently skipped (exec review)' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    write_file("$dir/notes/n.md", "n\n", 0400);
    chmod 0500, "$dir/notes" or die "chmod: $!";
    my ($rc, $out, $err) = delete_task($repo);
    chmod 0700, "$dir/notes" if -d "$dir/notes";    # let the tempdir go either way
    is($rc, 0, 'deleted') or diag $err;
    ok(!-e $dir, 'nothing left: not reported removed while still there');
};

subtest 'TC-1.3 (guard): phase files and plan-reviews/x/r.md are deleted' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    write_file("$dir/plan-reviews/x/r.md", "report\n");
    my ($rc, $out, $err) = delete_task($repo);
    is($rc, 0, 'deleted') or diag $err;
    ok(!-e $dir, 'directory gone');
    unlike(read_file("$repo/.cwf/task-stack") // '', qr/\Q$TASK\E/, 'stack popped');
    like($out, qr/deleted task 5/, 'reports it');
};

subtest 'TC-1.4/1.6/5.4: the step-E re-check keeps the directory on any change' => sub {
    my @modes = (
        [ 'replace', 'a clean directory swapped in' ],
        [ 'link',    'a symlink added inside' ],
        [ 'task',    'a nested task added inside' ],
        [ 'die',     'a plain error from the re-check' ],
        [ 'dup',     'a broken tree met only at the re-check (TC-5.4)' ],
        [ 'chmod',   'the target made 000 (TC-1.6)', 'perm' ],
    );
    for my $m (@modes) {
        my ($mode, $what, $perm) = @$m;
        SKIP: {
            skip "$what: permission bits not enforced (root?)", 6 if $perm && !perms_ok();
            my ($repo, $dir) = fixture() or skip 'git unavailable', 6;
            my $guard = $perm ? mode_guard($dir, 0700) : undef;
            my ($rc, undef, $err) = delete_task($repo, swap => $mode);
            is($rc, 2, "$what: partial (exit 2)") or diag $err;
            ok(-d $dir, "$what: the directory is still there");
            is(git($repo, 'branch', '--list', $BRANCH), '', "$what: the task branch is gone");
            like(read_file("$repo/.cwf/task-stack") // '', qr/\Q$TASK\E/, "$what: the stack entry is kept");
            like($err, qr/kept/, "$what: says what was kept");
            unlike($err, qr/rerun/i, "$what: gives no rerun advice");
        }
    }
};

subtest 'TC-1.5: an ESC-named blocker is rendered, never echoed raw' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    symlink '/nonexistent', "$dir/l\e[2J" or die;
    my $before = snapshot($repo, $dir);
    my ($rc, undef, $err) = delete_task($repo);
    refused_unchanged('ESC-named link', $repo, $dir, $before, $rc, $err, qr/l\?\[2J/);
};

subtest 'TC-1.6: delete holds no -d gate on the target' => sub {
    my $src = read_file($DELETE);
    unlike($src, qr/-d\s+\$full_path/, 'no -d $full_path test');
};

subtest 'Task 289.5 TC-1a: an unreadable task root, from a checkout path with a space' => sub {
    plan skip_all => 'permission bits not enforced (root?)' unless perms_ok();
    my $parent = tempdir(CLEANUP => 1) . '/with space';
    make_path($parent);
    my ($repo, $dir) = fixture(parent => $parent, cwf => 1) or plan skip_all => 'git unavailable';
    my $ig = "$repo/implementation-guide";
    my $before = snapshot($repo, $dir);
    my $guard = mode_guard($ig);
    chmod 0000, $ig or die "chmod: $!";
    my ($rc, undef, $err) = delete_task($repo,
        script => "$repo/.cwf/scripts/command-helpers/task-workflow.d/delete");
    chmod 0700, $ig;
    is($rc, 1, 'refused (exit 1)') or diag $err;
    my @lines = grep { length } split /\n/, $err;
    is(scalar @lines, 1, 'one line') or diag $err;
    like($err, qr/\[CWF\] ERROR: cannot read .*with space.*: \S.* refusing to delete$/m,
         'the detail, then the refusal');
    unlike($err, qr/ line \d+/, 'no Perl source location');
    is_deeply(snapshot($repo, $dir), $before, 'nothing changed');
    done_testing();
};

subtest 'Task 289.5 TC-1c/1d: each handler passes on what is not its own' => sub {
    require CWF::TaskPath;
    my $prefix = $CWF::TaskPath::UNREADABLE_PREFIX;   # the live wording, so TC-1d cannot go stale
    plan skip_all => 'git unavailable' unless fixture();
    for my $at (qw(main::resolve_arg main::find_children)) {
        my ($repo, $dir) = fixture() or BAIL_OUT('fixture failed mid-file');
        my $before = snapshot($repo, $dir);
        my ($rc, undef, $err) = delete_task($repo, shim => 'BrokenTreeAt',
                                            env => { CWF_TEST_BROKEN_AT => $at });
        is($rc, 65, "$at, broken tree: exit 65") or diag $err;
        is_deeply(snapshot($repo, $dir), $before, "$at, broken tree: nothing changed");

        ($repo, $dir) = fixture() or BAIL_OUT('fixture failed mid-file');
        $before = snapshot($repo, $dir);
        ($rc, undef, $err) = delete_task($repo, shim => 'BrokenTreeAt',
            env => { CWF_TEST_BROKEN_AT => $at, CWF_TEST_DIE_MSG => "x: $prefix: y" });
        ok($rc != 0 && $rc != 1, "$at, prefix not at the start: passed on, not refused (exit $rc)")
            or diag $err;
        unlike($err, qr/refusing to delete/, "$at, prefix not at the start: not reported as unreadable");
        like($err, qr/^x: \Q$prefix\E: y$/m, "$at, prefix not at the start: the error itself");
        is_deeply(snapshot($repo, $dir), $before, "$at, prefix not at the start: nothing changed");
    }
    done_testing();
};

done_testing();
