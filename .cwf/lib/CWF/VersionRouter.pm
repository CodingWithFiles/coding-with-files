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
# Returns: "v2.1" (the only routable layout today)
sub detect_version {
    my ($task_arg, $base_dir) = @_;
    $task_arg //= '';

    # A specific task: route by its layout version. A format with no backend
    # takes the default, and the backend then refuses an unresolved task-id
    # itself. A v2.0 task never gets here: resolve_num_first refuses it (exit
    # 66, Task 308). A die from the resolver is not trapped: the backend would
    # hit the same one. resolve_num_first, as the status backends resolve it, so
    # a task-num two directories share is routed to the backend that lists it.
    # A future layout with its own backend is added to the routable set here.
    if (length $task_arg) {
        # Routed by layout version: a v2.2 task keeps the v2.1 file names.
        my ($t) = resolve_num_first(undef, undef, $task_arg, $base_dir);
        my $layout = $t ? CWF::WorkflowFiles::layout_version_of($t->{format}) : undef;
        return "v$layout" if ($layout // '') eq '2.1';
    }

    # No task: a whole-tree sweep has no single format, so it goes to the
    # helper that resolves each directory's own (CWF::TaskLayout::resolve).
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
    my $version = detect_version($id // '');  # "v2.1"
    route_to_version("status-aggregator", $version, @ARGV);

=head1 DESCRIPTION

Centralized version detection and routing logic for CWF command helper modules.
Eliminates 108 lines of duplication across inheritance, status, and create modules.

=head1 FUNCTIONS

=head2 detect_version($task_arg)

Detects task format version from a task-id argument.

Args: $task_arg (any task-id, e.g. "41", "1.2.3" or "41-feature-x", or empty)
Returns: "v2.1"

If a specific task is provided, resolves the task-id and routes by its layout
version; only C<2.1> is routable today, and a future layout's backend is added
here. A v2.0 task is refused by the resolver (exit 66) before routing. With no
task, or a task in an unroutable format, returns "v2.1": a whole-tree sweep is
answered per directory by the v2.1 helpers.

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
