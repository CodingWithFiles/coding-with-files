#!/usr/bin/env perl
# Task 322 (e- TC-19, TC-20, TC-23, TC-28, TC-29): the owner's waiver of a
# phase's latest round covers its earlier rounds with no record, never a record
# git still holds; the recorder, the question and the checkpoint read that rule.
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
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must isolate_git);
use CWF::ReportPreserve ();
use CWF::TaskState ();
use CWF::OwnerDialog ();

CWFTest::Fixtures::tap_utf8();
isolate_git(tempdir(CLEANUP => 1));

my $REPO  = Cwd::realpath("$FindBin::Bin/..");
my $TASK  = 'implementation-guide/9-feature-x';
my $PHASE = "$TASK/changeset-reviews/implementation-exec";
my ($K1, $K2, $K3, $K4) = map { "abcdefabcdef-170000000$_" } 1 .. 4;

# Run $key with a security report, and a round record unless `bare`.
sub put_run {
    my ($repo, $key, %o) = @_;
    my $run = { family => 'changeset', phase => 'implementation-exec', task_num => '9',
                rev => 'a' x 40, key => $key, over_cap => 'no' };
    my $octets = CWF::ReportPreserve::compose_header($run, 'security', 'findings')
               . "\n" . ($o{body} // "body of $key\n");
    write_file("$repo/$PHASE/$key/security.md", $octets);
    return if $o{bare};
    my ($record, $why) = CWF::TaskState::compose_round(
        family => 'changeset', task => '9', letter => 'f', version => '2.2',
        start => 'a' x 40, end => 'b' x 40,
        lenses => [['security', 'findings',
                    { count => 1, security => [], body => CWF::ReportPreserve::body_bound($octets) }]]);
    die "compose_round: $why\n" unless defined $record;
    write_file("$repo/$PHASE/$key/round", $record);
}

# Round 1 recorded, round 2 never recorded, round 3 recorded and the latest:
# the stuck shape. Committed, on a baseline.
sub stuck_repo {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die "no git repository\n";
    make_path("$tmp/home");
    write_file("$repo/README", "seed\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    my (undef, $base) = run_cmd({ chdir => $repo }, 'git', 'rev-parse', 'HEAD');
    chomp $base;
    write_file("$repo/$TASK/a-task-plan.md", "# T\n\n## Task Reference\n- **Baseline Commit**: $base\n"
             . "- **Template Version**: 2.2\n\n## Status\n**Status**: In Progress\n");
    write_file("$repo/$TASK/f-implementation-exec.md", "# T\n\n## Task Reference\n"
             . "- **Template Version**: 2.2\n\n## Status\n**Status**: In Progress\n");
    put_run($repo, $K1);
    put_run($repo, $K2, bare => 1);
    put_run($repo, $K3);
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'rounds');
    return ($tmp, $repo, "$repo/$TASK");
}

sub runs_of {
    my ($task_dir) = @_;
    my ($runs, $why) = CWF::TaskState::phase_round_records($task_dir, family => 'changeset',
                                                           letter => 'f');
    die "phase_round_records: $why\n" unless $runs;
    return $runs;
}

sub wf { "$_[0]/f-implementation-exec.md" }

# The owner's waiver of round $key, bound to its record's digest.
sub waive {
    my ($task_dir, $key) = @_;
    my ($run) = grep { $_->{key} eq $key } @{ runs_of($task_dir) };
    CWF::TaskState::code_review_disposition_set(wf($task_dir), kind => 'waived', round => $key,
        round_digest => $run->{record}{digest}, reason => 'The owner accepts the risk.',
        path => 'owner-route');
}

sub cover_of {
    my ($task_dir, %o) = @_;
    return CWF::TaskState::waiver_cover(wf($task_dir), runs_of($task_dir), %o);
}

# --- TC-19: waiver_cover ------------------------------------------------------

subtest 'TC-19: what a waiver of the latest round covers' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    is(cover_of($task_dir), undef, 'no waiver: no cover');
    is_deeply(cover_of($task_dir, key => $K3), { kind => 'cover', key => $K3, covered => [$K2] },
              'a waiver not yet recorded is judged by key');
    is(cover_of($task_dir, key => $K1), undef, 'a key that is not the latest: none');

    waive($task_dir, $K3);
    is_deeply(cover_of($task_dir), { kind => 'cover', key => $K3, covered => [$K2] },
              'the recorded waiver covers the earlier round with no record');

    my $round = "$repo/$PHASE/$K3/round";
    my $orig = must_read_text($round);
    write_file($round, $orig =~ s/^(start )a/${1}c/mr);
    is(cover_of($task_dir), undef, 'a latest record that no longer verifies: no cover');
    write_file($round, $orig);

    write_file("$repo/$PHASE/$K2/round", "not a round record\n");
    my $b = cover_of($task_dir, records_only => 1);
    is($b->{kind}, 'blocked', 'a present record that does not verify is no cover');
    like($b->{why}, qr/\Around \Q$K2\E: record-/, 'and names the round');
    unlink "$repo/$PHASE/$K2/round";

    put_run($repo, $K4, bare => 1);
    is(cover_of($task_dir), undef, 'a later round with no record: the waiver covers nothing');
};

# --- TC-20: a record git still holds ----------------------------------------

subtest 'TC-20: a deleted record is never covered' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    waive($task_dir, $K3);
    my $rel = "$PHASE/$K2/round";
    my $record = must_read_text("$repo/$PHASE/$K1/round");

    write_file("$repo/$rel", $record);
    git_must($repo, 'add', '--', $rel);
    unlink "$repo/$rel";
    my $d = cover_of($task_dir);
    is_deeply([@$d{qw(kind key at rel)}], ['deleted', $K2, 'index', $rel], 'in the index');
    like(CWF::TaskState::record_deleted_text($d),
         qr/git show ':\Q$rel\E'\n.*git checkout -- '\Q$rel\E'\n/s, 'show and restore from the index');
    is(cover_of($task_dir, records_only => 1)->{kind}, 'cover', 'records_only spawns no git');

    write_file("$repo/$rel", $record);
    git_must($repo, 'commit', '-q', '-m', 'the record');
    git_must($repo, 'rm', '-q', '--', $rel);
    $d = cover_of($task_dir);
    is($d->{at}, 'HEAD', 'deleted and staged: in HEAD');
    like(CWF::TaskState::record_deleted_text($d), qr/git show 'HEAD:\Q$rel\E'\n.*git checkout HEAD -- '/s,
         'show and restore from HEAD');

    git_must($repo, 'commit', '-q', '-m', 'drop the record');
    my (undef, $sha) = run_cmd({ chdir => $repo }, 'git', 'rev-parse', 'HEAD~1');
    chomp $sha;
    $d = cover_of($task_dir);
    is($d->{at}, $sha, 'deleted in a later commit: the commit that held it');
    like(CWF::TaskState::record_deleted_text($d), qr/git show '\Q$sha:$rel\E'\n.*git checkout '\Q$sha\E' -- /s,
         'show and restore from that commit');

    my $plan = "$task_dir/a-task-plan.md";
    write_file($plan, must_read_text($plan) =~ s/^- \*\*Baseline Commit\*\*.*\n//mr);
    ok(!eval { cover_of($task_dir); 1 } && $@ =~ /baseline commit cannot be read/,
       'no baseline: it dies, never "not in git"');
};

subtest 'TC-20: git answering outside its grammar dies, never "not in git"' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    waive($task_dir, $K3);
    my ($real) = grep { -x } map { "$_/git" } split /:/, $ENV{PATH};
    make_path("$tmp/bin");
    write_file("$tmp/bin/git", "#!/bin/sh\nfor a in \"\$@\"; do [ \"\$a\" = log ] && { echo notasha; exit 0; }; done\n"
                             . "exec '$real' \"\$@\"\n");
    chmod 0700, "$tmp/bin/git";
    local $ENV{PATH} = "$tmp/bin:$ENV{PATH}";
    ok(!eval { cover_of($task_dir); 1 } && $@ =~ /outside its grammar/, 'a non-sha answer dies');
};

subtest 'TC-20: a record renamed in, then deleted, is found' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    waive($task_dir, $K3);
    my $rel = "$PHASE/$K2/round";
    git_must($repo, 'mv', '--', "$PHASE/$K1/round", $rel);
    git_must($repo, 'commit', '-q', '-m', 'moved');
    git_must($repo, 'rm', '-q', '--', $rel);
    git_must($repo, 'commit', '-q', '-m', 'gone');
    is(cover_of($task_dir)->{kind}, 'deleted', 'a rename counts as adding it');
};

subtest 'TC-27: the gate explains a deleted record with show and restore' => sub {
    my $text = CWF::TaskState::closure_refusal_explain(CWF::TaskState::REFUSAL_ROUND_END_UNUSABLE(),
        { reason => 'record-deleted',
          deleted => { kind => 'deleted', key => $K2, rel => 'x/round', at => 'HEAD' } });
    like($text, qr/\Around \Q$K2\E's record was deleted.*git show 'HEAD:x\/round'\n.*git checkout HEAD -- 'x\/round'\n\z/s,
         'record_deleted_text is the explanation');
    like(CWF::TaskState::record_deleted_text({ key => $K2, at => 'index', rel => "a b/\$(x)'y/round" }),
         qr/git show ':a b\/\$\(x\)'\\''y\/round'\n.*git checkout -- 'a b\/\$\(x\)'\\''y\/round'\n/s,
         'a path that needs quoting is quoted');
    my $ctl = CWF::TaskState::record_deleted_text({ key => $K2, at => 'HEAD', rel => "a\e[31m b/round" });
    unlike($ctl, qr/\e/, 'a control byte never reaches the terminal');
    like($ctl, qr/git checkout HEAD -- 'a\\x\{1b\}\[31m b\/round'\n/, 'it is escaped, and still quoted');
    my $explain = sub { CWF::TaskState::closure_refusal_explain(
        CWF::TaskState::REFUSAL_ROUND_END_UNUSABLE(), { reason => 'record-absent', key => $K2, @_ }) };
    my $latest = $explain->();
    like($latest, qr/Re-run the review step \(Step 8\)/, 'the latest round: re-run Step 8');
    like($latest, qr/halts over the cap and the owner waives the window, the next round opens after it/,
         'and the over-cap route');
    like($explain->(not_latest => 1), qr/\Around \Q$K2\E has no record.*owner may waive the latest round/s,
         'an earlier round: the waiver of the latest round covers it');
    my $bare = CWF::TaskState::closure_refusal_explain(CWF::TaskState::REFUSAL_ROUND_END_UNUSABLE(),
                                                       { reason => 'record-deleted' });
    like($bare, qr/an earlier review round's record was deleted.*restore the phase's run directories/s,
         'record-deleted with no deleted answer: names the restore');
    unlike($bare, qr/Re-run the review step/, 'never the re-run, which cannot help');
};

# --- TC-23: the question ------------------------------------------------------

subtest 'TC-23: the question names the rounds a waiver covers' => sub {
    my $q = CWF::OwnerDialog::question({ kind => 'round', round => $K3, task => '9-feature-x',
                                         file => 'f-implementation-exec.md', covered => [$K2] });
    like($q->{questions}[0]{question}, qr/It also covers the rounds with no record: \Q$K2\E\./,
         'the covered rounds are named');
    unlike(CWF::OwnerDialog::question({ kind => 'round', round => $K3, task => 't', file => 'f' })
               ->{questions}[0]{question}, qr/also covers/, 'and nothing is said when there are none');
};

# --- TC-21: the recorder ------------------------------------------------------

sub record_waiver {
    my ($repo, $task_dir, $key) = @_;
    return run_cmd({ chdir => $repo, stderr => 'merge' },
        "$REPO/.cwf/scripts/command-helpers/cwf-record-code-review-disposition", '--owner-route',
        '--waive', '--file=' . wf($task_dir), "--round=$key", '--reason=The owner accepts it.');
}

subtest 'TC-21: the recorder refuses a waiver that cannot cover' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    write_file("$repo/$PHASE/$K2/round", "not a round record\n");
    my ($rc, $out) = record_waiver($repo, $task_dir, $K3);
    is($rc, 1, 'a present record that does not verify: refused');
    like($out, qr/cannot cover round \Q$K2\E: record-.*settles only a missing record/s, 'naming it');
    unlink "$repo/$PHASE/$K2/round";

    my $rel = "$PHASE/$K2/round";
    write_file("$repo/$rel", must_read_text("$repo/$PHASE/$K1/round"));
    git_must($repo, 'add', '--', $rel);
    unlink "$repo/$rel";
    ($rc, $out) = record_waiver($repo, $task_dir, $K3);
    is($rc, 1, 'a record git holds: refused');
    like($out, qr/git show ':\Q$rel\E'/, 'with how to show and restore it');
    unlike(must_read_text(wf($task_dir)), qr/Owner Choice/, 'nothing recorded');
};

# --- TC-28/TC-29: the checkpoint ------------------------------------------------

sub checkpoint {
    my ($repo, $home) = @_;
    local $ENV{CWFTEST_PRIVACY_HOME} = $home;
    return run_cmd({ chdir => $repo, stderr => 'merge' },
        "$REPO/.cwf/scripts/command-helpers/cwf-checkpoint-commit", '9', 'f', 'why',
        '--co-developed-by=Test Model test-model');
}

subtest 'TC-29: the stuck phase closes on one waiver' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my ($rc, $out) = checkpoint($repo, "$tmp/home");
    isnt($rc, 0, 'before the waiver: refused');
    like($out, qr/round \Q$K2\E has an unusable record \(record-absent\).*owner may waive the latest round/s,
         'naming the round and the waiver');

    waive($task_dir, $K3);
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'waived');
    my $report = "$repo/$PHASE/$K2/security.md";
    my $clean = must_read_text($report);
    write_file($report, $clean =~ s/(# Author Response\n)/$1\n- security-1: see $tmp\/home\/<user>\n/r);
    ($rc, $out) = checkpoint($repo, "$tmp/home");
    is($rc, 1, 'private text in a covered report: refused');
    like($out, qr/covers holds private text.*cwf-review-round-discard --task-num=9 --family=changeset --phase=implementation-exec --run-key=\Q$K2\E$/ms,
         'naming the discard route, filled in for that round');
    like(must_read_text($report), qr{\Q$tmp\E/home/<user>}, 'and the report is not rewritten');

    unlink $report;
    symlink "$repo/README", $report or die "symlink: $!";
    ($rc, $out) = checkpoint($repo, "$tmp/home");
    is($rc, 1, 'a symlinked covered report: refused');
    like($out, qr/is not a regular file/, 'it is never passed over as clean');
    unlink $report;
    write_file($report, $clean);

    ($rc, $out) = checkpoint($repo, "$tmp/home");
    is($rc, 0, 'after the waiver: the phase closes') or diag $out;
    like($out, qr/^round \Q$K2\E: no record; covered by the owner's waiver of round \Q$K3\E$/m,
         'and the closure prints the covered round');
};

subtest 'TC-29: a deleted record refuses the checkpoint' => sub {
    my ($tmp, $repo, $task_dir) = stuck_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    waive($task_dir, $K3);
    my $rel = "$PHASE/$K2/round";
    write_file("$repo/$rel", must_read_text("$repo/$PHASE/$K1/round"));
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'waived, with the record');
    unlink "$repo/$rel";
    my ($rc, $out) = checkpoint($repo, "$tmp/home");
    is($rc, 1, 'refused');
    like($out, qr/git still holds it in the index.*git checkout -- '\Q$rel\E'/s,
         'deleted from disk only: with show and restore from the index');
};

done_testing();
