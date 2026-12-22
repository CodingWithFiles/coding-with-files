#!/usr/bin/env perl
#
# find-git-root-worktree.t - Worktree-safety tests for CWF::Common::find_git_root
# (Task 173). find_git_root must return the MAIN worktree root even when invoked
# from inside a linked worktree, where `git rev-parse --show-toplevel` returns the
# (disposable) worktree path - the data-loss vector reproduced in Task 172.
#
# Covers:
#   TC-1: inside a linked worktree -> returns the MAIN tree root (not the worktree)
#   TC-2: inside the main tree     -> equals `git rev-parse --show-toplevel`
#   TC-3: outside any git repo     -> undef (contract preserved)
#   TC-4: derivation guard         -> result is absolute and has no trailing /.git
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use FindBin;
use Cwd qw(cwd);
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use CWF::Common qw(find_git_root);
use CWFTest::Fixtures qw(create_git_repo run_cmd tap_utf8 git_fails_once git_calls);
tap_utf8();

plan tests => 8;

# Build a main repo plus a linked worktree; return ($main_root, $worktree).
# Both paths are canonicalised with Cwd::abs_path so comparisons are robust to
# /tmp -> /private/tmp style symlinks (macOS) and trailing slashes.
sub make_repo_with_worktree {
    my $base = shift;
    my $repo = create_git_repo($base);
    return unless defined $repo;
    my $wt = File::Spec->catdir($base, 'wt');
    system('git', '-C', $repo, 'worktree', 'add', '-q', $wt, '-b', 'wtbranch') == 0
        or return;
    return (Cwd::abs_path($repo), Cwd::abs_path($wt));
}

subtest 'TC-1: inside a linked worktree -> returns the MAIN tree root' => sub {
    my $base = tempdir(CLEANUP => 1);
    my ($main, $wt) = make_repo_with_worktree($base);
    plan skip_all => 'git worktree unavailable' unless defined $main;
    plan tests => 3;

    my $orig = cwd();
    chdir $wt or die "chdir $wt: $!";
    my $got = find_git_root();
    chdir $orig;

    ok(defined $got, 'find_git_root returned a value from inside the worktree');
    my $got_rp = defined $got ? Cwd::abs_path($got) : undef;
    is($got_rp, $main, 'resolves the MAIN tree root, not the worktree');
    isnt($got_rp, $wt,  'does NOT resolve the disposable worktree path');
};

subtest 'TC-2: inside the main tree -> equals git rev-parse --show-toplevel' => sub {
    my $base = tempdir(CLEANUP => 1);
    my ($main, $wt) = make_repo_with_worktree($base);
    plan skip_all => 'git worktree unavailable' unless defined $main;
    plan tests => 1;

    my $orig = cwd();
    chdir $main or die "chdir $main: $!";
    my $got = find_git_root();
    my (undef, $top) = run_cmd({}, 'git', 'rev-parse', '--show-toplevel');
    chomp $top;
    chdir $orig;

    is(Cwd::abs_path($got), Cwd::abs_path($top),
        'main-tree behaviour unchanged (equals --show-toplevel)');
};

subtest 'TC-3: outside any git repo -> undef' => sub {
    plan tests => 1;
    my $not_a_repo = tempdir(CLEANUP => 1);
    my $orig = cwd();
    chdir $not_a_repo or die "chdir $not_a_repo: $!";
    my $got = find_git_root();
    chdir $orig;
    is($got, undef, 'undef when no enclosing git repo (contract preserved)');
};

# Task 334: the answer is kept, by directory and git location variables.
subtest 'a kept answer is for its own directory' => sub {
    my @r = map { Cwd::abs_path(create_git_repo(tempdir(CLEANUP => 1))) } 1, 2;
    my $orig = cwd();
    for my $r (@r, @r) {
        chdir $r or die "chdir: $!";
        is(find_git_root(), $r, 'the working directory');
        is(find_git_root('.'), $r, 'a relative argument');
    }
    is(find_git_root($r[0]), $r[0], 'an absolute argument');
    is_deeply([git_calls(sub { find_git_root($r[0]) for 1 .. 3 })], [], 'a question already answered runs no git');
    chdir $orig or die "chdir: $!";
};

subtest 'a kept answer is for its own environment' => sub {
    my ($a, $b) = map { Cwd::abs_path(create_git_repo(tempdir(CLEANUP => 1))) } 1, 2;
    for my $var (@CWF::Common::GIT_LOCATION_VARS, qw(GIT_CEILING_DIRECTORIES GIT_DISCOVERY_ACROSS_FILESYSTEM)) {
        for my $value (undef, '', "$b/.git") {
            local %ENV = %ENV;
            delete $ENV{$var};
            find_git_root($a);    # the plain answer, kept
            $ENV{$var} = $value if defined $value;
            my @asked = git_calls(sub { find_git_root($a) });
            is(@asked ? 1 : 0, defined $value ? 1 : 0,
               "$var " . (defined $value ? "set to '" . ($value && 'a path') . "' asks again" : 'unset does not'));
        }
    }
    local $ENV{GIT_DIR} = "$b/.git";
    is(find_git_root($a), $b, 'GIT_DIR set after the plain answer is obeyed');
};

subtest 'a failed call and "no repository" are not kept' => sub {
    my $base = tempdir(CLEANUP => 1);
    my ($main, $wt) = make_repo_with_worktree($base);
    plan skip_all => 'git worktree unavailable' unless defined $main;
    is(git_fails_once(qr/--git-common-dir/, ['', 128], sub { find_git_root($wt) }), $wt,
       'the call failing gives the fallback');
    is(find_git_root($wt), $main, 'and the next call the main root');
    my $dir = Cwd::abs_path(tempdir(CLEANUP => 1));
    is(find_git_root($dir), undef, 'no repository');
    run_cmd({ chdir => $dir }, 'git', 'init', '-q');
    is(find_git_root($dir), $dir, 'one made since is seen');
};

subtest 'a git directory elsewhere, as a submodule has: the fallback is kept' => sub {
    my $base = Cwd::abs_path(tempdir(CLEANUP => 1));
    run_cmd({}, 'git', 'init', '-q', "--separate-git-dir=$base/store", "$base/tree");
    is(find_git_root("$base/tree"), "$base/tree", 'the top level');
    is_deeply([git_calls(sub { find_git_root("$base/tree") })], [], 'asked for once');
};

subtest 'TC-4: derivation guard -> absolute, no trailing /.git' => sub {
    my $base = tempdir(CLEANUP => 1);
    my ($main, $wt) = make_repo_with_worktree($base);
    plan skip_all => 'git worktree unavailable' unless defined $main;
    plan tests => 2;

    my $orig = cwd();
    chdir $wt or die "chdir $wt: $!";
    my $got = find_git_root();
    chdir $orig;

    ok(File::Spec->file_name_is_absolute($got // ''),
        'resolved root is an absolute path (--path-format=absolute honoured)');
    unlike($got // '', qr{/\.git/?$}, 'resolved root does not end in /.git');
};
