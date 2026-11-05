package CWF::VersionRouter;
#
# CWF::VersionRouter - Version detection and routing for CWF command helpers
#
# Centralizes version detection and routing logic that was previously duplicated
# across inheritance, status, and create modules.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use FindBin;
use CWF::TaskPath qw(resolve_num_first);
use CWF::WorkflowFiles ();

our @EXPORT_OK = qw(detect_version route_to_version get_script_dir);

# Detect version from task argument
# Args: $task_arg (any task-id, e.g. "41", "1.2.3", "41-feature-x", or empty)
#       $base_dir (optional; for tests)
# Returns: "v2.0" or "v2.1"
sub detect_version {
    my ($task_arg, $base_dir) = @_;
    $task_arg //= '';

    # A specific task: route by its format. Only the two formats with a backend
    # are routable; anything else (v1.0, or no match) takes the default, and the
    # backend then refuses an unresolved task-id itself. A die from the resolver
    # (an unreadable base) is not trapped: the backend would hit the same one.
    # resolve_num_first, as the status backends resolve it, so a task-num two
    # directories share is routed to the backend that then lists it.
    if (length $task_arg) {
        # Routed by layout version: a v2.2 task keeps the v2.1 file names.
        my ($t) = resolve_num_first(undef, undef, $task_arg, $base_dir);
        my $layout = $t ? CWF::WorkflowFiles::layout_version_of($t->{format}) : undef;
        return "v$layout" if ($layout // '') =~ /\A2\.[01]\z/;
    }

    # NO TASK SPECIFIED: v2.1.
    #
    # This was 'v2.0' until Task 265, and the default is not a stylistic
    # preference — it decides which helper runs for every WHOLE-TREE sweep,
    # because a sweep has no task argument to detect a format from. Two things
    # make v2.1 the right answer and v2.0 the wrong one:
    #
    #   - A whole-tree sweep spans BOTH formats, so the question "which format
    #     is this?" has no single answer at this level. It has to be asked per
    #     directory, and only the v2.1 helpers do that: since Task 265 they go
    #     through CWF::TaskLayout::resolve, which detects each directory's own
    #     format and picks its backend. status-aggregator-v2.0 has no format
    #     awareness at all — it walks every `^[0-9.]+-[a-z]+-` directory and
    #     applies the v2.0 name set to all of them.
    #   - The v2.0 helpers are deprecated and slated for removal, and were
    #     deliberately NOT given the undef-handling the v2.1 ones got in Task
    #     265. Routing the DEFAULT invocation into an unguarded deprecated
    #     helper is how that accepted exposure reached ordinary use: a plain
    #     no-argument status call over a v2.1 tree rendered `- %` and emitted
    #     malformed JSON for any task type outside @SUPPORTED_TYPES.
    #
    # An explicit task argument still routes by that task's real format, so
    # v2.0 directories keep their own helpers when named directly.
    return 'v2.1';
}

# Route to version-specific script
# Args: $base_name (e.g., "status-aggregator"), $version (e.g., "v2.1"), @args
# Returns: Does not return (execs script)
sub route_to_version {
    my ($base_name, $version, @args) = @_;
    my $script_dir = get_script_dir();
    my $script_path = "$script_dir/$base_name-$version";

    # Block form: with no @args a one-string exec reaches the shell, and the
    # checkout path may hold a space, `;` or `$` (Task 303.1 A1).
    { no warnings 'exec'; exec { $script_path } $script_path, @args; }
    die "Failed to exec $script_path: $!\n";
}

# Get command-helpers directory path
# Returns: Absolute path to .cwf/scripts/command-helpers/
sub get_script_dir {
    # Module is in context-manager.d/, parent is command-helpers/
    return "$FindBin::Bin/..";
}

1;

=head1 NAME

CWF::VersionRouter - Version detection and routing for CWF command helpers

=head1 SYNOPSIS

    use CWF::VersionRouter qw(detect_version route_to_version);

    my ($id) = grep { !/\A-/ } @ARGV;
    my $version = detect_version($id // '');  # "v2.0" or "v2.1"
    route_to_version("status-aggregator", $version, @ARGV);

=head1 DESCRIPTION

Centralized version detection and routing logic for CWF command helper modules.
Eliminates 108 lines of duplication across inheritance, status, and create modules.

=head1 FUNCTIONS

=head2 detect_version($task_arg)

Detects task format version from a task-id argument.

Args: $task_arg (any task-id, e.g. "41", "1.2.3" or "41-feature-x", or empty)
Returns: "v2.0" or "v2.1"

If a specific task is provided, resolves the task-id to determine its format.
If no task is provided or resolution fails, defaults to "v2.1" (Task 265): a
whole-tree sweep spans both formats, so the format question can only be answered
per directory, and only the v2.1 helpers ask it. See the reasoning at
C<detect_version> itself.

=head2 route_to_version($base_name, $version, @args)

Execs version-specific script with provided arguments.

Args: $base_name (e.g., "status-aggregator"), $version (e.g., "v2.1"), @args
Returns: Does not return (execs script)

Constructs the full path to the version-specific script and execs it with the
provided arguments. Dies if exec fails.

=head2 get_script_dir()

Returns absolute path to command-helpers directory.

Returns: Path to .cwf/scripts/command-helpers/

Calculates the path based on the assumption that modules are in subdirectories
of command-helpers/ (e.g., context-manager.d/, workflow-manager.d/).

=head1 AUTHOR

Coding with Files (CWF) System

=head1 SEE ALSO

L<CWF::TaskPath>, L<CWF::Common>

=cut
