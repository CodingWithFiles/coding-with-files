#!/usr/bin/env perl
#
# migrate-v21-file-order.t - End-to-end test for the v2.1 file-order migration
#
# Tier C: requires git.
#
# Before Task 271 nothing in t/ referenced this script at all, so everything that
# task changed in it would have shipped with nothing asserting any of it. What it
# changed: the script shelled out to a `hierarchy-resolver` helper that HAD BEEN
# REMOVED FROM THE TREE (it became `context-manager hierarchy`), so its `-x`
# guard failed on every invocation and the script was dead for every user — the
# unquoted backtick call below that guard, which would have broken under a
# whitespace path, was never even reached. Resolution is now in-process via
# CWF::TaskPath::resolve_num, the .md scan uses list_md_files, and the swap
# refuses to rename over a destination that already exists.
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Cwd qw(getcwd abs_path);
use POSIX ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::Common qw(run_quiet);

my $repo_root = abs_path("$FindBin::Bin/..");
my $script    = "$repo_root/.cwf/scripts/migrations/migrate-v2.1-file-order";

plan skip_all => 'git not available'  unless run_quiet('git', '--version') == 0;
plan skip_all => 'migration script not executable' unless -x $script;

plan tests => 9;

# Build a fixture repo whose ROOT CONTAINS A SPACE. That is the only thing
# separating this from an ordinary migration test, and it is the condition under
# which the script used to die before reaching any of its own logic.
#
# The repo needs no .cwf tree of its own: the script is invoked at its real path,
# so its `use lib "$FindBin::Bin/../../lib"` resolves against the real checkout;
# find_git_root() answers with the fixture repo because that is the cwd; and
# resolve_num reads only implementation-guide/ beneath it.
#
# Each workflow file carries a DISTINGUISHING MARKER. Byte-identical fixture
# files would let a swap that moved the wrong content into each name pass a
# pair of -f assertions.
sub build_repo {
    my (%opt) = @_;
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = "$tmp/my repo";
    make_path($repo);
    return undef unless run_quiet('git', '-C', $repo, 'init', '-q') == 0;
    run_quiet('git', '-C', $repo, 'config', 'user.email', 'test@example.com');
    run_quiet('git', '-C', $repo, 'config', 'user.name',  'CWFTest');

    my $task = "$repo/implementation-guide/25-feature-old-order";
    make_path($task);
    for my $f (@{ $opt{files} }) {
        open my $fh, '>', "$task/$f" or die "write $task/$f: $!";
        print $fh "# F\n\n## Task Reference\n- **Template Version**: 2.1\n"
                . "MARKER: $f\n";
        close $fh or die "close $task/$f: $!";
    }
    return ($repo, $task);
}

# Run the migration inside $repo. The chdir is restored from a guard object, not
# inline: an inline restore is skipped on a die, which is the same
# exception-safety point the mode guard in CWFTest::Fixtures exists to make.
sub run_migration {
    my ($repo) = @_;
    my $guard  = CWFTest::Chdir->new($repo);
    open my $ph, '-|', $script, '25' or die "cannot run $script: $!";
    local $/;
    my $out = <$ph> // '';
    close $ph;
    return ($?, $out);
}

sub marker_of {
    my ($path) = @_;
    open my $fh, '<', $path or return undef;
    local $/;
    my $body = <$fh>;
    close $fh;
    return $body =~ /^MARKER: (\S+)$/m ? $1 : undef;
}

#------------------------------------------------------------------------------
# The clean case: a v2.1 task in the old file order, under a whitespace path.
#------------------------------------------------------------------------------
{
    my ($repo, $task) = build_repo(
        files => [qw(a-task-plan.md e-implementation-exec.md f-testing-plan.md)]);
    ok($repo, 'git repo initialised under a whitespace path');

    my ($status, $out) = run_migration($repo);

    # WIFEXITED before WEXITSTATUS: `>> 8` is 0 for a signal-killed child, so a
    # migration that segfaulted would otherwise satisfy an exit-0 assertion.
    ok(POSIX::WIFEXITED($status) && POSIX::WEXITSTATUS($status) == 0,
       'migration exits 0 under a whitespace repo path')
        or diag("raw status $status; output: $out");

    ok(-f "$task/f-implementation-exec.md", 'f-implementation-exec.md exists after the swap');
    ok(-f "$task/e-testing-plan.md",        'e-testing-plan.md exists after the swap');

    # The names alone prove nothing: assert the CONTENT landed under the right
    # one, so a swap in the wrong direction is distinguishable.
    is(marker_of("$task/f-implementation-exec.md"), 'e-implementation-exec.md',
       'the old e-implementation-exec content is now under f-implementation-exec.md');
    is(marker_of("$task/e-testing-plan.md"), 'f-testing-plan.md',
       'the old f-testing-plan content is now under e-testing-plan.md');
}

#------------------------------------------------------------------------------
# The half-migrated case: rename(2) unlinks its destination silently, and the
# "already migrated" check needs BOTH targets — so a tree holding one target and
# both sources used to fall through to the swap and destroy the target.
#------------------------------------------------------------------------------
{
    my ($repo, $task) = build_repo(
        files => [qw(a-task-plan.md e-implementation-exec.md f-testing-plan.md
                     e-testing-plan.md)]);

    my ($status, $out) = run_migration($repo);

    isnt(POSIX::WEXITSTATUS($status), 0,
         'a half-migrated tree is refused, not silently repaired')
        or diag($out);
    is(marker_of("$task/e-testing-plan.md"), 'e-testing-plan.md',
       'the existing e-testing-plan.md was NOT renamed over');
    ok(-f "$task/e-implementation-exec.md" && -f "$task/f-testing-plan.md",
       'and both sources are left where they were');
}

{
    package CWFTest::Chdir;
    sub new {
        my ($class, $to) = @_;
        my $from = Cwd::getcwd();
        chdir $to or die "chdir $to: $!";
        return bless { from => $from }, $class;
    }
    sub DESTROY {
        my ($self) = @_;
        local ($!, $@);
        chdir $self->{from} or warn "cannot chdir back to $self->{from}: $!\n";
        return;
    }
}
