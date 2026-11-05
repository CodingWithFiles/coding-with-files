#!/usr/bin/env perl
#
# security-review-module.t - Unit tests for CWF::SecurityReview::classify_message
# (.cwf/lib/CWF/SecurityReview.pm), the shared verdict-classification wrapper
# consumed by the SubagentStop guard and the PostToolUse interceptor.
#
# Mirrors the token cases in security-review-classify.t / the guard test, plus
# the module-specific fail-open sentinel (undef) and caller-location independence.
#
use strict;
use warnings;
use utf8;

use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";

# A switchable `stat` failure, installed BEFORE CWF::SecurityReview (and the
# CWF::Common reader it calls) is compiled. A CORE::GLOBAL override only reaches
# call sites compiled after it exists, so a `local *CORE::GLOBAL::stat` inside
# the test body is inert against a module already loaded — it looks like it
# works and asserts nothing.
#
# Off by default and toggled for exactly one call: it is the only way to reach
# classify_dir's "mtime undeterminable" case, since there is no portable way to
# make fstat fail on a descriptor that is already open.
our $STAT_FAILS = 0;
BEGIN {
    *CORE::GLOBAL::stat = sub (;*) {
        return () if $main::STAT_FAILS;
        return @_ ? CORE::stat($_[0]) : CORE::stat();
    };
}

use CWF::SecurityReview qw(classify_message);
# After the BEGIN above: the fixtures load CWF::IO, which must see the override.
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file write_file_bytes tap_utf8);
tap_utf8();

sub block {
    my ($state) = @_;
    return "Reasoning prose.\n\n```cwf-review\nstate: $state\n```\n";
}

# ----- TC-M1: valid tokens round-trip -------------------------------------
for my $tok ('no findings', 'findings', 'error') {
    is(classify_message(block($tok)), $tok, "TC-M1: valid '$tok' block -> '$tok'");
}

# ----- TC-M2: zero / duplicate / non-token / malformed -> error -----------
is(classify_message("Prose, no verdict block at all."), 'error',
   'TC-M2: no block -> error');
is(classify_message(block('no findings') . block('findings')), 'error',
   'TC-M2: two valid blocks -> error');
is(classify_message("```cwf-review\nstate: maybe\n```\n"), 'error',
   'TC-M2: non-token state -> error');
is(classify_message("```cwf-review\nstate: <no findings|findings|error>\n```\n"), 'error',
   'TC-M2: echoed placeholder never validates -> error');

# ----- TC-M4: caller-location independence --------------------------------
# This test file is under t/, not .cwf/scripts/hooks/. Getting any real token
# above already proves the module located the classifier via __FILE__, not the
# caller's directory. Assert once explicitly for the record.
ok(defined classify_message(block('findings')),
   'TC-M4: classifier located from a caller outside .cwf/scripts/hooks/');

# ----- TC-M5: UTF-8 report classifies correctly ---------------------------
is(classify_message("Café findings — naïve façade.\n\n```cwf-review\nstate: findings\n```\n"),
   'findings', 'TC-M5: multi-byte report -> correct token (UTF-8 pipe)');

# ----- TC-M3: classifier unreachable -> undef (fail-open sentinel) --------
{
    local $CWF::SecurityReview::CLASSIFIER = "$FindBin::Bin/no-such-classifier-xyz";
    is(classify_message(block('no findings')), undef,
       'TC-M3: missing classifier -> undef (not a token)');
}

# ----- TC-H (Task 303.1.2): a failed classifier is no classification -------
# A classifier that prints a token but exits non-zero without reading its input
# has not classified anything; its token must not be taken.
{
    my $stub = File::Temp::tempdir(CLEANUP => 1) . '/stub-classifier';
    write_file($stub, "#!/bin/sh\necho 'no findings'\nexit 3\n", 0700);
    local $CWF::SecurityReview::CLASSIFIER = $stub;
    is(classify_message(block('findings')), undef,
       'TC-H: a classifier exiting non-zero unread -> undef, not its token');
}

# ---------------------------------------------------------------------------
# classify_dir — the discovery enumeration (Task 274)
#
# It moved here from the security-review-classify script body when
# review-report-preserve became a second consumer. `t/security-review-classify.t`
# asserts the SCRIPT's output is unchanged; these assert the module boundary the
# other caller uses, which that test cannot see.
# ---------------------------------------------------------------------------
{
    use File::Temp qw(tempdir);
    use CWF::SecurityReview qw(classify_dir);

    my $P = 'implementation-exec';
    my $d = tempdir(CLEANUP => 1) . '/task-274';
    mkdir $d or die "mkdir $d: $!";
    # Bytes: one case below seeds a report that is not valid UTF-8.
    my $put = sub {
        my ($name, $body) = @_;
        write_file_bytes("$d/$name", $body);
    };
    $put->("security-review-output-$P.out",     "```cwf-review\nstate: findings\n```\n");
    $put->("improvements-review-output-$P.out", "```cwf-review\nstate: no findings\n```\n");
    $put->("robustness-review-output-$P.out",   "no verdict block here\n");
    $put->("not-a-report.out",                  "ignored\n");

    # A caller-supplied epoch OLDER than every file: nothing is demoted.
    my $res = classify_dir($d, $P, ['security', 'improvements', 'robustness', 'misalignment'],
                           run => { epoch => 1 }, prog => 'test');
    my %st = map { $_->[0] => $_->[1] } @{ $res->{states} };
    is($st{security},     'findings',    'classify_dir: a findings report');
    is($st{improvements}, 'no findings', 'classify_dir: a clean report');
    is($st{robustness},   'error',       'classify_dir: no valid block is error, never silence');
    is_deeply($res->{missing}, ['misalignment'],
              'classify_dir: an expected reviewer with no file is missing, in --expect order');
    is_deeply([map { $_->[0] } @{ $res->{states} }],
              ['improvements', 'robustness', 'security'],
              'classify_dir: states come back in sorted FILENAME order');
    is($res->{attribution}, undef,
       'a caller that supplied its own epoch gets no attribution line invented for it');

    # STRICT DECODE (Task 303.1, D5): a report that is not valid UTF-8 has no
    # verdict to read, whatever block it carries.
    $put->("misalignment-review-output-$P.out", "caf\xe9\n```cwf-review\nstate: no findings\n```\n");
    my $bad = classify_dir($d, $P, ['misalignment'], run => { epoch => 1 }, prog => 'test');
    my %bad = map { $_->[0] => $_->[1] } @{ $bad->{states} };
    is($bad{misalignment}, 'error', 'classify_dir: an undecodable report is error, not its block');
    unlink "$d/misalignment-review-output-$P.out";

    # THE AGE DEMOTION. A report older than the run did not come from it — the
    # marker rotated under it, or it is a previous round's. It must be `missing`,
    # not classified: classifying it would report a previous round's verdict as
    # though it were current. Since Task 277 removed the run-boundary sweep this
    # is the ONLY thing that separates the two.
    my $future = time + 3600;
    my $demoted = classify_dir($d, $P, ['security'], run => { epoch => $future },
                               prog => 'test');
    is(scalar @{ $demoted->{states} }, 0, 'a report predating the run is not classified');
    is_deeply($demoted->{missing}, ['security'], 'it is reported missing instead');

    # AN UNDETERMINABLE MTIME FAILS CLOSED. Task 277 made it stale (`missing:`);
    # since Task 281 the report is read through CWF::IO::read_bytes, which
    # cannot test a descriptor it cannot fstat for a regular file, so it is an
    # unreadable report: `error`, found and loud. Either way its verdict is never
    # classified. The capture hook's opposite disposition — where a wrong
    # "stale" licenses a destructive overwrite — is pinned in its own suite.
    #
    # `stat` is overridden rather than a filesystem trick because there is no
    # portable way to make fstat fail on a descriptor that is already open. The
    # override itself is installed in a BEGIN at the top of this file — see the
    # note there for why it cannot be done here.
    {
        local $STAT_FAILS = 1;
        my $blind = classify_dir($d, $P, ['security'], run => { epoch => 1 }, prog => 'test');
        my %blind = map { $_->[0] => $_->[1] } @{ $blind->{states} };
        is($blind{security}, 'error', 'a report whose fstat fails is error — fail closed, not open');
        is_deeply($blind->{missing}, [], 'and it is found, never silently dropped');
    }

    # An unreadable directory is a STATE, not an exception: it is the one input
    # where nothing at all could be read, so it is where silence is most
    # dangerous.
    my $gone = classify_dir("$d/nope", $P, ['security'], run => { epoch => 1 }, prog => 'test');
    ok($gone->{unreadable_dir}, 'an unreadable dir is flagged');
    is_deeply($gone->{missing}, ['security'], 'and every expected reviewer is missing');

    # ... but a MISSING dir with a known round is a reaped leaf, not an unreadable
    # one (Task 281): the round's preserved copies are still looked up.
    my $round = { epoch => 1, task_dir => $d, family => 'changeset', phase => $P,
                  key => ('e' x 12) . '-1' };
    my $reaped = classify_dir("$d/nope", $P, ['security'], run => $round, prog => 'test');
    ok(!$reaped->{unreadable_dir}, 'a missing dir with a known round is not unreadable');
    is_deeply($reaped->{missing}, ['security'], 'and a lens with no copy is missing');

    # ... and a lens whose copy declares `State: error` stays `error` when there
    # is no scratch report left to decide: the REDUCE recorded it, and it is not
    # an absence.
    require CWF::ReportPreserve;
    require File::Path;
    my $copy = CWF::Common::preserved_report_path($d, 'changeset', $P, $round->{key}, 'security');
    (my $copy_dir = $copy) =~ s{/[^/]+\z}{};
    File::Path::make_path($copy_dir);
    my %hdr = (%$round, task_num => '1', rev => 'e' x 40, over_cap => 'no');
    write_file($copy, CWF::ReportPreserve::compose_header(\%hdr, 'security', 'error') . "\n"
                    . "Report written.\n");
    my $err_copy = classify_dir("$d/nope", $P, ['security'], run => $round, prog => 'test');
    is_deeply($err_copy->{states}, [['security', 'error']],
              'a declared-error copy with no scratch report is error');
    is_deeply($err_copy->{missing}, [], 'never missing');
}

# ---------------------------------------------------------------------------
# overwrite_licensed — the OTHER staleness predicate, and the opposite direction
#
# It lives in this module rather than in the capture hook precisely so it can be
# asserted: inside the hook the undeterminable-mtime arm is only reachable by
# making a subprocess's fstat fail, so the branch that licenses DESTROYING a
# real reviewer's report had no case that fails when it is inverted.
#
# Every row states the direction it protects. A change that unified this with
# classify_dir's `<=` would turn "age unknown" into "overwrite permitted", and
# these are what go red.
# ---------------------------------------------------------------------------
{
    use CWF::SecurityReview qw(overwrite_licensed);

    ok( overwrite_licensed(100, 200), 'strictly older than the run: licensed');
    ok(!overwrite_licensed(200, 200),
       'EQUAL to the run epoch: NOT licensed — this round\'s report, and the '
     . 'message that would replace it is routinely a post-hand-back acknowledgement');
    ok(!overwrite_licensed(300, 200), 'newer than the run: not licensed');
    ok(!overwrite_licensed(undef, 200),
       'UNDETERMINABLE mtime: NOT licensed — absence of evidence never licenses '
     . 'a destructive write. This is the arm the hook cannot reach in-process');
    ok(!overwrite_licensed(100, undef), 'no run epoch: not licensed');
    ok(!overwrite_licensed(undef, undef), 'neither: not licensed');

    # The asymmetry, asserted rather than only commented: the same inputs get
    # opposite answers from the two sites, on purpose.
    ok(!overwrite_licensed(200, 200),
       'the equal-mtime case is NOT stale here, while classify_dir treats it AS '
     . 'stale (`<=`) — one loud missing: line there, one destroyed report here');
}

done_testing();
