#!/usr/bin/env perl
#
# security-review-module.t - Unit tests for CWF::SecurityReview: the reading of
# one report's verdict, and the classification of a round's reports.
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

use CWF::SecurityReview qw(classify_text verdict_detail verdict_fault holds_verdict_fence);
# After the BEGIN above: the fixtures load CWF::IO, which must see the override.
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file write_file_bytes run_cmd tap_utf8);
tap_utf8();

# ---------------------------------------------------------------------------
# Whether a finding's grade holds its phase open (Task 338). One row per way a
# reviewer writes a grade; undef is "it does not".
# ---------------------------------------------------------------------------
{
    my $bad = 'has a grade that cannot be read';
    my $imp = 'is important';
    for my $r (['minor',                      "Why.\n\nGrade: Correct, minor",               undef],
               ['important',                  "Why.\n\nGrade: Correct, important",           $imp],
               ['in capitals',                "Grade: Correct, IMPORTANT",                   $imp],
               ['a list item',                "- Grade: Simple, important",                  $imp],
               ['in bold',                    "**Grade:** Simple, minor",                    undef],
               ['in bold, important',         "**Grade: Simple, important**",                $imp],
               ['at the end of a paragraph',  "It breaks. Grade: Useful, important.",        $imp],
               ['none',                       "Why, and nothing else.",                      undef],
               ['another word',               "Grade: Correct, moderate",                    $bad],
               ['in lower case',              "grade: correct, important",                   $imp],
               ['with a weight alone',        "It breaks (Grade: important).",               $imp],
               ['no weight',                  "Grade: Correct",                              $bad],
               ['two grades',                 "Grade: Correct, minor\nGrade: Simple, minor", $bad],
               ['two on one line',            "Grade: Correct, minor. Grade: Simple, minor", $bad],
               ['in a code block',            "```\nGrade: Correct, important\n```",         undef],
               ['the word in prose',          "The upgrade path has no Grade line.",         undef]) {
        my ($name, $text, $want) = @$r;
        my $body = "# R\n\nGrade: Correct, important\n\n## Findings\n\n1. **first**\n$text\n\n"
                 . "2. **second**\nGrade: Correct, important\n\n## After\n\nGrade: Correct, important\n";
        is(CWF::SecurityReview::grade_holds_open($body, 1), $want, "a grade, $name");
    }
}

# ---------------------------------------------------------------------------
# Which reports have a verdict (Task 337)
#
# One row per kind of report: name, text, state, and the fault or undef. Every
# reader is asked about every row, so two readers cannot disagree about one
# report. Where a row's blocks differ, the reviewer's own says `findings` and
# the quoted one `no findings`: the wrong answer is the clean one.
# ---------------------------------------------------------------------------
{
    use File::Temp ();
    my $own    = "My review.\n\n```cwf-review\nstate: findings\nfindings: 1\n```\n";
    my $quoted = "```cwf-review\nstate: no findings\n```\n";
    my $shown  = $quoted =~ s/^/> /gmr;
    my $two    = qr/^it holds 2 verdict blocks, and only one may appear$/;
    my $state  = qr/^its verdict block does not hold one valid state$/;
    my $after  = qr/^text follows its verdict block$/;
    my @rows = (
        ['one block that ends it',            $own,                           'findings',    undef],
        ['blank lines after the block',       "$own\n  \n",                   'findings',    undef],
        ["the reviewer's own error",          "```cwf-review\nstate: error\n```\n", 'error', undef],
        ['an example shown with "> " before', "$shown\n$own",                 'findings',    undef],
        ['... after the prose',               "My review.\n\n$shown\n" . $own =~ s/\AMy review\.\n\n//r, 'findings', undef],
        ['no block',                          "All clear.\n",                 'error', qr/^it holds no verdict block$/],
        ['an empty report',                   '',                             'error', qr/^it holds no verdict block$/],
        ['a quote after',                     "$own\n$quoted",                'error', $two],
        ['a quote before',                    "$quoted\n$own",                'error', $two],
        ['two blocks that agree',             "$own\n$own",                  'error', $two],
        ['two quotes',                        "$quoted\n$own\n$quoted",       'error', qr/^it holds 3 verdict blocks/],
        ['an indented quote',                 $quoted =~ s/^/    /gmr . "\n$own", 'error', $two],
        ['own block with no state',           "```cwf-review\nsummary: x\n```\n$quoted",    'error', $two],
        ['own block with a wrong state',      "```cwf-review\nstate: clean\n```\n$quoted",  'error', $two],
        ['own block with two states',         "```cwf-review\nstate: findings\nstate: findings\n```\n$quoted", 'error', $two],
        ['own block not closed',              "```cwf-review\nstate: findings\n$quoted",    'error', $two],
        ['own block cut off at its opener',   "```cwf-review\n$quoted",       'error', $two],
        ['a lone block not closed',           "```cwf-review\nstate: no findings\n",        'error', qr/^its verdict block is not closed$/],
        ['a lone block with no state',        "```cwf-review\nsummary: x\n```\n",           'error', $state],
        ['a lone block with two states',      "```cwf-review\nstate: no findings\nstate: no findings\n```\n", 'error', $state],
        ['text after the block',              "${quoted}One more thing.\n",   'error', $after],
        ['a block in a longer fence',         "````\n${quoted}````\n",        'error', $after],
    );
    ok(!eval { my $v = CWF::SecurityReview::_read_verdict($own); 1 }, '337: the reading refuses scalar context');
    like($@, qr/list context required/, '337: and says why');

    my $dir = File::Temp::tempdir(CLEANUP => 1);
    my $helper = "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-classify";
    for my $r (@rows) {
        my ($what, $text, $want, $fault) = @$r;
        is(classify_text($text), $want, "337 $what: classify_text");
        my $d = verdict_detail($text);
        my $f = verdict_fault($text);
        if ($fault) {
            is($d, undef, "337 $what: verdict_detail has nothing");
            like($f, $fault, "337 $what: the fault");
        }
        else {
            is($d && $d->{state}, $want, "337 $what: verdict_detail");
            is($f, undef, "337 $what: no fault");
        }
        is(!!holds_verdict_fence($text), scalar $text =~ /^\s*`+cwf-review$/m,
           "337 $what: holds_verdict_fence");
        my (undef, $out) = run_cmd({ stdin => $text }, $helper);
        is($out, "$want\n", "337 $what: on standard input");

        for my $phase ('design-plan', 'implementation-exec') {
            write_file("$dir/security-review-output-$phase.out", $text);
            my @warn;
            my $res = do { local $SIG{__WARN__} = sub { push @warn, @_ };
                           CWF::SecurityReview::classify_dir($dir, $phase, ['security'],
                                                             run => { epoch => 1 }, prog => 'test') };
            is_deeply($res->{states}, [['security', $want]], "337 $what: in a round, $phase");
            is(scalar @warn, $fault ? 1 : 0, "337 $what: warnings, $phase") or diag @warn;
            next unless $fault;
            my ($said) = $warn[0] =~ /security-review-output-\Q$phase\E\.out has no verdict and reads error: (.*?)\. It takes a new round or, at the round limit, the owner's waiver to clear this$/;
            is($said, $f, "337 $what: the warning gives the fault and what clears it, $phase");
        }
    }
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
    my @warn;
    my $bad = do { local $SIG{__WARN__} = sub { push @warn, @_ };
                   classify_dir($d, $P, ['misalignment'], run => { epoch => 1 }, prog => 'test') };
    like("@warn", qr/misalignment\S* has no verdict and reads error: it is not valid UTF-8\./,
         'classify_dir: ... and the warning says so');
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
