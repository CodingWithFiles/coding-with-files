package CWF::WorkflowFiles::V20;

=encoding utf8

=head1 NAME

CWF::WorkflowFiles::V20 - Workflow file mappings for v2.0 format

=head1 SYNOPSIS

    use CWF::WorkflowFiles::V20;

    my $files = CWF::WorkflowFiles::V20::get_workflow_files($task_type);

=head1 DESCRIPTION

Defines workflow file names and task-type-specific file lists for v2.0 format.
v2.0 uses 8 workflow phases (a-h) with consistent naming across all phases.

=cut

use strict;
use warnings;
use utf8;
use Carp qw(carp);

# Types already reported as unsupported. A warned-set, not a cache: it holds
# nothing that is returned. Same discipline as the v2.1 producer's, and keyed by
# type for the same reason — the fault is a property of the type, so a
# whole-tree sweep should report it once, not once per task.
my %_warned_types;

=head1 WORKFLOW FILES

v2.0 format uses lettered naming:
  a-plan.md
  b-requirements.md
  c-design.md
  d-implementation.md
  e-testing.md
  f-rollout.md
  g-maintenance.md
  h-retrospective.md

=cut

# Workflow file lists by task type.
#
# Deliberately still a literal, where V21's equivalent was deleted at Task 261
# in favour of deriving the set from .cwf/templates/<type>/. There is nothing
# to derive it from: v2.0 is a frozen legacy format read only to interpret task
# directories created before v2.1, and no v2.0 template directories exist. A
# literal describing a format that cannot change is not a second encoding.
our %WORKFLOW_FILES = (
    feature => [
        'a-plan.md',
        'b-requirements.md',
        'c-design.md',
        'd-implementation.md',
        'e-testing.md',
        'f-rollout.md',
        'g-maintenance.md',
        'h-retrospective.md',
    ],
    bugfix => [
        'a-plan.md',
        'c-design.md',
        'd-implementation.md',
        'e-testing.md',
        'h-retrospective.md',
    ],
    hotfix => [
        'a-plan.md',
        'd-implementation.md',
        'e-testing.md',
        'f-rollout.md',
        'h-retrospective.md',
    ],
    chore => [
        'a-plan.md',
        'd-implementation.md',
        'e-testing.md',
        'h-retrospective.md',
    ],
    discovery => [
        'a-plan.md',
        'b-requirements.md',
        'c-design.md',
        'd-implementation.md',
        'e-testing.md',
        'h-retrospective.md',
    ],
);

=head1 FUNCTIONS

=head2 get_workflow_files($task_type)

Get workflow file list for a task type.

Parameters:
  $task_type - Task type (feature, bugfix, hotfix, chore, discovery)

Returns:
  Arrayref of workflow filenames; an EMPTY arrayref for an unsupported type.

Empty, not the feature set. This is the v2.0 half of C4 (Task 265): the fallback
here was the same silent wrong answer C<CWF::WorkflowFiles> carried, and leaving
it would have made the two format versions disagree about the same type — v2.1
reporting undeterminable while v2.0 handed back a plausible set.

Empty rather than C<undef>, and that is the second half of the same symmetry.
C<CWF::WorkflowFiles::V21>'s equivalent maps a list return and answers C<[]>
here, so a caller doing C<@{ $ref }> would have got an empty list from one
backend and a die under C<strict refs> from the other. Two shapes for one
condition are not interchangeable, and the shape should be caller-safe by
construction rather than by the current absence of callers.

=cut

sub get_workflow_files {
    my ($task_type) = @_;

    return [] unless defined $task_type && exists $WORKFLOW_FILES{$task_type};
    return $WORKFLOW_FILES{$task_type};
}

=head2 phase_set($task_type)

Get the phase set for a task type as a determinability-carrying hashref, so
v2.0 and v2.1 answer the same question in the same shape.

v2.0 reads a literal rather than a directory, so the environment conditions
(C1-C3) cannot arise here. B<C4 can>: an unsupported task type is undeterminable
in this backend too, since Task 265. That symmetry is required rather than
tidy — the two backends must not disagree about the same type, or a directory's
answer would depend on which format it happens to be in.

The emptiness test is written out rather than asserting C<determined =E<gt> 1>
unconditionally: the invariant that a determined set is never empty should be
structural in both producers, not structural in one and argued in the other.

Parameters:
  $task_type - Task type (feature, bugfix, hotfix, chore, discovery)

Returns:
  { determined => 1, files => [ ordered names, never empty ] }
  { determined => 0, files => undef }   (C4: unsupported type)

Never dies. The full condition space (C1-C5) and the reasoning behind the two
shapes are in the contract block above C<phase_set_from_dir> in
F<.cwf/lib/CWF/WorkflowFiles.pm> - a source comment, not POD, because that
module is comment-documented throughout.

=cut

sub phase_set {
    my ($task_type) = @_;

    # A COPY, not the table. get_workflow_files hands back %WORKFLOW_FILES's own
    # arrayref, and V21's equivalent documents "a fresh arrayref per call" - so
    # without this the same contract returns an aliased package global on one
    # branch and a private list on the other. No consumer mutates it today; the
    # point is that none can start to and quietly edit the table.
    my $files = get_workflow_files($task_type);

    # C4's diagnostic, and it must be here rather than in get_workflow_files:
    # that function answers undef for a condition its own callers may treat as
    # ordinary, while THIS is the contract-bearing entry point where an
    # undeterminable answer is a fact somebody needs to know. Keyed on the type,
    # matching the v2.1 producer's warned-set discipline, so a whole-tree sweep
    # reports once per bad type rather than once per task.
    #
    # $task_type is interpolated: it missed an exists() test on a literal table,
    # so it is unvalidated here in a way v2.1's is not. It is clamped to the
    # same charset the other producer enforces before it reaches the message.
    unless ($files && @$files) {
        my $shown = defined $task_type && $task_type =~ /\A[a-z]+\z/
                  ? "'$task_type'" : 'the requested type';
        carp "[CWF] WorkflowFiles::V20: $shown is not a supported task type; "
           . "phase set undeterminable"
            unless $_warned_types{ defined $task_type ? $task_type : "\0undef" }++;
        return { determined => 0, files => undef };
    }

    return { determined => 1, files => [ @$files ] };
}

1;

__END__

=head1 AUTHOR

CIG System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
