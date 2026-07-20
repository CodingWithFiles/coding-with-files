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

done_testing();
