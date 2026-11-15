#!/usr/bin/env perl
#
# t/task-workflow-delete-containment.t - delete removes only what git reports as
# this task's: tracked files, through step A's checkout, and untracked phase files.
# Anything else in the task directory refuses before anything changes. TC numbers
# are Task 291's e-testing-plan.md.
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

CWFTest::Fixtures::tap_utf8();

my $DELETE = "$FindBin::Bin/../.cwf/scripts/command-helpers/task-workflow.d/delete";
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $TASK   = '5-feature-p';
my $BRANCH = 'feature/5-p';

sub git { my ($repo, @a) = @_; my ($x, $o, $e) = run_cmd({ chdir => $repo }, 'git', @a); die "git @a: $e" if $x; chomp $o; return $o }

# A repo on main with the task tree committed, checked out on the task's branch,
# the task directory on top of the task stack. Untracked unless commit => 1.
sub fixture {
    my (%o) = @_;
    my $repo = create_git_repo($o{parent} // tempdir(CLEANUP => 1)) or return;
    install_cwf($repo) if $o{cwf};   # a copy of this checkout's .cwf/, run from there
    git($repo, 'branch', '-M', 'main');
    write_file("$repo/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n*.ign\n");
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
    if ($o{commit}) {
        git($repo, 'add', '--', $dir);
        git($repo, 'commit', '-q', '-m', 'Task 5: Complete task plan phase');
    }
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
    local @ENV{ keys %{ $o{env} // {} } } = values %{ $o{env} // {} };
    local $ENV{PERL5LIB} = join ':', grep { defined && length } "$FindBin::Bin/lib", $ENV{PERL5LIB}
        if defined $o{shim};
    local $ENV{PERL5OPT} = join ' ', grep { defined && length } $ENV{PERL5OPT}, "-MCWFTestShim::$o{shim}"
        if defined $o{shim};
    my $script = $o{script} // $DELETE;
    return run_cmd({ chdir => $repo }, $script, $o{id} // '5');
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

sub deleted_ok {
    my ($what, $repo, $dir, $rc, $out, $err) = @_;
    is($rc, 0, "$what: deleted") or diag $err;
    ok(!-e $dir, "$what: directory gone");
    is(git($repo, 'branch', '--list', "$BRANCH*"), '', "$what: both branches gone");
    unlike(read_file("$repo/.cwf/task-stack") // '', qr/\Q$TASK\E/, "$what: stack popped");
}

my $PERMS;   # undef until probed: permission cases skip as root
sub perms_ok {
    $PERMS //= permissions_enforced(tempdir(CLEANUP => 1));
    return $PERMS;
}

subtest 'TC-6/TC-8: committed files, plan-reviews and an untracked phase file are deleted' => sub {
    my ($repo, $dir) = fixture(commit => 1) or plan skip_all => 'git unavailable';
    write_file("$dir/plan-reviews/x/r.md", "report\n");
    git($repo, 'add', '--', $dir);
    git($repo, 'commit', '-q', '-m', 'Task 5: Complete requirements plan phase');
    git($repo, 'rm', '-q', '--cached', '--', "$dir/e-testing-plan.md");
    git($repo, 'commit', '-q', '-m', 'Task 5: Complete testing plan phase');
    ok(-f "$dir/e-testing-plan.md", 'precondition: e-testing-plan.md is untracked');
    deleted_ok('committed task', $repo, $dir, delete_task($repo));
};

subtest 'TC-9 to TC-12: content git does not report as an untracked phase file refuses' => sub {
    my @cases = (
        [ 'modified tracked file (TC-9)', sub { write_file("$_[0]/b-requirements-plan.md", "changed\n") },
          qr/ M [^\n]*b-requirements-plan\.md/ ],
        [ 'ignored file (TC-10)', sub { write_file("$_[0]/x.ign", "x\n") }, qr/!! [^\n]*x\.ign/ ],
        [ 'untracked non-phase file (TC-11)', sub { write_file("$_[0]/notes.txt", "n\n") }, qr/\?\? [^\n]*notes\.txt/ ],
        [ 'untracked file in a subdirectory (TC-11)', sub { write_file("$_[0]/sub/f", "f\n") }, qr/\?\? [^\n]*sub\/f/ ],
        [ 'dot-named file (TC-12)', sub { write_file("$_[0]/.hidden", "h\n") }, qr/\?\? [^\n]*\.hidden/ ],
        [ 'non-phase symlink (TC-12)', sub { symlink '/nonexistent', "$_[0]/z-link.md" or die }, qr/\?\? [^\n]*z-link\.md/ ],
    );
    for my $c (@cases) {
        my ($what, $plant, $names) = @$c;
        SKIP: {
            my ($repo, $dir) = fixture(commit => 1) or skip 'git unavailable', 4;
            $plant->($dir);
            my $before = snapshot($repo, $dir);
            my ($rc, undef, $err) = delete_task($repo);
            refused_unchanged($what, $repo, $dir, $before, $rc, $err, $names);
            like($err, qr/Remove an untracked .* by hand; restore or commit a changed one; .*Then rerun\./,
                 "$what: gives the remedy");
        }
    }
};

subtest 'TC-13: an unreadable subdirectory refuses, with git\'s warning' => sub {
    plan skip_all => 'permission bits not enforced (root?)' unless perms_ok();
    my ($repo, $dir) = fixture(commit => 1) or plan skip_all => 'git unavailable';
    mkdir "$dir/sub" or die;
    write_file("$dir/sub/f", "f\n");
    my $guard = mode_guard("$dir/sub", 0700);
    chmod 0000, "$dir/sub" or die;
    my $before = snapshot($repo, $dir);
    my ($rc, undef, $err) = delete_task($repo);
    refused_unchanged('000 subdirectory', $repo, $dir, $before, $rc, $err, qr/sub/);
};

subtest 'TC-14: an ESC-named file is rendered, never echoed raw' => sub {
    my ($repo, $dir) = fixture(commit => 1) or plan skip_all => 'git unavailable';
    write_file("$dir/l\e[2J", "x\n");
    my $before = snapshot($repo, $dir);
    my ($rc, undef, $err) = delete_task($repo);
    refused_unchanged('ESC-named file', $repo, $dir, $before, $rc, $err, qr/l\?\[2J/);
};

subtest 'TC-15: an undeterminable phase set allows no untracked file' => sub {
    my ($repo) = fixture() or plan skip_all => 'git unavailable';
    File::Path::remove_tree("$repo/implementation-guide/$TASK");
    my $dir = "$repo/implementation-guide/5-zzz-p";
    write_file("$dir/a-task-plan.md", "# x\n**Task**: 5 (zzz)\n");
    write_file("$repo/.cwf/task-stack", "5-zzz-p\n");
    my $before = snapshot($repo, $dir);
    my ($rc, undef, $err) = delete_task($repo);
    refused_unchanged('undeterminable', $repo, $dir, $before, $rc, $err, qr/\?\? [^\n]*a-task-plan\.md/);
    like($err, qr/phase set is undeterminable/, 'says why');
    like($err, qr/Remove an untracked .* by hand/, 'gives the remedy');
};

subtest 'TC-16: HEAD off the task branch, with files tracked at HEAD, refuses' => sub {
    my ($repo, $dir) = fixture(commit => 1) or plan skip_all => 'git unavailable';
    git($repo, 'checkout', '-q', '-b', 'other');
    my $before = snapshot($repo, $dir);
    my ($rc, undef, $err) = delete_task($repo);
    refused_unchanged('tracked at HEAD', $repo, $dir, $before, $rc, $err, qr/tracked at HEAD: [^\n]*a-task-plan\.md/);
};

subtest 'TC-17: a directory that cannot be removed is partial; a rerun completes' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    mkdir "$dir/empty" or die;                          # git does not report it
    my ($rc, undef, $err) = delete_task($repo);
    is($rc, 2, 'partial (exit 2)') or diag $err;
    like($err, qr/cannot remove [^\n]*5-feature-p .*by hand, then rerun/, 'names the directory and the remedy');
    is(git($repo, 'branch', '--list', $BRANCH), '', 'the task branch is gone');
    like(read_file("$repo/.cwf/task-stack") // '', qr/\Q$TASK\E/, 'the stack entry is kept');
    rmdir "$dir/empty" or die;
    my ($rc2, undef, $err2) = delete_task($repo);
    is($rc2, 0, 'rerun: exit 0') or diag $err2;
    ok(!-e $dir, 'rerun: directory gone');
    unlike(read_file("$repo/.cwf/task-stack") // '', qr/\Q$TASK\E/, 'rerun: stack popped');
};

subtest 'TC-18: a rerun without the plan file refuses, and does not crash' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    git($repo, 'checkout', '-q', '--detach');
    git($repo, 'branch', '-q', '-D', $BRANCH);
    unlink glob("$dir/*.md");
    # Not a phase file. (A v2.1 phase name here no longer blocks: with no plan
    # file the directory resolves as damaged v2.1, Task 308 D3, so it is a member.)
    write_file("$dir/notes.md", "x\n");
    my $before = snapshot($repo, $dir);
    my ($rc, undef, $err) = delete_task($repo);
    refused_unchanged('plan file gone', $repo, $dir, $before, $rc, $err, qr/notes\.md/);
    like($err, qr/Remove an untracked .* by hand/, 'gives the remedy');
};

subtest 'a tag named like the task branch does not hide that HEAD is on it' => sub {
    my ($repo, $dir) = fixture(commit => 1) or plan skip_all => 'git unavailable';
    git($repo, 'tag', $BRANCH);
    deleted_ok('tag-shadowed branch', $repo, $dir, delete_task($repo));
};

subtest 'the target itself is not a plain, readable directory' => sub {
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
    my $prefix = '[CWF] TaskPath: unreadable directory';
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
