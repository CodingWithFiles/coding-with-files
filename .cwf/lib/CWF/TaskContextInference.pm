package CWF::TaskContextInference;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Cwd;
use File::Find;
use File::Basename;
use List::Util ();
use CWF::TaskState qw(state_achievable);
use CWF::IO ();
use CWF::TaskPath qw(parse_dirname resolve_num resolve_branch find_descendants find_ancestors find_base_dir get_depth enumerate_tasks version_compare list_md_files);
use CWF::TaskStack ();
use CWF::TaskLayout ();
use CWF::Common qw(capture_git);

our $VERSION = '1.0';
our @EXPORT_OK = qw(
    infer_task_context
    get_all_signals
    correlate_signals
    format_output
);

# Weight constants for signal scoring
use constant {
    WEIGHT_BRANCH => 100,
    WEIGHT_WORKTREE => 95,
    WEIGHT_STATE => 85,
    WEIGHT_RECENCY_MAX => 90,
    WEIGHT_PROGRESS_MAX => 60,
    WEIGHT_STATUS_MAX => 80,
    WEIGHT_STEP_STATUS => 100,
    WEIGHT_STEP_RECENCY_MAX => 90,
    WEIGHT_STEP_SEQUENCE => 70,
};

# Decay constant for recency scoring (seconds)
use constant RECENCY_DECAY_CONSTANT => 7200;  # 2 hours

#==============================================================================
# PUBLIC API
#==============================================================================

sub infer_task_context {
    my %opts = @_;
    my $verbose = $opts{verbose} || 0;

    my $result = eval {
        my @signals = get_all_signals();
        # A signal that could not be read is not an absent one (FR7 of Task 283).
        if (my ($bad) = grep { defined $_->{error} } @signals) {
            return {
                confidence => 'error',
                current    => 'inconclusive',
                signals    => \@signals,
                output     => "current: inconclusive\nconfidence: error\nerror: $bad->{error}\n",
            };
        }
        my $correlation = correlate_signals(\@signals);

        if ($correlation->{confidence} eq 'no_signals') {
            my $context = {
                confidence => 'no_signals',
                current => 'inconclusive',
                candidates => 0,
                task_nums => ['unknown'],
                task_slugs => ['unknown'],
                phases => ['unknown'],
                reasons => ['none'],
                signals => \@signals,
            };
            my $output = format_output($context, $verbose);
            $context->{output} = $output;
            return $context;
        }

        if ($correlation->{confidence} eq 'uncorrelated') {
            # Build plural fields for inconclusive case
            my @candidates = @{$correlation->{candidates}};
            my @task_nums = @candidates;
            my @task_slugs;
            my @phases;

            # Get slug and phase for each candidate
            for my $task (@candidates) {
                my $r = resolve_num($task);
                push @task_slugs, ($r && $r->{slug}) || 'unknown';
                push @phases, _infer_phase($r ? $r->{full_path} : undef) || 'unknown';
            }

            my $context = {
                confidence => 'uncorrelated',
                current => 'inconclusive',
                candidates => scalar(@candidates),
                task_nums => \@task_nums,
                task_slugs => \@task_slugs,
                phases => \@phases,
                # The signals that counted (Task 308: a deliberate v2.0 vote
                # is named, marked `(v2.0)`).
                reasons => $correlation->{reasons},
                signals => \@signals,
                correlation => $correlation,
            };
            my $output = format_output($context, $verbose);
            $context->{output} = $output;
            return $context;
        }

        # Correlated - determine task details
        my $task_num = $correlation->{chosen_task};
        my $resolved = resolve_num($task_num);
        my $task_slug = ($resolved && $resolved->{slug}) || 'unknown';
        my $phase = _infer_phase($resolved ? $resolved->{full_path} : undef);

        my $context = {
            task_num => $task_num,
            task_slug => $task_slug,
            phase => $phase,
            confidence => 'correlated',
            current => 'conclusive',
            candidates => 1,
            signals => \@signals,
            correlation => $correlation,
        };

        my $output = format_output($context, $verbose);
        $context->{output} = $output;

        return $context;
    };

    if (my $err = $@) {
        # A broken task tree is the caller's to handle (exit 65, or the write
        # guard's own deny), not an inference error.
        CWF::TaskPath::rethrow_if_broken($err);
        warn "TaskContextInference error: $err\n";
        return {
            confidence => 'error',
            output => "Error: $err\n",
        };
    }

    return $result;
}

# Votes from the heuristic signals: a vote for a v2.0 task from one of these is
# dropped. Any other signal, a future one included, is deliberate.
my %HEURISTIC_SIGNAL = (recency => 1, progress => 1);

# Split live votes by the v2.0 rule (Task 308), resolving each task once.
# Returns (\@kept, \@v20_votes): the votes that count, and the deliberate votes
# for a v2.0 task, which count against agreement but name no candidate.
sub _split_v20_votes {
    my (@live) = @_;
    my (%is_v20, @kept, @v20_votes);
    for my $s (@live) {
        my $top = $s->{top};
        my $old = defined $top
            && ($is_v20{$top} //= CWF::TaskPath::is_v20_record(resolve_num($top)));
        if    (!$old)                                    { push @kept, $s }
        elsif (!$HEURISTIC_SIGNAL{ $s->{name} // '' })   { push @v20_votes, $s }
    }
    return (\@kept, \@v20_votes);
}

sub get_all_signals {
    my @signals;

    # Task inference signals (5 signals - Status removed during implementation)
    push @signals, _get_branch_signal();
    push @signals, _get_worktree_signal();
    push @signals, _get_state_file_signal();
    push @signals, _get_recency_signal();
    push @signals, _get_progress_signal();
    # Status signal removed: Low quality (manual, stale), heavily correlates with Progress
    # Completed tasks (Finished=100) dominated current task (In Progress=80), causing false negatives

    return @signals;
}

sub correlate_signals {
    my ($signals) = @_;

    # A v2.0 task is no candidate (Task 308), so it is never chosen and never
    # reaches a raise site. From the heuristic signals (recency, progress) its
    # vote is dropped: an old v2.0 task left In Progress must not block current
    # work. From a deliberate one (branch, worktree, state) it still counts
    # against agreement: dropping it would turn "HEAD is on a v2.0 branch,
    # recency names a v2.1 task" into a confident pick, and the planning-write
    # guard allows on a confident pick.
    my ($kept, $v20_votes) = _split_v20_votes(grep { !$_->{null} } @$signals);
    my @non_null = @$kept;

    if (@non_null == 0) {
        return { confidence => 'no_signals' };
    }

    # Extract top task from each non-null signal
    my @top_tasks = map { $_->{top} } @non_null;

    # Deduplicate
    my %seen;
    $seen{$_}++ for @top_tasks;
    my @unique = keys %seen;

    # The reasons an uncorrelated result names: every vote that counted, a
    # deliberate v2.0 vote marked as such, so the result says why.
    my @reasons = ((map { $_->{name} } @non_null), (map { "$_->{name}(v2.0)" } @$v20_votes));
    # The one shape of an uncorrelated result; candidates sorted, so the order
    # does not follow hash order.
    my $uncorrelated = sub {
        return {
            confidence => 'uncorrelated',
            candidates => [ sort @unique ],
            signals => $signals,
            top_tasks => \@top_tasks,
            reasons => \@reasons,
        };
    };

    return $uncorrelated->() if @$v20_votes;

    # D3 step 2: single unique → today's path, unchanged.
    if (@unique == 1) {
        return {
            confidence => 'correlated',
            chosen_task => $unique[0],
            signals => $signals,
            top_tasks => \@top_tasks,
        };
    }

    # D3 step 3: compute depth(t) for each t ∈ U; D = max-depth subset.
    my %depth = map { $_ => get_depth($_) } @unique;
    my $max_depth = 0;
    for my $d (values %depth) {
        $max_depth = $d if $d > $max_depth;
    }
    my @deepest = grep { $depth{$_} == $max_depth } @unique;

    # D3 step 4: tied deepest on disjoint branches → uncorrelated.
    return $uncorrelated->() if @deepest > 1;

    # D3 step 5: stale deepest (resolve_num undef) → uncorrelated.
    my $deepest = $deepest[0];
    my $deepest_resolved = resolve_num($deepest);
    return $uncorrelated->() unless $deepest_resolved;

    # D3 step 6: A = {deepest} ∪ ancestors(deepest) by num.
    my %ancestors_set = ($deepest => 1);
    for my $a (find_ancestors($deepest)) {
        $ancestors_set{$a->{num}} = 1;
    }

    # D3 step 7: U ⊆ A → correlated on deepest.
    my $all_in_chain = 1;
    for my $t (@unique) {
        unless ($ancestors_set{$t}) {
            $all_in_chain = 0;
            last;
        }
    }

    if ($all_in_chain) {
        return {
            confidence => 'correlated',
            chosen_task => $deepest,
            signals => $signals,
            top_tasks => \@top_tasks,
        };
    }

    # D3 step 8: otherwise uncorrelated.
    return $uncorrelated->();
}

# A slug or step for output (Task 289.4): both come from directory and file
# names, so one that fails the clamp is withheld, never echoed. Clamped here and
# not in the context hash, which other callers consume.
sub _shown {
    my ($v) = @_;
    return defined $v ? CWF::TaskLayout::clamp_name($v) // '(withheld)' : $v;
}

sub format_output {
    my ($context, $verbose) = @_;

    # Common fields for all scenarios
    my $output = sprintf("current: %s\nconfidence: %s\n",
        $context->{current},
        $context->{confidence}
    );

    if ($context->{current} eq 'conclusive') {
        # Singular fields for conclusive case
        $output .= sprintf(
            "task_num: %s\ntask_slug: %s\nphase: %s\nworkflow_step: %s\n",
            $context->{task_num},
            _shown($context->{task_slug}),
            _shown($context->{phase}),
            _shown($context->{phase})   # old field name, removed next minor
        );
    } else {
        # Plural fields for inconclusive case
        my $task_nums = join(',', @{$context->{task_nums} || ['unknown']});
        my $task_slugs = join(',', map { _shown($_) } @{$context->{task_slugs} || ['unknown']});
        my $phases = join(',', map { _shown($_) } @{$context->{phases} || ['unknown']});
        my $reasons = join(',', @{$context->{reasons} || ['none']});

        $output .= sprintf(
            "task_nums: %s\ntask_slugs: %s\nphases: %s\nworkflow_steps: %s\ncandidates: %d\nreasons: %s\n",
            $task_nums,
            $task_slugs,
            $phases,
            $phases,   # old field name, removed next minor
            $context->{candidates} || 0,
            $reasons
        );
    }

    if ($verbose) {
        $output .= "\n" . _format_verbose_breakdown($context);
    }

    return $output;
}

#==============================================================================
# SIGNAL COLLECTION - TASK SIGNALS
#==============================================================================

sub _get_branch_signal {
    my ($branch) = capture_git({ stderr => 'discard' }, 'rev-parse', '--abbrev-ref', 'HEAD');
    chomp $branch if defined $branch;

    return { name => 'branch', weight => WEIGHT_BRANCH, null => 1 }
        unless $branch;

    # Parse task number from branch name via canonical TaskPath helper.
    # Accepts decimal numbers (e.g. "feature/3.1-slug"); subtask branches
    # are not a convention today, but parsing via the canonical helper is
    # harmless for top-level branches and removes the last in-module regex.
    my $resolved = resolve_branch($branch);
    if ($resolved) {
        my $task = $resolved->{num};
        return {
            name => 'branch',
            weight => WEIGHT_BRANCH,
            candidates => [{ task => $task, score => WEIGHT_BRANCH }],
            top => $task,
            null => 0,
        };
    }

    return { name => 'branch', weight => WEIGHT_BRANCH, null => 1 };
}

sub _get_worktree_signal {
    my $cwd = Cwd::getcwd();
    # Porcelain and -z: a worktree path is bytes and may hold a space or a
    # newline, which the human-readable listing cannot carry.
    my ($worktree_list) = capture_git({ stderr => 'discard' },
                                      'worktree', 'list', '--porcelain', '-z');

    return { name => 'worktree', weight => WEIGHT_WORKTREE, null => 1 }
        unless $worktree_list;

    # Check if CWD is in a worktree and extract task number from path
    for my $field (split /\0/, $worktree_list) {
        if ($field =~ /\Aworktree (.+)\z/s) {
            my $wt_path = $1;
            if ($cwd =~ /^\Q$wt_path\E/ && $wt_path =~ /task[_-]?(\d+)/i) {
                my $task = $1;
                return {
                    name => 'worktree',
                    weight => WEIGHT_WORKTREE,
                    candidates => [{ task => $task, score => WEIGHT_WORKTREE }],
                    top => $task,
                    null => 0,
                };
            }
        }
    }

    return { name => 'worktree', weight => WEIGHT_WORKTREE, null => 1 };
}

# The task stack's top, by CWF::TaskStack's verdict (D12 of Task 283): valid or
# out of step -> the frame's top task alone; clean return -> the frame beneath
# DETACHED; empty, or DETACHED on top with HEAD detached -> null. A corrupt or
# unreadable stack is an error, which infer_task_context reports as
# `confidence: error`: no task is inferred from a stack that breaks the rule.
sub _get_state_file_signal {
    my %null = (name => 'state', weight => WEIGHT_STATE, null => 1);
    my $v = eval { CWF::TaskStack::check() };
    unless ($v) {
        my $err = $@;
        CWF::TaskPath::rethrow_if_broken($err);   # resolving the top can meet one
        (my $why = "$err") =~ s/\s+\z//;
        return { %null, error => $why };
    }
    return { %null, error => "task stack: $v->{message}" } if $v->{verdict} eq 'corrupt';
    return \%null unless $v->{top};
    return \%null if $v->{lines}[-1] eq CWF::TaskStack::DETACHED
                  && ($v->{head}{head} // '') eq 'detached';
    my $task = $v->{top}{num};
    return {
        name       => 'state',
        weight     => WEIGHT_STATE,
        candidates => [ { task => $task, score => WEIGHT_STATE } ],
        top        => $task,
        null       => 0,
    };
}

sub _get_recency_signal {
    my @tasks = enumerate_tasks();
    return { name => 'recency', weight => WEIGHT_RECENCY_MAX, null => 1 }
        unless @tasks;

    my %task_mtimes;
    for my $task (@tasks) {
        # Completed tasks have no live work, but their dirs keep getting touched
        # by merges, commits and hash refreshes — which would let a finished task
        # win recency and disagree with branch/progress (false uncorrelated).
        # Gate via the same CWF::TaskState framework progress relies on. (Task 171)
        #
        # `defined` first (Task 265): state_done answers undef when there is
        # nothing to measure against, and `undef >= 100` is a warning and a
        # false — so an unassessable task would silently stay in the recency
        # race rather than being excluded from it. Keeping it IN is the right
        # disposition; doing so by accident, with a warning, is not.
        my $done = CWF::TaskState::state_done($task->{full_path});
        next if defined $done && $done >= 100;
        next if _is_cancelled($task->{full_path});
        my $max_mtime = _get_dir_max_mtime($task->{full_path});
        $task_mtimes{$task->{num}} = $max_mtime if $max_mtime;
    }

    return { name => 'recency', weight => WEIGHT_RECENCY_MAX, null => 1 }
        unless %task_mtimes;

    # Score tasks by recency (exponential decay)
    my $now = time();
    my @candidates;

    for my $task (keys %task_mtimes) {
        my $seconds_ago = $now - $task_mtimes{$task};
        my $score = _score_recency($seconds_ago);
        push @candidates, { task => $task, score => $score, mtime => $task_mtimes{$task} };
    }

    # Score, then raw mtime (scores are rounded, so many tasks share one), then
    # task number: without the last two, a tie went to hash order (Task 288).
    # A zero score is no recency at all, and must not become a top.
    @candidates = sort { $b->{score} <=> $a->{score}
                      || $b->{mtime} <=> $a->{mtime}
                      || version_compare($a->{task}, $b->{task}) } @candidates;
    @candidates = grep { $_->{score} > 0 } @candidates;
    @candidates = splice(@candidates, 0, 5);

    return { name => 'recency', weight => WEIGHT_RECENCY_MAX, null => 1 }
        unless @candidates;

    return {
        name => 'recency',
        weight => WEIGHT_RECENCY_MAX,
        candidates => \@candidates,
        top => $candidates[0]->{task},
        null => 0,
    };
}

sub _get_progress_signal {
    my @tasks = enumerate_tasks();
    return { name => 'progress', weight => WEIGHT_PROGRESS_MAX, null => 1 }
        unless @tasks;

    my %task_progress;
    for my $task (@tasks) {
        my $progress_pct = _calculate_task_progress($task->{full_path});
        $task_progress{$task->{num}} = $progress_pct
            if $progress_pct && !_is_cancelled($task->{full_path});
    }

    return { name => 'progress', weight => WEIGHT_PROGRESS_MAX, null => 1 }
        unless %task_progress;

    # Score tasks by progress (bell curve, peak at 50%)
    my @candidates;
    for my $task (keys %task_progress) {
        my $score = _score_progress($task_progress{$task});
        push @candidates, { task => $task, score => $score };
    }

    @candidates = sort { $b->{score} <=> $a->{score}
                      || version_compare($a->{task}, $b->{task}) } @candidates;
    @candidates = grep { $_->{score} > 0 } @candidates;
    @candidates = splice(@candidates, 0, 5);

    return { name => 'progress', weight => WEIGHT_PROGRESS_MAX, null => 1 }
        unless @candidates;

    return {
        name => 'progress',
        weight => WEIGHT_PROGRESS_MAX,
        candidates => \@candidates,
        top => $candidates[0]->{task},
        null => 0,
    };
}

#==============================================================================
# SCORING ALGORITHMS
#==============================================================================

sub _score_recency {
    my ($seconds_ago) = @_;
    return 0 unless defined $seconds_ago && $seconds_ago >= 0;

    # Exponential decay: score = max_weight * exp(-seconds / decay_constant)
    my $score = WEIGHT_RECENCY_MAX * exp(-$seconds_ago / RECENCY_DECAY_CONSTANT);
    return int($score + 0.5);  # Round to nearest integer
}

sub _score_progress {
    my ($percentage) = @_;
    return 0 unless defined $percentage && $percentage >= 0 && $percentage <= 100;

    # Linear scoring: higher work potential = higher score
    # Cliff function from state_achievable creates linear ramp where
    # tasks closer to completion score higher (momentum to finish)
    my $score = int(($percentage / 100) * WEIGHT_PROGRESS_MAX);
    return $score;
}

#==============================================================================
# HELPER FUNCTIONS
#==============================================================================

# Task directories already warned about this run (Task 289.4): the recency and
# step lookups can both meet one, and one unreadable directory warning twice per
# run is how a real signal gets learned as noise. A warned-set, not a cache.
my %_warned_unreadable;

# A directory listing through $lister (list_files or list_md_files), with an
# unreadable directory warned about once and read as nothing. Anything else —
# a broken tree, a bug — propagates.
sub _list_or_warn {
    my ($lister, $dir) = @_;
    my @f = eval { $lister->($dir) };
    if (my $err = $@) {
        my $detail = CWF::TaskPath::trap_unreadable($err);
        warn "[CWF] TaskContextInference: $detail; it is left out of inference\n"
            unless $_warned_unreadable{$dir}++;
        return (undef);
    }
    return (\@f);
}

# The newest mtime among the regular files directly in $dir: every regular file
# dates a task, not only the .md ones. A symlink never dates a task (Task 289.4).
sub _get_dir_max_mtime {
    my ($dir) = @_;
    my ($files) = _list_or_warn(\&CWF::TaskPath::list_files, $dir);
    return unless $files;

    my $max_mtime = 0;
    for my $path (@$files) {
        my @st = lstat $path or next;             # vanished since the listing
        $max_mtime = $st[9] if -f _ && $st[9] > $max_mtime;
    }

    return $max_mtime > 0 ? $max_mtime : undef;
}

sub _calculate_task_progress {
    my ($task_dir) = @_;

    # Use TaskState library for work potential calculation (cliff function).
    # It answers undef for a directory it cannot read, and compare, below it,
    # says why; so there is no -d gate here (Task 289.4).
    #
    # `scalar` is load-bearing, not decoration: a bare `return f()` propagates
    # THIS function's caller's context into state_achievable, so a caller in
    # list context would put that function in list context — the one thing its
    # contract prohibits, and the shape in which its undef becomes a true
    # one-element list.
    return scalar CWF::TaskState::state_achievable($task_dir);
}

# The statuses that record no work done.
my %NO_WORK = map { $_ => 1 } ('Cancelled', 'Skipped', 'Backlog', 'To-Do');

# True for a task whose plan reads Cancelled and whose other phase files record
# no work (Task 330). Recency and progress leave it out before they rank:
# dropping its vote afterwards would also hide the task ranked second.
# status_get answers Unknown for a file it cannot read or parse, which is not in
# %NO_WORK, so a task that cannot be judged still counts.
sub _is_cancelled {
    my ($task_dir) = @_;
    my $plan = CWF::TaskLayout::plan_file_of($task_dir);
    return 0 unless defined $plan
                 && CWF::TaskState::status_get("$task_dir/$plan") eq 'Cancelled';
    my $cmp = CWF::TaskLayout::compare($task_dir);
    return 0 unless $cmp->{determined};
    my @on_disk = (@{ $cmp->{present} }, @{ $cmp->{off_set} },
                   map { $_->{name} } grep { $_->{reason} ne 'absent' } @{ $cmp->{missing} });
    return (List::Util::all { $NO_WORK{ CWF::TaskState::status_get("$task_dir/$_") } } @on_disk) ? 1 : 0;
}

sub _infer_phase {
    my ($task_dir) = @_;
    return 'unknown' unless defined $task_dir;

    # Look for "In Progress" status in workflow files. list_md_files owns
    # absent (empty) versus unreadable (a prefixed croak) and lists regular
    # files only (Task 289.4).
    my ($md) = _list_or_warn(\&list_md_files, $task_dir);
    return 'unknown' unless $md;

    my @workflow_files = grep { /^[a-j]-.*\.md$/ } map { basename($_) } @$md;

    # Each phase file is read through read_bytes (O_NOFOLLOW, O_NONBLOCK, -f on
    # the handle), so a symlinked phase file is never read and a FIFO cannot
    # block the write guard; the mtime is the opened handle's (Task 289.2).
    my (%status_text, %mtime);
    for my $file (@workflow_files) {
        my ($octets, undef, $st) = CWF::IO::read_bytes("$task_dir/$file");
        next unless defined $octets;
        ($status_text{$file}, $mtime{$file}) = ($octets, $st->[9]);
    }

    # First pass: find "In Progress" file
    for my $file (sort keys %status_text) {
        # [ \t]*, not \s*: the whole file is matched, and \s would cross a line end.
        if ($status_text{$file} =~ /^\*\*Status\*\*:[ \t]*In Progress/im) {
            (my $phase = $file) =~ s/\.md$//;
            return $phase;
        }
    }

    # Second pass: find most recently modified file
    my $newest_file;
    my $newest_mtime = 0;

    for my $file (@workflow_files) {
        my $mtime = $mtime{$file} // next;
        if ($mtime > $newest_mtime) {
            $newest_mtime = $mtime;
            $newest_file = $file;
        }
    }

    if ($newest_file) {
        $newest_file =~ s/\.md$//;
        return $newest_file;
    }

    return 'unknown';
}

sub _format_verbose_breakdown {
    my ($context) = @_;

    my $output = "Signal Breakdown:\n";
    $output .= "=" x 60 . "\n";

    $output .= sprintf("Task: %s (%s)\n", $context->{task_num}, _shown($context->{task_slug}));
    $output .= sprintf("Phase: %s\n", _shown($context->{phase}));
    $output .= sprintf("Confidence: %s\n\n", $context->{confidence});

    $output .= "Task Signals:\n";
    $output .= _format_signal_details($context->{signals});

    $output .= "\nCorrelation: ALL SIGNALS AGREE\n";

    return $output;
}

sub _format_signal_details {
    my ($signals) = @_;
    my $output = "";

    for my $signal (@$signals) {
        my $name = $signal->{name};
        my $weight = $signal->{weight};

        if ($signal->{null}) {
            $output .= sprintf("  %-15s null\n", "$name:");
            next;
        }

        my $top = $signal->{top};
        my $candidates = $signal->{candidates};
        my $top_score = $candidates->[0]->{score};

        $output .= sprintf("  %-15s task %s (score: %d, top of %d)\n",
            "$name:", $top, $top_score, scalar(@$candidates));
    }

    return $output;
}

1;

__END__

=head1 NAME

TaskContextInference - Signal-based inference for task and phase detection

=head1 SYNOPSIS

    use CWF::TaskContextInference qw(infer_task_context);

    my $context = infer_task_context(verbose => 0);
    print $context->{output};

=head1 DESCRIPTION

This module implements signal-based inference to automatically determine the
current task and phase by correlating multiple environmental signals
(git branch, worktree, file timestamps, status markers, etc.).

=head1 FUNCTIONS

=head2 infer_task_context(%opts)

Main entry point for task and phase inference.

B<Parameters:>

=over 4

=item * verbose => 0|1 - Enable verbose signal breakdown (default: 0)

=back

B<Returns:> Hashref with keys:

=over 4

=item * task_num - Inferred task number (e.g., "32")

=item * task_slug - Task slug from directory name

=item * phase - Inferred phase file name without .md (e.g., "f-implementation-exec")

=item * confidence - 'correlated', 'uncorrelated', or 'no_signals'

=item * output - Formatted output string ready to print

=back

B<Example:>

    my $ctx = infer_task_context(verbose => 1);
    print $ctx->{output};
    exit($ctx->{confidence} eq 'correlated' ? 0 : 1);

=head2 get_all_signals()

Collects all task and phase signals from environment.

B<Task Signals:> Branch, Worktree, State File, Recency (top 5), Progress (top 5)

B<Phase Signals:> Status, Recency, Sequence

B<Returns:> Array of signal hashrefs, each containing:

=over 4

=item * name - Signal name

=item * weight - Signal weight (importance)

=item * candidates - Arrayref of candidate tasks/phases with scores

=item * top - Top candidate (highest score)

=item * null - 1 if signal provided no information, 0 otherwise

=back

B<Example:>

    my @signals = get_all_signals();
    for my $sig (@signals) {
        next if $sig->{null};
        print "$sig->{name}: task $sig->{top} (score: ...)\n";
    }

=head2 correlate_signals(\@signals)

Checks if all non-null signals agree on the top task.

B<Parameters:>

=over 4

=item * \@signals - Arrayref of signal hashes from get_all_signals()

=back

B<Returns:> Hashref with keys:

=over 4

=item * confidence - 'correlated' (all agree), 'uncorrelated' (disagree), or 'no_signals'

=item * chosen_task - Task number if correlated

=item * candidates - Arrayref of candidate tasks if uncorrelated, sorted

=item * reasons - Arrayref of the names of the signals that counted, if
uncorrelated; a branch, worktree or state vote for a v2.0 task is named
C<< <signal>(v2.0) >> and names no candidate

=back

B<Correlation Logic:> Filters out null signals, extracts top task from each,
returns 'correlated' if all non-null signals agree on same task.

B<Example:>

    my $corr = correlate_signals(\@signals);
    if ($corr->{confidence} eq 'correlated') {
        print "All signals agree on task $corr->{chosen_task}\n";
    }

=head2 format_output($context, $verbose)

Formats inference results as string for output.

B<Parameters:>

=over 4

=item * $context - Hashref with task_num, task_slug, phase, confidence

=item * $verbose - 0 for simple output, 1 for verbose signal breakdown

=back

B<Returns:> String ready to print to STDOUT

B<Output Formats:>

=over 4

=item * Conclusive: 6 lines (current, confidence, task_num, task_slug, phase, and
workflow_step, the old name of phase with the same value, removed next minor)

=item * Inconclusive: 8 lines (current, confidence, task_nums, task_slugs, phases,
workflow_steps (the old name of phases), candidates, reasons)

=item * Verbose: Conclusive + signal breakdown with scores and correlation status

=item * Uncorrelated: Shows top candidates and prompts user

=back

B<Example:>

    my $output = format_output($context, 0);
    print $output;  # Prints 6 lines when conclusive

=head1 SIGNAL WEIGHTS

Task inference uses weighted signal aggregation:

=over 4

=item * Branch: 100 (strongest when present)

=item * Worktree: 95 (strong indication of isolated work)

=item * State File: 85 (explicit but can be stale)

=item * Recency: 0-90 (exponential decay over time)

=item * Progress: 0-60 (linear scoring based on work potential)

=back

Phase inference:

=over 4

=item * Status: 100 (current phase status marker)

=item * Recency: 0-90 (most recently modified phase file)

=item * Sequence: 70 (alphabetical progression)

=back

=head1 AUTHOR

Claude Sonnet 4.5 with Matt Keenan

=cut
