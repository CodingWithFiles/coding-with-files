#!/usr/bin/env perl
#
# review-runs.t — the per-run directory in CWF::ReportPreserve (Task 318, D2):
# the archived marker, held-report primitives, the listing and the retention
# sweep. Every test localises $CWF::Common::SCRATCH_BASE to a tempdir.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp ();
use File::Path qw(make_path);
use FindBin;
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use CWF::Common qw(run_marker_text review_state_parent REVIEW_RETENTION);
use CWF::ReportPreserve qw(archive_marker read_archived_marker held_read held_move_aside
                           held_write sweep_runs held_reports held_line);
CWFTest::Fixtures::tap_utf8();

# In the past: held_reports reads markers against the real clock, and a
# future-dated marker is refused.
my $NOW = time - 3600;
my $REV = 'a' x 40;

sub fresh {
    my $dir = File::Temp->newdir(CLEANUP => 1);
    my ($parent) = do { local $CWF::Common::SCRATCH_BASE = "$dir"; CWF::Common::scratch_parent() };
    make_path($parent, { mode => 0700 });
    return ($dir, "$dir", $parent);
}

sub marker {
    my ($run, %o) = @_;
    return scalar run_marker_text(task => $o{task} // '318', phase => $o{phase} // 'implementation-exec',
                                  run => $run, rev => $REV);
}

subtest 'archive and read back, write-once, run-id check' => sub {
    my ($g, $base, $parent) = fresh();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $run = sprintf('%d-1-abcdef01', $NOW - 10 * 86400);
    is_deeply([ archive_marker($run, marker($run)) ], [1], 'archived');
    is((stat "$parent/review-runs/$run")[2] & 07777, 0700, 'run directory is 0700');
    is_deeply([ archive_marker($run, marker($run)) ], [1], 'the same bytes again are accepted');
    my ($ok, $why) = archive_marker($run, marker($run, task => '9'));
    ok(!$ok, 'other bytes are refused') and like($why, qr/different bytes/, '...saying so');
    my ($info, $err) = read_archived_marker('changeset', $run, now => $NOW);
    ok($info, 'read back TTL-exempt, ten days on') or diag($err);
    is($info->{task}, '318', 'its task');

    my $other = sprintf('%d-1-abcdef02', $NOW - 100);
    make_path("$parent/review-runs/$other", { mode => 0700 });
    CWFTest::Fixtures::write_file("$parent/review-runs/$other/marker", marker($run));
    (undef, $err) = read_archived_marker('changeset', $other, now => $NOW);
    is($err, 'run-mismatch', 'a marker copied into another run is refused');

    (undef, $err) = read_archived_marker('changeset', '../x', now => $NOW);
    is($err, 'bad-run-id', 'a run id failing its grammar forms no path');
};

subtest 'a planted entry is refused by the walk and replaced by the sweep' => sub {
    my ($g, $base, $parent) = fresh();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $run = sprintf('%d-1-abcdef01', $NOW);
    symlink("$base/elsewhere", "$parent/review-runs") or die;
    my ($ok) = archive_marker($run, marker($run));
    ok(!$ok, 'a symlinked review-runs/ is refused');
    ok(!-e "$base/elsewhere", 'nothing created through it');
    my @log;
    sweep_runs($NOW, log => sub { push @log, @_ });
    ok(!-l "$parent/review-runs", 'the sweep removed it');
    like("@log", qr/review-runs .* not a directory — removed/, 'logged');
    is_deeply([ archive_marker($run, marker($run)) ], [1], 'and the next archive works');

    my $old = sprintf('%d-1-abcdef02', $NOW - REVIEW_RETENTION - 10);
    CWFTest::Fixtures::write_file("$parent/review-runs/$old", 'planted');
    @log = ();
    sweep_runs($NOW, log => sub { push @log, @_ });
    ok(!-e "$parent/review-runs/$old", 'a file at an aged run-id name is removed');
    like("@log", qr/review run \Q$old\E was not a directory — removed/, 'logged');
};

subtest 'held_reports: listing, the aside pattern, and the line' => sub {
    my ($g, $base, $parent) = fresh();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $task_dir = File::Temp->newdir(CLEANUP => 1);
    my $run = sprintf('%d-1-abcdef01', $NOW);
    archive_marker($run, marker($run));
    held_write($run, 'security', 'implementation-exec', "s\n");
    held_write($run, 'privacy', 'implementation-exec', "p\n");
    held_move_aside($run, 'privacy', 'implementation-exec');
    held_write($run, 'robustness', 'testing-exec', "other phase\n");
    my $other = sprintf('%d-1-abcdef02', $NOW);
    archive_marker($other, marker($other, task => '9'));
    held_write($other, 'security', 'implementation-exec', "other task\n");

    my ($held) = held_reports("$task_dir", family => 'changeset', phase => 'implementation-exec',
                            task_num => '318');
    is($held->[0]{cause}, 'phase-unreadable', 'no phase file: phase-unreadable, never refreshable');
    CWFTest::Fixtures::write_file("$task_dir/f-implementation-exec.md",
        "# f\n\n## Status\n**Status**: In Progress\n");
    ($held) = held_reports("$task_dir", family => 'changeset', phase => 'implementation-exec',
                         task_num => '318');
    is(scalar @$held, 1, 'one held report: other tasks, phases and aside names are not listed');
    is($held->[0]{lens}, 'security', 'its lens');
    is($held->[0]{octets}, "s\n", 'its bytes');
    is($held->[0]{admitted}, undef, 'no capture record: provenance unknown, not "not listed"');
    like(held_line($held->[0]),
         qr/\Aheld: security \(round \S+\) — not recorded; provenance unknown \(the capture record could not be read: [^)]+\); it is removed at retention\z/,
         'unknown provenance is said as unknown, with no path and no route in');
    $held->[0]{admitted} = 0;
    like(held_line($held->[0]),
         qr/\Aheld: security \(round \S+\) — not recorded; untrusted: not in its run's capture record; it is removed at retention\z/,
         'an unvouched file is named untrusted, with no path and no route in');
    $held->[0]{admitted} = 1;
    $held->[0]{cause} = 'not-recorded';    # Task 324: the cause now comes from seals
    like(held_line($held->[0]),
         qr/\Aheld: security \(round [0-9a-f]{12}-[0-9]+\) — not recorded \(not-recorded: .*run the record step first\); it is at \Q$parent\E/,
         'a vouched one names the lens, the round, the cause and the path');
    $held->[0]{cause} = 'takeable';
    like(held_line($held->[0]),
         qr/\(takeable: the lens has no verdict; a new round reviews it\); it is at /,
         'a takeable one routes to a new round');

    CWFTest::Fixtures::write_file("$task_dir/f-implementation-exec.md",
        "# f\n\n## Status\n**Status**: Finished\n");
    ($held) = held_reports("$task_dir", family => 'changeset', phase => 'implementation-exec',
                         task_num => '318');
    is($held->[0]{cause}, 'finished', 'a Finished phase: finished');

    # A held file that cannot be read is named, never read as "nothing held".
    my $f = "$parent/review-runs/$run/security-review-output-implementation-exec.out";
    chmod 0, $f;
    my ($part, $pwhy) = held_reports("$task_dir", family => 'changeset', phase => 'implementation-exec',
                                     task_num => '318');
    chmod 0600, $f;
    is_deeply($part, [], 'an unreadable held file: still a list');
    like($pwhy // '', qr/security of run \Q$run\E could not be read/, '...and the file named');

    # An unlistable scratch parent is a failure with a cause, never an empty list.
    chmod 0, $parent;
    my ($none, $why) = held_reports("$task_dir", family => 'changeset', phase => 'implementation-exec',
                                    task_num => '318');
    chmod 0700, $parent;
    ok(!defined $none, 'an unreadable parent: undef') and ok(length $why, '...with a cause');
};

subtest 'the sweep ages by run-id epoch, not mtime' => sub {
    my ($g, $base, $parent) = fresh();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $run = sprintf('%d-1-abcdef01', $NOW);
    archive_marker($run, marker($run));
    # Held late in its run: written two days after the run opened.
    held_write($run, 'security', 'implementation-exec', "late\n");
    my @log;
    is(sweep_runs($NOW + REVIEW_RETENTION, log => sub { push @log, @_ }), 0, 'kept at the edge');
    ok(-d "$parent/review-runs/$run", 'still there');
    is(sweep_runs($NOW + REVIEW_RETENTION + 1, log => sub { push @log, @_ }), 1,
       'removed one second past retention, however recent its file');
    ok(!-e "$parent/review-runs/$run", 'gone');
    like("@log", qr/held report security-review-output-implementation-exec\.out of review run \Q$run\E removed at retention/,
         'the held report removed is logged');
};

done_testing();
