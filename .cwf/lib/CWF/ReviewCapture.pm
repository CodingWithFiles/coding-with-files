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
# PROVENANCE COMES FIRST (Task 281). Before the monotonic compare, a current-run
# report whose bytes the family's capture record does not list is moved aside as
# a plant, and the slot is treated as absent. Every write appends its line to the
# record first. An unreadable record is provenance UNKNOWN and changes nothing.
# See CWF::Common's capture-record section for the record and its boundary.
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
use Digest::SHA qw(sha256_hex);
use CWF::SecurityReview qw(classify_message classify_text overwrite_licensed);
use CWF::IO qw(decode_text encode_text read_bytes write_bytes with_flock);
use CWF::Common qw(scratch_dir reviewer_and_family_from_agent_type
                   review_report_path append_diagnostic append_record
                   read_run_marker run_ledger_path read_ledger_entry
                   capture_record_path capture_record_line
                   capture_record_admits capture_lock_path round_file_path RUN_MARKER_TTL);
use CWF::ReportPreserve qw(preserved_run_dir preserve_lens held_read held_write
                           held_move_aside held_path held_name aside_name);

our @EXPORT_OK = qw(capture_report warn_nonwrite);

# Seconds a capture waits for its family's capture lock (Task 318, c- D5); a
# test sets it sub-second. Short because the capture hooks run under a 5 s
# harness timeout: a capture that waits longer is killed and its report lost,
# where one that gives up is held and named, and a new round reviews again.
our $CAPTURE_LOCK_BOUND = 2;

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
# The ordinary monotonic and membership refusals stay on `diag` alone: those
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

# Which run does this reviewer belong to, and is that run still open? (Task 318,
# D1; Task 273 before it). The one membership answer every component shares.
#
# belongs_to_run($family, $agent_id, $reviewer, \%marker, now => …)
#   -> ('current' | 'late' | 'unledgered', \%run_marker) / (undef, $token)
# \%marker is the family's current marker, read TTL-exempt.
#
# A reviewer belongs to the run its LEDGER ENTRY names, however long it runs.
# Age decides only whether a reviewer with no entry may join: the join limit
# (RUN_MARKER_TTL). Whether the run is still OPEN is two facts, neither age:
# the current marker still names it, and its round file does not exist yet.
#
#   - the ledger names the current run   -> `current`, or `late` once its
#                                           round file exists
#   - the ledger names ANOTHER run       -> `late`, against that run's
#                                           archived marker; `late-unplaceable`
#                                           when it is missing or fails a check
#                                           (a forged or future-dated entry
#                                           attributes nothing)
#   - no entry, or no readable ledger    -> `unledgered`, within the join limit
#     (the first round after a ship)        (`late` once the round file exists);
#                                           past it, `expired` (Task 273)
#
# A late report is HELD in its run's directory, never written into a recorded
# round: a new round reviews that lens again. No run id is logged — the
# ledger and marker are untrusted input; the reviewer name is roster-checked.
sub belongs_to_run {
    my ($family, $agent_id, $reviewer, $info, %opt) = @_;
    my $now = $opt{now} // time;

    my $launched_under;
    if (defined $agent_id && !ref $agent_id) {
        my ($ledger, $perr) = run_ledger_path();
        if (defined $ledger) {
            my $lerr;
            ($launched_under, $lerr) = read_ledger_entry($ledger, $agent_id);
            diag("attribution unavailable ($lerr): $reviewer has no launch record")
                unless defined $launched_under;
        } else {
            diag("attribution unavailable: no ledger path ($perr) for $reviewer");
        }
    } else {
        diag("attribution unavailable: no agent_id in the payload for $reviewer");
    }

    if (defined $launched_under && $launched_under ne $info->{run}) {
        my ($archived, $aerr) = CWF::ReportPreserve::read_archived_marker($family, $launched_under,
                                                                          now => $now);
        return ('late', $archived) if $archived;
        diag("capture refused (late-unplaceable): $reviewer was launched under another review "
           . "run whose archived marker is unusable ($aerr)");
        return (undef, 'late-unplaceable');
    }
    unless (defined $launched_under) {
        my $age = $now - $info->{epoch};
        if ($age > RUN_MARKER_TTL) {
            diag("capture refused (expired): $reviewer has no launch record and the "
               . "$family run marker is past the join limit");
            return (undef, 'expired');
        }
    }
    my $kind = defined $launched_under ? 'current' : 'unledgered';
    return (_round_recorded($family, $info, $reviewer) ? 'late' : $kind, $info);
}

# Has the marker's run already been recorded (its round file exists)? A task
# directory that cannot be resolved answers no, logged: today's behaviour.
sub _round_recorded {
    my ($family, $info, $reviewer) = @_;
    # A config warning is announced as the preserve path announces it (the
    # config read is cached, so whichever runs first says it once).
    my ($run, $cause) = eval { local $SIG{__WARN__} = \&_announce_warning;
                               preserved_run_dir($family, marker => $info, create => 0,
                                                 prog => basename($0)) };
    unless ($run) {
        diag("round-file test unavailable (" . ($cause // 'internal-error')
           . ") for $reviewer — capturing into the current round");
        return 0;
    }
    my $round = round_file_path($run->{task_dir}, family => $family, phase => $run->{phase},
                                key => $run->{key});
    return defined $round && (-e $round || -l $round) ? 1 : 0;
}

# Read $target for the monotonic comparison. Returns:
#   (1, $octets, $mtime) the file exists and was read
#   (0, undef)           the file is definitely absent (ENOENT)
#   (-1, $why)           the file could not be read for any other reason
#
# RAW OCTETS (Task 281), not decoded text: the capture record's digest is over
# the octets written, and hashing decoded text would make every non-ASCII report
# read as a plant. The caller decodes for classification. Read through
# CWF::IO::read_bytes, so a FIFO planted at the path cannot hang the hook,
# and it and every other non-regular file is "could not tell", not absent.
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
#
# A zero-byte report reads as '' (not undef), so it classifies `error` and stays
# UPGRADEABLE rather than jamming this reviewer's slot for the run.
sub read_existing {
    my ($target) = @_;
    my ($octets, $why, $st, $detail) = read_bytes($target);
    return (1, $octets, $st->[9]) if defined $octets;
    return (0, undef) if $why eq 'absent';
    return (-1, $detail);                                 # ELOOP for a symlink, EACCES, …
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
    # TTL-EXEMPT (Task 318): a ledgered reviewer belongs to its run however
    # long it runs; belongs_to_run applies the join limit to the unledgered.
    my ($info, $merr) = read_run_marker($family, ttl => 'exempt');
    unless ($info) {
        warn_nonwrite(
            "capture skipped: $family run marker unusable ($merr) for $reviewer");
        return;
    }

    # The membership decision (with its round-file test) and the write run in
    # ONE hold of the family's capture lock, so a capture either lands before
    # the record step (and is classified) or sees the round file and is held.
    # Without the lock the decision is made unlocked and any non-refusal is
    # HELD: a held report can never corrupt a record (c- D5).
    my @result;
    my ($lock, $lerr) = capture_lock_path($family);
    my ($got, $why) = defined $lock
        ? with_flock($lock, 'ex', $CAPTURE_LOCK_BOUND, sub {
              @result = _capture($reviewer, $family, $agent_id, $msg, $info, 0) })
        : ('unlockable', $lerr);
    return @result if $got eq 'locked';
    diag("capture lock " . ($got eq 'timeout' ? 'busy' : "unusable ($why)")
       . " for $reviewer — deciding unlocked; the report is held, not recorded");
    return _capture($reviewer, $family, $agent_id, $msg, $info, 1);
}

# The decision and the gate, given the current marker. $force_hold: the lock
# was not had, so any accepted report goes to the held store.
sub _capture {
    my ($reviewer, $family, $agent_id, $msg, $info, $force_hold) = @_;
    my ($kind, $run) = belongs_to_run($family, $agent_id, $reviewer, $info);
    return unless defined $kind;
    my $phase = $run->{phase};

    my $t = ($kind eq 'late' || $force_hold)
        ? _held_target($run, $reviewer)
        : _slot_target($run, $reviewer);
    return unless $t;
    my $target = $t->{path};

    # --- The monotonic gate ---------------------------------------------
    my ($state, $existing, $mtime) = $t->{read}->();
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
    if ($state == 1 && overwrite_licensed($mtime, $run->{epoch})) {
        warn_nonwrite(
            "capture: $target predates this review run — OVERWRITING a previous "
          . "round's report for $reviewer");
        $state = 0;
    }
    # PROVENANCE (Task 281). A current-run report whose bytes the capture record
    # does not list was not written by this path: something planted it before
    # the real report arrived, and under the monotonic rule alone it would keep
    # the slot. AFTER the stale branch, so a previous round's report is dated out
    # first and never raises a false tamper line.
    #
    # Only a SUCCESSFUL record read that lacks the digest is evidence. A record
    # that cannot be read is provenance UNKNOWN, and the monotonic rule decides
    # as it did before — a move-aside is never taken on the absence of evidence.
    #
    # A report dated in the run's FIRST SECOND is still moved aside, but not
    # announced as tampering: the strict stale gate above cannot date it out, and
    # it may be the previous round's. Leaving it in the slot instead let it
    # refuse the genuine report (a verdict is not an upgrade over a verdict),
    # while the classify's `<=` gate discarded it — so the lens ended
    # capture-absent (Task 281 round 4). A move destroys nothing either way.
    if ($state == 1) {
        my ($admitted, $why) = capture_record_admits($run->{run}, $phase, $reviewer,
                                                     $existing);
        if (!defined $admitted) {
            diag("capture provenance unknown ($why) for $reviewer — the monotonic rule decides");
        }
        elsif (!$admitted) {
            my $in_first_second = defined $mtime && $mtime == $run->{epoch};
            return unless _move_aside($t, $existing, $reviewer,
                                      ambiguous => $in_first_second);
            $state = 0;
        }
    }
    if ($state == 1) {
        # Decoded into its own variable: $existing stays octets throughout.
        # Strictly, as in classify_dir: a report that does not decode has no
        # verdict, so it reads `error` and stays upgradeable.
        my $text     = eval { decode_text($existing, $target) };
        my $on_disk  = defined $text ? classify_message($text) : 'error';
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

    # write_bytes DIES on failure, so encode to UTF-8 octets first and wrap the
    # call. Its same-dir temp + rename REPLACES a pre-planted symlink rather
    # than writing through it. A message that cannot be encoded (a lone
    # surrogate from a JSON escape) is not written.
    my $octets = eval { encode_text($msg, 'review report') };
    unless (defined $octets) {
        warn_nonwrite("capture skipped: the report for $reviewer cannot be encoded as UTF-8");
        return;
    }

    # RECORD, THEN WRITE. When the line cannot be appended the report is STILL
    # written, and the bytes survive. Where the record is absent or not a regular
    # file every verifier reads provenance unknown. Where it is readable the
    # report reads as untrusted: the classify records `error` — unless it is a
    # `findings` report, whose preserved copy (placed below) then decides the
    # lens as `findings`. A later capture for this lens moves it aside with a
    # tamper line, a false one in this case, which the warning here explains.
    # Dropping the report instead turned a `findings` verdict into a silent
    # `capture-absent`. Recreating the record would make the run's earlier
    # reports read as plants.
    my ($record, $rerr) = capture_record_path($family);
    my ($line,   $lerr) = capture_record_line($run->{run}, $phase, $reviewer, $octets);
    my ($appended, $awhy) = (defined $record && defined $line)
        ? append_record($record, $line) : (0, $rerr // $lerr);
    if (!$appended && ($awhy eq 'absent' || $awhy eq 'not-regular')) {
        warn_nonwrite(
            "capture: the $family capture record is $awhy — writing the report for "
          . "$reviewer with provenance unknown");
    }
    elsif (!$appended) {
        warn_nonwrite(
            "capture: cannot append to the $family capture record ($awhy) — writing the "
          . "report for $reviewer, which verifiers will not trust");
    }

    unless ($t->{write}->($octets)) {
        warn_nonwrite("capture failed: cannot write $target for $reviewer");
        return;
    }
    if ($t->{held}) {
        warn_nonwrite("capture: the $reviewer report is held at $target — its round was already "
                    . 'recorded or its run is not the current one; the record step names it');
        return ($target, $family, $state == 1 ? 'upgrade' : 'create');
    }

    # A `findings` report is placed in the task tree now, from these octets, so
    # it no longer lives only in /tmp until the REDUCE. `classify_text`, not
    # classify_message: the same parser in-process, so no new subprocess. Not
    # for a held report: it never enters a recorded round.
    _preserve_at_capture($run, $family, $reviewer, $octets)
        if classify_text($msg) eq 'findings';
    # $state is read AFTER the stale-overwrite branch above, deliberately:
    # replacing a previous round's report is a 'create' for this round, and the
    # stop hook's matcher-miss warning should fire on it for the same reason it
    # fires on a genuinely absent target — the hand-back hook did not write.
    return ($target, $family, $state == 1 ? 'upgrade' : 'create');
}

# The two targets the one gate runs against (Task 318): the round's scratch
# slot, or the run directory's held file. Each is three callbacks — read
# (read_existing's three-way answer), aside (-> (1, $aside) / (0, $why)) and
# write (-> true on success) — so a held file is never reached by a path that
# skips the gate. Returns undef, logged, when no target can be formed.
sub _slot_target {
    my ($run, $reviewer) = @_;
    my ($task, $phase) = @{$run}{qw(task phase)};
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
    # interpolated value is this path.
    if ($target =~ /[\r\n]/) {
        warn_nonwrite("capture skipped: target path contains a newline for $reviewer");
        return;
    }
    return {
        path  => $target,
        read  => sub { read_existing($target) },
        aside => sub { my $aside = aside_name($target);
                       rename($target, $aside) ? (1, $aside) : (0, "$!") },
        # write_bytes' same-dir temp + rename REPLACES a planted symlink rather
        # than writing through it.
        write => sub { eval { write_bytes($target, $_[0], mode => 0600); 1 } },
    };
}

sub _held_target {
    my ($run, $reviewer) = @_;
    my ($id, $phase) = @{$run}{qw(run phase)};
    my $name = held_name($reviewer, $phase);
    unless (defined $name) {
        warn_nonwrite("capture skipped: no held name formed for $reviewer phase $phase");
        return;
    }
    my $path = held_path($id, $name);
    return {
        held  => 1,
        path  => $path,
        read  => sub { held_read($id, $reviewer, $phase) },
        aside => sub { held_move_aside($id, $reviewer, $phase) },
        write => sub { (held_write($id, $reviewer, $phase, $_[0]))[0] },
    };
}

# Move a report the capture record does not list out of the reviewer's slot.
# MOVED, NOT DESTROYED: the bytes are evidence of whatever planted them, and
# `<report>.untrusted-<epoch>-<pid>` is a name classify_dir's anchored pattern
# does not match, so it can never be read as a report. If the rename fails the
# capture is refused — never overwrite evidence.
#
# The tamper line carries the sha256 and the length, never the content: the
# content is untrusted, and this log is read by an agent. %opt: ambiguous => 1
# for a report dated in the run's first second, possibly the previous round's,
# which says so in place of the tamper wording.
# Returns 1 when moved, 0 when refused.
sub _move_aside {
    my ($t, $octets, $reviewer, %opt) = @_;
    my $ambiguous = $opt{ambiguous};
    my $target = $t->{path};
    my ($moved, $aside) = $t->{aside}->();
    unless ($moved) {
        warn_nonwrite(
            "capture refused: $target is not in this run's capture record and could "
          . "not be moved aside ($aside) for $reviewer — refusing to overwrite");
        return 0;
    }
    my $what = $ambiguous
        ? "is dated in this run's first second and not in its capture record (possibly "
        . "the previous round's report)"
        : "is not in this run's capture record";
    warn_nonwrite(
        "capture: $target $what — moved aside to $aside "
      . "(sha256 " . sha256_hex($octets) . ', ' . length($octets) . " octets) for $reviewer");
    return 1;
}

# A __WARN__ handler: the warning to the session and the log, one line,
# escaped HERE so its safety does not rest on the caller. Each distinct
# warning once per hook run: the round-file test and the preserve both read the
# same config.
my %ANNOUNCED;
sub _announce_warning {
    (my $w = join '', @_) =~ s/\n\z//;
    $w =~ s/([^\x20-\x7e])/sprintf('\\x{%x}', ord $1)/ge;
    warn_nonwrite($w) unless $ANNOUNCED{$w}++;
}

# Place the preserved report for a `findings` capture (Task 281 D1). NEVER
# blocks the hand-back: any failure, a die included, is one log line, and the
# REDUCE preserves the lens later from scratch.
#
# The marker PASSED IN is the one this capture validated, so a run boundary
# between two reads cannot file this report under the next run.
#
# Two failures are expected states rather than faults, and go to the log only:
# `no-rev` (a marker written before Task 274) and `task-unresolved` (no task
# directory — a capture outside a CwF task tree). Everything else wanted to
# write and could not, so it is announced.
sub _preserve_at_capture {
    my ($info, $family, $reviewer, $octets) = @_;
    my ($result, $cause, $detail);
    eval {
        # A config warning from the preserve path (Task 311: an unusable config,
        # a rejected base-path) must reach the session, not only the log: one
        # line each, escaped HERE so its safety does not rest on the caller:
        # every character outside printable ASCII. Not display(), whose set
        # misses U+061C and the zero-width format characters; not printable(),
        # which also escapes ' and \ and so would escape a caller's
        # already-escaped value a second time.
        local $SIG{__WARN__} = \&_announce_warning;
        my $run;
        ($run, $cause, $detail) = preserved_run_dir($family, marker => $info,
                                                    prog => basename($0));
        ($result, $cause, $detail) = preserve_lens($run, $reviewer, 'findings', $octets)
            if $run;
        1;
    } or do {
        my $e = $@;
        ($result, $cause, $detail) = (undef, 'internal-error', $e);
    };
    return if $result;
    $detail = defined $detail ? $detail : '';
    $detail =~ s/[\x00-\x1f\x7f]/ /g;
    my $msg = "preserve at hand-back failed ($cause) for $reviewer: $detail "
            . "— the REDUCE preserves it from scratch";
    if ($cause eq 'no-rev' || $cause eq 'task-unresolved') { diag($msg) }
    else                                                   { warn_nonwrite($msg) }
    return;
}

1;
