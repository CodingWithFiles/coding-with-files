package CWF::SubtaskGate;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::TaskPath qw(resolve find_children);
use CWF::TaskState qw(state_done status_get status_is_terminal);
use CWF::TaskLayout ();

our @EXPORT_OK = qw(
    nonterminal_children
    task_is_terminal
    phase_is_gated
    format_blocked
);

our $VERSION = '1.0.0';

=encoding utf8

=head1 NAME

CWF::SubtaskGate - Refuse a parent task's exec and later phases while any child
subtask is non-terminal

=head1 SYNOPSIS

    use CWF::SubtaskGate qw(nonterminal_children phase_is_gated format_blocked);

    if (phase_is_gated($letter)) {
        my @blocked = nonterminal_children($task_num);
        if (@blocked) {
            warn format_blocked($task_num, $letter, \@blocked);
            exit 3;
        }
    }

=head1 DESCRIPTION

A subtask is blocking by definition: work that must not block its parent belongs
in a top-level follow-up task, not a subtask. This module answers one question —
"may task N enter phase L?" — and is the single source of truth for the gated
phase set, for child terminality, and for the operator-facing refusal message.

The gate fires on phase B<entry>, never on subtask creation, so decomposing a
task mid-implementation cannot deadlock it.

=head2 Terminality

A child is terminal only if all three conditions hold:

=over 4

=item 1. B<Completeness> — every workflow file its task type expects is present.

=item 2. B<Parseability> — each of those files yields a status other than C<Unknown>.

=item 3. B<Closure> — every one of those statuses is terminal.

=back

Conditions 1 and 2 are not redundant with 3. C<CWF::TaskState::_get_all_statuses>
skips files that do not exist and discards C<Unknown> statuses before aggregating,
so a child holding nothing but a Finished C<a-task-plan.md> would otherwise
aggregate to 100% and read as terminal.

=head2 The legacy-directory carve-out

Task 260 added C<b-requirements-plan.md> to the C<bugfix>, C<chore> and
C<hotfix> expected sets. Because that set is keyed by task type alone, the
change is B<retroactive>: it altered what every already-existing directory of
those types is expected to hold. Completeness therefore ignores a missing
C<b-requirements-plan.md> in a C<bugfix>/C<chore>/C<hotfix> child that holds
B<no> C<b-> file at all — a task that predates the change is not punished for a
phase it was never given. A partially written C<b-> still blocks, which is what
condition 1 exists for. C<feature> and C<discovery> are unaffected: they always
had the phase, so an absent C<b-> there is a genuine gap.

Note the asymmetry this shares with the requirements check in
C<plan-mechanical-check>: neither can distinguish a pre-change directory from
one whose requirements phase was deliberately deleted. The changeset diff is the
remaining control in both cases.

=cut

# Phases that consume a subtask's outcome, and so may not begin before it lands.
my %GATED_PHASES = map { $_ => 1 } qw(f g h i j);

=head1 FUNCTIONS

=head2 phase_is_gated($letter)

True when phase C<$letter> may not begin while a child subtask is non-terminal.
The planning phases (a-e) are ungated: a parent must be free to plan the work
that its subtasks will carry out.

=cut

sub phase_is_gated {
    my ($letter) = @_;
    return 0 unless defined $letter;
    return $GATED_PHASES{$letter} ? 1 : 0;
}

=head2 nonterminal_children($num, $base_dir)

Returns the list of direct children of task C<$num> that are not terminal, each
as a hashref of C<num>, C<type>, C<percent>, C<undeterminable>, and
C<blocking_phases> (an arrayref of C<[ filename, status ]> pairs, where status is
the literal C<missing> for an absent file, or C<not a regular file> for one
present in some other form — a symlink, a directory).

C<undeterminable> is true when the child's phase set could not be determined at
all:

=over

=item * C<blocking_phases> carries one explanatory pair whose first element is
B<not a filename>. Render the flag, not the pair; C<format_blocked> does.

=back

C<percent> is C<undef> whenever there was nothing to measure — which is B<not>
the same set of cases as C<undeterminable>, and the difference is why they are
two fields rather than one. An undeterminable set has no denominator; but a
directory whose phase set resolved and whose files are all present, with not one
parseable status among them, also has nothing to measure and is B<not>
undeterminable. Check C<defined> on C<percent> in its own right.

An empty list means the gate permits entry. Dies when C<$num> cannot be resolved —
an unresolvable task must fail closed, never read as "no children".

Only direct children are examined. Each child's own gate is what holds back its
grandchildren, so the invariant propagates by induction.

=cut

sub nonterminal_children {
    my ($num, $base_dir) = @_;

    my $task = resolve($num, $base_dir)
        or die "CWF::SubtaskGate: cannot resolve task: $num\n";

    my @blocked;
    for my $child (find_children($task->{num}, $base_dir)) {
        # Out of band, not encoded into the payload. The contract two layers
        # down chose `determined => 0|1` precisely so this fact never has to be
        # read back out of the value's content; signalling it here as a magic
        # [ '(phase set)', 'undeterminable' ] pair and matching on the spelling
        # would reintroduce that shape inside the function being fixed.
        my ($undeterminable, @blocking) = _blocking_phases($child);
        next unless @blocking;

        push @blocked, {
            num             => $child->{num},
            type            => $child->{type},
            # The hand-rolled pre-check that used to sit here — `$undeterminable
            # ? undef : state_done(...)` — is gone (Task 265). state_done now
            # answers undef itself when there is nothing to measure against, so
            # asking it and reading the answer is the whole of it. Scalar
            # context, per that function's contract.
            percent         => scalar state_done($child->{full_path}),
            undeterminable  => $undeterminable,
            blocking_phases => \@blocking,
        };
    }

    return @blocked;
}

=head2 task_is_terminal($task, \%override)

True when the task C<$task> (a C<CWF::TaskPath> record) is terminal by the rule
above: its phase set determinable and nothing blocking. C<\%override>, optional,
maps a workflow file's basename to a status read in place of the file's own, so a
caller can ask whether a status write B<would> end the task without making it.
C<CWF::TaskStack> uses both forms; "ended" and "does not block its parent" are
one judgement.

=cut

sub task_is_terminal {
    my ($task, $override) = @_;
    my ($undeterminable, @blocking) = _blocking_phases($task, $override);
    return !$undeterminable && !@blocking ? 1 : 0;
}

=head2 format_blocked($num, $letter, \@blocked)

Renders the refusal message shown to the operator. Call sites print it verbatim,
so statuses — which C<status_get> returns unvalidated — are clamped first.

=cut

sub format_blocked {
    my ($num, $letter, $blocked) = @_;

    my $count = scalar @$blocked;
    my $noun  = $count == 1 ? 'subtask' : 'subtasks';

    my $msg = "[CWF] BLOCKED: task $num cannot enter phase $letter\n"
            . "  $count $noun not in a terminal status:\n";

    for my $child (@$blocked) {
        # One statement per fact. For an undeterminable child the substituted
        # text replaces BOTH the percentage and the phase detail — the detail
        # would otherwise render the same fact a second time as
        # "(phase set): undeterminable".
        if ($child->{undeterminable}) {
            $msg .= "    $child->{num} ($child->{type}) — phase set undeterminable\n";
            next;
        }

        my $detail = join ', ',
            map { "$_->[0]: " . _clamp_status($_->[1]) } @{ $child->{blocking_phases} };

        # percent can be undef WITHOUT the phase set being undeterminable
        # (Task 265): the set resolved, the files are on disk, and not one of
        # their statuses could be parsed. That is a third state, and printing
        # "%" after nothing — or worse, letting an uninitialised value render as
        # "0%" — would report the most damaged directory in the tree as the
        # least progressed one.
        my $pct = defined $child->{percent} ? "$child->{percent}%"
                                            : 'completion unknown';
        $msg .= "    $child->{num} ($child->{type}) — $pct — $detail\n";
    }

    $msg .= "\nA subtask blocks its parent until it is Finished, Skipped, or Cancelled.\n"
          . "Work that should not block the parent belongs in a top-level follow-up\n"
          . "task, not a subtask.\n";

    return $msg;
}

=head1 PRIVATE FUNCTIONS

=cut

# Returns ($undeterminable, @blocking): a flag, then every expected workflow
# file that keeps this child from being terminal, as [ filename, status ] pairs.
# An empty @blocking means the child is terminal.
#
# The flag is a separate return value rather than a distinguished entry in
# @blocking, so no caller has to recognise the condition by the spelling of a
# sentinel. When it is set, @blocking carries a single explanatory pair whose
# first element is not a filename — format_blocked renders the flag and does not
# read that pair.
#
# The expected set comes from CWF::TaskLayout — the same owner state_done
# aggregates over, so the completeness check and the closure check can never
# disagree about which files should be present.
#
# It takes compare()'s answer rather than running its own -f loop, and the
# difference is a fail-open this consumer could not afford: -f FOLLOWS SYMLINKS,
# so a symlinked a-task-plan.md pointing at any readable Finished file would
# have satisfied the check here and let the child stop blocking its parent.
# compare() classifies on lstat, so a symlink of an expected name is malformed,
# not present.
#
# "Empty list means terminal" is why this consumer, of the twelve, is the one
# the phase-set contract was written for: before Task 264 an undeterminable set
# arrived here as an empty arrayref, produced no blocking phases, and opened the
# gate. An answer nobody could compute read as an answer of "nothing left to do".
#
# \%override (optional) maps a present file's basename to the status to judge in
# place of status_get's: task_is_terminal's hypothetical write. An overridden file
# must still be present and regular, as the write it stands for requires.
sub _blocking_phases {
    my ($child, $override) = @_;
    $override //= {};

    my $task_dir = $child->{full_path};
    my $cmp = CWF::TaskLayout::compare($task_dir, $child->{type});

    # Fail closed. There is no denominator here, so there is nothing to check
    # the child against — and the one thing that must not happen is for that to
    # be reported as a clean bill of health.
    return (1, [ '(phase set)', 'undeterminable' ]) unless $cmp->{determined};

    # Legacy-directory carve-out (Task 260). The phase set is keyed by task
    # type ALONE, so adding b-requirements-plan.md to bugfix/chore/hotfix is
    # RETROACTIVE: it changed what every already-existing v2.1 directory of
    # those types is expected to hold. A task that predates the change must not
    # be punished for a phase it was never given, and this consumer is the one
    # that fails CLOSED with no override — it would permanently block parents of
    # already-finished legacy subtasks.
    #
    # Narrow deliberately: only a directory holding NO b- file at all qualifies.
    # A partially written b- still blocks, which is exactly what terminality
    # condition 1 exists for. lstat, not compare()'s classification and not -e:
    # a b- that is on disk in ANY form (including a symlink, which compare
    # calls malformed) means the directory does not predate the change, so the
    # carve-out does not apply and the malformed entry goes on blocking. -e
    # stats THROUGH the link and so cannot see a dangling one — it would fire
    # the carve-out on exactly the entry compare classified malformed, which is
    # the case the lstat rule thirty lines above exists for.
    my %skip;
    if (grep { $_ eq $child->{type} } qw(bugfix chore hotfix)) {
        my $b = "$task_dir/b-requirements-plan.md";
        $skip{'b-requirements-plan.md'} = 1 unless lstat($b);
    }

    my @blocking;

    # Missing carries its reason so the operator is not told that a file they
    # can see in `ls` is absent. Both reasons block identically — the split is
    # diagnostic, not dispositional.
    for my $miss (@{ $cmp->{missing} }) {
        next if $skip{ $miss->{name} };
        push @blocking, [ $miss->{name}, $miss->{reason} eq 'absent'
                                       ? 'missing'
                                       : 'not a regular file' ];
    }

    for my $file_name (@{ $cmp->{present} }) {
        next if $skip{$file_name};
        my $status = $override->{$file_name} // status_get("$task_dir/$file_name");
        push @blocking, [ $file_name, $status ] unless status_is_terminal($status);
    }

    # Set order, not the order the two loops above happen to produce: the
    # message lists phases and an operator reads it as a sequence.
    my %rank;
    my $files = $cmp->{layout}{files};
    $rank{ $files->[$_] } = $_ for 0 .. $#$files;
    @blocking = sort { ($rank{ $a->[0] } // 0) <=> ($rank{ $b->[0] } // 0) } @blocking;

    return (0, @blocking);
}

# status_get returns the raw text following "**Status**:" without validating it
# against the status enum, and call sites print this message verbatim into model
# context. Keep a crafted phase file from routing arbitrary text through it.
sub _clamp_status {
    my ($status) = @_;

    $status =~ s/\s+/ /g;
    $status = substr($status, 0, 32) if length($status) > 32;

    return $status;
}

1;

__END__

=head1 AUTHOR

Coding with Files (CWF) System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
