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
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd mode_guard permissions_enforced);
use CWF::TaskState ();
use CWF::ReportPreserve ();
use CWF::Common ();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";
my $ATTR   = '--co-developed-by=Test Model test-model';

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
               "# Exec\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
             . "## Status\n**Status**: Testing\n");
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'seed');
    return ($repo, $task);
}

# One recorded review round of phase f, as Step 8 leaves it (Task 302.4: the
# closure gate reads the round): the producer's end tree, the sealed round
# record, the preserved `findings` report (header and $body) staged, and the wf
# file naming the round. Returns the run directory.
sub reviewed_round {
    my ($repo, $task, $body) = @_;
    my $producer = "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-changeset";
    my ($rc, $out, $err) = run_cmd({ cwd => $repo }, $producer, '--wf-step=implementation-exec',
                                   '--task-num=277');
    die "producer: $err" unless $rc == 0;
    my ($art) = $out =~ /wrote \d+ lines to (\S+)/;
    my ($recs) = CWF::Common::context_records_of($art, 'window-record');
    my $wr = $recs->{'window-record'};
    my $start = `git -C '$repo' rev-parse '$wr->{window}^{tree}'`;
    chomp $start;
    my $key = substr($start, 0, 12) . '-1700000000';
    my $dir = "$task/changeset-reviews/implementation-exec/$key";
    my ($round) = CWF::TaskState::compose_round(family => 'changeset', task => '277', letter => 'f',
        start => $start, end => $wr->{end}, lenses => [[security => 'findings']]);
    write_file("$dir/round", $round);
    my $run = { family => 'changeset', phase => 'implementation-exec', task_num => '277',
                rev => 'a' x 40, key => $key, over_cap => 'no' };
    write_file("$dir/security.md", CWF::ReportPreserve::compose_header($run, 'security', 'findings')
                                 . "\n$body");
    git_in($repo, 'add', '--', $dir);
    my $rel = "implementation-guide/277-bugfix-demo/changeset-reviews/implementation-exec/$key";
    write_file("$task/f-implementation-exec.md",
               "# Exec\n\n## Task Reference\n- **Template Version**: 2.1\n"
             . "- **Reviewers launched**: security\n\nRun key: `$key`\n\n"
             . "## Security Review\n\n**State**: findings\n\nReport: `$rel/security.md`\n\n"
             . "## Status\n**Status**: Testing\n");
    return $dir;
}

sub run_helper {
    my ($repo, @args) = @_;
    return (run_cmd({ cwd => $repo }, $HELPER, @args, $ATTR))[0];
}

subtest 'TC-20: an Author Response written after preservation reaches the commit' => sub {
    my ($repo, $task) = fixture();
    # Exactly the sequence review-report-preserve leaves behind: the report is
    # written and staged, and only then is the response written into it.
    my $dir = reviewed_round($repo, $task, "the reviewer's bytes\n");
    my $staged = do { local $/; open my $h, '<:raw', "$dir/security.md" or die; <$h> };
    (my $answered = $staged) =~ s/(# Author Response\n)/$1\n- finding 1: applied\n/ or die;
    write_file("$dir/security.md", $answered);

    is(run_helper($repo, 'implementation-guide/277-bugfix-demo', 'f', 'why'), 0,
       'the checkpoint committed');

    (my $rel = $dir) =~ s{\A\Q$repo\E/}{};
    my $committed = `git -C '$repo' show 'HEAD:$rel/security.md' 2>/dev/null`;
    like($committed, qr/finding 1: applied/,
         'the response written AFTER preservation is in the commit');
    like($committed, qr/the reviewer's bytes/, 'and the reviewer\'s own bytes are still there');
};

subtest 'TC-20b: a stray under the review directories is NOT swept in' => sub {
    my ($repo, $task) = fixture();
    my $dir = reviewed_round($repo, $task, "bytes\n");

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

# ---------------------------------------------------------------------------
# Task 289.4 TC-19 (AC9): the phase files are read before they are trusted.
# ---------------------------------------------------------------------------

# ($exit, $stderr) of the helper run in $repo.
sub run_err {
    my ($repo, @args) = @_;
    my ($rc, undef, $err) = run_cmd({ cwd => $repo }, $HELPER, @args, $ATTR);
    return ($rc, $err);
}

# git's stdout in $repo, list form: no path reaches a shell.
sub git_out { my ($repo, @a) = @_; return (run_cmd({ cwd => $repo }, 'git', @a))[1] }

sub state_of { my ($repo) = @_; return join "\0", git_out($repo, 'rev-parse', 'HEAD'), git_out($repo, 'ls-files', '-s') }

# The fixture, its task directory renamed to $name.
sub fixture_named {
    my ($name) = @_;
    my ($repo, $task) = fixture();
    my $to = "$repo/implementation-guide/$name";
    rename $task, $to or die "rename: $!";
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'renamed');
    return ($repo, $to);
}

my $TP = 'implementation-guide/277-bugfix-demo';

subtest 'TC-19 (AC9): an unreadable task directory stops before anything is written' => sub {
    my ($repo, $task) = fixture();
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($task);
    for my $mode (0000, 0400) {
        my $before = state_of($repo);
        my $g = mode_guard($task);
        chmod $mode, $task or die "chmod: $!";
        # A guard: by number and by task-path alike, resolution refuses a task
        # it cannot read before the phase listing is reached. The listing's own
        # unreadable branch is met after the commit (TC-19b).
        for my $id ('277', $TP) {
            my ($rc, $err) = run_err($repo, $id, 'a', 'why');
            isnt($rc, 0, sprintf('%04o, %s: exit non-zero', $mode, $id));
            like($err, qr/could not be read|cannot read/, sprintf('%04o, %s: says so', $mode, $id)) or diag $err;
        }
        undef $g;
        is(state_of($repo), $before, sprintf('%04o: HEAD and the index unchanged', $mode));
    }
    my ($erepo, $etask) = eval { fixture_named("277-bugfix-demo\e[31m") }
        or return done_testing();
    my $g = mode_guard($etask);
    chmod 0000, $etask or die "chmod: $!";
    my ($rc, $err) = run_err($erepo, "implementation-guide/277-bugfix-demo\e[31m", 'a', 'why');
    isnt($rc, 0, 'ESC-named 0000: exit non-zero');
    unlike($err, qr/\e/, 'ESC-named 0000: no raw control byte');
    done_testing();
};

subtest 'TC-19b (AC9): a directory unreadable after the commit records no anchor, and says why' => sub {
    my ($repo, $task) = fixture();
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($task);
    my $g = mode_guard($task);
    # The path goes in a file the hook reads, not into the hook's shell text.
    write_file("$repo/.git/lock-target", $task);
    write_file("$repo/.git/hooks/post-commit", "#!/bin/sh\nchmod 000 \"\$(cat .git/lock-target)\"\n");
    chmod 0700, "$repo/.git/hooks/post-commit" or die "chmod: $!";
    my $head = git_out($repo, 'rev-parse', 'HEAD');
    my ($rc, $err) = run_err($repo, $TP, 'f', 'why');
    undef $g;
    isnt(git_out($repo, 'rev-parse', 'HEAD'), $head, 'the commit stands');
    like($err, qr/cannot read task directory [^\n]*; no anchor recorded/, 'says why no anchor') or diag $err;
    unlike($err, qr/not a phase of this task type/, 'not read as an unknown phase');
    done_testing();
};

subtest 'TC-19c/19d (AC9, S8): the phase file count is clamped, and a link is not a phase file' => sub {
    my ($repo, $task) = eval { fixture_named("277-bugfix-demo\e[31m") }
        or plan skip_all => 'filesystem rejects the name';
    write_file("$task/a-plan.md", "# Plan\n\n## Status\n**Status**: Finished\n");
    my ($rc, $err) = run_err($repo, '277', 'a', 'why');
    like($err, qr/expected 1 wf file for phase 'a', found 2/, 'two a- files: the count');
    unlike($err, qr/\e/, 'no raw control byte');

    my ($lrepo, $ltask) = fixture();
    my $target = "$lrepo/outside.md";
    write_file($target, "# Elsewhere\n\n## Status\n**Status**: Backlog\n");
    unlink "$ltask/a-task-plan.md" or die "unlink: $!";
    symlink $target, "$ltask/a-task-plan.md" or plan skip_all => 'symlink unsupported';
    ($rc, $err) = run_err($lrepo, '277', 'a', 'why');
    like($err, qr/expected 1 wf file for phase 'a', found 0/, 'a symlinked a-task-plan.md: found 0');
    like(CWFTest::Fixtures::read_file($target), qr/\*\*Status\*\*: Backlog/, 'nothing written through the link');
    done_testing();
};

done_testing();
