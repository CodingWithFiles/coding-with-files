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
use CWF::SecurityReview qw(classify_message);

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
    my $put = sub {
        my ($name, $body) = @_;
        open my $f, '>:raw', "$d/$name" or die "open $name: $!";
        print $f $body;
        close $f;
    };
    $put->("security-review-output-$P.out",     "```cwf-review\nstate: findings\n```\n");
    $put->("improvements-review-output-$P.out", "```cwf-review\nstate: no findings\n```\n");
    $put->("robustness-review-output-$P.out",   "no verdict block here\n");
    $put->("not-a-report.out",                  "ignored\n");

    # A caller-supplied epoch OLDER than every file: nothing is demoted.
    my $res = classify_dir($d, $P, ['security', 'improvements', 'robustness', 'misalignment'],
                           run_epoch => 1, prog => 'test');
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

    # THE AGE DEMOTION. A report older than the run did not come from it — it
    # survived the sweep, or the marker rotated under it. It must be `missing`,
    # not classified: classifying it would report a previous round's verdict as
    # though it were current.
    my $future = time + 3600;
    my $demoted = classify_dir($d, $P, ['security'], run_epoch => $future, prog => 'test');
    is(scalar @{ $demoted->{states} }, 0, 'a report predating the run is not classified');
    is_deeply($demoted->{missing}, ['security'], 'it is reported missing instead');

    # An unreadable directory is a STATE, not an exception: it is the one input
    # where nothing at all could be read, so it is where silence is most
    # dangerous.
    my $gone = classify_dir("$d/nope", $P, ['security'], run_epoch => 1, prog => 'test');
    ok($gone->{unreadable_dir}, 'an unreadable dir is flagged');
    is_deeply($gone->{missing}, ['security'], 'and every expected reviewer is missing');
}

done_testing();
