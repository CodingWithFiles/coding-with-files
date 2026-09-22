package CWF::ReviewCapture;
#
# CWF::ReviewCapture — the monotonic write path for reviewer reports (Task 279).
#
# WHY THIS IS A MODULE AND NOT A SUB IN A HOOK. Two hooks now reach this gate on
# two different fronts:
#
#   - pretooluse-changeset-review-capture, on `SubagentHandback`, where
#     `tool_input.message` IS the report. This is the primary path.
#   - subagentstop-changeset-review-capture, on SubagentStop, retained as the
#     matcher-miss fallback (Task 279 d- Step 4, decision (a)).
#
# The alternative was to leave capture_report in one hook and have the other
# reach past it into read_existing and reimplement the comparison — which is
# exactly the bypass the interface below exists to prevent.
#
# CAPTURE IS MONOTONIC (Task 243). A write may only IMPROVE what is on disk:
#
#   - target absent                                  -> write
#   - target classifies `error` AND the new message
#     classifies non-`error`                         -> write (a real correction)
#   - anything else                                  -> refuse, and log why
#
# This replaced "last stop wins", which was destructive in exactly the case that
# matters: a short or malformed second message overwrote a complete report. The
# rule needs no message-shape predicate, no sentinel and no `stop_hook_active`
# — a refusal is decided by comparing two classifications, both from the one
# shared parser.
#
# THE MONOTONIC RULE IS ALSO THE TWO-HOOK BOUND, AND THIS MODULE OWNS THE
# DERIVATION. Every other statement of it points here; do not restate it.
#
#   - At most TWO writes per reviewer per round across BOTH hooks: the initial
#     write, and at most one `error` -> verdict upgrade. Nothing else is ever
#     written, whichever hook asks.
#   - The two hooks are exclusive with respect to the INITIAL write only —
#     whichever reaches the gate first takes the slot. They are not exclusive
#     with respect to the upgrade, which is the whole point of keeping it.
#   - The stop hook blocks only behind a write, so the block chain terminates in
#     <= 2 with `stop_hook_active` never set. Unchanged by adding a second hook.
#
# An earlier revision of this header said "at most ONE write across both hooks".
# That was wrong and t/pretooluse-changeset-review-capture.t TC-HB-12b already
# demonstrated two writes in a round through one hook. TC-2H-4 asserts the
# cross-hook count; TC-2H-6 asserts the upgrade is still reachable across hooks.
#
# INTERFACE. Only capture_report and warn_nonwrite are exported. diag,
# belongs_to_run and read_existing are internal: a caller that reaches
# read_existing directly can form its own opinion about what is an upgrade,
# which is the one thing this module exists to stop.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename qw(basename);
use Fcntl ();
use CWF::SecurityReview qw(classify_message overwrite_licensed);
use CWF::ArtefactHelpers qw(atomic_write_text);
use CWF::Common qw(scratch_dir reviewer_and_family_from_agent_type
                   review_report_path append_diagnostic
                   read_run_marker run_ledger_path read_ledger_entry);

our @EXPORT_OK = qw(capture_report warn_nonwrite);

# Diagnostics live OUTSIDE the task scratch leaf: they are a cross-run record,
# and the leaf is per-task. (They were put here when the run boundary still
# deleted reports from the leaf — Task 277 removed that, but a cross-run log
# still does not belong in a per-task directory.)
#
# Two destinations, walked at each append, first that takes the line wins:
#   1. <root>/.cwf/changeset-review-capture.log — the firing repo is a CwF project.
#   2. $SCRATCH_BASE/changeset-review-capture.log — everything else, including a
#      git repo without .cwf/ and no git root at all.
# Never a script-relative path: t/ runs the real hooks against throwaway repos,
# and that fallback logged their fixtures into this checkout.
#
# The walk advances when append_diagnostic returns false, not only on a
# pre-flight test: a symlinked log FILE, a full or read-only filesystem all pass
# any test of the parent and fail only at the write.
#
# Both exhausted: the line is lost, and that is accepted (275.2 c- D5). It needs
# $SCRATCH_BASE itself unusable, in which case scratch_dir has already failed and
# the parent reads capture-absent. There is no channel this module owns to say
# more.
sub diag {
    my ($msg) = @_;
    my $root = eval { CWF::Common::find_git_root() };
    $root = undef unless defined $root && length $root;

    if (defined $root && -d "$root/.cwf" && !-l "$root/.cwf") {
        return if append_diagnostic("$root/.cwf/changeset-review-capture.log", $msg);
    }

    # An inline guard, not _scratch_levels: that helper is repo-scoped (it calls
    # scratch_parent first and returns not_a_repo), so it cannot serve the
    # no-root case this destination exists for. Common.pm:149-151 warns against
    # a second copy of its ORDER; this checks one level, not two.
    my $base = $CWF::Common::SCRATCH_BASE;
    mkdir($base, 0700) unless -e $base || -l $base;
    return if -l $base || !-d $base;

    # A shared file across every repository, so each line names its repo. The
    # sink only chomps; an embedded newline in a path would forge a line.
    (my $where = defined $root ? $root : '(no git root)') =~ s/[\x00-\x1f\x7f]/ /g;
    append_diagnostic("$base/changeset-review-capture.log", "[$where] $msg");
}

# Something the session should SEE, not only the log (Task 277, FR6). The log is
# the record; STDERR is the only channel that reaches the session in the same
# turn, and a capture that silently did not happen is indistinguishable from a
# quiet one until someone thinks to read the log.
#
# STDERR, never STDOUT. For the stop hook stdout is the block-decision channel;
# for the PreToolUse hook it is the PERMISSION channel
# (hookSpecificOutput.permissionDecision), where anything JSON-shaped turns an
# observe-only recorder into a tool gate. Both callers need this to be stderr,
# for different reasons, and neither may relax it.
#
# TWO CLASSES, both loud, and deliberately not the ordinary refusals:
#   1. the hook wanted to write and could not;
#   2. the hook DESTROYED something — the cross-round overwrite below. That is
#      the only branch here that removes a previous round's report, and it must
#      not be the one branch nobody sees in the turn it happens.
# The ordinary monotonic and foreign-run refusals stay on `diag` alone: those
# are the mechanism working, and they lose nothing.
#
# The prefix is basename($0), not a literal: with two hooks sharing this path, a
# hardcoded name would attribute one hook's warnings to the other. That is the
# one body change the extraction makes, and it is made because the extraction is
# what invalidates the literal.
sub warn_nonwrite {
    my ($msg) = @_;
    diag($msg);
    print STDERR "[CWF] WARNING: " . basename($0) . ": $msg\n";
    return;
}

# Decide whether this stopping/handing-back subagent belongs to the run its
# marker names (Task 273). Returns 1 to proceed with the capture, 0 to refuse.
#
# THE CASE THIS EXISTS FOR. A reviewer launched in run N that is still running
# when run N+1 opens reads N+1's marker here — it has no way to know otherwise,
# because the payload carries no launch time and no run field. Its stale report
# was therefore written under N+1's name, landed first, and made the genuine
# run-N+1 report fail the monotonic gate below as a non-upgrade. The launch
# ledger, written by subagentstart-changeset-review-ledger, is the only record
# of which run actually launched this agent_id.
#
# WHICH WAY EACH FAILURE FALLS, and they are not the same way:
#
#   - the ledger says a DIFFERENT run   -> refuse. This is the straggler, and
#                                          capturing it is the bug.
#   - the ledger says the SAME run      -> proceed. The ordinary case.
#   - no entry for this agent_id        -> PROCEED, with a diagnostic. This is
#     ("unledgered")                       the guaranteed state of the first
#                                          round after a ship, because hooks
#                                          load at session start and the start
#                                          hook was not registered when this
#                                          reviewer launched. Refusing here
#                                          would discard a whole real round.
#   - the ledger cannot be read at all  -> PROCEED, with a diagnostic. An
#                                          unusable ledger is not evidence
#                                          against a report.
#
# So the refusal is narrow by construction: it fires only on positive evidence
# of a mismatch, never on the absence of evidence. That is the right asymmetry
# for a capture path whose failure mode is losing a real reviewer's work.
sub belongs_to_run {
    my ($agent_id, $reviewer, $run) = @_;

    unless (defined $agent_id && !ref $agent_id) {
        diag(
            "attribution unavailable: no agent_id in the payload for $reviewer");
        return 1;
    }
    my ($ledger, $perr) = run_ledger_path();
    unless (defined $ledger) {
        diag(
            "attribution unavailable: no ledger path ($perr) for $reviewer");
        return 1;
    }
    my ($launched_under, $lerr) = read_ledger_entry($ledger, $agent_id);
    unless (defined $launched_under) {
        diag(
            "attribution unavailable ($lerr): capturing $reviewer without a launch record");
        return 1;
    }
    return 1 if $launched_under eq $run;

    # NO run id in the message. The marker is untrusted input, a run id could
    # in principle carry a newline, and this log is read by an agent at the
    # closure gate — a forged line there is a forged finding. The reviewer name
    # comes from a closed roster and is safe to name.
    diag(
        "capture refused (foreign-run): $reviewer was launched under a different "
      . "review run than the one currently marked");
    return 0;
}

# Read $target for the monotonic comparison. Returns:
#   (1, $text, $mtime)  the file exists and was read ($mtime undef if unknowable)
#   (0, undef)          the file is definitely absent (ENOENT)
#   (-1, $why)          the file could not be read for any other reason
#
# The three-way return matters. "Absent" is the only state that licenses a
# write, so "could not tell" must NOT collapse into it — a symlinked target
# (ELOOP under O_NOFOLLOW) and an unreadable one would otherwise both read as
# absent and license an overwrite, which is precisely the destruction the
# monotonic rule exists to prevent.
#
# The mtime comes from an fstat on the descriptor already open, never from a
# second `stat $target`: a path lookup follows symlinks and would re-create the
# check-then-use pair the O_NOFOLLOW open exists to remove.
sub read_existing {
    my ($target) = @_;
    if (sysopen(my $fh, $target, Fcntl::O_RDONLY() | Fcntl::O_NOFOLLOW())) {
        binmode($fh, ':encoding(UTF-8)') or do { close $fh; return (-1, 'no utf8 layer') };
        my @st = stat $fh;
        my $mtime = @st ? $st[9] : undef;     # undef => undeterminable, NOT stale
        # Slurp mode returns '' (not undef) for a zero-byte file, so an empty
        # report classifies `error` and stays UPGRADEABLE rather than jamming
        # this reviewer's slot for the run. Verified, not assumed.
        my $text = do { local $/; <$fh> };
        close $fh;
        return (-1, 'unreadable') unless defined $text;   # e.g. target is a directory
        return (1, $text, $mtime);
    }
    return (0, undef) if $!{ENOENT};
    return (-1, "$!");                                    # ELOOP for a symlink, EACCES, …
}

# Capture the report, monotonically.
#
# Returns ($target, $family, $kind) on success, where $kind is 'create' or
# 'upgrade'. Returns an EMPTY LIST if nothing was written — for ANY reason,
# refusal and failure alike. The stop hook blocks only on a defined $target, so
# a non-write here is what keeps it from promising a path it did not write.
# Every non-write leaves a diagnostics line; a die is never allowed to escape,
# because it would skip the caller's decision and surface a hook error on every
# reviewer stop.
#
# `return;` rather than `return undef;` throughout: in list context the latter
# yields the one-element list `(undef)`, which is TRUE, so `if (my @r = ...)`
# would succeed on failure. Both callers destructure, so nothing today is
# harmed; a new module is the cheapest moment to not leave that trap set.
#
# $kind exists for ONE caller and one purpose: the stop hook announces
# `handback-capture-missing` only on a 'create', because an 'upgrade' is a
# legitimate second write and says nothing about the hand-back hook's
# registration.
#
# THE ROSTER GATE MUST STAY THE FIRST STATEMENT OF THIS SUB. Under the
# PreToolUse caller's TOOL-NAME matcher, every subagent of every type reaches it
# as the NORMAL case, so nothing here may be read, logged or written before
# agent_type has been validated against the closed roster.
#
# The CALLER's guarantee is narrower and is stated where it belongs, in that
# hook's header: nothing is logged before the gate on every path where
# `agent_type` is OBTAINABLE. Three causes necessarily precede it, because on
# those paths there is no decoded payload to take an agent_type from.
sub capture_report {
    my ($agent_type, $agent_id, $msg) = @_;

    my ($reviewer, $family) = reviewer_and_family_from_agent_type($agent_type);
    unless (defined $reviewer) {
        # Neither family's. No diagnostics line: under a tool-name matcher
        # unrelated subagents reach this path routinely, and logging every one
        # of them would make the log useless.
        return;
    }

    # Each refusal carries its own token — `absent` is an ordinary first round,
    # `expired` a stale run, `legacy` a pre-Task-273 marker, `malformed`
    # corruption or tampering. The single "no usable run marker" line this
    # replaces named all four identically, which made the log unable to answer
    # the only question anyone brings to it.
    my ($info, $merr) = read_run_marker($family);
    unless ($info) {
        warn_nonwrite(
            "capture skipped: $family run marker unusable ($merr) for $reviewer");
        return;
    }
    my ($task, $phase) = @{$info}{qw(task phase)};

    return unless belongs_to_run($agent_id, $reviewer, $info->{run});

    # scratch_dir re-validates the task number and applies the two-level
    # symlink-attack guard on a freshly-formed path.
    my ($scratch, $serr) = scratch_dir($task);
    unless (defined $scratch) {
        warn_nonwrite("capture skipped: scratch unavailable ($serr) for $reviewer task $task");
        return;
    }

    my $target = review_report_path($scratch, $reviewer, $phase);
    unless (defined $target) {
        warn_nonwrite("capture skipped: no path formed for $reviewer phase $phase");
        return;
    }

    # Defence in depth for the stop hook's ack_reason interpolation, whose sole
    # interpolated value is this path. Every component is already validated
    # above; this asserts the composed result rather than trusting that
    # composition preserved it.
    if ($target =~ /[\r\n]/) {
        warn_nonwrite("capture skipped: target path contains a newline for $reviewer");
        return;
    }

    # --- The monotonic gate ---------------------------------------------
    my ($state, $existing, $mtime) = read_existing($target);
    if ($state == -1) {
        warn_nonwrite(
            "capture refused: cannot read existing $target ($existing) for $reviewer — refusing to overwrite");
        return;
    }
    # A report left from a PREVIOUS run is not a peer of this one: the run
    # boundary no longer deletes it (Task 277), so without this it would jam
    # this reviewer's slot for the whole round under the monotonic rule below.
    # It has already been preserved, or it never will be.
    #
    # STRICTLY OLDER, and deliberately not classify_dir's `<=`. Here a "stale"
    # verdict LICENSES A DESTRUCTIVE OVERWRITE, so erring towards stale destroys
    # a real report — and the message that would replace it is routinely the
    # reviewer's post-hand-back acknowledgement, which is the loss Task 279
    # exists to prevent. A wrong "current" costs nothing: the monotonic rule
    # still admits a genuine verdict-bearing upgrade. An undeterminable mtime
    # therefore falls through to the monotonic rule, not to stale.
    if ($state == 1 && overwrite_licensed($mtime, $info->{epoch})) {
        warn_nonwrite(
            "capture: $target predates this review run — OVERWRITING a previous "
          . "round's report for $reviewer");
        $state = 0;
    }
    if ($state == 1) {
        my $on_disk  = classify_message($existing);
        my $incoming = classify_message($msg);
        # Write ONLY to upgrade a verdict-less report to one with a verdict.
        # A classifier that returns undef is not an `error` verdict, it is no
        # verdict at all, so it cannot license the upgrade either.
        my $upgrade = defined $on_disk  && $on_disk  eq 'error'
                   && defined $incoming && $incoming ne 'error';
        unless ($upgrade) {
            my $od = defined $on_disk  ? $on_disk  : 'unclassifiable';
            my $in = defined $incoming ? $incoming : 'unclassifiable';
            diag(
                "capture refused: $target already holds '$od', incoming '$in' is not an upgrade for $reviewer");
            return;
        }
    }

    # atomic_write_text writes :raw and DIES on failure, so encode to UTF-8
    # octets first and wrap the call. Its same-dir temp + rename REPLACES a
    # pre-planted symlink rather than writing through it.
    my $octets = $msg;
    utf8::encode($octets) if utf8::is_utf8($octets);
    unless (eval { atomic_write_text($target, $octets, mode => 0600); 1 }) {
        warn_nonwrite("capture failed: cannot write $target for $reviewer");
        return;
    }
    # $state is read AFTER the stale-overwrite branch above, deliberately:
    # replacing a previous round's report is a 'create' for this round, and the
    # stop hook's matcher-miss warning should fire on it for the same reason it
    # fires on a genuinely absent target — the hand-back hook did not write.
    return ($target, $family, $state == 1 ? 'upgrade' : 'create');
}

1;
