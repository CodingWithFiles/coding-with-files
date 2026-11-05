#!/usr/bin/env perl
#
# workflowfiles-duplicate-phase-letters.t - CWF::WorkflowFiles::duplicate_phase_letters
# (CWF Task 263).
#
# The set-level twin of phase_entry_name: which phase letters are claimed more
# than once. Multiplicity, name-filtering and return ordering are properties of
# the predicate itself and are pinned here rather than through a temp-tree
# fixture; only the cases that turn on WHICH input set a consumer feeds it, or
# on formatting decided at an emit site, are integration-level (see
# t/template-copier-symlink-refusal.t TC-13..TC-15 and t/validate-templates.t
# TC-V13..TC-V15).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::WorkflowFiles qw(duplicate_phase_letters);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

# U-1 ------------------------------------------------------------------------
{
    my @dups = duplicate_phase_letters();
    is(scalar @dups, 0, 'U-1 no entries yields no collisions');
}

# U-2 ------------------------------------------------------------------------
# The case that must never regress: it is what makes every shipped type
# directory, and every task creation, work at all.
{
    my @full = map { "$_.md.template" } qw(
        a-task-plan b-requirements-plan c-design-plan d-implementation-plan
        e-testing-plan f-implementation-exec g-testing-exec h-rollout
        i-maintenance j-retrospective
    );
    my @dups = duplicate_phase_letters(@full);
    is(scalar @dups, 0, 'U-2 a complete a-j set has no collisions')
        or diag(explain(\@dups));
}

# U-3 ------------------------------------------------------------------------
# Filtering is delegated to phase_entry_name, not to a leading-letter test. An
# underscore, a bare name and an out-of-range letter must not be grouped — if
# any were, the predicate would be restating the pattern rather than sharing it.
{
    my @dups = duplicate_phase_letters(
        'README',
        'a-task_plan.md.template',      # underscore: fails the slug shape
        'k-out-of-range.md.template',   # k: outside [a-j]
        'a-task-plan.md.template',      # the only conforming entry
    );
    is(scalar @dups, 0, 'U-3 names failing phase_entry_name are ignored, not grouped');
}

# U-4 ------------------------------------------------------------------------
{
    my @dups = duplicate_phase_letters(
        'd-implementation-plan.md.template',
        'd-alternate-plan.md.template',
        'd-third-plan.md.template',
    );
    is(scalar @dups, 1, 'U-4 one colliding letter');
    is($dups[0][0], 'd', 'U-4 the letter is reported');
    is_deeply($dups[0][1], [
        'd-alternate-plan.md.template',
        'd-implementation-plan.md.template',
        'd-third-plan.md.template',
    ], 'U-4 EVERY colliding entry is returned, sorted — not just the first two');
}

# U-5 ------------------------------------------------------------------------
# Input deliberately in an order no consumer should depend on. The return shape
# is what makes this assertion stable rather than flaky; the reasoning lives
# once, at the sub in .cwf/lib/CWF/WorkflowFiles.pm.
{
    my @dups = duplicate_phase_letters(
        'd-implementation-plan.md.template',
        'b-requirements-plan.md.template',
        'd-alternate-plan.md.template',
        'b-alternate-plan.md.template',
        'a-task-plan.md.template',
    );
    is(scalar @dups, 2, 'U-5 two colliding letters');
    is($dups[0][0], 'b', 'U-5 pairs are sorted by letter: b first');
    is($dups[1][0], 'd', 'U-5 pairs are sorted by letter: d second');
    is_deeply($dups[0][1], [
        'b-alternate-plan.md.template',
        'b-requirements-plan.md.template',
    ], 'U-5 inner list is sorted too');
}

# U-6 ------------------------------------------------------------------------
# A TRUE scalar-context call, not the `my $n = () = ...` countof idiom — that
# one imposes LIST context and then counts, so it would pass without touching
# the contract being asserted. The module documents scalar context as the
# number of colliding LETTERS; four entries over two letters is the input that
# tells the two answers apart.
{
    my $count = duplicate_phase_letters(
        'd-implementation-plan.md.template',
        'b-requirements-plan.md.template',
        'd-alternate-plan.md.template',
        'b-alternate-plan.md.template',
    );
    is($count, 2, 'U-6 scalar context counts letters, not entries');
}

# U-7 ------------------------------------------------------------------------
# An undef entry must not become a group of its own. phase_entry_name guards
# it, so this asserts the guard is actually reached.
{
    my @dups = duplicate_phase_letters(undef, undef, 'a-task-plan.md.template');
    is(scalar @dups, 0, 'U-7 undef entries are ignored, not grouped together');
}

# U-8 ------------------------------------------------------------------------
# A derived .md name must be IGNORED, never fatal. The distinction matters
# because every caller passes raw readdir output, so this argument is
# filesystem content: a regular file named 'a-task-plan.md' in a template
# directory reaches here. A croak would let that one stray file abort
# cwf-manage's whole violation report — sha256 and permission results included
# — which is a way to silence the integrity gate, not a way to catch a caller
# error. See the note at the sub.
{
    my @dups = duplicate_phase_letters(
        'a-task-plan.md',
        'd-implementation-plan.md',
        'd-implementation-plan.md.template',
    );
    is(scalar @dups, 0, 'U-8 derived .md names are ignored, not fatal');
}

# U-9 ------------------------------------------------------------------------
# A wide character in an entry name. phase_entry_name's [a-z-] class rejects
# it, so it must be ignored here and left to the caller's escaped refusal path
# — not grouped, and not a warning or a die under PERL5OPT=-CDSLA.
{
    my @dups = duplicate_phase_letters(
        "a-t\x{00e4}sk-plan.md.template",
        'a-task-plan.md.template',
    );
    is(scalar @dups, 0, 'U-9 a wide character in a name is ignored, not grouped');
}

done_testing();
