package CWF::StatusAggregator::Core;

=head1 NAME

CWF::StatusAggregator::Core - Version-agnostic status aggregation logic

=head1 SYNOPSIS

    use CWF::StatusAggregator::Core;

    my $progress = CWF::StatusAggregator::Core::aggregate($task_dir, \@workflow_files);

=head1 DESCRIPTION

Core status aggregation algorithm shared across v2.0 and v2.1 workflow versions.
Accepts a list of workflow files and returns aggregated progress percentage.

=cut

use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename qw(basename);
use CWF::TaskState qw(status_get status_percent);
use CWF::TaskPath qw(find_base_dir enumerate_tasks version_compare get_depth
                     resolve_num_first reason_class parse_dirname diag_path
                     rethrow_if_broken skipped_subtree_text);
use CWF::TaskLayout qw(clamp_task_path);

# The status view's exit codes, beside 0 (complete) and 65 (broken tree, from
# the walker). record-phase-sets uses 3 for the same partial condition.
use constant { EX_ERROR => 1, EX_UNRESOLVED => 2, EX_UNREADABLE => 3 };

our @EXPORT_OK = qw(view_scope unreadable_text EX_ERROR EX_UNRESOLVED EX_UNREADABLE);

=head1 FUNCTIONS

=head2 aggregate($task_dir, $workflow_files)

Calculate aggregated progress for a task based on workflow file statuses.

Parameters:
  $task_dir       - Path to task directory
  $workflow_files - Arrayref of workflow file hashes with 'path' and 'name' keys

Returns:
  Progress percentage (0-100)

Algorithm:
  MAX(IF(MAX(all) >= 25%) THEN 25% ELSE 0%, MIN(all status percentages))

=cut

sub aggregate {
    my ($task_dir, $workflow_files) = @_;

    return 0 unless $workflow_files && @$workflow_files;

    my @percentages;
    for my $file (@$workflow_files) {
        my $status = status_get($file->{path});
        my $pct = status_percent($status);

        # Warn on unknown status
        if ($pct == 0 && $status ne "Unknown" && $status !~ /^(Backlog|To-Do)$/i) {
            my $filename = "$task_dir/" . $file->{name};
            print STDERR "Warning: Unknown status \"$status\" in $filename\n";
        }

        push @percentages, $pct;
    }

    return 0 unless @percentages;

    # Calculate progress using formula: MAX(IF(MAX(all) >= 25%) THEN 25% ELSE 0%, MIN(all status))
    my $max_pct = 0;
    my $min_pct = 100;

    for my $pct (@percentages) {
        $max_pct = $pct if $pct > $max_pct;
        $min_pct = $pct if $pct < $min_pct;
    }

    my $base_pct = ($max_pct >= 25) ? 25 : 0;
    my $progress = ($min_pct > $base_pct) ? $min_pct : $base_pct;

    return $progress;
}

=head2 get_workflow_status($task_dir, $workflow_files)

Get detailed status information for all workflow files.

Parameters:
  $task_dir       - Path to task directory
  $workflow_files - Arrayref of workflow file hashes with 'path' and 'name' keys

Returns:
  Arrayref of hashes with name, path, status, percent keys

=cut

sub get_workflow_status {
    my ($task_dir, $workflow_files) = @_;

    my @workflow_status;

    for my $file (@$workflow_files) {
        my $status = status_get($file->{path});
        my $percent = status_percent($status);

        push @workflow_status, {
            name => $file->{name},
            path => $file->{path},
            status => $status,
            percent => $percent
        };
    }

    return \@workflow_status;
}

=head2 view_scope($task_id, $depth)

The status view's tree (Task 289.3), for both aggregators: the task root, one
walk of the whole tree, the task-id resolved, and the rows in scope.

The walk covers the whole tree whatever the display filter, so a skipped
subtree is always reported and a broken one always stops the view (exit 65,
from the walker itself). It runs before resolution, so an unreadable root is
never taken for a resolution failure. The records are sorted flat by number,
which is depth-first order: number parts are at least 1, a child's number
extends its parent's, and no two tasks share one (check_task_level).

Parameters:
  $task_id - the raw task-id, or '' for every task
  $depth   - the display depth: 0 the scope's top only, -1 unlimited

Returns:
  ({ rows => [ [ $record, $level ], ... ], skipped => [ $rel, ... ],
     unreadable => [ $clamped_or_undef, ... ] })
  or (undef, $exit, $message) when the view cannot be shown. The message is
  input-free: the raw task-id is never echoed.

An exception this does not recognise is rethrown with $! and $? cleared, so it
exits 255 rather than with a leftover errno that reads as one of the codes
above.

=cut

sub view_scope {
    my ($task_id, $depth) = @_;
    my ($base_dir, @records, @skipped);
    my $task_num = '';
    my @fail;
    my $step = 'root';
    eval {
        $base_dir = find_base_dir();
        unless ($base_dir) {
            @fail = (EX_ERROR, 'Error: Cannot find implementation-guide directory');
            return 1;                         # leaves the eval, true
        }
        $step = 'walk';
        @records = sort { version_compare($a->{num}, $b->{num}) }
                   enumerate_tasks($base_dir, on_unreadable => sub { push @skipped, $_[0] });
        $step = 'resolve';
        if (length $task_id) {
            my ($result, $err) = resolve_num_first(undef, undef, $task_id, $base_dir);
            unless ($result) {
                @fail = (reason_class($err) eq 'unresolved' ? EX_UNRESOLVED : EX_ERROR, "Error: $err");
                return 1;
            }
            $task_num = $result->{num};
        }
        1;
    } or do {
        my $err = $@;
        rethrow_if_broken($err);
        unless (index($err, $CWF::TaskPath::UNREADABLE_PREFIX) >= 0) {
            ($!, $?) = (0, 0);
            die $err;
        }
        return (undef, EX_UNRESOLVED, "Error: $CWF::TaskPath::PART_UNREADABLE") if $step eq 'resolve';
        return (undef, EX_ERROR, 'Error: cannot read the task root'
                                 . (defined $base_dir ? ' ' . diag_path($base_dir) : ''));
    };
    return (undef, @fail) if @fail;

    # The scope, by number: the named task and its descendants, or every task.
    # The display level counts from the scope's top.
    my $top = length $task_num ? get_depth($task_num) : 1;
    my @rows;
    for my $t (@records) {
        next if length $task_num && $t->{num} ne $task_num && index($t->{num}, "$task_num.") != 0;
        my $level = get_depth($t->{num}) - $top;
        next if $depth >= 0 && $level > $depth;
        push @rows, [ $t, $level ];
    }

    # A named task the walk did not yield is either in the report, or gone since
    # resolution found it. The second is never an empty view with exit 0.
    if (length $task_num && !grep { $_->{num} eq $task_num } @records) {
        my $reported = grep { my ($n) = parse_dirname(basename($_)); defined $n && $n eq $task_num }
                       @skipped;
        return (undef, EX_UNRESOLVED, 'Error: no task matches identifier') unless $reported;
    }

    # clamp_task_path returns an explicit undef: one element per path, null when
    # withheld, never dropped.
    return { rows => \@rows, skipped => \@skipped,
             unreadable => [ map { clamp_task_path($_) } @skipped ] };
}

=head2 unreadable_text($scope)

The text view's report of skipped subtrees: a blank line, then one line per
subtree, or '' when nothing was skipped. Report text, never a diagnostic, so it
goes to stdout and is never suppressed with stderr.

=cut

sub unreadable_text {
    my ($scope) = @_;
    return '' unless @{ $scope->{skipped} };
    return "\n" . join('', map { skipped_subtree_text($_ // '(unprintable task path)') . "\n" }
                           @{ $scope->{unreadable} });
}

1;

__END__

=head1 AUTHOR

CIG System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
