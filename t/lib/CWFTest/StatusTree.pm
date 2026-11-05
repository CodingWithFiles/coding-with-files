package CWFTest::StatusTree;
#
# CWFTest::StatusTree - the status view's `valid` fixture and its guard matrix
# (Task 289.3), shared by t/status-aggregator-walker.t and the one-off capture
# that produced t/data/status-aggregator-walker/golden.json from the unchanged
# aggregators. The literals are never re-captured: a change to this fixture or
# matrix is a change to what the guard compares, and shows in review as such.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename ();
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use CWFTest::Fixtures qw(create_git_repo write_file run_cmd repo_root);
require CWF::WorkflowFiles::V20;
require CWF::WorkflowFiles::V21;

our @EXPORT_OK = qw(VERSIONS new_repo mk_task build_valid guard_matrix agg);

use constant VERSIONS => qw(v2.0 v2.1);

# The phase files of $type in $version's naming.
sub phase_files {
    my ($version, $type) = @_;
    my $mod = $version eq 'v2.0' ? 'CWF::WorkflowFiles::V20' : 'CWF::WorkflowFiles::V21';
    return @{ $mod->can('get_workflow_files')->($type) };
}

# A git repository with an empty implementation-guide; returns ($repo, $base).
# Its one commit holds README.md only, so the phase files have no history and
# the aggregators date tasks by mtime.
sub new_repo {
    my $root = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($root) or return;
    my $base = "$repo/implementation-guide";
    make_path($base);
    return ($repo, $base);
}

# One task directory at $base/$rel, every phase file at $status, mtimes $mtime.
sub mk_task {
    my ($version, $base, $rel, $status, $mtime) = @_;
    my $dir = "$base/$rel";
    make_path($dir);
    my ($num, $type) = File::Basename::basename($rel) =~ /\A([\d.]+)-([a-z]+)-/
        or die "mk_task: bad element $rel";
    my $tv = substr($version, 1);
    for my $f (phase_files($version, $type)) {
        write_file("$dir/$f", "# $f\n\n## Task Reference\n- **Template Version**: $tv\n\n"
                            . "## Status\n**Status**: $status\n");
        utime($mtime, $mtime, "$dir/$f") if defined $mtime;
    }
    return $dir;
}

# `valid`: 1, 2 (holding 2.1, holding 2.1.1) and 10. Configured Status values
# only, so no Unknown-status warning; mtimes run against number order, so a date
# sort is visible.
sub build_valid {
    my ($version, $base) = @_;
    my @tasks = (
        [ '1-chore-a',                             'Finished',    1_700_000_500 ],
        [ '2-feature-b',                           'In Progress', 1_700_000_400 ],
        [ '2-feature-b/2.1-bugfix-c',              'Testing',     1_700_000_300 ],
        [ '2-feature-b/2.1-bugfix-c/2.1.1-chore-d', 'Backlog',    1_700_000_200 ],
        [ '10-feature-e',                          'Finished',    1_700_000_100 ],
    );
    mk_task($version, $base, @$_) for @tasks;
    return;
}

# The AC6 matrix: argument lists, each run in text and in JSON.
sub guard_matrix {
    my @m = (
        ['--depth=0'], ['--depth=1'], ['--depth=-1'], ['--limit=1'],
        ['--depth=-1', '--limit=1'],
        ['--sort=numeric'], ['--depth=-1', '--sort=date'], ['--depth=-1', '--sort=modified'],
        ['--workflow'], ['--depth=-1', '--workflow'],
    );
    for my $id ('2', '2.1', 'c', '2-feature-b/2.1-bugfix-c') {
        push @m, [$id], [$id, '--depth=0'], [$id, '--depth=1'], [$id, '--limit=1'];
    }
    return map { ([@$_], [@$_, '--format=json']) } @m;
}

# Run one aggregator in $repo. Returns ($exit, $stdout, $stderr).
sub agg {
    my ($repo, $version, @args) = @_;
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($repo);
    my $agg = repo_root() . "/.cwf/scripts/command-helpers/status-aggregator-$version";
    return run_cmd({ chdir => $repo }, $agg, @args);
}

1;
