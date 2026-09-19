#!/usr/bin/env perl
#
# checkpoint-commit-staging.t - The preserved-review staging in
# .cwf/scripts/command-helpers/cwf-checkpoint-commit (CWF Task 277).
#
# THE DEFECT THIS GUARDS. review-report-preserve stages each report as it writes
# it; the Author Response is written into those files AFTERWARDS; and the
# checkpoint commits the index without `-a`. So without a `git add` here, the
# committed review record systematically carries pre-response bytes — the
# reviewer's words survive and the author's answers do not. Observed on Task
# 277's own phase b, where five responses never reached git.
#
# It was verified end-to-end on Task 277's phase-f commit, but an observation of
# one execution is not a regression guard: the next edit to the staging block
# reintroduces the defect with nothing red. That is what this file is for.
#
# The SECOND assertion is the narrowing, and it matters as much as the first:
# the add is `-u`, restricted to paths already in the index, so a stray file
# dropped under these directories is never swept into a commit unreviewed. Those
# two prefixes are in the changeset excludes, so anything that landed there would
# never be shown to a reviewer again.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd ();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";

sub git_in { my ($d, @a) = @_; system('git', '-C', $d, @a) == 0 or die "git @a failed" }

sub write_file {
    my ($path, $content) = @_;
    (my $dir = $path) =~ s{/[^/]+$}{};
    make_path($dir) if length $dir && !-d $dir;
    open my $f, '>:raw', $path or die "open $path: $!";
    print $f $content;
    close $f or die "close $path: $!";
}

# A minimal CWF-layout repo with one task, its f- wf file carrying a terminal
# review state (the closure gate refuses otherwise), and one preserved report.
sub fixture {
    my $repo = tempdir(CLEANUP => 1) . '/repo';
    my $task = "$repo/implementation-guide/277-bugfix-demo";
    make_path($task);
    git_in($repo, 'init', '-q', '--initial-branch=main');
    git_in($repo, 'config', 'user.email', 'test@example.com');
    git_in($repo, 'config', 'user.name',  'Test');
    write_file("$repo/implementation-guide/cwf-project.json",
               qq({ "versioning": { "major_minor": "v1.0" } }\n));
    write_file("$task/a-task-plan.md",
               "# Plan\n\n## Task Reference\n- **Branch**: bugfix/277-demo\n"
             . "- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n");
    write_file("$task/f-implementation-exec.md",
               "# Exec\n\n## Task Reference\n- **Template Version**: 2.1\n"
             . "- **Reviewers launched**: security\n\n"
             . "## Security Review\n\n**State**: no findings\n\n"
             . "## Status\n**Status**: Testing\n");
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'seed');
    return ($repo, $task);
}

sub run_helper {
    my ($repo, @args) = @_;
    my $orig = Cwd::getcwd();
    chdir $repo or die "chdir $repo: $!";
    my $rc = system("'$HELPER' " . join(' ', map { "'$_'" } @args) . ' >/dev/null 2>&1');
    chdir $orig or die $!;
    return $rc >> 8;
}

subtest 'TC-20: an Author Response written after preservation reaches the commit' => sub {
    my ($repo, $task) = fixture();
    my $dir = "$task/changeset-reviews/implementation-exec/abc123abc123-1700000000";

    # Exactly the sequence review-report-preserve leaves behind: the report is
    # written and staged, and only then is the response written into it.
    write_file("$dir/security.md", "# Author Response\n\nthe reviewer's bytes\n");
    git_in($repo, 'add', '--', "$dir/security.md");
    write_file("$dir/security.md",
               "# Author Response\n\n- finding 1: applied\n\nthe reviewer's bytes\n");

    is(run_helper($repo, 'implementation-guide/277-bugfix-demo', 'f', 'why'), 0,
       'the checkpoint committed');

    my $committed = `git -C '$repo' show 'HEAD:implementation-guide/277-bugfix-demo/changeset-reviews/implementation-exec/abc123abc123-1700000000/security.md' 2>/dev/null`;
    like($committed, qr/finding 1: applied/,
         'the response written AFTER preservation is in the commit');
    like($committed, qr/the reviewer's bytes/, 'and the reviewer\'s own bytes are still there');
};

subtest 'TC-20b: a stray under the review directories is NOT swept in' => sub {
    my ($repo, $task) = fixture();
    my $dir = "$task/changeset-reviews/implementation-exec/abc123abc123-1700000000";
    write_file("$dir/security.md", "# Author Response\n\nbytes\n");
    git_in($repo, 'add', '--', "$dir/security.md");

    # Never staged by anything, and nothing in CwF wrote it. `git add <dir>`
    # would commit it; `git add -u` does not. The material under these paths is
    # model-generated prose that no later review will ever see again, so an
    # unvetted file must not ride in on the phase's commit.
    write_file("$dir/stray.md", "not written by CwF\n");

    is(run_helper($repo, 'implementation-guide/277-bugfix-demo', 'f', 'why'), 0,
       'the checkpoint committed');

    my $tree = `git -C '$repo' ls-tree -r --name-only HEAD`;
    like($tree, qr{changeset-reviews/.*/security\.md}, 'the real report is committed');
    unlike($tree, qr/stray\.md/, 'the stray is not');
};

done_testing();
