package CWF::WorkflowFiles::V21;

=encoding utf8

=head1 NAME

CWF::WorkflowFiles::V21 - Workflow file mappings for v2.1 format

=head1 SYNOPSIS

    use CWF::WorkflowFiles::V21;

    my $files = CWF::WorkflowFiles::V21::get_workflow_files($task_type);

=head1 DESCRIPTION

Defines workflow file names and task-type-specific file lists for v2.1 format.
v2.1 uses 10 workflow phases (a-j) with explicit separation of planning and execution.

Key changes from v2.0:
- Added f-implementation-exec.md (execution phase after d-implementation-plan.md)
- Added g-testing-exec.md (execution phase after e-testing-plan.md)
- Sequential a-j lettering for clean alphabetical progression

=head1 SINGLE SOURCE OF TRUTH

The phase set a task type gets is C<.cwf/templates/E<lt>typeE<gt>/> — the same
symlinks the template copier reads when it creates the task. This module derives
its answer from them and holds no list of its own; nor does it name the phases in
prose, which was a third copy of the same fact.

Failure contract, inherited from C<CWF::WorkflowFiles::template_phase_entries>
(stated in full above that sub in F<.cwf/lib/CWF/WorkflowFiles.pm>, which is
comment-documented rather than POD-documented): a malformed task type is caller
misuse and C<croak>s; a missing, unreadable or empty template directory is an
environment failure, which warns via C<Carp::carp> and yields an empty list.

=cut

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Cwd ();
use File::Basename ();
use CWF::WorkflowFiles ();

# phase_set is deliberately absent: every caller is fully qualified, and this
# module's own convention is `use CWF::WorkflowFiles ()`, importing nothing.
our @EXPORT_OK = qw(get_workflow_files supported_types);

# Resolved from THIS module's directory (.cwf/lib/CWF/WorkflowFiles/ -> ../../../
# is .cwf/), not $FindBin::Bin, which is the entry-point script's directory and
# would resolve differently for every caller. Deliberately does NOT die when the
# directory is absent: CWF::Validate::Config and CWF::Validate::Templates import
# only supported_types() and never read it, and a load-time die would break them
# for a resource they do not use. The failure surfaces at first use, where
# template_phase_entries already reports it.
#
# `my`, not `our`: the design ruled out a caller-settable package variable, and
# nothing outside this file reads it. An exposed `our` here would make the
# directory a security-relevant enumeration is read from settable at a
# distance — and this module is deleting an `our %WORKFLOW_FILES` whose
# external readability had already bitten once.
my $TEMPLATES_DIR = do {
    my $path = File::Basename::dirname(__FILE__) . '/../../../templates';
    Cwd::abs_path($path) // $path;
};

=head1 FUNCTIONS

=head2 get_workflow_files($task_type)

Get workflow file list for a task type, derived from the type's template symlinks.

Parameters:
  $task_type - Task type (feature, bugfix, hotfix, chore, discovery)

Returns:
  Arrayref of workflow filenames — a fresh arrayref per call. May be empty when
  the template directory cannot be read; the callee has warned by then.

=cut

sub get_workflow_files {
    my ($task_type) = @_;

    my @names = CWF::WorkflowFiles::template_phase_entries(
        $TEMPLATES_DIR, $task_type);
    return \@names;
}

=head2 phase_set($task_type)

Get the phase set for a task type as a determinability-carrying hashref.

Prefer this over C<get_workflow_files>, which cannot distinguish "no phases"
from "could not tell".

Parameters:
  $task_type - Task type (feature, bugfix, hotfix, chore, discovery)

Returns:
  { determined => 1, files => [ ordered a..j names, never empty ] }
  { determined => 0, files => undef }

Never dies. The full condition space (C1-C5) and the reasoning behind the two
shapes are in the contract block above C<phase_set_from_dir> in
F<.cwf/lib/CWF/WorkflowFiles.pm> — a source comment, not POD, because that
module is comment-documented throughout.

=cut

sub phase_set {
    my ($task_type) = @_;

    return CWF::WorkflowFiles::phase_set_from_dir($TEMPLATES_DIR, $task_type);
}

=head2 pool_linked_names($task_type)

The names C<.cwf/templates/E<lt>typeE<gt>/> links to the pool, for the version
vocabulary (Task 286). The rule and its stricter-than-C<phase_set> reasons are
above C<pool_linked_names_from_dir> in F<.cwf/lib/CWF/WorkflowFiles.pm>.

Returns:
  { determined => 1, files => [ sorted names ] }
  { determined => 0, files => undef }

=cut

sub pool_linked_names {
    my ($task_type) = @_;

    return CWF::WorkflowFiles::pool_linked_names_from_dir($TEMPLATES_DIR, $task_type);
}

=head2 supported_types()

Return the canonical list of supported task types.

Returns:
  Sorted list of type name strings

=cut

sub supported_types {
    return CWF::WorkflowFiles::supported_types();
}

1;

__END__

=head1 AUTHOR

CIG System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
