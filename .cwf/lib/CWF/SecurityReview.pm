package CWF::SecurityReview;
#
# CWF::SecurityReview - Shared verdict-classification for the exec-phase review
# subagents (CWF Task 234).
#
# Wraps the deterministic classifier `security-review-classify` behind a single
# in-process entry point, `classify_message($text) -> $token`, so both hook
# consumers — the SubagentStop security re-emit guard and the PostToolUse
# changeset-review interceptor — invoke one copy of the security-critical
# fork/pipe/exec plumbing instead of two hand-maintained duplicates. The message
# is fed on the classifier's stdin via a self-managed pipe (no shell, no
# message-derived path), exactly as the guard hook did inline before extraction.
#
# The classifier is resolved relative to THIS module's own location
# (`__FILE__`), NOT the caller's `$FindBin::Bin`, so the entry point returns the
# same verdict wherever it is called from.
#
# Return contract:
#   - a canonical token ('no findings' | 'findings' | 'error') on a clean run;
#   - `undef` as the FAIL-OPEN SENTINEL when the classifier is unreachable or the
#     pipe/fork machinery fails. `undef` is distinct from the 'error' token: a
#     caller decides whether an unreachable classifier means "allow the stop"
#     (the guard) or "record error" (the interceptor, which is itself the
#     classification authority on its happy path).
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Fcntl ();
use File::Basename ();
use POSIX ();
use CWF::Common qw(run_marker_family_for_phase read_run_marker run_ledger_path
                   read_ledger);

our @EXPORT_OK = qw(classify_message classify_text classify_dir
                    run_attribution ledger_state overwrite_licensed);

# The classifier, resolved from this module's directory: .cwf/lib/CWF/ -> ../../
# is .cwf/, then scripts/command-helpers/security-review-classify. Caller-
# location independent (does not read $FindBin::Bin). Package-scoped and
# overridable so a test can `local`-point it at a missing path to exercise the
# fail-open sentinel (mirrors CWF::Common::$SCRATCH_BASE).
our $CLASSIFIER = File::Basename::dirname(__FILE__)
    . '/../../scripts/command-helpers/security-review-classify';

# Run the deterministic classifier as a subprocess, feeding $msg on its stdin
# via a self-managed pipe (no shell, no message-derived path). Returns the
# canonical token, or undef if the classifier is unreachable or the machinery
# fails (the fail-open sentinel).
sub classify_message {
    my ($msg) = @_;
    $msg = '' unless defined $msg;
    return undef unless -f $CLASSIFIER && -x $CLASSIFIER;

    pipe(my $child_in,  my $parent_out) or return undef;
    pipe(my $parent_in, my $child_out)  or return undef;

    my $pid = fork();
    return undef unless defined $pid;
    if ($pid == 0) {
        # Child: wire the pipes to std handles and exec the classifier with the
        # list/block form (no shell). POSIX::_exit on any failure so inherited
        # END blocks never run in the child (Task 159).
        open(STDIN,  '<&', $child_in)  or POSIX::_exit(127);
        open(STDOUT, '>&', $child_out) or POSIX::_exit(127);
        close $parent_out;
        close $parent_in;
        exec { $CLASSIFIER } $CLASSIFIER or POSIX::_exit(127);
        POSIX::_exit(127);
    }

    # Parent: write the message, signal EOF, then read the one-token verdict.
    # The write layer is validating :encoding(UTF-8) (not lax :utf8) so a
    # multi-byte report is encoded correctly onto the classifier's UTF-8 stdin.
    close $child_in;
    close $child_out;
    binmode $parent_out, ':encoding(UTF-8)';
    print { $parent_out } $msg;
    close $parent_out;
    binmode $parent_in, ':encoding(UTF-8)';
    my $token = do { local $/; <$parent_in> };
    close $parent_in;
    waitpid($pid, 0);

    return undef unless defined $token;
    $token =~ s/\s+\z//;
    return $token;
}

# =============================================================================
# Discovery-mode classification (CWF Task 274)
#
# Everything below moved here VERBATIM from the `security-review-classify`
# script body. It moved because a second consumer arrived:
# `review-report-preserve` must know each lens's state to decide what to
# preserve, and it must reach that decision the same way the reconcile does.
#
# WHAT MOVED IS THE LOOP, NOT JUST ITS CALLEES. The design named the three leaf
# subs; the per-lens states a caller actually consumes are produced by the
# enumeration around them — the name match, the age demotion, the O_NOFOLLOW
# read, the --expect reconciliation. Moving only the leaves would have left the
# preserve helper to re-implement the enumeration, which is the second
# enumerator this extraction exists to prevent.
#
# `context_state` deliberately did NOT move: it answers a question only the
# reconcile asks (did the changeset carry its disclosure block), and the
# preserve helper takes the over-cap fact from the docs artefact directly.
# =============================================================================

my %VALID = ('no findings' => 1, 'findings' => 1, 'error' => 1);

# classify_text($input, $last_wins) -> one canonical token. The single parse
# authority (Task 162): both modes call it, so there is one parser and no drift.
# $last_wins is set by file mode only (Task 243) and changes nothing about which
# blocks are VALID — only which of several valid ones is returned.
sub classify_text {
    my ($input, $last_wins) = @_;
    $input = '' unless defined $input;

    # Walk lines, extracting closed cwf-review fenced blocks. A block opens with
    # a line of >=3 backticks followed by the `cwf-review` info string, and
    # closes with a line of at least as many backticks (and nothing else). This
    # length rule means a shorter nested fence inside the block does not close it
    # early.
    #
    # DELIBERATELY INDEPENDENT of CWF::MarkdownParser::fence_map, and of the
    # `split /^/` line model with it. This is a verifier at a trust boundary, and
    # a verifier that shares an implementation with the thing it verifies stops
    # being independent evidence. See
    # `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster`.
    my @valid_states;
    my @lines = split /\n/, $input, -1;
    my $in_block   = 0;
    my $fence_len  = 0;
    my @block_body;

    for my $line (@lines) {
        if (!$in_block) {
            if ($line =~ /^\s*(`{3,})\s*cwf-review\s*$/i) {
                $in_block  = 1;
                $fence_len = length $1;
                @block_body = ();
            }
            next;
        }

        # In a block: a run of >= $fence_len backticks (only) closes it.
        if ($line =~ /^\s*(`{3,})\s*$/ && length($1) >= $fence_len) {
            # Block closed: extract its single valid state, if any.
            my @states;
            for my $bl (@block_body) {
                if ($bl =~ /^\s*state\s*:\s*(.*?)\s*$/i) {
                    my $val = $1;
                    $val =~ s/\s+/ /g;
                    $val =~ s/^\s+|\s+$//g;
                    push @states, lc $val;
                }
            }
            if (@states == 1 && $VALID{ $states[0] }) {
                push @valid_states, $states[0];
            }
            $in_block = 0;
            next;
        }

        push @block_body, $line;
    }
    # An unterminated block (opened, never closed) contributes nothing.

    return 'error' unless @valid_states;
    return $valid_states[-1] if $last_wins;
    return (@valid_states == 1) ? $valid_states[0] : 'error';
}

# ---- Run attribution (Task 273) ---------------------------------------------
#
# Answers one question: are the reports in this directory the ones THIS review
# run produced? Before this, the answer was assumed — a report left by the
# previous round, or written under a marker naming a different task, classified
# exactly like a fresh one. Since Task 277 removed the run-boundary sweep, this
# is the ONLY thing that answers it.
#
# Returns ($epoch, $reason) — VALUE FIRST, reason second, the same shape as
# every sub CWF::Common added for this feature:
#   ($epoch, undef)  attribution is available; $epoch is the run's start time and
#                    a report older than it did not come from this run.
#   (undef, $reason) attribution is NOT available, for a NAMED reason.
#
# The order is not cosmetic. The two orders have opposite scalar-context
# behaviour under the comma operator, which is exactly why run_marker_text needed
# a `wantarray` guard; a reader who has learned the library's convention would
# otherwise read this one backwards.
#
# EVERY unavailable condition keeps its own reason string, because they mean
# different things to whoever reads the log: `unmapped-phase` is a caller using
# a phase no reviewer MAP runs under, `task-mismatch` is a marker from another
# task's round still in the parent, `marker-expired` is an abandoned run,
# `marker-malformed` is corruption or tampering. Collapsing them would leave the
# reader with "something was wrong" and no way to tell a migration from an
# attack.
#
# Attribution being unavailable is NOT a reason to discard the round. Every
# verdict still prints exactly as it would have; the caller simply learns that
# the dating could not be done.
# May an existing report be DESTROYED because it belongs to a previous run?
#
# One caller (the SubagentStop capture hook) and it stays here anyway, for two
# reasons that are about this predicate specifically rather than about reuse:
#
#   1. IT IS REACHABLE. Inside the hook the arm is only exercisable by running a
#      subprocess and making its fstat fail, which nothing portable can do — so
#      the branch that licenses destroying a real reviewer's report had no test
#      that fails when it is inverted. Here it has one.
#   2. IT IS NAMED FOR ITS DIRECTION. `classify_dir` above answers the same
#      question with the OPPOSITE fail-safe (`!@st || $st[9] <= $run_epoch`),
#      because a wrong "stale" there costs a loud `missing:` line while a wrong
#      "stale" here destroys a real report. The two sitting in one file under
#      names that state their directions is what makes a later "tidy-up" that
#      unifies them visibly wrong. Task 277 removed the run-boundary sweep,
#      which promoted both from one guard among several to the only guard.
#
# So: an undeterminable mtime is NOT a licence. Absence of evidence never
# licenses a destructive write.
sub overwrite_licensed {
    my ($mtime, $run_epoch) = @_;
    return 0 unless defined $mtime && defined $run_epoch;
    return $mtime < $run_epoch ? 1 : 0;      # strictly older, never `<=`
}

sub run_attribution {
    my ($dir, $phase) = @_;

    my ($family) = run_marker_family_for_phase($phase);
    return (undef, 'unmapped-phase') unless defined $family;

    # The task this directory belongs to. The marker names a task too, and the
    # two must agree: a marker left by ANOTHER task's round in the shared
    # scratch parent would otherwise date this task's reports against a run that
    # never produced them.
    my $leaf = File::Basename::basename($dir);
    return (undef, 'dir-not-task-scoped')
        unless $leaf =~ /\Atask-([0-9]+(?:\.[0-9]+)*)\z/aa;
    my $task = $1;

    my ($info, $merr) = read_run_marker($family);
    return (undef, "marker-$merr") unless $info;
    return (undef, 'task-mismatch')  unless $info->{task}  eq $task;
    return (undef, 'phase-mismatch') unless $info->{phase} eq $phase;

    return ($info->{epoch}, undef);
}

# What state is the launch ledger in for this run?
#
# WHY A WHOLE-ROUND CHECK RATHER THAN N PER-REVIEWER ONES. This helper never
# sees an `agent_id` — it reads files, not payloads — so it cannot ask whether a
# particular reviewer was ledgered. What it CAN see is the state that matters
# most: no entry for the current run means the SubagentStart hook did not
# record anything, and without a line saying so that regression is
# indistinguishable from an ordinary quiet round.
#
# TWO REFUSAL TOKENS, NOT ONE, and the distinction is the point. Three different
# causes would otherwise arrive as the same word:
#
#   `ledger-absent`      no ledger file exists. The hook never ran — almost
#                        always because it is not registered in
#                        .claude/settings.json. A DEPLOYMENT state.
#   `ledger-unavailable` the file exists but holds nothing for this run. The
#                        hook ran and produced nothing usable — `agent_id`
#                        correlation lapsing in a newer build, or a drifted
#                        matcher. A CORRELATION state.
#
# Collapsing them is the "a clean start looks identical to success"
# anti-pattern: a reader of a green run could not tell "the control ran and
# found nothing" from "the control was never installed", and those call for
# completely different responses.
#
# Returns 'ok', 'ledger-absent' or 'ledger-unavailable'.
sub ledger_state {
    my ($run_epoch) = @_;
    my ($path, $perr) = run_ledger_path();
    return 'ledger-absent' unless defined $path;
    my ($entries, $rerr) = read_ledger($path);
    return 'ledger-absent' unless $entries;
    for my $id (keys %$entries) {
        return 'ok' if $entries->{$id}{epoch} == $run_epoch;
    }
    return 'ledger-unavailable';
}

# classify_dir($dir, $phase, \@expect, %opt) -> \%result
#
# The discovery enumeration: which reports are in $dir, what each says, and
# which expected reviewer produced nothing this round.
#
# %opt:
#   run_epoch => the epoch to date reports against. A caller that already holds
#                the run's epoch passes it. ABSENT means "resolve it here", and
#                the difference matters:
#
#                run_attribution re-reads the marker at the DEFAULT TTL. The
#                preserve helper reads its marker `ttl => 'exempt'`, because it
#                runs after the reviewers it is preserving and a slow round can
#                legitimately put it past the lifetime. Left to re-derive, the
#                two reads would disagree in exactly that case: the helper would
#                proceed while attribution failed `marker-expired`, no report
#                would be dated, and a surviving PREVIOUS round's report would be
#                preserved as this round's committed evidence — the failure the
#                dating exists to stop, arriving silently through the one door
#                the exemption opens.
#   prog      => program name for the warning prefix, so the moved warnings read
#                identically from either caller.
#
# Returns:
#   { states  => [ [ $who, $state ], ... ],  # sorted by FILENAME, print order
#     missing => [ $who, ... ],              # in @expect order
#     run_epoch => $epoch | undef,
#     attribution => 'ok' | 'ledger-absent' | 'ledger-unavailable'
#                    | 'unavailable (<reason>)' | undef,
#     unreadable_dir => 1 | 0 }
#
# `unreadable_dir` is a state, not an exception: it is the one input where
# nothing at all could be read, so it is the input where silence is most
# dangerous. Every expected reviewer is missing, and attribution is undef
# because none was attempted.
sub classify_dir {
    my ($dir, $phase, $expect, %opt) = @_;
    my @expected = @{ $expect || [] };
    my $prog = defined $opt{prog} ? $opt{prog} : 'security-review-classify';
    my %out = (states => [], missing => [], run_epoch => undef,
               attribution => undef, unreadable_dir => 0);

    opendir(my $dh, $dir) or do {
        warn "[CWF] WARNING: $prog: cannot open dir $dir: $!\n";
        # RECONCILE BEFORE EXITING (Task 239). An unreadable dir is the one input
        # where nothing at all could be read, so it is the input where silence is
        # most dangerous — reporting nothing satisfies neither of the caller's two
        # signals and reproduces exactly the silence --expect exists to remove.
        # Every expected reviewer is unreadable here, so every one of them is
        # missing.
        $out{unreadable_dir} = 1;
        $out{missing} = [@expected];
        return \%out;
    };
    # One pass: capture reviewer + canonical filename from a single match. NO
    # lstat filter (Task 243, D9): a matching symlink or subdir used to be
    # silently skipped, which then produced a `missing:` line — reporting a
    # planted symlink as "this reviewer never wrote a report". It is the
    # opposite: something IS sitting at the report path, and swapping a report
    # for a symlink is the attack this helper is the last reader before. Every
    # matching name is now classified, and an unreadable one classifies `error`.
    # The `-review-output-` infix excludes the larger `-review-changeset-`
    # diffs; the `\Q$phase\E` suffix scopes to this phase.
    my @pairs =
        sort { $a->[1] cmp $b->[1] }
        # \A...\z, not ^...$: `$` also matches before a trailing newline, so a
        # file literally named "...-<phase>.out\n" would classify here while the
        # dating below would never reach it — a report invisible to the
        # classifier AND suppressing this reviewer's `missing:` line. Every
        # reader of these names must agree on exactly which names are reports.
        map  { /\A(.+)-review-output-\Q$phase\E\.out\z/ ? [$1, $_] : () }
        readdir $dh;
    closedir $dh;

    warn "[CWF] WARNING: $prog: no *-review-output-$phase.out files in $dir\n"
        unless @pairs;

    # Attribution is resolved ONCE for the round, before any report is read, so
    # every report is dated against the same run.
    my ($run_epoch, $attr_reason);
    if (exists $opt{run_epoch}) {
        $run_epoch = $opt{run_epoch};
    }
    else {
        ($run_epoch, $attr_reason) = run_attribution($dir, $phase);
    }
    $out{run_epoch} = $run_epoch;

    my %found;
    for my $p (@pairs) {
        my ($who, $file) = @$p;
        # O_NOFOLLOW, not `-l` then open: an lstat followed by an open is
        # check-then-use, and a same-uid process can swap the file for a symlink
        # in the gap. The kernel refuses the symlink atomically instead (ELOOP),
        # and the refusal lands in the same branch as any other read failure —
        # `error`. A symlinked report is NEVER followed, never read, and never
        # reported as `no findings`.
        #
        # The open comes FIRST so the dating below can fstat this descriptor
        # rather than the path: a second path lookup is a check-then-use pair of
        # exactly the kind the O_NOFOLLOW open exists to avoid.
        if (sysopen(my $rfh, "$dir/$file", Fcntl::O_RDONLY() | Fcntl::O_NOFOLLOW())) {
            # A report older than the run that is supposed to have produced it
            # did not come from this run — the marker rotated under it, or it is
            # a previous round's. Leaving it out of %found gives it a `missing:`
            # line, which the caller already records as `capture-absent`: this
            # reviewer produced nothing THIS round, which is the truth.
            # Classifying it instead would report a previous round's verdict as
            # though it were current, and that is the failure this dating exists
            # to stop.
            #
            # STALE unless strictly newer than the run, and an undeterminable
            # mtime is stale too. Task 277 removed the run-boundary sweep, so
            # this comparison is now the ONLY thing keeping a previous round's
            # verdict out of the current round's record — it must fail closed.
            # The two directions are not symmetric HERE: a wrongly-skipped report
            # is a loud `missing:` line, a wrongly-accepted one is a silent false
            # verdict. `<=`, not `<`, and deliberately NOT the strict `<` the
            # capture hook's monotonic gate uses, where a wrong "stale" licenses
            # a destructive overwrite instead. Same asymmetry, opposite sides.
            #
            # Only when attribution is available. With no run epoch there is
            # nothing to compare against, and every report is classified exactly
            # as before.
            if (defined $run_epoch) {
                my @st = stat $rfh;              # fstat: no second path lookup
                if (!@st || $st[9] <= $run_epoch) {
                    close $rfh;
                    # Two causes, two messages. This is what a maintainer reads
                    # while working out why a report vanished from a round, and
                    # "predates the run" would be a false statement about the
                    # arm where the age is simply unknown.
                    warn @st
                        ? "[CWF] WARNING: $prog: $file predates this review run — not counted\n"
                        : "[CWF] WARNING: $prog: $file has no determinable mtime — "
                        . "not counted, because it cannot be shown to be this run's\n";
                    next;                        # BEFORE %found: it must still be `missing:`
                }
            }
            $found{$who} = 1;                    # AFTER the stale next, never before
            binmode($rfh, ':encoding(UTF-8)');
            my $in = do { local $/; <$rfh> };
            close $rfh;
            push @{ $out{states} }, [$who, classify_text($in, 1)];  # file mode: last block wins
        } else {
            # Found, not missing (Task 243 D9): something IS sitting at the
            # report path. A planted symlink must never surface as "this
            # reviewer never wrote a report" — it is a read failure, which is a
            # different thing from an undeterminable mtime above.
            $found{$who} = 1;
            warn "[CWF] WARNING: $prog: cannot read $dir/$file: $!\n";
            push @{ $out{states} }, [$who, 'error'];
        }
    }

    # RECONCILIATION (Task 239). Every expected reviewer with no report gets an
    # explicit `missing:` entry. This is the whole point of --expect: an absent
    # report is a positive statement, not an absence the caller has to notice.
    # The caller records each as `capture-absent` — never as `no findings`,
    # which is what silence used to be read as.
    for my $who (@expected) {
        next if $found{$who};
        push @{ $out{missing} }, $who;
    }

    # A caller that supplied its own epoch did its own dating, so there is no
    # attribution to report and none is invented.
    unless (exists $opt{run_epoch}) {
        $out{attribution} = defined $attr_reason ? "unavailable ($attr_reason)"
                                                 : ledger_state($run_epoch);
    }
    return \%out;
}

1;

=encoding utf8

=head1 NAME

CWF::SecurityReview - Shared verdict classification for exec-phase review hooks

=head1 SYNOPSIS

    use CWF::SecurityReview qw(classify_message);

    my $token = classify_message($subagent_output);
    if (!defined $token) {
        # classifier unreachable — fail-open sentinel
    } elsif ($token eq 'error') {
        # no valid verdict block, or more than one
    } else {
        # 'no findings' or 'findings'
    }

=head1 DESCRIPTION

Single in-process wrapper over the C<security-review-classify> helper, shared by
the SubagentStop security re-emit guard and the PostToolUse changeset-review
interceptor so the security-critical fork/pipe/exec plumbing lives in one place.

=head2 classify_message($text)

Feeds C<$text> to the classifier on its stdin (self-managed pipe, no shell) and
returns the single canonical verdict token, or C<undef> when the classifier is
unreachable or the fork/pipe machinery fails.

The C<undef> return is the B<fail-open sentinel> and is deliberately distinct
from the C<'error'> token: C<'error'> is an affirmative "no valid verdict block"
result from a cleanly-run classifier, whereas C<undef> means the classifier
could not be run at all. Callers treat the two differently.

=head1 AUTHOR

Coding with Files (CWF) System

=head1 SEE ALSO

L<CWF::Common>, the C<security-review-classify> helper.

=cut
