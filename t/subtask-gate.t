#!/usr/bin/env perl
#
# subtask-gate.t - CWF::SubtaskGate and the `workflow-manager gate` CLI (Task 225)
#
# A parent task may not enter an exec or later phase while any direct child
# subtask is non-terminal. The weight here is on the fail-open cases: a safety
# gate that wrongly *permits* is the only failure mode that matters.
#
# Two fixture hazards, both load-bearing:
#   1. $base_dir must reach both resolve() and find_children(), or each falls
#      back to find_base_dir() — the real repo — and the suite passes for the
#      wrong reason. TC-13 exists to detect that.
#   2. The CLI takes no --base-dir, so its tests chdir to a tempdir outside any
#      git repository, where find_base_dir() falls back to ./implementation-guide.
#

use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Basename;
use Cwd qw(getcwd);

use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();

use CWF::SubtaskGate qw(nonterminal_children phase_is_gated format_blocked);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(mode_guard permissions_enforced);
use CWF::TaskState qw(state_done status_percent);

CWFTest::Fixtures::tap_utf8();

my $WORKFLOW_MANAGER = "$FindBin::Bin/../.cwf/scripts/command-helpers/workflow-manager";
my $ORIG_CWD         = getcwd();

#==============================================================================
# Fixtures
#==============================================================================

# Full v2.1 file set per task type, mirroring CWF::WorkflowFiles::V21.
# Delegated to CWF::WorkflowFiles::V21 at Task 260 rather than restated. The
# inline copy here predated b- becoming universal, so leaving it would have made
# every fixture in this file legacy-shaped — and the new carve-out would then
# have made them pass for the wrong reason, hiding TC-26 rather than isolating
# it.
require CWF::WorkflowFiles::V21;
my %FILES = map { $_ => CWF::WorkflowFiles::V21::get_workflow_files($_) }
            qw(bugfix chore);

# Create a task directory holding one workflow file per entry in %statuses.
# Passing a partial %statuses creates a partial (incomplete) task on purpose.
sub mk_task {
    my ($parent_dir, $num, $type, $slug, $statuses) = @_;

    my $dir = "$parent_dir/$num-$type-$slug";
    make_path($dir);

    for my $file (sort keys %$statuses) {
        my $status = $statuses->{$file};
        CWFTest::Fixtures::write_file("$dir/$file",
            "# $slug\n- **Template Version**: 2.1\n\n## Status\n"
            . (defined $status ? "**Status**: $status\n" : ''));   # undef => Unknown
    }

    return $dir;
}

# Every expected file of $type at a single status.
sub all_at {
    my ($type, $status) = @_;
    return { map { $_ => $status } @{ $FILES{$type} } };
}

sub new_base {
    my $root = tempdir(CLEANUP => 1);
    my $base = "$root/implementation-guide";
    make_path($base);
    return ($root, $base);
}

#==============================================================================
# Permitted paths - the gate must not fire
#==============================================================================

subtest 'TC-1: no children => permitted' => sub {
    my ($root, $base) = new_base();
    mk_task($base, '1', 'bugfix', 'lonely', all_at('bugfix', 'In Progress'));

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 0, 'a childless parent is never blocked');
};

# Task 308: a non-terminal v2.0 child does not block its v2.1 parent; one
# notice names it, its name clamped.
subtest 'Task 308: a v2.0 child does not block, with one notice' => sub {
    my ($root, $base) = new_base();
    my $p = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'In Progress'));
    for my $name ('1.1-feature-old', "1.2-feature-\x{e9}vil") {
        CWFTest::Fixtures::create_v20_task("$p/$name", 'In Progress');
    }
    my @warn;
    my @blocked = do {
        local $SIG{__WARN__} = sub { push @warn, $_[0] };
        nonterminal_children('1', $base);
    };
    is(scalar @blocked, 0, 'not blocked');
    is(scalar(grep { /1\.1-feature-old uses the old v2\.0 phase-file names/ } @warn), 1,
       'one notice for the v2.0 child');
    ok(!(grep { /\x{e9}vil/ } @warn), 'a name clamp_name refuses is never printed');
};

subtest 'TC-2/3/4: a child wholly at one terminal status => permitted' => sub {
    for my $status (qw(Finished Skipped Cancelled)) {
        my ($root, $base) = new_base();
        my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
        mk_task($parent, '1.1', 'chore', 'child', all_at('chore', $status));

        my @blocked = nonterminal_children('1', $base);
        is(scalar @blocked, 0, "child all-$status permits the parent");
    }
};

subtest 'TC-4b: Cancelled is 0% yet terminal' => sub {
    # Cancelled maps to 0% in the raw status map and is rescued only by the
    # terminality predicate. A percentage-based gate would wrongly block here.
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    my $child  = mk_task($parent, '1.1', 'chore', 'child', all_at('chore', 'Cancelled'));

    is(status_percent('Cancelled'), 0, 'Cancelled is 0% in the raw map');
    is(scalar nonterminal_children('1', $base), 0, 'yet it does not block');
};

subtest 'TC-5: mixed terminal statuses across phases => permitted' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    # One terminal status per expected file, cycling: a short list would leave a
    # file undef, i.e. Unknown, and this test would then be measuring
    # parseability rather than the mix it names.
    my @cycle = qw(Finished Skipped Cancelled);
    my %statuses;
    my $i = 0;
    $statuses{$_} = $cycle[ $i++ % @cycle ] for @{ $FILES{chore} };
    mk_task($parent, '1.1', 'chore', 'child', \%statuses);

    is(scalar nonterminal_children('1', $base), 0, 'a mix of terminal statuses permits');
};

subtest 'TC-6: two children, both terminal => permitted' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'first',  all_at('chore', 'Finished'));
    mk_task($parent, '1.2', 'chore', 'second', all_at('chore', 'Skipped'));

    is(scalar nonterminal_children('1', $base), 0, 'both terminal permits');
};

subtest 'TC-7: plan phases are ungated' => sub {
    ok(!phase_is_gated($_), "phase $_ is ungated") for qw(a b c d e);
    ok( phase_is_gated($_), "phase $_ is gated")   for qw(f g h i j);
    ok(!phase_is_gated(undef), 'undef phase is not reported as gated');
};

subtest 'TC-8: a non-terminal grandchild does not block the grandparent' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    my $child  = mk_task($parent, '1.1', 'chore', 'child', all_at('chore', 'Finished'));
    mk_task($child, '1.1.1', 'chore', 'grandchild', all_at('chore', 'In Progress'));

    is(scalar nonterminal_children('1', $base), 0,
       'parent permitted: 1.1 is terminal, and 1.1 own gate holds back 1.1.1');
    is(scalar nonterminal_children('1.1', $base), 1,
       'the grandchild blocks its own parent, by induction');
};

#==============================================================================
# Blocked paths - the gate must fire
#==============================================================================

subtest 'TC-9: each non-terminal status blocks' => sub {
    for my $status ('In Progress', 'Testing', 'Blocked', 'Backlog', 'To-Do') {
        my ($root, $base) = new_base();
        my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

        my %statuses = %{ all_at('chore', 'Finished') };
        $statuses{'d-implementation-plan.md'} = $status;
        mk_task($parent, '1.1', 'chore', 'child', \%statuses);

        my @blocked = nonterminal_children('1', $base);
        is(scalar @blocked, 1, "child at '$status' blocks the parent");
        is($blocked[0]{num}, '1.1', 'the offending child is named');
        is_deeply($blocked[0]{blocking_phases}, [['d-implementation-plan.md', $status]],
                  "the offending phase and status '$status' are named");
    }
};

subtest 'TC-10: an unparseable status blocks (regression: fail-open)' => sub {
    # Until Task 285 _get_all_statuses discarded Unknown before aggregating, so
    # state_done returned 100 here; it now counts the phase as 0% (FR10). The
    # gate's own check does not depend on that: it names the phase as Unknown.
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    my %statuses = %{ all_at('chore', 'Finished') };
    $statuses{'e-testing-plan.md'} = undef;   # file present, no **Status**: line
    mk_task($parent, '1.1', 'chore', 'child', \%statuses);

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1, 'a corrupt status line blocks');
    is_deeply($blocked[0]{blocking_phases}, [['e-testing-plan.md', 'Unknown']],
              'the unparseable phase is named as Unknown');
};

subtest 'TC-11: a partial file set blocks (regression: the D2 bug)' => sub {
    # Until Task 285 _get_all_statuses skipped absent files, so a child holding
    # only Finished files aggregated to 100% however few of them there were. It
    # now counts each absent phase as 0%, so the score and the gate agree; the
    # gate still names the phases, which the score cannot. No b- file, so the
    # Task-260 carve-out leaves it out of this unrecorded chore's set.
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    my $child  = mk_task($parent, '1.1', 'chore', 'child', {
        'a-task-plan.md'           => 'Finished',
        'f-implementation-exec.md' => 'Finished',
    });

    is(state_done($child), 25, 'state_done counts the absent phases, agreeing with the gate');

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1, 'yet the gate blocks it');

    my @named = map { $_->[0] } @{ $blocked[0]{blocking_phases} };
    is_deeply([sort @named],
              [qw(d-implementation-plan.md e-testing-plan.md g-testing-exec.md j-retrospective.md)],
              'exactly the four absent workflow files are named');
    is_deeply([map { $_->[1] } @{ $blocked[0]{blocking_phases} }],
              [('missing') x 4], 'each is reported missing');
};

# Task 260's legacy-directory carve-out. The phase set is keyed by task type
# alone, so adding b- to bugfix/chore/hotfix is RETROACTIVE — it changed what
# every already-existing directory of those types is expected to hold. This
# consumer fails CLOSED with no override, so without the carve-out the change
# would permanently block parents of already-finished legacy subtasks. There are
# no such subtasks in this repo, so the fixture is constructed.
subtest 'TC-26: a finished legacy subtask with no b- file does not block' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    # The legacy shape: every file the type expected BEFORE Task 260, Finished,
    # and no b- file at all.
    my %legacy = %{ all_at('chore', 'Finished') };
    delete $legacy{'b-requirements-plan.md'};
    my $child = mk_task($parent, '1.1', 'chore', 'child', \%legacy);
    ok(!-e "$child/b-requirements-plan.md", 'the fixture holds no b- file');

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 0,
       'a task that predates the change is not punished for a phase it never had');
};

# The carve-out is deliberately narrow: only a directory holding NO b- at all
# qualifies. A partially written one is the case terminality condition 1 exists
# for, and must still block.
subtest 'TC-27: a Backlog b- file in the same subtask still blocks' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    my %files = %{ all_at('chore', 'Finished') };
    $files{'b-requirements-plan.md'} = 'Backlog';
    mk_task($parent, '1.1', 'chore', 'child', \%files);

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1, 'the gate still fires');
    is_deeply([map { $_->[0] } @{ $blocked[0]{blocking_phases} }],
              ['b-requirements-plan.md'],
              'and names the unfinished requirements phase');
};

# TC-27b pins the primitive, not just the outcome. Pass 1 wrote the carve-out
# with -e and a comment claiming it caught "a b- on disk in ANY form (including a
# symlink)". -e stats THROUGH the link, so a dangling one is invisible to it: the
# carve-out fires and the entry compare() classified not-a-regular-file stops
# blocking. The gate's disposition happens to be the same either way — an absent
# b- is skipped too — which is exactly why this needs a test rather than an
# argument: nothing about the blocked/not-blocked answer distinguishes the two
# primitives, so the wrong one could sit here indefinitely.
subtest 'TC-27b: a DANGLING b- symlink is on disk, so the carve-out does not fire'
    => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    my %legacy = %{ all_at('chore', 'Finished') };
    delete $legacy{'b-requirements-plan.md'};
    my $child = mk_task($parent, '1.1', 'chore', 'child', \%legacy);

    my $b = "$child/b-requirements-plan.md";
    symlink("$child/nothing-is-here.md", $b)
        or plan skip_all => 'filesystem does not support symlinks';

    # The distinction the whole subtest rests on: present to lstat, absent to -e.
    ok(lstat($b), 'the entry exists as a directory entry');
    ok(!-e $b,    'and -e cannot see it, because it dangles');

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1,
       'so the directory does not predate the change and the entry still blocks');
    is_deeply([map { $_->[0] } @{ $blocked[0]{blocking_phases} }],
              ['b-requirements-plan.md'],
              'named as the malformed phase it is');
};

subtest 'TC-11b: a child without f-implementation-exec.md still blocks as v2.1' => sub {
    # Until Task 285 deleting f-implementation-exec.md flipped the task to the
    # v2.0 file names, none of which existed. a-task-plan.md is v2.1-only, so it
    # now keeps the directory v2.1 (FR7): the v2.1 chore set, minus the Task-260
    # carve-out's b- (unrecorded, no b- entry), with f- among the missing.
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    my $child  = mk_task($parent, '1.1', 'chore', 'child',
                         { 'a-task-plan.md' => 'Finished' });

    is(state_done($child), 25, 'state_done counts the five missing phases as 0%');

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1, 'the gate blocks it');
    is_deeply([sort map { $_->[0] } @{ $blocked[0]{blocking_phases} }],
              [qw(d-implementation-plan.md e-testing-plan.md f-implementation-exec.md
                  g-testing-exec.md j-retrospective.md)],
              'and names the v2.1 phases it lacks, f- included');
};

subtest 'TC-12: only the non-terminal sibling is reported' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'done', all_at('chore', 'Finished'));
    mk_task($parent, '1.2', 'chore', 'open', all_at('chore', 'In Progress'));

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1, 'one child blocks');
    is($blocked[0]{num}, '1.2', 'and it is the open one');
};

# Task 285: a RECORDED phase set gets no carve-out. The record says the child
# was given b-, so its absence is a gap, not a legacy shape (e- TC-22).
subtest 'TC-22 (Task 285): a recorded child including b-, b- deleted, blocks' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    my %files = %{ all_at('chore', 'Finished') };
    delete $files{'b-requirements-plan.md'};
    my $child = mk_task($parent, '1.1', 'chore', 'child', \%files);
    CWFTest::Fixtures::write_file("$child/a-task-plan.md",
                "# child\n\n## Task Reference\n- **Template Version**: 2.1\n"
              . "- **Phase Set**: " . join(', ', @{ $FILES{chore} }) . "\n\n"
              . "## Status\n**Status**: Finished\n");

    my @blocked = nonterminal_children('1', $base);
    is(scalar @blocked, 1, 'the gate fires');
    is_deeply($blocked[0]{blocking_phases}, [['b-requirements-plan.md', 'missing']],
              'naming the recorded b- as missing');
    is(state_done($child), 25, 'and the score agrees');
};

#==============================================================================
# Contract and plumbing
#==============================================================================

subtest 'TC-13: $base_dir is honoured, not find_base_dir()' => sub {
    # Runs from inside the real CWF repo, where task 225 exists with no children.
    # If $base_dir failed to reach resolve() or find_children(), the fixture's
    # open child would be invisible and this would wrongly report permitted.
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '225', 'bugfix', 'fixture', all_at('bugfix', 'Finished'));
    mk_task($parent, '225.1', 'chore', 'open-child', all_at('chore', 'In Progress'));

    is(getcwd(), $ORIG_CWD, 'still inside the real repository');
    is(scalar nonterminal_children('225', $ORIG_CWD . '/implementation-guide'), 0,
       'the real task 225 has no children');
    is(scalar nonterminal_children('225', $base), 1,
       'the fixture task 225 has an open child');
};

subtest 'TC-14: an unresolvable task dies (fail closed)' => sub {
    my ($root, $base) = new_base();
    my @blocked = eval { nonterminal_children('99999', $base) };
    ok($@, 'dies rather than returning the empty list');
    like($@, qr/cannot resolve task/, 'and says why');
};

subtest 'TC-15: format_blocked clamps status text' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    my %statuses = %{ all_at('chore', 'Finished') };
    $statuses{'g-testing-exec.md'} = "A\tB" . ('X' x 200);
    mk_task($parent, '1.1', 'chore', 'child', \%statuses);

    my @blocked = nonterminal_children('1', $base);
    my $msg = format_blocked('1', 'f', \@blocked);

    unlike($msg, qr/\t/, 'no tab survives into the message');
    unlike($msg, qr/X{33}/, 'the status is truncated to 32 characters');
    like($msg, qr/BLOCKED: task 1 cannot enter phase f/, 'names the task and phase');
    like($msg, qr/Finished, Skipped, or Cancelled/, 'states the remedy');
};

subtest 'TC-15b: format_blocked pluralises' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'one', all_at('chore', 'In Progress'));

    my @one = nonterminal_children('1', $base);
    like(format_blocked('1', 'f', \@one), qr/1 subtask not in/, 'singular');

    mk_task($parent, '1.2', 'chore', 'two', all_at('chore', 'To-Do'));
    my @two = nonterminal_children('1', $base);
    like(format_blocked('1', 'f', \@two), qr/2 subtasks not in/, 'plural');
};

#==============================================================================
# TC-16/17/18: an undeterminable phase set blocks (Task 264 — THE DEFECT)
#==============================================================================

# The stub targets *CWF::TaskLayout::compare — the OWNER's glob, which is what
# SubtaskGate calls, fully qualified, since Task 265. (Before that the call was
# an imported phase_set and the stub had to target the IMPORTING package's glob,
# because overriding the defining package's would have been inert against a
# compile-time import. Fully-qualified calls do not have that hazard, which is
# one fewer way for this test to report green having never entered the branch it
# exists to prove.) The call counter is kept regardless: it is what makes an
# inert stub loud rather than silent.
#
# Pre-fix observation (run 2026-09-01, before _blocking_phases was changed):
#   "Not an ARRAY reference at .cwf/lib/CWF/SubtaskGate.pm line 204" — the old
#   code dereferenced the hashref as an arrayref. It died; it did not pass.
subtest 'TC-16: an undeterminable phase set blocks the parent' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'child', all_at('chore', 'Finished'));

    my $calls = 0;
    my @blocked;
    {
        no warnings 'redefine';
        local *CWF::TaskLayout::compare = sub {
            $calls++;
            return { determined => 0, present => undef, missing => undef,
                     off_set => undef,
                     layout => { determined => 0, files => undef,
                                 type => undef, version => undef } };
        };
        @blocked = nonterminal_children('1', $base);
    }

    ok($calls > 0, 'the stub was actually reached — it is not inert');
    is(scalar @blocked, 1, 'the child blocks despite every file being Finished');
    is($blocked[0]{num}, '1.1', 'and it is named');
};

# TC-17: the rendered message. The percentage is REPLACED rather than printed
# alongside: state_done folds terminal statuses to 100 and would read
# confidently wrong over a denominator nobody knows. And the fact appears once
# — not "phase set undeterminable — (phase set): undeterminable".
subtest 'TC-17: the refusal says the set could not be determined, once' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'child', all_at('chore', 'Finished'));

    my @blocked;
    {
        no warnings 'redefine';
        local *CWF::TaskLayout::compare = sub {
            return { determined => 0, present => undef, missing => undef,
                     off_set => undef,
                     layout => { determined => 0, files => undef,
                                 type => undef, version => undef } };
        };
        @blocked = nonterminal_children('1', $base);
    }

    my $msg = format_blocked('1', 'f', \@blocked);

    like($msg, qr/phase set undeterminable/, 'it says what went wrong');
    unlike($msg, qr/\d+%/, 'no percentage is printed');
    my $count = () = $msg =~ /undeterminable/g;
    is($count, 1, 'the fact is stated once, not twice');
    like($msg, qr/1\.1 \(chore\)/, 'the child is named');
};

# TC-18: where the C5 boundary ACTUALLY is — corrected here against the code
# rather than carried forward from the plan.
#
# The plan (FR9) held that a child directory typed 'Bug_Fix' reaches
# _blocking_phases and dies on the producer's croak, reasoning from
# CWF::TaskPath::parse_dirname's (\w+) being wider than the producer's [a-z]+.
# That gap is real in parse_dirname, but find_children does not use it to build
# the child: it calls resolve() -> resolve_num(), which re-matches the basename
# with ([a-z]+) at TaskPath.pm:148 and returns undef. A malformed type is
# therefore filtered out one layer ABOVE the gate and never reaches the phase
# set at all.
#
# So the eval at the hinge is a guard on a condition no CURRENT consumer can
# deliver, not on a live crash. It stays — nothing in the contract may die, and
# eleven consumers pass types this module does not control — but the honest
# assertion here is where the boundary is, not a fabricated crash.
#
# Note what this also means, and what it does NOT mean: the malformed-typed
# directory is invisible to the gate — it neither blocks nor is reported. That
# is a find_children question rather than a phase-set one, and is recorded in
# BACKLOG.md rather than widened into this task.
subtest 'TC-18: a malformed child type is a broken tree (Task 289.2)' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'Bug_Fix', 'child', { 'a-task-plan.md' => 'Backlog',
                                                  'f-implementation-exec.md' => 'Backlog' });

    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { local $SIG{__WARN__} = sub { }; nonterminal_children('1', $base) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'the gate does not open over it');
};

# The Task 260 carve-out must be untouched by all of the above.
subtest 'TC-19: the legacy b- carve-out still applies' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));

    my %statuses = %{ all_at('chore', 'Finished') };
    delete $statuses{'b-requirements-plan.md'};
    mk_task($parent, '1.1', 'chore', 'legacy', \%statuses);

    is(scalar nonterminal_children('1', $base), 0,
        'a finished legacy subtask with no b- file still permits its parent');
};

#==============================================================================
# CLI exit codes
#==============================================================================

# Run a command without a shell, capturing stdout, stderr and the exit code.
sub run_cmd {
    my (@argv) = @_;
    return CWFTest::Fixtures::run_cmd({}, @argv);
}

sub run_gate { return run_cmd($WORKFLOW_MANAGER, 'gate', @_) }

subtest 'CLI exit codes' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'clean', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'done', all_at('chore', 'Finished'));

    my $blocked_parent = mk_task($base, '2', 'bugfix', 'dirty', all_at('bugfix', 'Finished'));
    mk_task($blocked_parent, '2.1', 'chore', 'open', all_at('chore', 'In Progress'));

    # find_base_dir() falls back to ./implementation-guide only outside a git repo.
    chdir $root or die "chdir $root: $!";

    subtest 'TC-16/22: permitted is exit 0 and silent' => sub {
        my ($rc, $out, $err) = run_gate('--task-path=1', '--phase=j');
        is($rc, 0, 'exit 0');
        is($out, '', 'silent on stdout');
        is($err, '', 'silent on stderr');
    };

    subtest 'TC-17: blocked is exit 3, with the remedy on stderr' => sub {
        my ($rc, $out, $err) = run_gate('--task-path=2', '--phase=f');
        is($rc, 3, 'exit 3');
        like($err, qr/\[CWF\] BLOCKED/, 'stderr carries the marker');
        like($err, qr/\b2\.1\b/, 'names the offending child');
        like($err, qr/Finished, Skipped, or Cancelled/, 'names the terminal statuses');
    };

    subtest 'TC-7b: an ungated phase permits despite an open child' => sub {
        my ($rc) = run_gate('--task-path=2', '--phase=a');
        is($rc, 0, 'phase a exits 0 with an open child');
    };

    subtest 'TC-18: an unknown phase is exit 1, never a silent exit 0' => sub {
        for my $phase (qw(Z 1 aa)) {
            my ($rc) = run_gate('--task-path=2', "--phase=$phase");
            is($rc, 1, "--phase=$phase exits 1");
        }
        my ($rc_empty) = run_gate('--task-path=2', '--phase=');
        is($rc_empty, 1, '--phase= (empty) exits 1');

        my ($rc_missing) = run_gate('--task-path=2');
        is($rc_missing, 1, 'a missing --phase exits 1');
    };

    subtest 'TC-19: a malformed task-id is exit 1, and never reaches a shell' => sub {
        # Shell metacharacters and path traversal are rejected at the screen
        # (exit 1, "invalid identifier") before enumeration. A bare slug like
        # "abc" is now a VALID identifier SHAPE that simply matches nothing —
        # exit 2, covered by TC-20 — so it is no longer in the malformed bucket.
        for my $path ('1; rm -rf /', '../../etc') {
            my ($rc) = run_gate("--task-path=$path", '--phase=f');
            is($rc, 1, "--task-path='$path' exits 1");
        }
        ok(-d $base, 'the fixture tree survived');
    };

    subtest 'TC-20: an unmatched identifier is exit 2, distinct from 1 and 3' => sub {
        # A numeric non-existent task and a slug-shaped non-existent identifier
        # both resolve to no task -> exit 2 with an input-free reason.
        for my $id ('99999', 'abc') {
            my ($rc, $out, $err) = run_gate("--task-path=$id", '--phase=f');
            is($rc, 2, "--task-path='$id' exits 2");
            like($err, qr/no task matches identifier/, "'$id' says why (input-free)");
        }
    };

    subtest 'TC-24: a Unicode digit is not a task-num (regression: \d without /a)' => sub {
        # Without /a, \d matches Unicode digits, so this reaches resolve() and
        # reports "task not found" (2) rather than "invalid argument" (1).
        my ($rc) = run_gate(CWF::IO::encode_text("--task-path=\x{0662}\x{0662}\x{0665}"), '--phase=f');
        is($rc, 1, 'Arabic-Indic digits are rejected as malformed, not merely unresolvable');
    };

    chdir $ORIG_CWD or die "chdir back: $!";
};

subtest 'TC-25: a trailing newline cannot disable the gate' => sub {
    # `$` matches before a trailing newline, so /^[a-j]$/ accepts "f\n" — which
    # phase_is_gated (an exact hash lookup) then reports ungated. The validators
    # anchor with \A..\z so the letter never reaches the gate in that shape.
    ok(!phase_is_gated("f\n"), 'phase_is_gated rejects "f\\n" (it is not the letter f)');

    ok("f\n" =~ /^[a-j]$/,   'the ^..$ anchors would have admitted it');
    ok("f\n" !~ /\A[a-j]\z/, 'the \\A..\\z anchors do not');

    # cwf-checkpoint-commit reads $letter straight from @ARGV, so this is the
    # reachable path: it must reject the letter, not skip the gate and then fail
    # later on the glob. (CWF::Options::parse strips the newline before the gate
    # CLI ever sees it, so the CLI was never exposed.)
    my $ccc = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";
    my ($rc, $out, $err) = run_cmd($ccc, '225', "f\n", 'probe', '--co-developed-by=Test Model test-model');
    is($rc, 1, 'cwf-checkpoint-commit exits 1');
    like($err, qr/invalid phase letter/, 'rejecting the letter, not falling through to the glob');
};

subtest 'TC-21: the dispatcher registers the subcommand' => sub {
    my (undef, $usage) = CWFTest::Fixtures::run_cmd({ stderr => 'merge' }, $WORKFLOW_MANAGER);
    like($usage, qr/\{status\|control\|gate\}/, 'usage names gate');

    my ($rc, $out, $err) = run_gate('--task-path=225', '--phase=a');
    unlike($err, qr/Unknown subcommand/, 'gate dispatches');
    is($rc, 0, 'and runs');
};

#==============================================================================
# task_is_terminal (Task 283.2, TC-H)
#==============================================================================

subtest 'TC-H1: task_is_terminal agrees with nonterminal_children, and takes an override' => sub {
    require CWF::TaskPath;
    my ($root, $base) = new_base();
    my %almost = %{ all_at('chore', 'Finished') };
    my $last = $FILES{chore}[-1];
    $almost{$last} = 'In Progress';
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'In Progress'));
    my $dir    = mk_task($parent, '1.1', 'chore', 'child', \%almost);
    my $task   = CWF::TaskPath::resolve('1.1', $base);

    ok(!CWF::SubtaskGate::task_is_terminal($task), 'one phase In Progress: not terminal');
    is(scalar nonterminal_children('1', $base), 1, '...and the gate agrees');
    ok(CWF::SubtaskGate::task_is_terminal($task, { $last => 'Finished' }),
       'the override answers "would this write end it?"');
    ok(!CWF::SubtaskGate::task_is_terminal($task, { $last => 'Blocked' }),
       'a non-terminal override does not end it');
    is(CWF::TaskState::status_get("$dir/$last"), 'In Progress', 'the override writes nothing');

    ok(CWF::SubtaskGate::task_is_terminal($task, { $last => 'Cancelled' }),
       'Cancelled ends it too');
};

subtest 'TC-H1b: the legacy b- carve-out holds under an override' => sub {
    require CWF::TaskPath;
    my ($root, $base) = new_base();
    my %legacy = %{ all_at('bugfix', 'Finished') };
    delete $legacy{'b-requirements-plan.md'};
    my $last = $FILES{bugfix}[-1];
    $legacy{$last} = 'In Progress';
    mk_task($base, '1', 'bugfix', 'legacy', \%legacy);
    my $task = CWF::TaskPath::resolve('1', $base);
    ok(CWF::SubtaskGate::task_is_terminal($task, { $last => 'Finished' }),
       'a legacy task with no b- file ends when its last phase does');
};

# --- Task 289.2 (TC numbers: its e-testing-plan.md) -------------------------

subtest 'Task 289.2 TC-6.1: symlinked children and phase files' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    mk_task($parent, '1.1', 'chore', 'done', all_at('chore', 'Finished'));
    my $elsewhere = mk_task("$root/elsewhere", '1.2', 'chore', 'open', all_at('chore', 'In Progress'));
    symlink $elsewhere, "$parent/notes" or die "symlink: $!";
    is(scalar nonterminal_children('1', $base), 0,
       'a non-task-shaped symlinked child is not a child: the gate opens');

    symlink $elsewhere, "$parent/1.2-chore-open" or die "symlink: $!";
    {
        local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
        eval { nonterminal_children('1', $base) };
        isa_ok($@, 'CWF::TaskPath::BrokenTree', 'a task-shaped one is a broken tree');
    }
    unlink "$parent/1.2-chore-open" or die;

    # Guard: compare() classifies on lstat, so a symlinked phase file blocks.
    my $child = "$parent/1.1-chore-done";
    my $f = $FILES{chore}[0];
    rename "$child/$f", "$root/$f" or die;
    symlink "$root/$f", "$child/$f" or die;
    my @b = nonterminal_children('1', $base);
    is(scalar @b, 1, 'a symlinked phase file blocks (guard)');
};

subtest 'Task 289.2 TC-6.2: unreadable and unsearchable children block, named' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    my $locked = mk_task($parent, '1.1', 'chore', 'locked', all_at('chore', 'Finished'));
    my $nosrch = mk_task($parent, '1.2', 'chore', 'nosearch', all_at('chore', 'Finished'));
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($locked);
    my @g = map { mode_guard($_) } $locked, $nosrch;
    chmod 0000, $locked or die;
    chmod 0400, $nosrch or die;
    my @blocked;
    my $ok = eval { local $SIG{__WARN__} = sub { }; @blocked = nonterminal_children('1', $base); 1 };
    ok($ok, 'the gate answers') or diag $@;
    is_deeply([ map { $_->{num} } @blocked ], [ '1.1', '1.2' ], 'both block, named by number');
    my $msg = format_blocked('1', 'f', \@blocked);
    like($msg, qr/1\.1 \(chore\).*\n.*1\.2 \(chore\)/, 'the refusal names them');
};

subtest 'Task 289.2 TC-6.3: an ESC in a Status value is withheld' => sub {
    my ($root, $base) = new_base();
    my $parent = mk_task($base, '1', 'bugfix', 'parent', all_at('bugfix', 'Finished'));
    my %st = %{ all_at('chore', 'Finished') };
    $st{ $FILES{chore}[0] } = "In\e[2JProgress";
    mk_task($parent, '1.1', 'chore', 'esc', \%st);
    my $msg = format_blocked('1', 'f', [ nonterminal_children('1', $base) ]);
    like($msg, qr/\(withheld\)/, 'rendered (withheld)');
    unlike($msg, qr/\e/, 'no ESC byte');
};

done_testing();
