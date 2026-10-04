package CWF::TaskState;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(carp croak);
use File::Basename;
use File::Spec;
use CWF::WorkflowFiles qw(load_config config_file_present phase_letter_of
                          task_reference_locate);
use Digest::SHA qw(sha256_hex);
use CWF::TaskLayout ();
use CWF::MarkdownParser qw(find_field_line find_field_line_lines fence_map
                           headings heading_extent);
use CWF::ArtefactHelpers qw(atomic_write_text);
use Encode qw(decode encode FB_CROAK LEAVE_SRC);

our @EXPORT_OK = qw(
    state_done
    state_achievable
    status_percent
    status_get
    status_set
    status_is_valid
    status_is_terminal
    anchor_get
    anchor_set
    baseline_get
    reviewers_launched_get
    reviewers_launched_set
    phase_set_record_set
    task_type_header_set
    plan_review_header_get
    plan_review_states_get
    review_complete
    review_round_state
    closure_refusal
    closure_refusal_explain
    off_record_evidence_get
    off_record_evidence_set
    code_review_disposition_set
    code_review_disposition_clear
    code_review_disposition_get
    preserve_cutover_unconfigured
    ROUND_COMPLETE
    ROUND_EVIDENCE_FREE
    ROUND_PARTIAL
    ROUND_NONE
    ROUND_UNDECIDABLE
    REFUSAL_EVIDENCE_FREE
    REFUSAL_UNDECIDABLE_FENCE
    REFUSAL_UNDECIDABLE_ROSTER
    REFUSAL_UNDECIDABLE_HEADING
    REFUSAL_MARKER_UNUSABLE
    REFUSAL_CONFIGURED_STATE
    REFUSAL_CODE_REVIEW_HALTED
    REFUSAL_DISPOSITION_UNVERIFIED
);

our $VERSION = '1.0.0';

# The round taxonomy. `review_complete` answers one question — "may the anchor
# advance?" — and collapses everything else into false. The gate needs the shape
# of that false, because the four non-complete rounds call for four different
# actions, and one of them (evidence-free) must stop the phase closing at all.
#
# GOTCHA that bites exactly once: `use constant` names are inlined subs, so a
# hash key written bare (`{ REFUSAL_EVIDENCE_FREE => ... }`) autoquotes to the
# literal NAME rather than the value. Every table below writes
# `REFUSAL_X() => ...` or `+REFUSAL_X`. The failure is silent: the exit code is
# right and the message is empty.
use constant {
    ROUND_COMPLETE      => 'complete',        # every lens terminal AND corroborated
    ROUND_EVIDENCE_FREE => 'evidence-free',   # a round ran and produced NO terminal state
    ROUND_PARTIAL       => 'partial',         # some evidence, not all of it
    ROUND_NONE          => 'none',            # no round was launched at all
    ROUND_UNDECIDABLE   => 'undecidable',     # the record cannot be read as a round
};

use constant {
    REFUSAL_EVIDENCE_FREE       => 'evidence-free',
    REFUSAL_UNDECIDABLE_FENCE   => 'undecidable-fence',
    REFUSAL_UNDECIDABLE_ROSTER  => 'undecidable-roster',
    # A heading inside the review record (an orphaned State, or a `# x` ending
    # a block early). Its own class because the roster message would send the
    # operator after a line that may be fine; the detail names the line that is not.
    REFUSAL_UNDECIDABLE_HEADING => 'undecidable-heading',
    REFUSAL_MARKER_UNUSABLE     => 'marker-unusable',
    REFUSAL_CONFIGURED_STATE    => 'configured-state',
    # An over-cap halt. Technically an evidence-free round — no reviewer ran, so
    # no lens carries a terminal state — but it gets its own class because the
    # evidence-free REMEDY is wrong for it in both halves: there is no round to
    # re-run (it was never launched), and an off-record evidence marker does not
    # clear it (the marker is for a round that happened off the record; this is
    # a round that did not happen). A refusal whose advice cannot be followed
    # teaches the reader to ignore refusals.
    REFUSAL_CODE_REVIEW_HALTED => 'code-review-halted',
    # A disposition record that does not verify: edited after it was written,
    # or not written for this file. Its own class because its remedy is its
    # own — re-halt over it — and the halt's four routes would each act on a
    # record nothing can trust.
    REFUSAL_DISPOSITION_UNVERIFIED => 'disposition-unverified',
};

# The task number from which the exec phases own report preservation.
#
# THIS IS CwF'S OWN TASK NUMBER, AND TASK NUMBERING IS PER-PROJECT. An earlier
# revision of this comment claimed "a project cannot have a different answer to
# it"; that is the inverse of the truth, and it mattered — `.cwf/lib/` ships, so
# a project that adopts this version at its own task 40 would get 40 < 274,
# read every phase as pre-cutover, and run with the gate silently off until its
# 274th task. The failure direction is permissive and nothing prints when the
# gate declines to engage.
#
# So the value is a DEFAULT, overridable per project at
# `workflow.closure.preserve-cutover-task`. A project sets it to the number of
# the first task it ran with a CwF that had the preservation step.
#
# WHY CONFIG IS ACCEPTABLE HERE, given that raising it above your current task
# number switches the gate off: `cwf-project.json` is committed and read only
# from the committed copy, so a change to it is a reviewable diff — the same
# bound `security.review.exclude-paths.review` already rests on. What is NOT
# acceptable is the previous state, where a downstream project had no lever at
# all and no way to see that it had none.
#
# THE RESIDUAL, stated rather than left to be found: this still asks a project
# to know its own history. The discriminator that would not is a CwF version
# stamped into each wf file by code at MAP launch, which is a workflow-file
# format change and is on the backlog. Until then, an unconfigured project below
# CwF's own cutover keeps the pre-cutover rule, which is exactly today's
# behaviour — a gap, not a regression.
use constant REVIEW_PRESERVE_CUTOVER => 274;

# The effective cutover: the project's own, else CwF's.
#
# Cached per process like the status map beside it. A malformed or non-numeric
# value falls back to the shipped default rather than disabling the gate: a
# typo in a config must not be a way to switch a security gate off.
my $_cutover_cache;

# Drop the cache. Exists for the contract test, which has to exercise both the
# default and a configured value in one process; a file-scoped `my` cannot be
# `local`ised from outside.
sub _reset_cutover_cache { undef $_cutover_cache }

sub _preserve_cutover {
    return $_cutover_cache if defined $_cutover_cache;
    $_cutover_cache = _configured_cutover() // REVIEW_PRESERVE_CUTOVER;
    return $_cutover_cache;
}

# The project's configured cutover if it is a valid value, else undef: the one
# validity rule, shared by the gate and the validate note. Each level is checked
# for a HASH, so a config such as `"closure": true` reads as unset, not a die.
sub _configured_cutover {
    my $config = load_config();
    my $wf = ref $config eq 'HASH' ? $config->{workflow} : undef;
    my $cl = ref $wf     eq 'HASH' ? $wf->{closure}      : undef;
    my $v  = ref $cl     eq 'HASH' ? $cl->{'preserve-cutover-task'} : undef;
    return defined $v && !ref $v && $v =~ /\A[0-9]+\z/a ? $v + 0 : undef;
}

# The shipped default when the project has configured no valid cutover, else
# undef. cwf-manage validate uses it to say the gate is off for an adopter whose
# task numbers sit below CwF's own.
sub preserve_cutover_unconfigured {
    return defined _configured_cutover() ? undef : REVIEW_PRESERVE_CUTOVER;
}

# Default status value mappings (if not in cwf-project.json)
my %DEFAULT_STATUS_MAP = (
    'Finished'    => 100,
    'Skipped'     => 100,
    'Testing'     => 75,
    'In Progress' => 25,
    'Blocked'     => 15,
    'To-Do'       => 0,
    'Backlog'     => 0,
    'Cancelled'   => 0,
);

# Cache for status map loaded from config
my $_status_map_cache;

=encoding utf8

=head1 NAME

TaskState - Task state measurements for retrospective and prospective analysis

=head1 SYNOPSIS

    use CWF::TaskState qw(state_done state_achievable status_percent status_get status_set);

    # Retrospective: How far have we got?
    my $completion = state_done('implementation-guide/32-feature-foo');
    # Returns: 0-100% (MIN bottleneck formula)

    # Prospective: How much room to progress?
    my $potential = state_achievable('implementation-guide/32-feature-foo');
    # Returns: 0-100% (cliff function)

    # Utility: Map status string to percentage
    my $pct = status_percent('In Progress');  # Returns: 25

    # Utility: Get status from workflow file
    my $status = status_get('path/to/a-plan.md');  # Returns: "Finished"

    # Utility: Set status in workflow file (validates, idempotent)
    my $changed = status_set('path/to/a-plan.md', 'In Progress');  # Returns: 1

=head1 DESCRIPTION

TaskState provides state measurement functions for CIG tasks, separating
retrospective analysis ("where are we?") from prospective analysis ("where
should we work?").

=head2 Retrospective vs Prospective

B<Retrospective> (state_done): Measures completion for status reporting.
Uses MIN bottleneck formula - task is only as complete as its slowest step.
Used by status-aggregator for progress reporting.

B<Prospective> (state_achievable): Measures work potential for inference.
Uses cliff function - "the closer a task is to complete, the more we want
to complete it". Used by task-context-inference for active work prediction.

=head2 Naming Convention

Functions follow MSB (Most Significant Byte) ordering - category first:
- state_* for measurements (nouns - present perfect gerund)
- status_* for utilities (extraction, mapping)

=head1 FUNCTIONS

=head2 state_done($task_dir)

Returns retrospective completion percentage (0-100), or C<undef> when there is
nothing to measure against, using the MIN bottleneck formula.

Formula: MAX(MIN(all status percentages), base 25% if any step >= 25%)

This represents "how far we've got" - the task is only as complete as its
slowest step (bottleneck).

Three conditions were collapsed into one C<0> before Task 265, and each now has
a stated answer:

  phase set undeterminable                 undef
  set determined, no expected file yet     0      (a fresh task; a measurement)
  files present, every status unparseable  undef

The middle row is the one that must not move. C<0> is the value a fresh task
legitimately has, which is exactly why returning it for "could not tell" was the
conflation: consumers cannot distinguish a task at the start from a task nobody
can assess.

B<CONTRACT — SCALAR CONTEXT ONLY.> No consumer may call C<state_done> or
C<state_achievable> in list context. Both answer with a VALUE, and C<undef> in
list context is a one-element list containing C<undef>, which is B<true> — so
C<if (my @r = state_done($d))> succeeds precisely when the answer is "unknown".
This binds the consumers, not just this file, and it is stated here because
C<CWF::Validate::PerlConventions> does not catch C<my @x = state_done(...)>.

=cut

sub state_done {
    my ($task_dir) = @_;

    my $agg = _get_all_statuses($task_dir);

    # `return undef`, not a bare `return` — see the contract above. The same
    # explicit form is already used unmarked at CWF::Backlog.pm, and
    # CWF::SecurityReview.pm, so the reason is what matters here rather than an
    # annotation syntax the tree does not otherwise carry (there is no
    # .perlcriticrc and no critic run).
    return undef unless $agg->{determined};

    my @statuses = @{ $agg->{statuses} };

    # Row 2 vs row 3, and this is the discrimination files_seen exists for.
    # Both reach here with an empty @statuses: a fresh task whose files are not
    # written yet (measure it: 0) and a task whose files are all present but
    # unparseable (nothing to measure: undef).
    unless (@statuses) {
        return 0 unless $agg->{files_seen};
        return undef;
    }

    my @percentages = map { _is_closed($_) ? 100 : status_percent($_) } @statuses;

    # No status recognised — every value is outside the project's
    # workflow.status-values. D3's table has no row for it; it folds into row 3
    # by that table's own rationale, which is "nothing to measure against".
    return undef unless grep { defined } @percentages;
    # One unrecognised among recognised ones scores 0, so it can only hold the
    # MIN down, never lift it.
    @percentages = map { $_ // 0 } @percentages;

    # A phase the set expects but the directory does not hold, or holds with no
    # parseable status, is not started — not absent from the calculation. Added
    # AFTER the rows above, which is what makes them win (Task 285).
    push @percentages, (0) x $agg->{zeroes};

    # MIN bottleneck formula
    my $max_pct = _max(@percentages);
    my $min_pct = _min(@percentages);
    my $base_pct = ($max_pct >= 25) ? 25 : 0;
    my $progress = ($min_pct > $base_pct) ? $min_pct : $base_pct;

    return $progress;
}

=head2 state_achievable($task_dir)

Returns prospective work potential percentage (0-100) using cliff function.

Cliff function implements: "The closer a task is to complete, the more we
want to complete it" with linear ramp and cliff at 100%.

Rules:
- Nothing to assess → undef (UNKNOWN, distinct from the 0 cliff below)
- 100% complete → 0 (CLIFF: no work left)
- Fresh (0%, no active work) → 10 (baseline)
- Dormant (started but no active) → completion * 0.3 (dampened)
- Active (has In Progress/Testing) → completion (linear ramp)

This represents "how much room to progress" - tasks near completion score
higher (momentum to finish), blocked tasks score 0 (can't work).

B<Scalar context only> — the contract is stated in full under C<state_done>.

=cut

sub state_achievable {
    my ($task_dir) = @_;

    # Step 1: Get completion
    my $completion = state_done($task_dir);

    # Step 2: Analyze statuses
    #
    # undef, NOT 0. Zero is this function's CLIFF value — "complete, no work
    # left" — so returning it here scored a task with nothing to assess
    # identically to a finished one, and inference ranked it last for the same
    # reason it ranks a finished task last. That is the conflation this module's
    # phase_set contract exists to remove, one layer out from the gate. undef
    # means unknown, and every caller is expected to treat it as such.
    #
    # SCOPE. Task 265 split the three conditions this guard used to cover.
    # state_done now answers undef for two of them (undeterminable set; files
    # present but nothing parseable) and 0 for the third (a fresh task, which is
    # a real measurement) — so the discrimination happens there and this
    # function reads the result.
    #
    # THE GUARD IS ON $completion, NOT ON @statuses, and the difference is a
    # wrong answer. `unless @statuses` fires only when the list is empty, so
    # D3's third row — files present, every status unparseable — reached the
    # arithmetic below with an undef $completion, warned twice, and fell through
    # to 10 (FRESH): the exact "nothing to assess scored as a real task" this
    # return exists to prevent.
    #
    # `return undef`, not bare `return`: this function's answer is a VALUE, and
    # a bare return would yield the empty list in list context — zero values
    # where the caller asked for one. perl-best-practices §124 addresses failure
    # signalling; "unknown" here is an answer, and it must be exactly one.
    return undef unless defined $completion;

    my $agg = _get_all_statuses($task_dir);
    my @statuses = @{ $agg->{statuses} };

    my $active_count = grep { _is_active_work($_) } @statuses;

    # Step 3: Cliff function
    my $work_potential;

    if ($completion >= 100) {
        # CLIFF: Complete, no work left
        $work_potential = 0;
    } elsif ($completion == 0 && $active_count == 0) {
        # FRESH: No progress yet, no active work - small baseline
        $work_potential = 10;
    } elsif ($active_count == 0) {
        # DORMANT: Started but no active work currently - dampened
        $work_potential = int($completion * 0.3);
    } else {
        # ACTIVE: Linear ramp - more complete = more desire to finish
        $work_potential = $completion;
    }

    return $work_potential;
}

=head2 status_percent($status)

Maps status string to percentage value (0-100).

Loads mappings from cwf-project.json workflow.status-values, falls back
to defaults if not configured.

Default mappings:
- Finished: 100%, Testing: 75%
- In Progress: 25%, Blocked: 15%
- To-Do: 0%, Backlog: 0%

Matches exactly, then case-insensitively. Returns undef for an undef, empty or
unrecognised status, and for a status the project maps to JSON null, so 0 always
means "recognised, at 0%". A caller doing arithmetic decides what undef scores
(every in-tree caller: 0, so progress never rises).

The explicit C<return undef> is deliberate: C<state_done> calls this inside a
C<map>, and a bare C<return> would drop the status from the list, which is how
progress rises.

=cut

sub status_percent {
    my ($status) = @_;
    return undef unless defined $status && length $status;

    _ensure_status_map();

    # Look up status (try exact match first, then case-insensitive)
    if (exists $_status_map_cache->{$status}) {
        return $_status_map_cache->{$status};
    }

    # Try lowercase
    my $lower = lc($status);
    for my $key (keys %$_status_map_cache) {
        if (lc($key) eq $lower) {
            return $_status_map_cache->{$key};
        }
    }

    return undef;
}

=head2 status_get($file_path)

Extracts status value from workflow markdown file.

Searches for "## Status" or "## Current Status" section and extracts
the value from "**Status**: <value>" line.

Returns: Status string or "Unknown" if not found.

=cut

sub status_get {
    my ($file_path) = @_;

    my ($line_idx, $value, @lines) = _find_status_line($file_path);
    return "Unknown" unless defined $line_idx;
    return $value;
}

=head2 status_set($file_path, $new_status)

Updates the status value in a workflow markdown file.

Validates C<$new_status> against C<cwf-project.json> status-values.
Idempotent in content: returns 1 if the status line changed, 0 if it was already
at the target value. The zero case still rewrites the file once when its on-disk
terminators are not already LF, after which the early return holds forever.

The write is a whole-file rewrite through C<atomic_write_text> -- same-directory
temp plus rename -- with C<< mode => 'preserve' >>, so the replacement carries
the target's own mode. The helper has no default mode: an omitted C<mode> is a
croak, not a silent C<0644>. That matters here because a widening produced by a
line-ending change would be permanent and invisible -- C<cwf-manage validate>
structurally cannot catch it, since workflow files are not in
C<script-hashes.json>.

=head3 DIAGNOSTICS

C<status_set> has B<six> distinct failure classes. They are listed rather than
quoted, because the strings are read by an agent and the classes are the
contract:

=over

=item 1. Invalid status value

C<$new_status> is not in C<cwf-project.json>'s status-values. C<die>.

=item 2. No C<**Status**:> field

The file parses, and has no status line in a C<## Status> section outside a
fence. C<die>.

=item 3. Unclosed code fence

The file ends inside a fence, so every line after the opener reads as fenced and
class 2 would be the wrong diagnosis. Checked B<before> class 2. C<croak>.

The answer comes from C<fence_map> over the lines already in hand -- there is no
second read of the file, and therefore no chance of two reads disagreeing.

=item 4. Cannot read the file

Reported with C<$!>. C<croak>.

=item 5. Refusing a symlinked target

Checked B<first>, before the C<stat>: C<stat> follows symlinks, so without this
the mode carried onto the replacement would be the link I<target's> rather than
the entry's. C<atomic_write_text>'s C<'preserve'> refuses a symlink for the same
reason, so the refusal is now made twice; this one is kept because it names the
class the caller's diagnostics contract promises. The residual TOCTOU between
this check and the rename is recorded, not closed. C<croak>.

=item 6. Cannot C<stat> the target

Reported with C<$!>. C<croak>. B<A missing file reaches this class>, where it
previously reached class 2 -- the parse returning empty for a file it could not
open. That is a deliberate change to an existing message.

The C<stat> no longer supplies the write mode -- C<'preserve'> reads it inside
the helper -- so this class is now the C<stat>'s I<only> purpose. It is kept
deliberately: without it a missing or unstatable target would collapse into
class 4, losing a distinction the messages are read for.

=back

Classes 1 and 2 C<die>; the four new classes C<croak>, so the reported file and
line blame the caller rather than a line inside this module. Converting the
existing pair is a separate, wider edit with its own test surface, and the split
is stated here rather than left to look like an oversight. C<atomic_write_text>
C<croak>s on a caller fault -- an omitted, mistyped or out-of-range C<mode>, and
a failed C<chmod> -- and C<die>s with its own C<[CWF] ERROR:> prefix on its
internal invariants; that mix is accepted rather than wrapped for cosmetic
consistency.

The messages name the B<class only>: no line number (the fence map's answer is a
boolean and cannot supply one) and no echo of the offending line, which is
model-written markdown from the artefact under review. Two exemptions, both
deliberate: C<$!> is a libc string, and C<$file_path> is caller-supplied rather
than artefact content. The residual on the second is real -- a POSIX filename
may contain a newline -- and is accepted only because these messages go to
STDERR on a dying path rather than into a structured report. A future caller
routing them into a report inherits it.

=cut

sub status_set {
    my ($file_path, $new_status) = @_;

    _ensure_status_map();
    unless (exists $_status_map_cache->{$new_status}) {
        my $list = join ', ', sort keys %$_status_map_cache;
        die "Invalid status \"$new_status\" — valid: $list\n";
    }

    # Classes 4 (cannot read), 5 (symlinked target) and 6 (cannot stat) are
    # raised here, before the parse. A missing file therefore now reports class
    # 6 rather than reaching class 2 with "No **Status**: field found" — the
    # better message, and a deliberate change to an existing string.
    my ($lines, $normalised) = _read_normalised_for_write($file_path);

    my ($line_idx, $current) = _find_status_line_lines($lines);

    unless (defined $line_idx) {
        # Class 3 is checked BEFORE class 2: an unclosed fence hides every line
        # after it, so "no **Status**: field" would be the wrong diagnosis for a
        # file that has one. The map is built from the lines already in hand —
        # no second read, and no chance of the two reads disagreeing.
        #
        # The message names the CLASS only: no line number (the map's answer is
        # a boolean) and no echo of the line, which is model-written markdown
        # from the artefact under review and this string is read by an agent.
        # $file_path is exempt because it is caller-supplied, not artefact
        # content; $! is exempt because a libc string is neither.
        croak "Unclosed code fence in $file_path" if (fence_map($lines))[1];
        die "No **Status**: field found in $file_path\n";
    }

    if ($current eq $new_status) {
        # Idempotent in CONTENT — the status line is never rewritten — but the
        # file is normalised once if its on-disk terminators were not already
        # LF, after which this early return holds forever. Without it a CRLF
        # workflow file already at its target status would never be normalised,
        # no matter how many times it is set.
        _write_normalised($file_path, $lines) if $normalised;
        return 0;
    }

    _replace_keeping_terminator($lines, $line_idx, "**Status**: $new_status\n");
    _write_normalised($file_path, $lines);

    return 1;
}

=head2 status_is_valid($status)

Returns true if C<$status> is a recognised status value in C<cwf-project.json>.

=cut

sub status_is_valid {
    my ($status) = @_;
    _ensure_status_map();
    return exists $_status_map_cache->{$status};
}

=head2 status_is_terminal($status)

Returns true if C<$status> means the step is intentionally ended — Finished,
Skipped, or Cancelled — rather than merely un-started or in flight.

Terminal is not the same as complete: Cancelled maps to 0%, yet a cancelled step
is no longer a progress bottleneck. Callers that need "is this step done with"
must ask this rather than compare percentages.

=cut

sub status_is_terminal {
    my ($status) = @_;
    return 0 unless defined $status;
    return ($status eq 'Finished' || $status eq 'Cancelled' || $status eq 'Skipped') ? 1 : 0;
}

=head2 anchor_get($file_path)

    my ($sha, $why) = anchor_get($file_path);   # list context
    my $sha         = anchor_get($file_path);   # scalar: croaks when $why is set

Returns the C<**Review Anchor**: E<lt>shaE<gt>> value recorded in C<$file_path>'s
C<## Task Reference> section, or C<undef> when there is none.

C<$why> is C<undef>, or the class C<< <cut-short Task Reference> >> when a heading
inserted inside the section, or a fence left open in or before it, stops the section
reaching lines that are still in the file. The sha is then C<undef> and must not be
read as "no anchor": that answer widens the next changeset to the task baseline, and
a writer acting on it adds a second anchor. B<Scalar context croaks> in that case,
with the class and the path and no line content, so a caller that cannot carry
C<$why> cannot mistake it for absence either.

The anchor is the commit a reviewer's changeset diffs B<from>: the checkpoint that
ended the previous wf phase. It is recorded in the file of the phase it applies to,
written there by the I<previous> phase's checkpoint — a commit cannot contain its own
sha, so the record goes forward rather than backward.

This is the single definition of where the field lives. Readers call it rather than
re-deriving the section and key. C<**Baseline Commit**> now has the same, in
C<baseline_get>; three older callers still parse it inline and are recorded in
BACKLOG.md for migration.

=cut

# Declared here, above the first sub that closes over them: a file-scope `my` is
# invisible to any sub compiled EARLIER in the file, which is a compile error
# rather than a subtle one.
#
# The Task Reference block is a list of `- **Key**: Value` lines, unlike the
# `## Status` block's bare `**Status**:`. There are now TWO Task-Reference-key
# writers (Review Anchor and Reviewers launched), so the single-key replacement
# rule is extracted into `_task_reference_set` and both call it. status_set
# remains deliberately separate: it differs in line shape AND in validation (it
# checks a configured value set and must die on anything outside it), so folding
# it in would mean parameterising the extracted writer on both — more moving
# parts than the six lines of open/print/close it would save. The Rule of Three
# is answered here: two writers of the SAME line shape share one; the third
# writer of a DIFFERENT shape is not a third instance of the same thing.
my $REF_SECTION_RE = $CWF::WorkflowFiles::TASK_REFERENCE_RE;
my $ANCHOR_KEY_RE  = qr/^- \*\*Review Anchor\*\*:\s*([0-9a-f]{40})\s*$/;
my $ROSTER_KEY_RE  = qr/^- \*\*Reviewers launched\*\*:\s*([a-z][a-z-]*(?:,[a-z][a-z-]*)*)\s*\z/;
my $ROSTER_LOOSE_RE = qr/^- \*\*Reviewers launched\*\*:/i;

# The third Task Reference key, same shape as the other two. The strict form
# captures the whole value (digest + reason) so _task_reference_set's idempotence
# test compares what was actually recorded.
my $MARKER_KEY_RE   = qr/^- \*\*Off-record evidence\*\*:\s*([0-9a-f]{12} \S.*?)\s*\z/;
my $MARKER_LOOSE_RE = qr/^- \*\*Off-record evidence\*\*:/i;

# The canonical review lenses. `our` rather than `my` — unexported and outside
# the documented interface, but t/checkpoint-anchor.t reads
# @CWF::TaskState::REVIEW_LENSES to assert this list agrees with
# CWF::Common::changeset_reviewers(). That assertion is what keeps the two
# vocabularies from drifting, and a file lexical cannot be read at all.
our @REVIEW_LENSES = ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');
my %REVIEW_TERMINAL = ('no findings' => 1, 'findings' => 1);

# A DERIVATION over @REVIEW_LENSES, not a second copy of the names. Three jobs:
# section recognition, roster validation, and the lowercase→heading mapping the
# roster reader returns. All three must agree or the union below mixes
# vocabularies.
my %lens_of = map { lc($_) => $_ } @REVIEW_LENSES;

# Phases whose reviewer MAP is narrower than the canonical five. Every other
# phase uses @REVIEW_LENSES; NO phase may map to an empty list — review_complete
# enforces that rather than trusting this comment.
# The MAPs are declared in:
#   .claude/skills/cwf-implementation-exec/SKILL.md   (five)
#   .claude/skills/cwf-testing-exec/SKILL.md          (two — this override)
#   .cwf/docs/skills/plan-review.md                   (five, fifth conditional)
# `our` for the same reason as @REVIEW_LENSES: unexported and outside the
# documented interface, but t/checkpoint-anchor.t must be able to `local` an
# empty entry to prove the empty-set guard actually fires.
our %PHASE_LENS_OVERRIDE = ( g => ['Security', 'Best-Practice'] );

my $ANCHOR_LOOSE_RE = qr/^- \*\*Review Anchor\*\*:/;

sub anchor_get {
    my ($file_path) = @_;
    my @lines = _read_lines($file_path);
    my ($sha, $why);
    my $loc = task_reference_locate(\@lines, $ANCHOR_LOOSE_RE);
    if (defined $loc->{cut}) {
        $why = $loc->{cut};
    }
    else {
        (undef, $sha) = find_field_line_lines(\@lines, $REF_SECTION_RE, $ANCHOR_KEY_RE);
    }
    return ($sha, $why) if wantarray;
    # Scalar (and void) context cannot carry $why, and undef there means "no
    # anchor" — the answer that widens the next changeset. Refuse instead.
    croak "anchor_get: $file_path: $why" if defined $why;
    return $sha;
}

=head2 baseline_get($a_plan_path)

    my ($sha, $why) = baseline_get($a_plan_path);   # list context
    my $sha         = baseline_get($a_plan_path);   # scalar: croaks on a cut-short section

Returns the C<**Baseline Commit**: E<lt>shaE<gt>> recorded in the task plan's
C<## Task Reference> section: the commit C<HEAD> pointed to when the task was created.
Modelled on C<anchor_get>, with the same section and key handling.

C<$why> is C<undef> with a sha; otherwise C<'absent'> (no such line in the section),
C<'malformed'> (a line whose value is not 40 lower-case hex digits, so it is never
handed to git), or the C<< <cut-short Task Reference> >> class, which scalar context
croaks on exactly as C<anchor_get> does. Absent and malformed return C<undef> in scalar
context: a caller for which the baseline is optional reads them as "none".

=cut

my $BASELINE_KEY_RE   = qr/^- \*\*Baseline Commit\*\*:\s*([0-9a-f]{40})\s*$/;
my $BASELINE_LOOSE_RE = qr/^- \*\*Baseline Commit\*\*:/;

sub baseline_get {
    my ($file_path) = @_;
    my @lines = _read_lines($file_path);
    my ($sha, $why);
    my $loc = task_reference_locate(\@lines, $BASELINE_LOOSE_RE);
    if (defined $loc->{cut}) {
        $why = $loc->{cut};
    }
    else {
        (undef, $sha) = find_field_line_lines(\@lines, $REF_SECTION_RE, $BASELINE_KEY_RE);
        $why = defined $loc->{in_idx} ? 'malformed' : 'absent' unless defined $sha;
    }
    return ($sha, $why) if wantarray;
    croak "baseline_get: $file_path: $why" if defined $loc->{cut};
    return $sha;
}

=head2 anchor_set($file_path, $sha)

Records C<$sha> as the C<**Review Anchor**> in C<$file_path>'s C<## Task Reference>
section. Replaces an existing entry B<in place>; appends after the section's last
field line when there is none.

B<Single-key replacement, never append.> Two C<**Review Anchor**:> lines would let a
first-wins reader and a last-wins reader pick different anchors — one of which
narrows the window further than the other, and neither of which is wrong on its own
terms.

Dies on a missing file or a file with no C<## Task Reference> section. Returns 1 when
the file was written, 0 when it already carried C<$sha>.

=cut

sub anchor_set {
    my ($file_path, $sha) = @_;

    die "anchor_set: invalid sha\n" unless defined $sha && $sha =~ /\A[0-9a-f]{40}\z/;

    return _task_reference_set($file_path, 'Review Anchor', $ANCHOR_KEY_RE,
                               $ANCHOR_LOOSE_RE, $sha);
}

=head2 reviewers_launched_get(\@lines)

Returns C<(\@canonical_lens_headings, $why)> for the C<**Reviewers launched**>
line in the already-slurped C<\@lines>. C<$why> is C<undef> when the line is usable
or absent, and otherwise names a failure B<class> — C<< <empty> >>,
C<< <unknown reviewer name> >>, C<< <outside Task Reference> >>,
C<< <cut-short Task Reference> >> (see C<anchor_get>; it takes priority over
C<< <outside Task Reference> >>, whose remedy differs) — never the offending text,
which is model-written markdown read by an agent.

Takes the lines rather than a path, like C<_collect_review_states> and
C<_disposition_state>, so the roster and the states are never judged from two
different reads of the file.

Returns B<canonical headings>, not the lowercase tokens it validates. The union in
C<review_complete> is keyed on headings; returning C<security> where the other
members are C<Security> would make every roster-bearing file read permanently
incomplete.

An absent line returns C<< ([], undef) >> — that is the normal state of every wf
file written before this field existed.

Exported, and B<takes lines where its C<anchor_get> / C<status_get> siblings take
a path> — the asymmetry is deliberate and is the point: the roster and the review
states must be judged from one read, not two.

=cut

sub reviewers_launched_get {
    my ($lines) = @_;

    # Both positions come from ONE fence-aware scan. A hand-rolled second walk
    # here was the defect: it had no ``` toggle, so a wf file quoting this field
    # in a fenced example — the shape the contract doc prints for agents to copy
    # — read as an out-of-section roster and stalled the phase forever.
    my $loc = task_reference_locate($lines, $ROSTER_LOOSE_RE);
    return ([], $loc->{cut}) if defined $loc->{cut};
    my ($in_idx, $out_idx) = @$loc{qw(in_idx out_idx)};

    unless (defined $in_idx) {
        # A roster line outside the section would otherwise read as ABSENT and
        # take the map alone. That is the degrade this field must not have, and
        # it is reachable by hand-edit.
        return ([], undef) unless defined $out_idx;
        return ([], '<outside Task Reference>');
    }

    chomp(my $line = $lines->[$in_idx]);
    my ($raw) = $line =~ /^- \*\*Reviewers launched\*\*:\s*(.*?)\s*\z/i;
    $raw //= '';

    return ([], '<empty>') if $raw eq '';

    my @canon;
    for my $tok (split /,/, $raw) {
        $tok =~ s/\A\s+//;
        $tok =~ s/\s+\z//;
        my $key = lc $tok;
        return ([], '<unknown reviewer name>') unless exists $lens_of{$key};
        push @canon, $lens_of{$key};
    }

    # `split /,/` drops trailing empty fields, so a value of `,` or `,,,` yields
    # NO fields at all and the loop above never runs. Without this the sub would
    # return the absent shape and the line would degrade to the map alone —
    # making malforming it the way to defeat it, which the contract forbids.
    return ([], '<empty>') unless @canon;

    return (\@canon, undef);
}

=head2 plan_review_header_get($content)

Returns C<($found_block, $run_key)> for the B<last> C<## Plan Review> block in
C<$content>. C<$found_block> is 1 when a block exists at all; C<$run_key> is the
value of its C<Run key:> line, or C<undef> when that line is absent or empty.

B<The two are returned separately because they mean different things.> No block
means this is the first round on the file; a block whose run key cannot be read
means a round happened and its identifier is unusable. Collapsing them into one
C<undef> would make a broken record indistinguishable from a first round, and the
first round is the benign one.

B<Backticks are stripped.> C<plan-review.md> writes C<< Run key: `<key>` >>, so an
accessor returning the raw line remainder fails every hex bound a caller applies —
every real round would degrade while synthetic un-backticked fixtures passed.

B<Takes content, not a path.> Its caller reads C<HEAD>'s copy of the plan file,
which never exists on disk. C<Plan revision reviewed:> is deliberately not
returned: nothing in C<.cwf/> or C<t/> reads it.

=cut

sub plan_review_header_get {
    my ($content) = @_;
    return (0, undef) unless defined $content && length $content;

    my @lines = split /^/, $content;
    my $fence = scalar fence_map(\@lines);
    my ($from, $to) = _last_plan_review_range(\@lines, $fence);
    return (0, undef) unless defined $from;

    for my $i ($from .. $to) {
        next if $fence->[$i];
        chomp(my $t = $lines[$i]);
        next unless $t =~ /^Run key:\s*(.+?)\s*$/;
        my $key = $1;
        $key =~ s/\A`\s*//;
        $key =~ s/\s*`\z//;
        return (1, length $key ? $key : undef);
    }
    return (1, undef);
}

=head2 plan_review_states_get($content)

Returns a hashref mapping canonical lens heading to
C<< { state => $token, report => $path_or_undef } >> for the B<last>
C<## Plan Review> block in C<$content>, or C<{}> when C<$content> carries no such
block.

A thin content-taking wrapper over C<_collect_review_states>, whose signature and
callers are untouched. It returns C<{}> for the C<exec> shape as well: a caller
asking for a plan block's states must not be handed a changeset record's, which
would let an exec phase's lens states decide a plan phase's dispositions.

=cut

sub plan_review_states_get {
    my ($content) = @_;
    return {} unless defined $content && length $content;

    my @lines = split /^/, $content;
    my ($shape, $states, $undecidable) = _collect_review_states(\@lines);
    return {} if defined $undecidable;    # unknown, never a partial map
    return {} unless defined $shape && $shape eq 'plan';
    return $states;
}

=head2 reviewers_launched_set($file_path, \@names)

Records the reviewer roster a phase's MAP actually launched as
C<**Reviewers launched**> in C<$file_path>'s C<## Task Reference> section, using
the same single-key replacement rule as C<anchor_set>.

B<The names are validated before the line is formed>, exactly as C<anchor_set>
validates its sha. C<\@names> comes from a harness-supplied skill variable, and a
name containing a newline would otherwise write a second physical line into
C<## Task Reference> — including a forged C<< - **Review Anchor**: <sha> >>.
Read-side validation cannot catch that, because the injected line is not the
roster line.

Emitted lowercase and B<without spaces> (C<security,best-practice>): the same
string is passed to C<security-review-classify --expect>, whose C<split /,/> does
not trim.

Dies on an empty list, on any name outside the lens vocabulary, and on a file with
no C<## Task Reference> section. Returns 1 when the file was written, 0 when it
already carried this roster.

=cut

sub reviewers_launched_set {
    my ($file_path, $names) = @_;

    croak 'reviewers_launched_set: reviewer list must be a non-empty arrayref'
        unless ref $names eq 'ARRAY' && @$names;

    my @canon;
    for my $name (@$names) {
        my $key = defined $name ? lc $name : '';
        $key =~ s/\A\s+//;
        $key =~ s/\s+\z//;
        # Names the vocabulary does not know are refused rather than passed
        # through: this is the write-side guard against injection, so it must
        # reject the whole call, not skip the element.
        croak 'reviewers_launched_set: unknown reviewer name'
            unless exists $lens_of{$key};
        push @canon, $key;
    }

    return _task_reference_set($file_path, 'Reviewers launched', $ROSTER_KEY_RE,
                               $ROSTER_LOOSE_RE, join(',', @canon));
}

=head2 phase_set_record_set($plan_path, \@names)

Records C<\@names> as the task's C<**Phase Set**> in C<$plan_path>'s
C<## Task Reference> section (Task 285), using the same single-key replacement
rule as C<anchor_set>. The one writer after creation: creation itself writes the
line through the template (C<template-copier-v2.1>'s C<phaseSet>); this serves the
C<record-phase-sets> migration and the test fixture.

The joined value is checked against C<$CWF::WorkflowFiles::PHASE_SET_KEY_RE>
before the line is formed, so this writer can produce only a line the reader
accepts, and a name carrying a newline cannot write a second line.

Dies on an empty list, on an invalid name, on a cut-short section, and on a file
with no C<## Task Reference> section. Returns 1 when written, 0 when unchanged.

=cut

sub phase_set_record_set {
    my ($plan_path, $names) = @_;

    croak 'phase_set_record_set: phase list must be a non-empty arrayref'
        unless ref $names eq 'ARRAY' && @$names;

    # Each NAME is checked on its own, \A...\z: the key regex's `,\s*`
    # separator would let a leading newline through, splitting the line.
    for my $name (@$names) {
        croak 'phase_set_record_set: invalid phase name'
            unless defined $name && $name =~ /\A[a-j]-[a-z-]+\.md\z/aa;
    }
    my $value = join ', ', @$names;
    croak 'phase_set_record_set: invalid phase name'
        unless "- **Phase Set**: $value" =~ $CWF::WorkflowFiles::PHASE_SET_KEY_RE;

    return _task_reference_set($plan_path, 'Phase Set',
                               $CWF::WorkflowFiles::PHASE_SET_KEY_RE,
                               $CWF::WorkflowFiles::PHASE_SET_LOOSE_RE, $value);
}

=head2 task_type_header_set($plan_path, $num, $type)

Writes the recorded-type header C<**Task**: $num ($type)> into a plan file that
has none (Task 286), directly after its first H1 line, followed by a blank line
unless the next line already is one. The template copier writes this header at
creation; this is the one writer after it, for the C<record-phase-sets> backfill.

Writes only when C<CWF::WorkflowFiles::recorded_phase_set> reports C<type_state>
C<absent>: any C<**Task**:> line before the first C<##>, well-formed or not, means
the file is never touched. All or nothing, through C<atomic_write_text> with
C<< mode => 'preserve' >>. The line is checked against
C<$CWF::WorkflowFiles::TASK_HEADER_RE> before it is written, so only a header the
reader accepts can be written. C<$num> is written as given: its one caller takes
it from the directory name, and the caller's read-back and C<CWF::TaskLayout>'s
number check both catch a wrong one.

Dies with C<[CWF] ERROR:> on an unsupported type, an invalid number, a header
already present, a file it cannot read, and a file with no H1 before its first
C<##> (C<no-title>). Returns 1 when written.

=cut

sub task_type_header_set {
    my ($plan_path, $num, $type) = @_;

    croak '[CWF] ERROR: task_type_header_set: unsupported task type'
        unless CWF::WorkflowFiles::is_supported_type($type);
    my $header = defined $num ? "**Task**: $num ($type)" : '';
    croak '[CWF] ERROR: task_type_header_set: invalid task number'
        unless $header =~ $CWF::WorkflowFiles::TASK_HEADER_RE;

    my $rec = CWF::WorkflowFiles::recorded_phase_set($plan_path);
    croak '[CWF] ERROR: task_type_header_set: plan file has a **Task**: header already, '
        . 'or cannot be read'
        unless $rec->{type_state} eq 'absent';

    my ($lines) = _read_normalised_for_write($plan_path);
    my ($fence) = fence_map($lines);
    my $h1;
    for my $h (@{ headings($lines, $fence) }) {
        last if $h->{level} >= 2;                    # the header region ends here
        if ($h->{level} == 1) { $h1 = $h; last }
    }
    # A Refusal of kind 'no-title', so a caller can skip the task by KIND rather
    # than by matching this text.
    _refuse('no-title', '[CWF] ERROR: task_type_header_set: no-title (no H1 before the first ##)')
        unless defined $h1;

    my $at = $h1->{idx};
    $lines->[$at] .= "\n" unless $lines->[$at] =~ /\n\z/;
    my $next = $lines->[ $at + 1 ];
    my @insert = ("$header\n");
    push @insert, "\n" unless defined $next && $next =~ /\A[ \t]*\n\z/;
    splice @$lines, $at + 1, 0, @insert;

    _write_normalised($plan_path, $lines);
    return 1;
}

=head2 review_complete($file_path, $repo_root, $phase_letter)

Returns true when every review lens C<$phase_letter>'s MAP declares — plus every
lens C<$file_path> actually records — is B<terminal>. This is the question
C<cwf-checkpoint-commit> must answer before it may advance the review anchor past a
phase.

C<$phase_letter> is B<required> and must match C<[a-j]>; anything else C<croak>s.
That is a caller-contract assertion, not a runtime condition: the letter is the
caller's own already-validated argument, and a phase cannot be judged against a
denominator without knowing which phase it is. It is unreachable from
C<cwf-checkpoint-commit>, which validates C<$letter> at parse time — but that
helper documents every failure in its anchor path as "a silent no-op or a warning,
never an exit", and a croak here would abort I<after> a successful commit. A second
caller must validate the letter itself or wrap the call in C<eval>.

B<Terminal is C<no findings> or C<findings>, and nothing else.> C<error>,
C<capture-absent>, a qualified C<< <token>: <reason> >>, an absent section, and
B<C<deferred>> are all incomplete. C<deferred> matters specifically: a
C<## Changeset Review — Code (Deferred)> section means the code was I<not> reviewed,
and it does not look like an error — omitting it from this list would drop unreviewed
code out of every later window, which is the one forbidden direction.

B<The denominator is a three-way union, and it can only widen>: the lens set the
phase's MAP declares (C<%PHASE_LENS_OVERRIDE>, defaulting to the canonical five),
plus the roster the phase recorded as C<**Reviewers launched**>, plus every lens
the record carries a section for. It is B<never> the sections present alone. A
lens that died before its section was written must read as a missing state, not as
an absent lens — which is exactly what the first two terms preserve.

Nothing here can shrink the denominator. That is the invariant: a window judged
too wide costs tokens, a window judged too narrow drops unreviewed content out of
every later reviewer's view.

The recorded roster is B<evidence of what ran>, written by
C<reviewers_launched_set> at MAP launch. A roster that is a strict subset of the
map changes nothing. An B<absent> line is the normal state of every wf file
written before this field existed and contributes nothing. An B<invalid> line —
empty, naming anything outside the lens vocabulary, or sited outside
C<## Task Reference> — is B<incomplete with a C<carp> diagnostic>, never a
degrade to the map alone: otherwise malforming the line would be the way to
defeat it. The diagnostic names the field and a failure I<class>, never the
offending text, because that text is model-written markdown and the sink is read
by an agent.

Two record shapes, because CwF does not have one:

=over 4

=item * B<plan shape> — the B<last> C<< ## Plan Review — <type> >> block, whose
C<< ### <Lens> Review >> subsections carry the states. A C<findings> lens must also
have its C<Report:> file on disk: the report is preserved for plan phases, so its
absence means the record outran what was kept.

=item * B<exec shape> — top-level C<< ## <Lens> Review >> sections. B<No disk
corroboration>: exec reports were scratch-only and never preserved, so requiring
one would make C<f> and C<g> permanently incomplete and every later window would
re-ship the whole implementation phase. The closed token set already carries that
signal — C<capture-absent> is non-terminal.

=back

A phase with no review concept at all (C<a>, C<e>, C<h>, C<i>, C<j>) keeps the
five-lens default and so is never complete, which is intent rather than a defect:
its content simply stays in the next window, and widening is the safe direction. A
recorded roster is not a back door out of that — the map is a union term, not a
default the roster replaces.

C<$repo_root> resolves C<Report:> pointers for the plan shape. Without it the plan
shape cannot be corroborated, so it reads incomplete.

=cut

sub review_complete {
    my ($file_path, $repo_root, $phase_letter) = @_;

    croak 'review_complete requires a phase letter a-j'
        unless defined $phase_letter && $phase_letter =~ /\A[a-j]\z/;

    return (_judge_round($file_path, $repo_root, $phase_letter))[0] eq ROUND_COMPLETE ? 1 : 0;
}

=head2 review_round_state($file_path, $repo_root, $phase_letter)

Returns the round's C<ROUND_*> classification — the taxonomy C<review_complete>
collapses into a boolean. Same arguments, same C<croak> contract.

C<ROUND_COMPLETE> is exactly C<review_complete>. The other four are the shapes of
its false, and they are not interchangeable:

=over 4

=item * C<ROUND_EVIDENCE_FREE> — a round B<was> launched and B<no> lens recorded a
terminal state. This is the condition that must stop a phase closing: the phase
produced no review evidence at all.

=item * C<ROUND_PARTIAL> — some evidence, not all of it. One terminal lens among
four C<capture-absent> is B<partial>, and closes. That is the requirement's scope
(a round that produced I<no> evidence, not one that produced I<poor> evidence),
stated here so a later reader does not "fix" it.

=item * C<ROUND_NONE> — no round was launched: neither a usable roster nor any
lens carrying a C<< **State**: >> line. C<a>, C<e>, C<h>, C<i> and C<j> reach this
for free, without a phase-set constant to maintain.

B<C<b>, C<c> and C<d> are deliberately not in that list, and the omission is
load-bearing.> A plan phase carries a C<< ## Plan Review — <type> >> block whose
lens sections hold real C<< **State**: >> lines, so it reaches a genuine round
state — commonly C<ROUND_COMPLETE> — and the review anchor advances past it.
Reading the list above as "every phase that runs no B<changeset> review" is the
available misreading, and it is wrong in the direction that matters: it makes a
plan phase look like it confers nothing, when in fact it is the reason the anchor
sits where it does by the time C<f> runs. (Recorded because CwF's own task 276 made
exactly this error while reasoning about what a recorded window start is. Task
numbers are per-project, so that is CwF's history, not a path to look up here.)

=item * C<ROUND_UNDECIDABLE> — the record cannot be read as a round: an empty or
unreadable file, an unclosed fence, a heading inside the review record, an
empty declared lens set, or an unusable roster. It B<gates>; a record that
cannot be parsed is not a clean one.

=back

=cut

sub review_round_state {
    my ($file_path, $repo_root, $phase_letter) = @_;

    croak 'review_round_state requires a phase letter a-j'
        unless defined $phase_letter && $phase_letter =~ /\A[a-j]\z/;

    return (_judge_round($file_path, $repo_root, $phase_letter))[0];
}

=head2 closure_refusal($file_path, $phase_letter)

The gate's answer: C<undef> when C<$phase_letter> may be closed, or one of the
C<REFUSAL_*> classes when it may not.

B<The order is the correctness argument>: the undecidable floor; then a
code-review disposition record that does not verify
(C<REFUSAL_DISPOSITION_UNVERIFIED>); then a verified C<(Halted)> record
(C<REFUSAL_CODE_REVIEW_HALTED>) B<whatever the round's shape>; then the
evidence-free floor; then the configured layer. A halt refuses in every round
because it is the bar itself — it barring only C<ROUND_COMPLETE> let a partial
round close over code no reviewer saw.

B<Context-sensitive return, deliberately.> In scalar context the class; in list
context C<($class, \%detail)>, where C<%detail> carries what a message needs and
a bare class cannot hold — the roster for C<REFUSAL_EVIDENCE_FREE>, the failure
class for C<REFUSAL_MARKER_UNUSABLE> and C<REFUSAL_DISPOSITION_UNVERIFIED>, the
lens and token for C<REFUSAL_CONFIGURED_STATE>. Both enforcement points take the list form; the
scalar form exists so a caller that only asks "may this close?" reads as one.
Note the consequence a dual-context return always has: C<my $c = closure_refusal(…)>
and C<my ($c) = closure_refusal(…)> agree, but C<return closure_refusal(…)> from
a list-context sub propagates the pair.

B<Two arguments, no C<$repo_root>> — unlike its C<review_complete> and
C<review_round_state> siblings. B<The FLOOR is root-independent>:
C<ROUND_EVIDENCE_FREE> is judged on bare C<%REVIEW_TERMINAL> membership, and the
fence, roster and marker classes do not consult a root either. So no argument any
caller could pass would change a floor refusal, and the parameter would be one
every caller must compute, one caller (C<cwf-set-status>) cannot compute without
a subprocess it does not otherwise need, and no caller can influence.

B<The configured layer above the floor is NOT root-independent>, and saying
otherwise would be false. C<_refuse_on_states> reaches C<load_config>, whose
search path ends in three B<cwd-relative> names pushed unconditionally — no git
root is required for them. So the strictness list is read from B<the process's
current directory>, which need not be a repository at all: any directory holding
a C<cwf-project.json> supplies it. C<cwf-set-status> is the reachable caller
exactly because it spawns no git, so given an absolute path it anchors itself
nowhere.

The direction is bounded: a wrong-source read can only B<lose> configured
strictness or B<add> a refusal from a stray file. It can never close a round the
floor would refuse. That is why this is characterised (C<t/closure-gate.t>,
TC-53) rather than guarded — but "the list comes from the process's cwd" is a
different statement from "may lose strictness", and it is the one that matters
when config tiering lands: design for I<any cwd>, not for
repository-to-repository trust.

The floor is unconfigurable: C<ROUND_EVIDENCE_FREE> and C<ROUND_UNDECIDABLE>
always refuse. Above it, C<< workflow.closure.refuse-on-states >> may add lens
states a project wants closure refused on — see C<_refuse_on_state>. A project
may only ever raise the strictness, never lower it.

B<The off-record evidence marker clears the C<evidence-free> floor case only.> A
configured-state refusal is deliberately not markable: the marker is a
self-certification, and letting it clear the owner's own configured strictness
would put that strictness back within reach of the thing it was set to constrain.

=cut

sub closure_refusal {
    my ($file_path, $phase_letter) = @_;

    my ($round, $lines, $states, $disposition, $undecidable) =
        _judge_round($file_path, undef, $phase_letter);

    # --- The floor -------------------------------------------------------
    if ($round eq ROUND_UNDECIDABLE) {
        # Both classes come from the SAME read the judgement used. Re-reading
        # the file to tell them apart would let the two answers disagree.
        return _refusal(REFUSAL_UNDECIDABLE_FENCE)
            if @$lines && (fence_map($lines))[1];
        # Script-built ("orphan-state at line N"), never file text, so safe to echo.
        return _refusal(REFUSAL_UNDECIDABLE_HEADING, {at => $undecidable})
            if defined $undecidable;
        # Everything else undecidable — an empty or unreadable file, an empty
        # declared lens set, an unusable roster — lands here. The message says
        # so rather than naming only the roster, which would send an operator
        # looking for a line that may not exist.
        return _refusal(REFUSAL_UNDECIDABLE_ROSTER);
    }

    # Nothing below may act on what an unverified record says, so it refuses
    # before its kind is consulted. An unverified `(Halted)` refuses here too;
    # only the diagnosis differs.
    return _refusal(REFUSAL_DISPOSITION_UNVERIFIED, {class => $disposition->{why}})
        if $disposition && !$disposition->{verified};

    # THE HALT REFUSES IN EVERY ROUND SHAPE. It used to be answered only inside
    # the evidence-free arm, so a halt beside earlier terminal lens sections read
    # PARTIAL and closed.
    return _refusal(REFUSAL_CODE_REVIEW_HALTED)
        if $disposition && $disposition->{kind} eq 'halted';

    if ($round eq ROUND_EVIDENCE_FREE) {
        my ($roster) = reviewers_launched_get($lines);    # same lines, no second read
        my ($value, $why) = off_record_evidence_get($lines);
        return _refusal(REFUSAL_EVIDENCE_FREE, {roster => $roster})
            unless defined $value;
        return _refusal(REFUSAL_MARKER_UNUSABLE, {class => $why}) if $why;
        # Bound to the file as it stood when the marker was recorded, so an edit
        # between marking and closing invalidates it. Friction in the safe
        # direction, and it makes a marker effectively single-use.
        return _refusal(REFUSAL_MARKER_UNUSABLE, {class => '<stale>'})
            unless substr($value, 0, 12) eq _marker_digest($lines);
        return _refusal(undef);
    }

    # --- The configured layer, above the floor ---------------------------
    my $listed = _refuse_on_states();
    return _refusal(undef) unless @$listed;

    # `deferred` and `waived` are never lens states: the over-cap disposition is
    # written under `## Changeset Review — Code (<Kind>)`, a heading that does
    # not end in " Review" and so is never collected as a lens. Without these
    # clauses the tokens are dead and the over-cap case — the one an operator
    # configuring them means — still closes.
    #
    # Each reads the VERIFIED record's kind, never a heading scan: an unverified
    # record has already refused above, and a halt has too, so neither token can
    # be asked about one.
    my $kind = $disposition ? $disposition->{kind} : '';
    for my $token (qw(deferred waived)) {
        next unless $kind eq $token && grep { $_ eq $token } @$listed;
        return _refusal(REFUSAL_CONFIGURED_STATE,
                        {token => $token,
                         where => '## Changeset Review — Code (' . ucfirst($token) . ')'});
    }

    # The domain is the recorded states of the union denominator — NEVER the
    # roster. A roster-scoped test would make a deleted `- **Reviewers
    # launched**:` line a silent off switch: an absent roster returns
    # `([], undef)`, the normal non-diagnostic state, so nothing else would fire.
    for my $lens (sort keys %$states) {
        my $state = $states->{$lens}{state};
        next unless defined $state;
        for my $token (@$listed) {
            next unless _state_matches($state, $token);
            return _refusal(REFUSAL_CONFIGURED_STATE, {token => $token, where => $lens});
        }
    }

    return _refusal(undef);
}

=head2 closure_refusal_explain($class, \%detail)

The body of the refusal message for C<$class>: what happened, and what the
operator can do about it. Each enforcement point supplies its own lead-in
("refusing to close C<f>", "refusing to set Finished on I<file>") and appends
this, so the two speak their own dialect while the B<remedy> — the part an
operator acts on — cannot drift between them.

What is never echoed: a marker's reason, and a lens's recorded qualifier. Both
are model-written text and the sink is read by an agent. What is always named:
the configured token and its key, which are owner-written config.

Returns a string ending in a newline. Never returns empty, for any class — an
empty C<warn> beside a correct exit code is the C<use constant> hash-key trap,
and it is indistinguishable from a silent success.

=cut

sub closure_refusal_explain {
    my ($class, $detail) = @_;
    $detail ||= {};

    # `CONSTANT() =>`, never a bare name: `use constant` names are inlined subs
    # and a bare one autoquotes to the literal NAME. That failure is silent.
    my %BODY = (
        REFUSAL_EVIDENCE_FREE() => sub {
            my $roster = $detail->{roster} || [];
            my $who = @$roster ? scalar(@$roster) . " launched reviewers ("
                               . join(',', map { lc } @$roster) . ')'
                               : 'the launched reviewers';
            return "the review round produced no evidence: all $who are non-terminal.\n"
                 . "  Why: read the last lines of .cwf/changeset-review-capture.log.\n"
                 . "  Then either re-run the review round, or ask the owner to record an\n"
                 . "  off-record evidence marker:\n"
                 . "  .cwf/scripts/command-helpers/cwf-mark-off-record-evidence"
                 . " --file=… --phase=… --reason=…\n";
        },
        REFUSAL_UNDECIDABLE_FENCE() => sub {
            return "the review round cannot be judged (undecidable-fence:"
                 . " an unclosed \`\`\` fence). Fix the file, then re-run.\n";
        },
        REFUSAL_UNDECIDABLE_ROSTER() => sub {
            return "the review round cannot be judged (undecidable-roster: the file is"
                 . " empty or unreadable,\n  or its **Reviewers launched** line is"
                 . " unusable). Fix the file, then re-run.\n";
        },
        REFUSAL_UNDECIDABLE_HEADING() => sub {
            my $at = $detail->{at} // '<unknown>';
            return "the review round cannot be judged (undecidable-heading: $at).\n"
                 . "  A heading inside the review record makes it unreadable as a"
                 . " round.\n  Fix the file, then re-run.\n";
        },
        REFUSAL_MARKER_UNUSABLE() => sub {
            my $why = $detail->{class} // '<unusable>';
            return "an off-record evidence marker is present but unusable ($why).\n"
                 . "  It is not being read as an exemption. A marker is bound to the file as\n"
                 . "  it stood when it was recorded, so any later edit invalidates it.\n";
        },
        # ADDRESSED TO A HUMAN, THROUGH AN AGENT. The reader of this message is
        # almost always a model, and the one thing it must not do is find a way
        # onward — so the message says plainly that going on is not available to
        # it, names the four things that ARE, and does not offer a diagnostic to
        # go and investigate. There is nothing wrong to find: the round did not
        # happen because the changeset was too large to review, which is a
        # decision, not a fault.
        REFUSAL_CODE_REVIEW_HALTED() => sub {
            return "code review is HALTED — a human needs to step in and take"
                 . " over here.\n"
                 . "  The changeset exceeded the review cap, so NO reviewer saw"
                 . " the code. This is\n"
                 . "  not a fault to diagnose and not a step to work around:"
                 . " the review process has\n"
                 . "  reached a point where a person has to decide what happens"
                 . " next.\n"
                 . "  Do NOT hand-roll a commit, re-run reviewers by hand, raise"
                 . " the cap, or judge\n"
                 . "  the code yourself. Put these four routes to the owner and"
                 . " wait:\n"
                 . "    review  — split the changeset and review the code for"
                 . " real, then --clear\n"
                 . "    waive   — accept the risk, with a stated reason"
                 . " (the anchor advances)\n"
                 . "    defer   — review it later in a smaller changeset"
                 . " (the anchor is held)\n"
                 . "    discuss — none of the above fits; the halt stands\n"
                 . "  .cwf/scripts/command-helpers/cwf-record-code-review-disposition"
                 . " --help\n"
                 . "  An off-record evidence marker does NOT clear this: it is for"
                 . " a round that\n"
                 . "  happened off the record, and this is a round that did not"
                 . " happen.\n";
        },
        # The class is from a closed set and is safe to echo; the record's text
        # is not, and is never read here.
        #
        # THE REMEDY IS PER CLASS, because two classes refuse the re-halt this
        # message would otherwise prescribe for them: the writers refuse a
        # duplicated section, and they refuse a path with no identity. "A
        # refusal whose advice cannot be followed teaches the reader to ignore
        # refusals" — the argument the halt's own class was given for.
        REFUSAL_DISPOSITION_UNVERIFIED() => sub {
            my $why = $detail->{class} // '<unverified>';
            my $remedy =
                  $why eq '<duplicated>'
                ? "  Two disposition sections in one file cannot be superseded:"
                . " remove the extra\n  section by hand, then re-halt.\n"
                : $why eq '<no identity>'
                ? "  This record's own path yields no task number and phase letter, so no"
                . " record\n  written here could verify and every writer refuses it."
                . " Remove the section by\n  hand, and move the file into a"
                . " <num>-<type>-<slug> task directory before recording\n"
                . "  a disposition against it.\n"
                : "  Record a fresh halt over it, which keeps it as unverified history,"
                . " then put\n  the routes to the owner:\n"
                . "  .cwf/scripts/command-helpers/cwf-record-code-review-disposition"
                . " --halt --file=…\n";
            return "the code-review disposition record does not verify ($why).\n"
                 . "  It was edited after it was recorded, or it was not written for"
                 . " this file — the\n"
                 . "  two cannot be told apart. It is not being read as a disposition"
                 . " at all.\n"
                 . $remedy
                 . "  An off-record evidence marker does NOT clear this refusal.\n";
        },
        REFUSAL_CONFIGURED_STATE() => sub {
            my $where = $detail->{where} // 'a review record';
            my $token = $detail->{token} // '?';
            return "$where recorded a state named in"
                 . " workflow.closure.refuse-on-states ($token).\n"
                 . "  Either act on that review state, or change the setting. An off-record\n"
                 . "  evidence marker does NOT clear this refusal.\n";
        },
    );

    my $body = $BODY{ $class // '' };
    return $body ? $body->() : "closure was refused (unrecognised class: "
                             . (defined $class ? $class : 'undef') . ").\n";
}

=head2 off_record_evidence_get(\@lines)

Returns C<($value, $why)> for the C<< **Off-record evidence** >> line in the
already-slurped C<\@lines>, exactly as C<reviewers_launched_get> does for the
roster — one fence-aware scan, and C<$why> naming a failure B<class>
(C<< <outside Task Reference> >>, C<< <empty> >>, C<< <malformed> >>,
C<< <cut-short Task Reference> >>), never the
offending text, which is model-written markdown read by an agent.

An absent marker returns a bare C<return>, so C<my ($v, $w) = ...> binds both to
C<undef> rather than to the C<(undef)>-is-true trap.

B<Scalar context returns the value>, deliberately, rather than being left
undefined. A bare two-element C<return> yields the LAST element in scalar context
— the C<$why> — so C<< my $m = off_record_evidence_get(…) >> would read a healthy
marker (C<$why> undef) as absent and a malformed one as present. A comment saying
"list context only" does not bind a caller; C<wantarray> does.

=cut

sub off_record_evidence_get {
    my ($lines) = @_;

    my $loc = task_reference_locate($lines, $MARKER_LOOSE_RE);
    return _marker(undef, $loc->{cut}) if defined $loc->{cut};
    my ($in_idx, $out_idx) = @$loc{qw(in_idx out_idx)};

    unless (defined $in_idx) {
        return unless defined $out_idx;
        return _marker(undef, '<outside Task Reference>');
    }

    chomp(my $line = $lines->[$in_idx]);
    my ($raw) = $line =~ /^- \*\*Off-record evidence\*\*:\s*(.*?)\s*\z/i;
    $raw //= '';

    return _marker(undef, '<empty>') if $raw eq '';
    # A digest with no reason after it is malformed, not empty: the reason is
    # the one field that makes the exemption auditable.
    return _marker(undef, '<malformed>') unless $raw =~ /\A[0-9a-f]{12} \S/;

    return _marker($raw, undef);
}

# The scalar-or-pair shape for off_record_evidence_get, in one place. Scalar
# context gets the VALUE — the answer to "is there a usable marker?" — never the
# $why, which is what a bare `return ($v, $w)` would hand it.
sub _marker {
    my ($value, $why) = @_;
    return wantarray ? ($value, $why) : $value;
}

=head2 off_record_evidence_set($file_path, $reason)

B<The digest is computed here, not passed in.> C<_task_reference_set> NORMALISES
line terminators on the way through, so a digest computed by the caller from its
own read describes the file B<before> that normalisation — and on a CRLF file the
marker would be stale the instant it was written. Computing it from the same
normalised lines the write is about to produce is the only shape in which a
freshly recorded marker is guaranteed to validate.

That costs one extra read of the file on the WRITE path. The "one read" rule this
module holds to is about the JUDGEMENT path, where two reads can disagree about
whether a phase may close; here both reads precede a write that has not happened
yet, and the second is the write's own.


Records C<< - **Off-record evidence**: <digest> <reason> >> in C<$file_path>'s
C<## Task Reference> section, under the same single-key replacement rule as
C<anchor_set> and C<reviewers_launched_set>.

B<The reason is validated before the line is formed.> C<_task_reference_set>
forms its line from the value verbatim and documents that it does not guard it,
so this is the caller-side guard it names. C<croak>s — refusing the whole call,
never sanitising — when C<$reason> contains a C0 control character, C<\x{2028}>
or C<\x{2029}>; matches C<< /\A- \*\*/ >>; has no non-whitespace character; or
exceeds 200 characters.

The newline case is the one that matters: a reason carrying C<\n> writes a second
physical line into C<## Task Reference>, and that line can be a forged
C<< - **Review Anchor**: <sha> >>. That advances the anchor past unreviewed
content, is invisible in the rendered document, and is unreachable by any
read-side check, because the injected line is not the marker line.

=cut

sub off_record_evidence_set {
    my ($file_path, $reason) = @_;

    _validate_reason($reason, 'off_record_evidence_set');

    my ($lines) = _read_normalised_for_write($file_path);
    my $digest = _marker_digest($lines);

    return _task_reference_set($file_path, 'Off-record evidence', $MARKER_KEY_RE,
                               $MARKER_LOOSE_RE, "$digest $reason");
}

=head2 The code-review disposition record

C<code_review_disposition_set($file_path, %args)> writes the
C<< ## Changeset Review — Code (Halted|Waived|Deferred) >> section that records
what happened to a changeset whose code portion was too large to review;
C<code_review_disposition_clear($file_path, %args)> discharges the bar when the
code was in fact reviewed, rewriting the section as C<(Reviewed)>.

B<Named arguments, not positional.> C<kind> is always required; C<window> is
required for the two routes and optional for C<halted>; C<reason> is required
for C<waived> and C<deferred>, B<refused> for C<halted>, and optional for
C<clear>. A conditionally-absent positional would be an C<undef> placeholder at
the most frequent call site, whose meaning is recoverable only by counting
commas.

B<There is no C<phase> argument, deliberately.> The phase letter has exactly one
authority — C<phase_letter_of> over the file's own basename — and it is the same
one the digest identity and C<code_review_disposition_get> already use. An
argument carrying a second copy was required and validated here for one release
and then never read, so it could disagree with the path and nothing noticed;
what it cost was the illusion of a check. Callers that want to assert which
phase they are writing into assert it about C<$file_path>, which is the value
that decides.

B<Refusals carry a structured kind, never a prose string.> The caller owes five
distinct exit codes and cannot get them by matching on wording that may change.
Every refusal C<die>s a C<CWF::TaskState::Refusal> whose C<kind> is one of:

=over 4

=item C<usage>

The call was wrong: an unknown kind, a malformed window, a window naming a phase
other than the file's own, a missing or rejected reason, a reason supplied for a
halt, or a path from which no record identity can be derived.

=item C<transition>

The call was well-formed but a disposition of a kind that may not be replaced by
this one is already recorded. Nothing is written and nothing is wrong.

=item C<io>

The write did not happen and the record is unchanged: an unreadable or
unwritable target, or a target the writer refuses to act on — more than one
disposition section present, or an existing record that does not verify.
Investigate; do not retry blindly.

=back

The object stringifies to its message, so an uncaught refusal still prints
usefully and C<< "$@" >> is unchanged for a caller that does not inspect it.

B<The digest binds the record to itself and to where it is.> It is taken over
the record's own lines — heading through the closing fence of its one fenced
block, minus the digest line — prefixed with the identity C<task E<lt>nE<gt> phase
E<lt>xE<gt>> derived from the file's path. Computed here, from the lines the write
is about to produce, and read back by the same locator. What that does and does
not detect is stated once, in C<.cwf/docs/skills/security-review.md> §
"What the record's binding detects".

=cut

{
    package CWF::TaskState::Refusal;

    use strict;
    use warnings;
    # Stringification so an UNCAUGHT refusal is still a legible die message and
    # `"$@"` keeps working for every caller that does not inspect the kind. A
    # bare blessed ref would print as CWF::TaskState::Refusal=HASH(0x…), which
    # is how a structured exception becomes worse than the string it replaced.
    use overload '""' => sub { $_[0]->{message} . "\n" }, fallback => 1;

    sub new     { my ($class, %a) = @_; return bless {%a}, $class }
    sub kind    { return $_[0]->{kind} }
    sub message { return $_[0]->{message} }
}

# The heading family. ONE pattern, used only by _disposition_locate, which every
# writer, the reader and the closure gate go through — so none of them can
# disagree about what a disposition section is or which kind it names.
#
# `/aai`: `/i` is kept for legacy records written in other cases, and `/aa` is
# what makes keeping it safe — without it a non-ASCII character case-folds onto
# an ASCII one (U+017F onto `s`), and `\b` is Unicode.
my $DISPOSITION_HEAD_RE =
    qr/\A\#\# Changeset Review\b.*\b(Halted|Waived|Deferred|Reviewed)\b/aai;

# The window record, anchored and whole-string.
#
# NOT a field-presence check. Per the design the window is transcribed verbatim
# by an agent out of terminal output and lands at column 0 inside a fenced block
# — so a value carrying a newline followed by a fence delimiter closes that fence
# early and returns the rest of the file to top level, which is the same
# fence-desynchronisation the reason guard exists to close. Anchoring with \A…\z
# (never \Z) refuses a trailing newline too. `/a`, so `\d` is ASCII: a count in
# Devanagari or fullwidth digits is not a count any consumer can compare.
#
# The phase field CAPTURES BY NAME, because it is the one field the record can be
# reconciled against something outside itself: the file's own basename. Named,
# not positional — `$+{phase}` still means the phase after someone adds a group
# for another field, where `$1` would silently become that other field. Both
# existing uses are boolean, so the capture costs them nothing.
my $WINDOW_RE = qr/\Awindow [0-9a-f]{40} phase (?<phase>[a-j]) production \d+ cap \d+ files \d+\z/a;

# The record's other two machine fields, read only from inside its fenced block.
my $DIGEST_LINE_RE     = qr/\Adigest ([0-9a-f]{12})\z/a;
my $SUPERSEDED_LINE_RE = qr/\Asuperseded (halted|waived|deferred|reviewed)( unverified)?\z/a;

# The kinds `set` writes. `reviewed` is written only by clear.
my %DISPOSITION_KIND = map { $_ => 1 } qw(halted waived deferred);

# Which existing kind may be replaced by which new kind.
#
# Changing an accepted risk into a postponement is a decision that deserves a
# human reading the record rather than a flag, which is why no route becomes
# another. `(Waived)` is never discharged, and clear leaves it in place.
#
# ANY RECORD MAY BECOME A HALT. Arriving at the strictest state can never be a
# fail-open, and the record it replaces is not lost: its kind is carried forward
# as a `superseded` line (see _disposition_carry). It is also the one way out of
# a record that does not verify, which is what makes refusing every other
# transition over such a record survivable.
#
# HALT -> HALT is the resume case: a halted phase picked up again re-runs the
# changeset helper, and if it breaches on a different anchor or production count
# the recorded window no longer describes the phase.
my %DISPOSITION_TRANSITION = (
    halted   => {halted => 1, waived => 1, deferred => 1, reviewed => 1},
    waived   => {halted => 1},
    deferred => {halted => 1, reviewed => 1},
    reviewed => {halted => 1},
);

# The two writers' argument sets, named ONCE each. The hash slice that unpacks
# them and the membership test that refuses the rest read the same list, so a key
# cannot be admitted by one and rejected by the other — the defect this pair of
# subs exists to stop being possible for `phase` is not worth reintroducing one
# level down as a regex alternation transcribed beside a `qw()`.
my @SET_ARGS   = qw(kind window reason);
my @CLEAR_ARGS = qw(reason);

# AN UNKNOWN ARGUMENT IS A REFUSAL, not a silent ignore. `phase` was required by
# `set` until it was found to be dead, and a caller still passing it is a caller
# built against the contract where it meant something — accepting and dropping it
# would let that caller believe a reconciliation is happening. The same goes for
# a typo: `windwo => $w` would otherwise record a halt with no window at all, and
# `resaon => $r` a route with no reason.
#
# `exists`, not truth: an explicit `window => undef` is a key the caller meant to
# pass, and it must reach the branch that decides what an absent window means
# rather than being confused with one nobody typed.
sub _refuse_unknown_args {
    my ($who, $args, $allowed) = @_;
    my %ok = map { $_ => 1 } @$allowed;
    my @unknown = grep { !$ok{$_} } sort keys %$args;
    _refuse(usage => "$who: unknown argument(s): @unknown") if @unknown;
    return;
}

sub code_review_disposition_set {
    my ($file_path, %args) = @_;

    my ($kind, $window, $reason) = @args{@SET_ARGS};
    _refuse_unknown_args('code_review_disposition_set', \%args, \@SET_ARGS);

    _refuse(usage => 'file path is required')
        unless defined $file_path && length $file_path;
    _refuse(usage => "kind must be one of: "
                   . join(', ', sort keys %DISPOSITION_KIND))
        unless defined $kind && $DISPOSITION_KIND{$kind};
    # THE WINDOW IS OPTIONAL FOR A HALT AND REQUIRED FOR EVERY ROUTE.
    #
    # The halt is the BAR, and a bar that cannot be recorded is not a bar. The
    # changeset helper emits no window record when it cannot derive a phase
    # letter, and an earlier revision made the window unconditional — which left
    # exactly that run unable to record its halt at all. That is a fail-open
    # reached through a different door than the one this task closes: a re-run
    # phase still carries its earlier round's terminal lens sections, so the
    # round is not evidence-free, an unrecorded halt reads ROUND_COMPLETE, and the
    # anchor advances over code no reviewer read. A halt with no window bars just as hard; it simply says
    # less, and the reader surfaces that as `<no window>`.
    #
    # The ROUTES still require one. A waiver or a deferral is a decision about a
    # measured window, and one recorded without the measurement is not auditable.
    #
    # The message does NOT echo the window. It is agent-transcribed text bound
    # for a file an agent reads, and the grammar is the whole diagnosis.
    my $window_phase;
    if (defined $window || $kind ne 'halted') {
        _refuse(usage => 'window does not match'
                       . ' `window <40-hex> phase <a-j> production <n> cap <n> files <n>`')
            unless defined $window && $window =~ $WINDOW_RE;
        $window_phase = $+{phase};
    }

    if ($kind eq 'halted') {
        # Not merely "ignored". A caller passing a reason to a halt has
        # misunderstood which record it is writing, and silently dropping the
        # text would leave it believing the halt carries it.
        _refuse(usage => 'a halt takes no reason') if defined $reason;
    }
    else {
        _validate_disposition_reason($reason, 'code_review_disposition_set');
    }

    my $lines = _disposition_read($file_path);
    _disposition_require_identity($file_path);

    # THE WINDOW'S PHASE FIELD IS RECONCILED AGAINST THE FILE. The window carries
    # a third copy of a fact the path and the digest identity already fix, and
    # for one release nothing compared it — so `window … phase a …` sealed into
    # `f-implementation-exec.md` verified clean, while
    # [On resume](../../docs/skills/security-review.md#on-resume) treats that
    # letter as one of the three machine facts a resume compares. There is one
    # authority for it and it is the basename; a window that disagrees describes
    # a different phase and is refused rather than recorded.
    #
    # AFTER the read and the identity check, not before: an unreadable or
    # identity-less target is an `io` refusal ("investigate; do not retry
    # blindly"), and reconciling first would relabel it `usage` ("fix the
    # invocation and retry") — advice that cannot succeed.
    #
    # The message names BOTH sides. A transcription error is the likely cause and
    # the operator needs to see which end is wrong.
    if (defined $window_phase) {
        my $file_phase = phase_letter_of(basename($file_path));
        _refuse(usage => "window names phase $window_phase but "
                       . basename($file_path) . ' is phase '
                       . (defined $file_phase ? $file_phase : '<none>'))
            unless defined $file_phase && $file_phase eq $window_phase;
    }

    my ($start, $end, $existing, undef, undef, $unclosed) =
        _disposition_locate($lines, $file_path);
    _disposition_require_closed_fence($unclosed, $file_path);

    my @superseded;
    if (defined $existing) {
        my $state = _disposition_state($lines, $file_path);
        # VERIFICATION GATES ACTING ON A RECORD, NOT REPLACING IT WITH A BAR.
        #
        # Every route is acting on what the record says, so it must be able to
        # trust it. A halt is not: it is the strictest state, so arriving at it
        # can never be a fail-open, and the record it replaces is not discarded
        # but kept — tagged `unverified` when it failed. That makes the halt the
        # route out of a legacy, edited or transplanted record, which every other
        # transition refuses to touch.
        _disposition_require_verified($state, $file_path) unless $kind eq 'halted';
        _refuse(transition =>
                "a '$existing' disposition is already recorded; it may not become"
              . " '$kind'")
            unless $DISPOSITION_TRANSITION{$existing}{$kind};
        @superseded = _disposition_carry($state);
    }

    # THE ORDER HERE IS THE CORRECTNESS. The section is placed FIRST, with a
    # placeholder digest, and sealed from where it then sits: the seal reads the
    # record back through the same locator the reader uses, so a writer and a
    # reader cannot compute over two different extents.
    my @section = _disposition_render(kind => $kind, window => $window,
                                      reason => $reason, superseded => \@superseded,
                                      digest => '0' x 12);
    _disposition_splice($lines, $start, $end, \@section);
    _disposition_seal($lines, $file_path);

    eval { _write_normalised($file_path, $lines); 1 }
        or _refuse(io => "cannot write $file_path");

    return 1;
}

=head2 code_review_disposition_get($file_path)

What C<$file_path> records about its code review, for a reader that has to
B<surface> it rather than act on it. Returns C<undef> when the file carries no
disposition at all, otherwise a hashref:

    { kind       => 'halted'|'waived'|'deferred'|'reviewed'|undef,
      window     => <the window record>|undef,
      phase      => <the path's phase letter>|undef,
      why        => <a class>|undef,
      verified   => 1|0,
      superseded => [ { kind => <kind>, verified => 1|0 }, ... ] }

B<An unparsable or unverified section is reported AS such, never skipped.>
Silent omission is the failure that matters for a surfacing feature: a waiver
that does not appear in the retrospective has, for every practical purpose, not
been recorded. C<why> names a B<class> — C<< <unreadable> >>,
C<< <duplicated> >>, C<< <no identity> >>, C<< <no digest> >>,
C<< <malformed> >>, C<< <digest mismatch> >> (each with C<verified> 0), or
C<< <no window> >> (informational) — and never the offending text, which is
model-written markdown read by an agent. B<No reason text is ever returned>, so
no projection of this value can carry one.

C<phase> comes from the path, not from the record: the digest binds the record
to its path, so a verified record's phase is the path's by construction. Every
C<superseded> entry of an unverified record is C<verified> 0, whatever it says.

=cut

sub code_review_disposition_get {
    my ($file_path) = @_;

    # A file that is not there carries no disposition; a file that IS there and
    # cannot be read is a diagnostic. _read_lines returns the empty list for
    # both, so the two are separated before it is called rather than after.
    return undef unless -e $file_path;
    return undef if -z _;

    my @lines = _read_lines($file_path);
    return {kind => undef, window => undef, phase => phase_letter_of(basename($file_path)),
            why => '<unreadable>', verified => 0, superseded => []}
        unless @lines;

    my $state = _disposition_state(\@lines, $file_path) or return undef;
    return {map { $_ => $state->{$_} } qw(kind window phase why verified superseded)};
}

=head2 code_review_disposition_clear($file_path, %args)

Discharges a C<(Halted)> or C<(Deferred)> bar — the review route, taken when the
code was reviewed after all — by rewriting the section as C<(Reviewed)>. Returns 1
if it discharged one, 0 if there was no record or the record is a waiver. An
optional C<reason> is validated as C<set> validates one.

B<A discharge leaves a record.> Removing the section left nothing to say the
phase had ever been halted. C<(Reviewed)> is not evidence of review — the lens
sections are — so the round judges it exactly as it would a file with no record.

B<A C<(Waived)> section is never discharged>, and its presence is not an error. A
waiver is an accepted risk that must survive the review recorded alongside it,
or the waiver rate stops being honest. A second discharge is a C<transition>
refusal.

=cut

sub code_review_disposition_clear {
    my ($file_path, %args) = @_;

    _refuse(usage => 'file path is required')
        unless defined $file_path && length $file_path;
    # The same guard its sibling carries, for the same reason: `clear($p,
    # resaon => …)` would otherwise record no reason at all, and an old-contract
    # `clear($p, phase => 'f')` would be accepted where the identical call to
    # `set` is refused.
    _refuse_unknown_args('code_review_disposition_clear', \%args, \@CLEAR_ARGS);
    my $reason = $args{reason};
    _validate_disposition_reason($reason, 'code_review_disposition_clear')
        if defined $reason;

    my $lines = _disposition_read($file_path);
    _disposition_require_identity($file_path);
    my ($start, $end, $existing, undef, undef, $unclosed) =
        _disposition_locate($lines, $file_path);
    _disposition_require_closed_fence($unclosed, $file_path);

    return 0 unless defined $existing;

    # BEFORE the waiver short-circuit, not after. A record whose heading has been
    # edited from `(Halted)` to `(Waived)` would otherwise be honoured as a
    # waiver and silently left in place — the bar removed by editing the word
    # rather than by reviewing the code.
    my $state = _disposition_state($lines, $file_path);
    _disposition_require_verified($state, $file_path);
    return 0 if $existing eq 'waived';
    _refuse(transition =>
            "a '$existing' disposition is already recorded; it may not become"
          . " 'reviewed'")
        unless $DISPOSITION_TRANSITION{$existing}{reviewed};

    my @section = _disposition_render(kind => 'reviewed', window => $state->{window},
                                      reason => $reason,
                                      superseded => [_disposition_carry($state)],
                                      digest => '0' x 12);
    _disposition_splice($lines, $start, $end, \@section);
    _disposition_seal($lines, $file_path);
    eval { _write_normalised($file_path, $lines); 1 }
        or _refuse(io => "cannot write $file_path");

    return 1;
}

=head1 PRIVATE FUNCTIONS

=cut

# Every refusal in the disposition path goes through here, so there is exactly
# one place a kind can be spelled and exactly one shape a caller has to catch.
sub _refuse {
    my ($kind, $message) = @_;
    die CWF::TaskState::Refusal->new(kind => $kind, message => $message);
}

sub _disposition_read {
    my ($file_path) = @_;
    my $lines = eval { (_read_normalised_for_write($file_path))[0] };
    unless (defined $lines) {
        my $err = $@ || "cannot read $file_path";
        $err =~ s/\s+\z//;
        _refuse(io => $err);
    }
    return $lines;
}

# ($start, $end, $kind, $why, $fence, $unclosed) for the file's one disposition
# section. The fence map is returned so the block inside the section is found
# from the SAME map, never a second fence scan.
#
# THE ONE PLACE A DISPOSITION SECTION IS FOUND, for the writers, the reader and
# the closure gate alike. $soft selects what a fault does, and nothing else: a writer must refuse
# (it is about to change the file), while a reader must SURFACE the fault as a
# class — silent omission is the failure that matters for a surfacing feature.
# Two locators differing only in that would drift, which is the same defect
# $DISPOSITION_HEAD_RE's own comment exists to prevent one level up.
#
# MORE THAN ONE IS REFUSED. Picking one silently is the failure that matters
# here too: a second section is exactly how a forged disposition would sit beside
# a real one, and whichever the writer chose, some reader keying on the other
# would disagree with it.
#
# Extent comes from CWF::MarkdownParser::section_bounds — the one section rule —
# so the fenced window block inside the section is not mistaken for its end.
sub _disposition_locate {
    my ($lines, $file_path, $soft) = @_;

    my ($fence, $unclosed) = fence_map($lines);
    my @heads;
    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);
        push @heads, [$i, lc $1] if $t =~ $DISPOSITION_HEAD_RE;
    }

    return (undef, undef, undef, undef, $fence, $unclosed) unless @heads;
    if (@heads > 1) {
        return (undef, undef, undef, '<duplicated>', $fence, $unclosed) if $soft;
        _refuse(io => scalar(@heads) . " code-review disposition sections in"
                    . " $file_path; exactly one is expected. A duplicated record"
                    . " cannot be superseded: remove the extra section by hand,"
                    . " then re-halt");
    }

    my ($start, $end) =
        CWF::MarkdownParser::section_bounds($lines, $DISPOSITION_HEAD_RE, $fence);
    return ($start, $end, $heads[0][1], undef, $fence, $unclosed);
}

# A line's text without its terminator, CR included. The digest and every field
# match go through this, so a file whose terminators were rewritten reads the
# same, and a closing fence that gained a terminator on an append hashes the same.
sub _disposition_text {
    my ($line) = @_;
    $line =~ s/\x0D?\n\z//;
    return $line;
}

# The task number of the directory a file sits in — the FULL dotted number — or
# undef. The one checked reader of it: _wf_file_task_num and the record identity
# both call this rather than parsing the directory name themselves.
sub _task_num_of_path {
    my ($file_path) = @_;
    return undef unless defined $file_path;
    # parse_dirname owns the `<num>-<type>-<slug>` grammar, and its own comment
    # records why: "a third reader in a third file is exactly what D6 of Task 265
    # removed". An inline regex here would have been that reader. Only $num is
    # consumed, so parse_dirname's wider `\w+` type class changes no answer.
    require CWF::TaskPath;
    my ($num) = CWF::TaskPath::parse_dirname(basename(dirname($file_path)));
    return undef unless defined $num && $num =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa;
    return $num;
}

# `task <n> phase <x>` for a wf file, or undef.
#
# FROM THE PATH ALONE, so the writer, the reader and the gate cannot disagree
# about it, and nothing in the file can change it. rel2abs first, so a relative
# `./f-….md` does not yield `.` as its task directory — and not abs_path, so a
# symlinked task directory keeps its own name. No anchor sha: that changes as the
# phase proceeds, and an honest record must survive it.
sub _disposition_identity {
    my ($file_path) = @_;
    return undef unless defined $file_path && length $file_path;
    my $abs    = File::Spec->rel2abs($file_path);
    my $num    = _task_num_of_path($abs);
    my $letter = phase_letter_of(basename($abs));
    return undef unless defined $num && defined $letter;
    return "task $num phase $letter";
}

# The section's fenced block and its digest line, found in the locator's fence
# map. Returns a hashref:
#   runs   => [[$open, $close], ...]   every fenced run in the section
#   open, close, digest                indices, when the record is well formed
#   why    => '<no digest>' | '<malformed>' | undef
#
# EXACTLY ONE BLOCK, HOLDING EXACTLY ONE DIGEST LINE. No block, an unclosed one,
# or no digest line inside it is `<no digest>` — a truncated record lands here.
# More than one block, or more than one digest line anywhere in the section, is
# `<malformed>`: a second block is where a forged field would sit beside an
# honest record, and choosing one of them is how two readers come to disagree.
sub _disposition_block {
    my ($lines, $start, $end, $fence, $unclosed) = @_;

    my (@runs, $open);
    for my $i ($start .. $end) {
        if ($fence->[$i]) { $open //= $i; next }
        push @runs, [$open, $i - 1] if defined $open;
        undef $open;
    }
    # A run still open at the section's end is closed only if the file's fence
    # is: an unclosed fence runs to EOF, which is also where the section ends.
    my $dangling = defined $open && $unclosed;
    push @runs, [$open, $end] if defined $open;

    my @digest = grep { _disposition_text($lines->[$_]) =~ $DIGEST_LINE_RE }
                 $start .. $end;

    my %r = (runs => \@runs);
    return {%r, why => '<no digest>'} if !@runs || $dangling || !@digest;
    return {%r, why => '<malformed>'} if @runs > 1 || @digest > 1;
    my ($o, $c) = @{ $runs[0] };
    return {%r, why => '<no digest>'} unless $digest[0] > $o && $digest[0] < $c;
    return {%r, open => $o, close => $c, digest => $digest[0], why => undef};
}

# The disposition digest: sha256 over the identity and the record's own lines —
# heading through the block's closing fence — minus the digest line, which
# cannot hash itself. First 12 hex.
#
# RECORD-SCOPED, not whole-document: the whole-document form made every honest
# record stale on the next edit anywhere in the file. The record's own closing
# fence ends the scope, so a line inserted between the heading and the block
# stays in it, and nothing after the block is.
#
# TERMINATOR-NORMALISED: each line's terminator is removed and the lines joined
# with "\n". _disposition_splice moves a file's missing final terminator onto the
# section's last line — the closing fence — so an append would otherwise change
# the fence's bytes and break an honest record.
#
# NAMED, CHECKED ARGUMENTS. A missing `identity` hashing as empty would silently
# re-admit a transplanted record, which is the attack this exists to detect — so
# the check is here, not only in the callers.
sub _disposition_digest {
    my ($lines, %args) = @_;
    _disposition_check_args('_disposition_digest', \%args,
                            [qw(start end skip identity)], []);

    # EACH PIECE ENCODED ON ITS OWN, never the joined buffer. The lines may be
    # bytes (a read inside this module) while the identity carries the UTF-8
    # flag (a path from @ARGV under -CA): joining them first upgrades the bytes
    # as Latin-1, and the em dash in the heading is then hashed double-encoded —
    # so the same record verifies in one process and not in another.
    my $buf = join "\n",
              map  { my $s = $_; utf8::encode($s) if utf8::is_utf8($s); $s }
              $args{identity},
              map  { _disposition_text($lines->[$_]) }
              grep { $_ != $args{skip} } $args{start} .. $args{end};
    return substr(sha256_hex($buf), 0, 12);
}

# Croak on a missing required argument or on any argument not named.
sub _disposition_check_args {
    my ($who, $args, $required, $optional) = @_;
    my %known   = map { $_ => 1 } @$required, @$optional;
    my @unknown = grep { !$known{$_} } sort keys %$args;
    croak "$who: unknown argument(s): @unknown" if @unknown;
    my @missing = grep { !defined $args->{$_} } @$required;
    croak "$who: missing argument(s): @missing" if @missing;
    return;
}

# The ONE judgement of a file's disposition record: locate, verify, extract.
# Returns undef when the file carries no disposition section, otherwise a
# hashref {kind, why, verified, window, phase, superseded}.
#
# Every point of reliance goes through this — closure_refusal and _judge_round
# through _judge_round's fourth value, the writers and the reader directly — so
# none of them re-derives from a heading scan what the record says, and none can
# forget to verify it.
#
# `why` is decided in one order, first match wins, and every class but
# <no window> sets `verified` to 0. CONSUMERS READ `verified`, never `why`, so
# the failure/informational split lives here and nowhere else. (<unreadable> is
# the reader's, the only caller that can meet a file it could not read.)
#
# Fields come only from inside the block, each by an anchored pattern: the
# reason sits outside it, so no reason text can be taken for a field.
sub _disposition_state {
    my ($lines, $file_path) = @_;

    my $phase = defined $file_path ? phase_letter_of(basename($file_path)) : undef;
    my ($start, $end, $kind, $why, $fence, $unclosed) =
        _disposition_locate($lines, $file_path, 1);
    return {kind => undef, why => $why, verified => 0, window => undef,
            phase => $phase, superseded => []}
        if $why;
    return undef unless defined $kind;

    my $block = _disposition_block($lines, $start, $end, $fence, $unclosed);

    my ($window, @superseded);
    for my $run (@{ $block->{runs} }) {
        for my $i ($run->[0] .. $run->[1]) {
            my $t = _disposition_text($lines->[$i]);
            $window //= $t if @{ $block->{runs} } == 1 && $t =~ $WINDOW_RE;
            next unless $t =~ $SUPERSEDED_LINE_RE;
            my ($was, $tagged) = ($1, defined $2);
            # The untagged form names a ROUTE; a halt or a discharge superseded
            # while verified leaves no line, so an untagged one is not grammar.
            next unless $tagged || $was eq 'waived' || $was eq 'deferred';
            push @superseded, [$was, $tagged];
        }
    }

    my $identity = _disposition_identity($file_path);
    my $fail = !defined $identity ? '<no identity>' : $block->{why};
    unless ($fail) {
        my ($recorded) = _disposition_text($lines->[ $block->{digest} ]) =~ $DIGEST_LINE_RE;
        $fail = '<digest mismatch>'
            unless $recorded eq _disposition_digest($lines,
                                                    start    => $start,
                                                    end      => $block->{close},
                                                    skip     => $block->{digest},
                                                    identity => $identity);
    }
    my $verified = $fail ? 0 : 1;

    return {
        kind       => $kind,
        why        => $fail // (defined $window ? undef : '<no window>'),
        verified   => $verified,
        window     => $window,
        phase      => $phase,
        superseded => [map { {kind => $_->[0], verified => ($verified && !$_->[1]) ? 1 : 0} }
                       @superseded],
    };
}

# An unclosed fence masks every line after it, so the locator sees no heading:
# the section would be appended INSIDE the fence, where no reader will find it.
# Refused here, in the words the closure gate uses for the same file, rather
# than left to _disposition_seal's croak, which reports a module defect and
# names the wrong thing.
sub _disposition_require_closed_fence {
    my ($unclosed, $file_path) = @_;
    return 1 unless $unclosed;
    _refuse(io => "$file_path ends inside an unclosed ``` fence"
                . " (undecidable-fence); a record written now would be fenced"
                . " and unreadable. Close the fence, then record the disposition");
}

# Refused because the record such a write produced could never verify.
sub _disposition_require_identity {
    my ($file_path) = @_;
    return 1 if defined _disposition_identity($file_path);
    _refuse(usage => "no record identity can be derived from $file_path: it must be"
                   . " a phase file inside a <num>-<type>-<slug> task directory");
}

# Without this the digest is decorative and the documentation would claim a
# binding nothing enforces.
sub _disposition_require_verified {
    my ($state, $file_path) = @_;
    return 1 if $state && $state->{verified};
    my $why = $state ? $state->{why} : '<unverified>';
    _refuse(io => "the code-review disposition in $file_path does not verify ($why):"
                . " it was edited after it was recorded, or was not written for this"
                . " file. Record a fresh halt over it (--halt), then take a route");
}

# The `superseded` lines a rewrite over $state carries forward.
#
# EVERY rewrite carries every well-formed line forward — which is what makes
# waive -> halt -> discharge -> halt still report the waiver. A halt or a
# discharge superseded while verified adds no line: neither is a decision anyone
# needs reported. Nothing an unverified record said can be vouched for, so its
# own kind and every line it carried are tagged. Tagging is idempotent because
# the lines are rendered from the parsed entries rather than copied.
sub _disposition_carry {
    my ($state) = @_;
    my @out = map { "superseded $_->{kind}" . ($_->{verified} ? '' : ' unverified') }
              @{ $state->{superseded} };
    if (!$state->{verified}) {
        push @out, "superseded $state->{kind} unverified";
    }
    elsif ($state->{kind} eq 'waived' || $state->{kind} eq 'deferred') {
        push @out, "superseded $state->{kind}";
    }
    return @out;
}

# The disposition-local reason checks, shared by set and clear.
#
# _validate_reason holds only the rules every reason-taking writer shares; these
# are the ones THIS sink adds, because the reason is written on its own line at
# column 0 in a markdown document. A value that opens a fence, a heading or a
# bold run is structure rather than data, and one beginning with a field name
# would read as a field to anything that forgot the fields live in the block.
sub _validate_disposition_reason {
    my ($reason, $who) = @_;
    eval { _validate_reason($reason, $who); 1 }
        or do {
            my $err = $@ || 'reason rejected';
            $err =~ s/\s+\z//;
            _refuse(usage => $err);
        };
    _refuse(usage => 'reason may not open a fenced block')
        if CWF::MarkdownParser::fence_opener($reason);
    _refuse(usage => 'reason may not begin with a heading marker')
        if $reason =~ /\A[ ]{0,3}\#/;
    _refuse(usage => 'reason may not begin with a bold run')
        if $reason =~ /\A[ ]{0,3}\*\*/;
    _refuse(usage => 'reason may not begin with `window ` or `digest `, the'
                   . " record's field names")
        if $reason =~ /\A[ ]{0,3}(?:window|digest) /a;
    return 1;
}

# The section's lines, terminator-carrying, in the shape c-design-plan.md fixes.
# NAMED, CHECKED ARGUMENTS: `kind` and `digest` required; `window`, `reason` and
# `superseded` optional. No phase line: the phase is the path's, and a rendered
# copy would be a second source that could disagree with it.
sub _disposition_render {
    my (%args) = @_;
    _disposition_check_args('_disposition_render', \%args,
                            [qw(kind digest)], [qw(window reason superseded)]);
    my ($kind, $window, $reason) = @args{qw(kind window reason)};

    my @out = ("## Changeset Review — Code (" . ucfirst($kind) . ")\n",
               "\n",
               "**State**: $kind\n",
               "\n");
    push @out, "$reason\n", "\n" if defined $reason;
    # The block is emitted even with no window, carrying the digest alone. A
    # halt recorded on a run that could not measure its own window still binds
    # to the file it sits in, and the reader reports the absence as `<no window>`
    # rather than as no record — which is the difference between a bar that says
    # less and no bar at all.
    push @out, "```text\n";
    push @out, "$window\n" if defined $window;
    push @out, "$_\n" for @{ $args{superseded} || [] };
    push @out, "digest $args{digest}\n", "```\n";
    return @out;
}

# Replace [$start..$end] with @$section, or append the section at end of file
# when there is none. An empty @$section is a removal. Returns the index the
# section now begins at (undef for a removal).
#
# The end-of-file append MOVES the file's missing-final-terminator state onto
# the new last line rather than welding two lines together, for the same reason
# _task_reference_set does: _write_normalised joins with ''.
sub _disposition_splice {
    my ($lines, $start, $end, $section) = @_;

    if (defined $start) {
        splice @$lines, $start, $end - $start + 1, @$section;
        return @$section ? $start : undef;
    }
    return undef unless @$section;

    if (@$lines) {
        if ($lines->[-1] !~ /\n\z/) {
            $lines->[-1] .= "\n";
            $section->[-1] =~ s/\n\z//;
        }
        push @$lines, "\n" unless $lines->[-1] =~ /\A\s*\z/;
    }
    my $at = scalar @$lines;
    push @$lines, @$section;
    return $at;
}

# Write the real digest into the placed record, found by the SAME locator and
# block rule the reader uses, so the seal and the verification are one
# computation read from one extent.
#
# A placed record the reader could not verify is THIS MODULE'S invariant, not a
# caller's misuse, so these die rather than croak: croak reports the caller's
# frame, which sends a reader to the call site instead of to the disagreement
# between the splice, the locator and the block rule that actually fired. The
# write they precede never happens.
sub _disposition_seal {
    my ($lines, $file_path) = @_;

    my ($start, $end, undef, undef, $fence, $unclosed) =
        _disposition_locate($lines, $file_path);
    die "_disposition_seal: no disposition record to seal in $file_path\n"
        unless defined $start;
    my $block = _disposition_block($lines, $start, $end, $fence, $unclosed);
    die "_disposition_seal: the placed record is not sealable ($block->{why})\n"
        if $block->{why};
    my $identity = _disposition_identity($file_path);
    die "_disposition_seal: no record identity for $file_path\n"
        unless defined $identity;

    # The digest line is never the last of the section (the closing fence is),
    # so its terminator is not the one an end-of-file append may have moved.
    $lines->[ $block->{digest} ] = 'digest '
        . _disposition_digest($lines, start => $start, end => $block->{close},
                              skip => $block->{digest}, identity => $identity)
        . "\n";
    return;
}

# The reason guard, shared verbatim by both writers that accept an
# operator-written reason.
#
# IT TAKES NO SINK PARAMETER, and that is the design rather than an omission.
# There are two sinks, which is one short of the point at which a table of
# per-sink rules earns its keep, and parameterising by sink would put each
# sink's grammar one indirection away from the writer that governs it. With no
# sink argument, "the existing writer's behaviour is unchanged" is true by
# construction instead of by assertion — there is no branch that could take the
# wrong arm. A sink with extra rules composes them at its own call site, where
# its grammar is actually known.
#
# $who names the calling writer FOR THE MESSAGE ONLY. It selects nothing.
sub _validate_reason {
    my ($reason, $who) = @_;

    croak "$who: reason is required"
        unless defined $reason;
    # One anchored class covers the line-forging case (\n, \r), the ANSI-escape
    # variants (\e) and the Unicode line/paragraph separators in one stroke.
    croak "$who: reason contains a control character"
        if $reason =~ /[\x00-\x1f\x7f\x{2028}\x{2029}]/;
    croak "$who: reason may not look like a Task Reference key"
        if $reason =~ /\A- \*\*/;
    croak "$who: reason must not be blank"
        unless $reason =~ /\S/;
    croak "$who: reason exceeds 200 characters"
        if length($reason) > 200;

    return 1;
}

sub _read_lines {
    my ($file_path) = @_;
    open my $fh, '<', $file_path or return ();
    my @lines = <$fh>;
    close $fh;
    return @lines;
}

# The round taxonomy, in one walk. Returns ($round, \@lines, \%states,
# $disposition) so that closure_refusal can consult the marker, the fence, the
# recorded states and the disposition record from the SAME read that produced the
# judgement. Two reads is the defect this shape exists not to introduce: they can
# disagree, and the disagreement is invisible.
#
# $disposition is _disposition_state's answer, computed right after the fence
# check and returned on EVERY later path — including the empty-lens-set,
# unusable-roster and ROUND_NONE returns. Computed beside the tally instead, those
# shapes would carry no disposition, and a halt on a phase with no roster and no
# lens states would close.
#
# ORDER IS THE CORRECTNESS ARGUMENT, and each step is load-bearing:
#
#   1. the phase letter is a caller-contract assertion, so it croaks;
#   2. an empty or unreadable file is UNDECIDABLE, not clean. `_read_lines`
#      returns () for empty, missing and unreadable alike, so this one branch is
#      the gate's answer to "the wf file could not be read" — it must gate;
#   3. an unclosed fence means every review record after it reads as fenced, so
#      the file would judge as "no record at all" rather than "unreviewed";
#   4. the empty declared lens set. This guard is NOT subsumed by the tally: with
#      an empty override and terminal sections, %want would be keys %$states,
#      $full would equal $seen, and the round would newly read COMPLETE — the
#      worst reachable value. It runs BEFORE the launch test so it fires whatever
#      shape the file has;
#   5. an unusable roster is UNDECIDABLE with a diagnostic, never a degrade to
#      the map alone: otherwise malforming the line would be the way to defeat it.
#
# Only then the launch test, and only then the tally.
sub _judge_round {
    my ($file_path, $repo_root, $phase_letter) = @_;

    croak '_judge_round requires a phase letter a-j'
        unless defined $phase_letter && $phase_letter =~ /\A[a-j]\z/;

    my @lines = _read_lines($file_path);
    return (ROUND_UNDECIDABLE, \@lines, {}) unless @lines;
    return (ROUND_UNDECIDABLE, \@lines, {}) if (fence_map(\@lines))[1];

    my $disposition = _disposition_state(\@lines, $file_path);
    my ($shape, $states, $undecidable) = _collect_review_states(\@lines);

    # Before the roster and the launch test: an inserted heading must not reach
    # the roster-less ROUND_NONE path or the partial path, both of which close.
    if (defined $undecidable) {
        carp "review round: a heading inside the review record in $file_path makes it"
           . " unreadable: $undecidable";
        return (ROUND_UNDECIDABLE, \@lines, $states, $disposition, $undecidable);
    }

    # `//`, not `||`: behaviourally identical today, but it is what makes a
    # future empty entry take the guard below instead of silently falling back
    # to the five-lens default.
    my $expected = $PHASE_LENS_OVERRIDE{$phase_letter} // \@REVIEW_LENSES;
    return (ROUND_UNDECIDABLE, \@lines, $states, $disposition) unless @$expected;

    my ($recorded, $why) = reviewers_launched_get(\@lines);
    if ($why) {    # $why is a CLASS, never the offending text
        carp "review round: unusable **Reviewers launched** line in $file_path: $why";
        return (ROUND_UNDECIDABLE, \@lines, $states, $disposition);
    }

    # A phase bears a round when the FILE carries evidence one was launched: a
    # usable roster, or at least one lens with a recorded `**State**:` line.
    # This replaces a hardcoded set of review-bearing phases — it is FR1's own
    # wording, and it covers a/e/h/i/j for free.
    #
    # The `**State**:` qualifier is load-bearing, not defensive: a bare
    # `## Security Review` heading quoted as PROSE (a j-retrospective discussing
    # the mechanism, say) gives _collect_review_states a shape with no state, and
    # without this qualifier such a file would tally zero members and be REFUSED
    # closure — a new false failure on a phase that has no review concept.
    #
    # Accepted loss, stated: a review-bearing phase whose sections AND roster
    # line were both removed reads NONE. The roster is written at MAP launch and
    # alone makes the denominator non-empty, so deleting sections with the roster
    # intact is still caught.
    my $launched = (@$recorded ? 1 : 0)
                || (grep { defined $states->{$_}{state} } keys %$states);
    return (ROUND_NONE, \@lines, $states, $disposition) unless $launched;

    # Judge the union of "what this phase must record", "what it recorded that it
    # launched" and "what it did record". Nothing here can shrink it: a window
    # judged too wide costs tokens, a window judged too narrow drops unreviewed
    # content out of every later reviewer's view.
    #
    # A TALLY, not an early return: telling "no evidence at all" from "some
    # evidence" needs both counts, and the early-return form could not produce
    # either.
    my %want = map { $_ => 1 } (@$expected, @$recorded, keys %$states);

    # Tracked-ness is resolved ONCE, for every recorded pointer at the same time,
    # so the exec rule below costs one git call per phase rather than one per
    # lens. See _tracked_set.
    my $vintage = _wf_file_task_num($file_path);
    # The root the REPORT POINTERS resolve against, which is not always the one
    # the caller passed: closure_refusal passes undef. Resolved once here so the
    # `-f` test and the tracked-ness test agree with each other and with the
    # anchor path's answer.
    my $root_for_reports = $repo_root;
    unless (defined $root_for_reports) {
        require CWF::Common;
        $root_for_reports = CWF::Common::find_git_root();
    }
    # `$states->{$_} && ...`, never a bare `$states->{$_}{report}`: %want is the
    # UNION of the expected roster, the recorded roster and the recorded states,
    # so a bare subscript autovivifies an empty entry for every expected lens
    # that has no section. That structure is returned to closure_refusal, and a
    # returned structure changing shape as a side effect of an unrelated
    # tracked-ness check is the kind of thing that stops being inert quietly.
    my $tracked = _tracked_set($root_for_reports,
                               [map { $states->{$_} ? $states->{$_}{report} : () }
                                sort keys %want]);

    my ($seen, $members, $full) = (0, 0, 0);
    for my $lens (sort keys %want) {
        $seen++;
        my $rec = $states->{$lens};
        next unless $rec && defined $rec->{state};
        $members++ if $REVIEW_TERMINAL{ $rec->{state} };     # membership ONLY
        $full++    if _lens_corroborated($shape, $rec, $root_for_reports,
                                         $vintage, $tracked);
    }

    # THE BOUNDARY, stated so it is not "fixed" later: one terminal lens among
    # four `capture-absent` is PARTIAL and closes. The requirement is a round
    # that produced NO evidence, not one that produced POOR evidence. This branch
    # also covers roster-present-with-zero-sections, which is the same condition.
    #
    # WHEN NO LENS PRODUCED EVIDENCE, THE DISPOSITION RECORD IS THE EVIDENCE.
    # An over-cap breach now runs NO reviewers at all — not even on the docs —
    # so `$members == 0` is the ordinary state of a breached phase rather than a
    # fault, and the question "what happened to this review?" is answered by the
    # record the owner wrote, not by lens sections that do not exist.
    #
    # The answers, and they are not interchangeable. ONLY A VERIFIED RECORD
    # ANSWERS: one that does not verify is not evidence of anything.
    #
    #   (Halted)   — nobody has decided yet. EVIDENCE_FREE. (closure_refusal
    #                refuses a halt in every round shape, this one included.)
    #   (Deferred) — decided: review happens later, in a smaller changeset.
    #                PARTIAL, so the phase closes and the anchor is HELD.
    #   (Waived)   — decided: the code will not be reviewed, and that is
    #                accepted. COMPLETE, so the anchor ADVANCES.
    #   (Reviewed) — a discharged bar. Not evidence of review — the lens
    #                sections are — so it answers exactly as no record would.
    #
    # The waiver MUST reach COMPLETE. `review_complete` is what lets the
    # checkpoint advance the anchor, and a waiver that did not advance it would
    # leave this code inside the next phase's window — which breaches, halts,
    # and is waived again. That is the deferral loop Task 275 removes,
    # re-entered through the other door.
    #
    # NARROW BY CONSTRUCTION: it is reached only when no lens carried a terminal
    # state, so a round that really did review something is judged exactly as
    # before and cannot have its verdict overridden by a record.
    my $verified_kind = $disposition && $disposition->{verified}
                      ? $disposition->{kind} : '';
    if ($members == 0) {
        return (ROUND_COMPLETE, \@lines, $states, $disposition)
            if $verified_kind eq 'waived';
        return (ROUND_PARTIAL, \@lines, $states, $disposition)
            if $verified_kind eq 'deferred';
        return (ROUND_EVIDENCE_FREE, \@lines, $states, $disposition);
    }

    # A record bars COMPLETE — never more — unless it is a verified waiver or
    # discharge. It used to short-circuit the whole function, which would now
    # make such a round with non-terminal lenses read PARTIAL instead of
    # EVIDENCE_FREE.
    my $bars = $disposition
            && !($verified_kind eq 'waived' || $verified_kind eq 'reviewed');
    return (ROUND_COMPLETE, \@lines, $states, $disposition)
        if $full == $seen && !$bars;

    return (ROUND_PARTIAL, \@lines, $states, $disposition);
}

# The FULL terminality test: %REVIEW_TERMINAL membership AND the shape's
# corroboration. Split out from the membership test because the two notions are
# not the same question, and conflating them is what would advance the review
# anchor past uncorroborated content.
sub _lens_corroborated {
    my ($shape, $rec, $repo_root, $vintage, $tracked) = @_;

    return 0 unless $rec && defined $rec->{state};
    return 0 unless $REVIEW_TERMINAL{ $rec->{state} };

    if (defined $shape && $shape eq 'plan') {
        # Plan reports are PRESERVED, so a `findings` record whose report is not
        # on disk means the record outran what was kept.
        #
        # `findings`-only here, while the exec rule below covers `error` as well.
        # That asymmetry is a DECISION, not a leftover: the plan rule predates the
        # preserve helper and widening it would retroactively refuse closure to
        # every already-committed plan phase that recorded an `error` lens. It is
        # left as it is and stated so.
        return 1 unless $rec->{state} eq 'findings';
        return 0 unless defined $repo_root && defined $rec->{report};
        return -f "$repo_root/$rec->{report}" ? 1 : 0;
    }

    # Exec shape, VINTAGE-SCOPED (Task 274).
    #
    # Before Task 274 the exec phases had no preservation step: their reports were
    # scratch-only files, so requiring one would have made `f` and `g`
    # permanently incomplete and every later window would re-ship the whole
    # implementation phase. Those records stay legitimate for ever, so the old
    # best-effort rule still applies to them.
    #
    # From Task 274 the exec skills own preservation, so a recorded terminal lens
    # with no preserved report means the step was not run.
    #
    # WHY THE DISCRIMINATOR IS THE TASK NUMBER AND NOT THE RECORD. A `Report:`
    # line and a recorded run key are both MODEL-WRITTEN, so a post-cutover phase
    # where the step was skipped records neither and presents as pre-cutover —
    # passing the gate in exactly the case it exists to catch. The task number is
    # structural: it comes from the directory the file is in, and a model that
    # skips a step cannot also not be in its own task directory. An UNPARSEABLE
    # number takes the old rule, because a file outside the standard layout is a
    # shape this cannot judge, not a violation.
    my $post_cutover = defined $vintage && $vintage >= _preserve_cutover();

    unless ($post_cutover) {
        # Residual of the old rule, stated rather than left to be found: a state
        # recorded with NO `Report:` line at all still counts, because that is the
        # legitimate shape for a phase that preserved nothing. What is
        # closed is the case where a pointer IS recorded and does not resolve.
        return 1 unless defined $rec->{report};
        my $path = $rec->{report} =~ m{\A/}
                 ? $rec->{report}
                 : (defined $repo_root ? "$repo_root/$rec->{report}" : $rec->{report});
        return -e $path ? 1 : 0;
    }

    # Post-cutover. `findings` AND `error` both require a report: an `error`
    # report is precisely the one a later reader needs, since the state alone does
    # not say what broke. `no findings` requires none — there is nothing to keep.
    return 1 unless $rec->{state} eq 'findings' || $rec->{state} eq 'error';
    return 0 unless defined $rec->{report} && defined $repo_root;

    # SCOPED, not merely resolvable. The `Report:` line is model-written, so a
    # bare "does this path exist" test is satisfied by any committed file in the
    # repo — `README.md` would corroborate. The pointer must name a preserved
    # report of THIS task, under the reviews tree, at a well-formed run key:
    #
    #   <base>/<num>-<type>-<slug>/<family>-reviews/<phase>/<run-key>/<lens>.md
    #
    # This is what D7 asked for and what an earlier revision of this sub left
    # out. It still detects an ACCIDENT rather than defeating an assertion — a
    # determined author can write a pointer to a real preserved report of the
    # wrong lens — but it closes the case that costs nothing to hit.
    # The run-key and family grammars are INTERPOLATED from CWF::Common, not
    # respelled. `$RUN_KEY_RE` is `\A…\z`-anchored and cannot be used mid-path,
    # which is why `$RUN_KEY_ATOM` exists — without it this would have been a
    # third spelling of a grammar the same task relocated to have one home, and
    # a later widening of the key would silently stop the gate corroborating.
    require CWF::Common;
    my $family = join '|', map { quotemeta } @CWF::Common::REVIEW_FAMILIES;
    return 0 unless $rec->{report} =~ m{
        (?:\A|/) \Q$vintage\E (?:\.[0-9]+)* - [a-z]+ - [^/]+ /
        (?: (?: [0-9]+ (?:\.[0-9]+)* - [a-z]+ - [^/]+ ) / )*   # nested subtasks
        (?: $family ) -reviews /
        [a-z-]+ /
        $CWF::Common::RUN_KEY_ATOM /
        [a-z-]+ \.md \z
    }x;

    return 0 unless -f "$repo_root/$rec->{report}";
    # TRACKED, not merely present. A preserved report that was written but never
    # staged is exactly the failure the helper's staging verification exists to
    # catch, and a gate that stopped at `-f` would pass it.
    return $tracked && $tracked->{ $rec->{report} } ? 1 : 0;
}

# The task number of the directory a wf file sits in, or undef.
#
# STRUCTURAL, which is the whole reason the vintage rule uses it: it is a property
# of where the file is, not of anything a model wrote into it. Returns undef for
# any path outside the `<num>-<type>-<slug>/` layout, and the caller treats undef
# as pre-cutover — an unrecognised layout is a shape this cannot judge.
sub _wf_file_task_num {
    my ($file_path) = @_;
    my $num = _task_num_of_path($file_path);
    return undef unless defined $num;
    # A subtask (`274.1`) inherits its parent's vintage: the leading component is
    # the task that introduced the step, and a subtask of a post-cutover task runs
    # the same skills.
    $num =~ s/\..*\z//;
    return $num;
}

# Which of these repo-relative paths are in the index?
#
# ONE batched `git ls-files` for the whole phase, not one call per lens. Five
# forks to answer five one-bit questions is the kind of cost that gets a check
# removed later for being slow.
#
# FAIL-CLOSED: a git call that could not run returns an empty set, so every
# pointer reads as untracked and the phase does not close. Broken must never read
# as clean — the opposite convention would make "make git fail" the way to pass
# the gate.
sub _tracked_set {
    my ($repo_root, $paths) = @_;
    my @want = grep { defined $_ && length $_ && $_ !~ m{\A/} } @{ $paths || [] };
    return {} unless @want && defined $repo_root;
    require CWF::Common;
    # LIST context, and the status is CHECKED. In scalar context `capture_git`
    # returns '' on fork failure and '' on success-with-no-output alike — it
    # never returns undef — so a `defined` guard here would be dead code and the
    # fail-closed outcome would be obtained only incidentally, by `split` on an
    # empty string. That is fine while every failure of `git ls-files` happens to
    # emit nothing before exiting non-zero, and it stops being fine the moment
    # one emits partial output: a partial read would then be authoritative about
    # tracked-ness, which is the one direction that OPENS a preserved-evidence
    # gate rather than closing it.
    my ($out, $status) = CWF::Common::capture_git(
        { chdir => $repo_root, stderr => 'discard' },
        'ls-files', '-z', '--', @want);
    return {} unless defined $status && $status == 0;
    return { map { $_ => 1 } grep { length } split /\0/, $out };
}

# Scalar-or-pair return for closure_refusal, in one place so the two shapes
# cannot drift.
sub _refusal {
    my ($class, $detail) = @_;
    return wantarray ? ($class, $detail) : $class;
}

# The digest that binds a marker to the file it was recorded against.
#
# Over the wf file's LINES, with the marker's own line removed so it never
# hashes itself. The alternative — digesting the lens states — is constant across
# every evidence-free round of a fixed roster, which is the only case the digest
# is ever consulted in; it would make a marker a standing exemption. The file
# changes between rounds; the states need not.
#
# This is a BINDING digest, not integrity verification, so the
# implementation-diversity argument for shelling out to sha256sum does not apply.
sub _marker_digest {
    my ($lines) = @_;

    my $buf = '';
    for my $l (@$lines) {
        next if $l =~ $MARKER_LOOSE_RE;
        $buf .= $l;
    }
    # The lines may arrive decoded or as bytes depending on the process's IO
    # layers, and sha256_hex croaks on wide characters. Encode when they are
    # characters so the digest is the same either way.
    utf8::encode($buf) if utf8::is_utf8($buf);
    return substr(sha256_hex($buf), 0, 12);
}

# The vocabulary of `workflow.closure.refuse-on-states`. Every recorded state a
# lens can carry EXCEPT `no findings`, which is the one value that must never
# refuse — configuring it would turn the gate into a stop-everything switch.
#
# `capture-absent` IS accepted. It is not the floor (the floor is computed from
# terminality and never read from this list), and barring it would leave a
# four-clean-plus-one-absent round both closing by default and unconfigurable.
# `waived` is here AND has its own clause in closure_refusal, for the same reason
# `deferred` does: neither is ever a lens state, so a vocabulary entry alone
# would make the token configurable without making it effective — a knob that
# accepts the setting and then silently never fires, which is a fail-open on a
# security gate's configuration. `halted` is deliberately absent: a halt is a
# transient bar an operator resolves, not a disposition a project sets policy
# about, and it refuses closure in every round shape before this list is read.
# `reviewed` is absent for the same reason in reverse: a discharged bar is the
# ordinary state of a phase whose code was reviewed.
my %REFUSE_VOCABULARY = map { $_ => 1 }
    ('findings', 'error', 'capture-absent', 'deferred', 'waived');

my $_refuse_on_states_cache;

# The ONE read of the strictness knob. Returns a validated arrayref of tokens;
# the empty list is the default and means "floor only".
#
# PLURAL, matching the key it reads and the many-valued thing it returns. It is
# not a predicate and it does not refuse anything — it answers "which states did
# this project ask to be refused on?".
#
# Cached like _ensure_status_map: load_config caches the DOCUMENT but not the
# validation, and this is consulted once per closure.
#
# DEGRADE PER ENTRY, NOT WHOLESALE. An unrecognised entry drops THAT ENTRY and
# keeps the rest. The wholesale form — first bad token returns [] — is fail-open
# on a security gate's configuration in the most likely operator error there is:
# `["findings", "not-a-state"]` would silently stop refusing on `findings`
# too, leaving a project that has configured strictness quietly back at the
# floor. Per-entry is strictly stricter, and free.
#
# A STRUCTURAL fault (a non-array value) is different and still degrades whole:
# there are no entries to keep.
#
# Diagnostics name the KEY and the ENTRY'S INDEX, never the offending value. The
# index leaks nothing and is the difference between an operator who can fix a
# four-entry list and one who must bisect it. `carp` rather than `warn` so the
# diagnostic blames the caller holding the bad config, not this module.
#
# ROOT-DEPENDENT, and stated because a sibling claim in this module is not:
# load_config resolves the git root from the process's cwd, so unlike the rest
# of closure_refusal this read depends on where the caller was standing. The
# cache below is unkeyed, so a process that changed root mid-run would inherit
# the first root's policy. Both are boundaries rather than live defects — every
# caller is a one-shot CLI — and both are recorded rather than designed around.
sub _refuse_on_states {
    return $_refuse_on_states_cache if $_refuse_on_states_cache;

    my $key = 'workflow.closure.refuse-on-states';
    my $config = load_config();

    unless ($config) {
        # load_config wraps decode_json in a bare eval and returns undef, so an
        # unparseable cwf-project.json is otherwise indistinguishable from an
        # unconfigured project — and silently drops a configured strictness back
        # to the floor. Only the FIRST of those is a fault, which is why this
        # asks whether a file exists at all.
        carp "closure gate: cwf-project.json could not be read; $key ignored"
            if config_file_present();
        return $_refuse_on_states_cache = [];
    }

    my $raw = $config->{workflow} && ref $config->{workflow} eq 'HASH'
            && $config->{workflow}{closure} && ref $config->{workflow}{closure} eq 'HASH'
            ? $config->{workflow}{closure}{'refuse-on-states'}
            : undef;
    return $_refuse_on_states_cache = [] unless defined $raw;

    unless (ref $raw eq 'ARRAY') {
        carp "closure gate: $key must be an array; ignoring it";
        return $_refuse_on_states_cache = [];
    }

    my @tokens;
    for my $i (0 .. $#$raw) {
        my $entry = $raw->[$i];
        unless (defined $entry && !ref $entry) {
            carp "closure gate: $key entry $i is not a string; ignoring that entry";
            next;
        }
        my $tok = lc $entry;
        $tok =~ s/\A\s+//;
        $tok =~ s/\s+\z//;
        unless ($REFUSE_VOCABULARY{$tok}) {
            carp "closure gate: $key entry $i is not a recognised state"
               . " (expected one of: "
               . join(', ', sort keys %REFUSE_VOCABULARY)
               . "); ignoring that entry";
            next;
        }
        push @tokens, $tok;
    }

    return $_refuse_on_states_cache = \@tokens;
}

# Does a recorded state match a configured token?
#
# NOT a colon split — that rule was written against a premise the corpus refutes.
# Measured over implementation-guide/: 446 bare `findings`, 288 `no findings`, 33
# `error`, 15 `deferred`, and every qualified line uses an em-dash, period,
# comma, arrow or parenthesis. Zero are colon-qualified. A colon split would have
# closed a round recording `findings — <reason>`.
#
# The token must be the whole value, or be followed by a NON-ALPHANUMERIC, so
# `findings` cannot match `no findings` (it is not a prefix of it) and cannot
# match a longer word beginning with it.
#
# %REVIEW_TERMINAL is deliberately NOT loosened this way: it stays an exact
# lookup on the whole value. Loosening THAT match would make
# `no findings: <any reason>` terminal for every lens in every phase, deleting
# the closed-token-set guarantee the review anchor rests on.
sub _state_matches {
    my ($state, $token) = @_;
    return 0 unless defined $state;
    my $lc = lc $state;
    return 1 if $lc eq $token;
    return 1 if $lc =~ /\A\Q$token\E[^a-z0-9]/;
    return 0;
}

# --- The normalising write path ---------------------------------------------
#
# WHAT THIS PARTITION IS. These two writers are confined by what the target
# CONTAINS, not by where it lives. `cwf-set-status` is an arity check that
# passes @ARGV straight through, and status_set performs no path check at all —
# it proceeds on finding a `**Status**:` line. A file carrying that line IS a
# workflow file by CwF's own reckoning; there is no registry to consult.
#
# Rejected: a path allowlist at the writer. ArtefactHelpers'
# validate_write_path_allowlist refuses absolute paths, which is exactly what
# the recorded guidance tells cwf-set-status callers to pass, so adopting it
# would break the documented invocation.

# The write-path prologue, shared by both writers.
#
# Returns (\@lines, $normalised). The ORDER of the steps is load-bearing and
# safety-relevant, which is why this is one sub rather than six lines stated in
# prose and copied twice:
#
#   1. refuse a symlinked target FIRST — `stat` follows symlinks, so without
#      this the mode carried onto the replacement would be the link TARGET's,
#      not the entry's. Residual TOCTOU between the check and the rename is
#      recorded, not closed;
#   2. `stat` for diagnostics class 6 only. The MODE is no longer read here:
#      atomic_write_text's `mode => 'preserve'` is the one home for the rule
#      this sub used to hand-roll. There is no default to fall back to — an
#      omitted mode croaks — so the silent widening this step used to guard
#      against is now impossible to reach rather than guarded twice;
#   3. normalise BEFORE splitting, so the writer never chooses terminators per
#      line.
#
# $normalised is true when the on-disk bytes were not already LF. It is returned
# rather than re-derived by a second read because both callers' idempotent early
# returns need it, and a second read is what this task is removing elsewhere.
# Replace line $idx with $new, keeping the terminator state of the line being
# replaced. THE one home for that rule.
#
# It had four hand-written copies in three spellings before this, and two of the
# four write sites simply lacked it -- which is the failure mode of a rule with
# no owner: there is nothing to fail to call, so an omission looks like ordinary
# code. The splice in _task_reference_set is the deliberate exception (it MOVES
# the absence to the new last line rather than preserving it in place) and it
# names this sub to say so.
#
# $new is always passed terminated; this strips it when the target was not.
# Normalisation rewrites the terminators a file has, it never manufactures one,
# so a file that ended without a final newline still does.
sub _replace_keeping_terminator {
    my ($lines, $idx, $new) = @_;
    $lines->[$idx] = ($lines->[$idx] =~ /\n\z/) ? $new : ($new =~ s/\n\z//r);
    return;
}

sub _read_normalised_for_write {
    my ($file_path) = @_;

    croak "Refusing to write through a symlink: $file_path" if -l $file_path;

    # The `stat` no longer supplies the write mode — atomic_write_text's
    # `mode => 'preserve'` reads it itself. It stays as the class-6 check: it is
    # the only thing that distinguishes "the target is not there / not statable"
    # from the parse's own diagnoses, and deleting it would collapse a
    # documented diagnostic class into the generic read failure.
    stat $file_path or croak "Cannot stat $file_path: $!";

    # `<:raw` plus an EXPLICIT decode, not a plain open. The plain open's layers
    # depend on the ambient PERL5OPT, and MEASURED: inside this module it yields
    # BYTES even with -CDSLA set, while the same call in a script yields decoded
    # characters. That asymmetry is invisible until it meets the encode in
    # _write_normalised, and then every non-ASCII character in a workflow file
    # is written double-encoded -- silently, because there is no wide character
    # to warn about. Pinning both ends removes the dependency rather than
    # guarding against it. (SectionRefs::_slurp pins its layer for the same
    # class of reason.)
    #
    # FB_CROAK, not the substitution default: this is a write path, and turning
    # a malformed byte into U+FFFD would rewrite the document with the damage
    # baked in. Backlog.pm decodes the same way.
    open my $fh, '<:raw', $file_path or croak "Cannot read $file_path: $!";
    my $bytes = do { local $/; <$fh> };
    defined $bytes or croak "Cannot read $file_path: $!";
    close $fh      or croak "Cannot read $file_path: $!";

    my $text = eval { decode('UTF-8', $bytes, FB_CROAK | LEAVE_SRC) };
    defined $text or croak "Cannot decode $file_path as UTF-8";

    # `\x0D\x0A?`, NOT `\R`. \R is (?>\x0D\x0A|\v) and \v also matches U+000B,
    # U+000C, U+0085, U+2028 and U+2029 — so \R would invent lines and change
    # content the contract says is otherwise unchanged. `?` is greedy, so a CRLF
    # is consumed whole before the lone-CR reading, yielding one \n per line.
    # This does NOT add a missing final terminator: a file that ended without
    # one still does.
    my $normalised = ($text =~ s/\x0D\x0A?/\n/g) ? 1 : 0;

    # `split /^/` is the one line model: terminator-preserving, and the same
    # list `readline` would have produced.
    return ([split /^/, $text], $normalised);
}

# The write-path epilogue.
#
# atomic_write_text writes through a same-directory temp file and renames, so a
# failure leaves the target byte-identical rather than truncated — which matters
# now that the write re-emits every line of the document instead of one line.
# It also does binmode ':raw', so it takes BYTES: @$lines are decoded characters
# under PERL5OPT=-CDSLA, and printing those to a :raw handle would write each
# U+0080-U+00FF codepoint as ONE byte — Latin-1 where UTF-8 is expected, with no
# warning at all. Only codepoints above U+00FF raise "Wide character in print",
# which is exactly the wrong way round for noticing it.
sub _write_normalised {
    my ($file_path, $lines) = @_;
    # 'preserve' IS the rule this sub used to hand-roll: the target's own mode,
    # unchanged. It now lives in one place instead of two.
    atomic_write_text($file_path, encode('UTF-8', join('', @$lines)),
                      mode => 'preserve');
    return 1;
}

# The single-key replacement rule for a `## Task Reference` field, shared by
# anchor_set and reviewers_launched_set. Two lines carrying the same key would
# let a first-wins reader and a last-wins reader disagree, so this replaces and
# never appends.
#
# $strict_re is the validating match find_field_line uses inside the section;
# $loose_re matches the key regardless of value. Both are needed: a MALFORMED
# line does not match $strict_re, so appending on that branch would leave two
# lines with the same key — the invariant broken by exactly the input it exists
# to survive.
#
# Callers validate $value before calling. This sub forms the line from it
# verbatim, so an unvalidated value can write extra physical lines into the
# section.
sub _task_reference_set {
    my ($file_path, $key, $strict_re, $loose_re, $value) = @_;

    my $new = "- **$key**: $value\n";

    my ($lines, $normalised) = _read_normalised_for_write($file_path);

    # Before any branch that writes, including the normalising no-op: a
    # cut-short section still holds its keys, so every write from here would
    # add a second one outside the reader's view.
    my $loc = task_reference_locate($lines, $loose_re);
    _refuse(io => "$file_path: $loc->{cut}; remove the heading inserted inside"
                . " ## Task Reference, or close the fence, then re-run")
        if defined $loc->{cut};

    my ($line_idx, $current) =
        find_field_line_lines($lines, $REF_SECTION_RE, $strict_re);

    if (defined $line_idx) {
        if ($current eq $value) {                   # idempotent in content
            _write_normalised($file_path, $lines) if $normalised;
            return 0;
        }
        _replace_keeping_terminator($lines, $line_idx, $new);
    }
    else {
        # The field-absent branch is the FIRST-TIME set, i.e. the common path,
        # and it used to re-read the file here — discarding the normalised lines
        # and then scanning, splicing and writing the un-normalised array. On a
        # CRLF file the inserted line was bare LF among CRLF lines, emitting
        # mixed terminators silently; on a lone-CR file the re-read returned one
        # line and this sub croaked "No ## Task Reference section" against a
        # file that has one. The normalised lines are reused instead.
        #
        # SECTION-SCOPED and fence-aware. An unscoped whole-file grep was the
        # defect: a wf file quoting this field in a fenced example had that
        # quoted line silently rewritten, `## Task Reference` got nothing, and
        # the reader then reported the phase incomplete forever with no way
        # back. A line outside the section is never touched — it is the
        # reader's job to call that invalid, not this writer's to relocate it.
        my $loose = $loc->{in_idx};
        if (defined $loose) {
            _replace_keeping_terminator($lines, $loose, $new);
        }
        else {
            my $insert = $loc->{insert};
            croak "No ## Task Reference section in $file_path" unless defined $insert;

            # Inserting at end-of-array onto a file whose last line has NO
            # terminator would weld the two into one physical line, because
            # _write_normalised joins with ''. The `^`-anchored key scan could
            # then never see either key again, and the next anchor_set would
            # append a duplicate -- precisely the "reported incomplete forever
            # with no way back" failure the comment above names.
            #
            # The file's terminator state is MOVED, not added: the old last
            # line gains the newline it needs to be a line, and the inserted
            # line -- now last -- carries the absence instead. A file that
            # ended without a final terminator still does.
            #
            # This is the deliberate exception to _replace_keeping_terminator:
            # an insert has no line to take the state FROM, so the rule cannot
            # be a replacement here. Named rather than left to look like a site
            # that forgot to call the helper.
            my $line = $new;
            if ($insert >= scalar @$lines && @$lines && $lines->[-1] !~ /\n\z/) {
                $lines->[-1] .= "\n";
                $line =~ s/\n\z//;
            }
            splice @$lines, $insert, 0, $line;
        }
    }

    _write_normalised($file_path, $lines);
    return 1;
}

# Returns ($from, $to, $level1_in_block) — the line range of the LAST
# `## Plan Review` block, starting AFTER its own heading and ending where
# heading_extent ends it, so a later `## Status` section cannot contribute to it.
# The empty list when the file carries no such block; a caller distinguishes the
# two by list length.
#
# $level1_in_block is the 1-based line of a level-1 heading between the block
# heading and the next level-2 heading or EOF, or 0. That heading has ended the
# block early, so lenses after it are out of range: Task 275.3 (c- D5) makes the
# round undecidable rather than let it read partial or evidence-free, both of
# which can close.
#
# $fence is passed IN rather than recomputed: both callers already hold the
# whole-file map, and a second walk here is how the block bounds and the section
# scan come to disagree about what is inside a fence.
sub _last_plan_review_range {
    my ($lines, $fence) = @_;

    my $list = headings($lines, $fence);
    my ($n) = reverse grep { $list->[$_]{level} == 2 && $list->[$_]{title} =~ /\APlan Review\b/ }
                      0 .. $#$list;
    return () unless defined $n;

    my $level1 = 0;
    for my $j ($n + 1 .. $#$list) {
        last if $list->[$j]{level} == 2;
        if ($list->[$j]{level} == 1) { $level1 = $list->[$j]{idx} + 1; last }
    }
    return ($list->[$n]{idx} + 1, heading_extent($list, $n, $#$lines), $level1);
}

# Returns ($shape, \%states, $undecidable) where $shape is 'plan', 'exec', or
# undef (no review record at all) and %states maps a canonical lens name to
# { state => $token, report => $repo_relative_path_or_undef }. $undecidable is
# undef, or the class that stops the record being read as a round, with the line
# it was found at (Task 275.3, c- D5):
#   level1-in-block  a `# x` ended the last Plan Review block early;
#   orphan-state     a `**State**:` line sits under no lens because a heading
#                    other than a lens or the disposition section ended the lens
#                    above it.
# It is returned on EVERY path, including the no-states one: that is exactly
# where `# x` above every lens lands, and dropping it there reads ROUND_NONE.
#
# The plan shape wins when both are present: a plan file's block is written by
# the plan-review reduce and is the authority for that phase. Only the LAST
# `## Plan Review` block is read — a superseded block is evidence, not a record.
sub _collect_review_states {
    my ($lines) = @_;

    # %lens_of is the file-scope derivation above — NOT a second copy declared
    # here. Two live derivations of the same table is the drift the hoist
    # exists to remove: the moment they diverge, the section recogniser and the
    # roster canonicaliser disagree and every rostered file reads incomplete.
    # ONE whole-file map for all three loops below. This is a semantic change,
    # not a mechanical substitution: the two sub-range loops used to reset their
    # own fence parity to 0 at $from, and now they inherit the file's. The
    # effect is null, but NOT because "$from is never inside a fence" — $from is
    # $last_plan_block + 1 and that line can be a fence OPENING delimiter, which
    # counts as inside. What holds: the whole-file parity at $from is 0 whenever
    # $last_plan_block is outside a fence, and in the delimiter case the old
    # local loop toggled on that same line and skipped it, giving an identical
    # result.
    my $fence = scalar fence_map($lines);

    my ($shape, $from, $to, $undecidable);
    if (my ($block_from, $block_to, $level1) = _last_plan_review_range($lines, $fence)) {
        $shape = 'plan';
        $from  = $block_from;
        $to    = $block_to;
        $undecidable = "level1-in-block at line $level1" if $level1;
    }
    else {
        $shape = 'exec';
        $from  = 0;
        $to    = $#$lines;
    }

    # Heading depth differs by shape: `### <Lens> Review` inside a plan block,
    # `## <Lens> Review` at top level for exec.
    my ($head_re, $lens_level) = $shape eq 'plan' ? (qr/^### (.+?) Review\s*$/, 3)
                                                  : (qr/^## (.+?) Review\s*$/,  2);

    my %states;
    # $strands is true while the latest heading SINCE A LENS WAS ENTERED is one
    # that owns no State, and undef before any lens: an orphan is a State
    # stranded from a lens above it, so a record with no lens yet has nothing to
    # strand. Older exec files keep `### <Lens> Review` sections under a
    # `## Changeset Review` heading, and those read as no record, not as orphans.
    #
    # Exactly one non-lens heading owns State lines: the exec shape's code-review
    # disposition section. Every other heading strands them, whatever its level
    # (Task 275.3): an inserted same-level `### Notes` or `## Notes` used to strip
    # a lens's State silently, so the round read partial and closed past a
    # configured refusal.
    my ($current, $strands, $seen_lens);
    for my $i ($from .. $to) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);

        if ($t =~ $head_re) {
            my $name = $lens_of{ lc $1 };
            $current = $name;                       # undef for an unknown lens
            if (defined $name) {
                $states{$name} ||= {};
                ($seen_lens, $strands) = (1, 0);
            }
            elsif ($seen_lens) { $strands = 1 }
            next;
        }
        # ANY heading ends the current lens, so a state written under a following
        # section cannot be attributed to the preceding lens. Deliberately wider
        # than heading_of (Task 275.3, c- D6): it also ends on an empty-title marker.
        # See `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster`.
        if ($t =~ /\A[ ]{0,3}(#{1,6})(?:[ \t]|\z)/a) {
            $current = undef;
            $strands = !($shape eq 'exec' && $t =~ $DISPOSITION_HEAD_RE) if $seen_lens;
            next;
        }

        unless (defined $current) {
            $undecidable //= 'orphan-state at line ' . ($i + 1)
                if $strands && $t =~ /^\*\*State\*\*:/;
            next;
        }

        if ($t =~ /^\*\*State\*\*:\s*(.+?)\s*$/) {
            $states{$current}{state} //= lc $1;
        }
        elsif ($t =~ /^Report:\s*`(.+?)`\s*$/) {
            $states{$current}{report} //= $1;
        }
    }

    return (undef, {}, $undecidable) unless %states;
    return ($shape, \%states, $undecidable);
}

# Ensure $_status_map_cache is populated from config or defaults
sub _ensure_status_map {
    return if $_status_map_cache;
    my $config = load_config();
    if ($config && $config->{workflow} && $config->{workflow}{'status-values'}) {
        $_status_map_cache = $config->{workflow}{'status-values'};
    } else {
        $_status_map_cache = \%DEFAULT_STATUS_MAP;
    }
}

# Status-specific regexes for MarkdownParser delegation
my $STATUS_SECTION_RE = qr/^## (?:Current )?Status\s*$/i;
my $STATUS_KEY_RE     = qr/^\*\*Status\*\*:\s*(.+?)\s*$/;

# Find the **Status**: line — delegates to MarkdownParser::find_field_line.
# Returns: ($line_index, $status_value, @all_lines) or () if not found.
sub _find_status_line {
    my ($file_path) = @_;
    return find_field_line($file_path, $STATUS_SECTION_RE, $STATUS_KEY_RE);
}

# The lines-taking sibling, for the write path — which must parse the text it
# has already slurped and normalised, not re-open the file. The two regexes stay
# private to this file-scope block rather than being lifted above status_set,
# which is why status_set calls this rather than find_field_line_lines directly.
# Returns: ($line_index, $status_value, @all_lines) or ().
sub _find_status_line_lines {
    my ($lines) = @_;
    return find_field_line_lines($lines, $STATUS_SECTION_RE, $STATUS_KEY_RE);
}

# Get all status values from workflow files in task directory.
#
# RETURNS A HASHREF, not a list. Until Task 265 this returned () at three sites
# and the callers guarded on `@statuses` — which is the very list-context
# collapse this cluster exists to remove, one function inward from where it was
# fixed. `(\@statuses, $determined)` would reintroduce it just as surely.
#
#   { determined => 0|1,   # the phase set could be resolved at all
#     files_seen => N,     # expected files actually on disk
#     statuses   => [...], # parsed, 'Unknown' dropped
#     zeroes     => N }    # determined only: missing + unparseable phases
#
# `files_seen` IS THE POINT, and without it the caller cannot answer correctly.
# `determined` is two-way but state_done's table has three rows, and two of them
# produce an EMPTY statuses list:
#
#   row 2  set determined, no expected file on disk yet  -> must stay 0 (a fresh
#          task is a real measurement over a known denominator)
#   row 3  files present, every status unparseable       -> must become undef
#
# A guard on `@statuses` alone cannot tell them apart and flips row 2 — the
# commonest case in the tree — from a right answer to a new wrong one.
sub _get_all_statuses {
    my ($task_dir) = @_;

    return { determined => 0, files_seen => 0, statuses => [], zeroes => 0 }
        unless -d $task_dir;

    # The type sniff, the version detection and the backend choice were all
    # done here by hand. They are now one call to the owner (Task 265), which
    # is also where the "no default to feature" rule lives — a directory name
    # that does not parse is undeterminable rather than silently measured
    # against the feature set.
    my $cmp = CWF::TaskLayout::compare($task_dir);

    return { determined => 0, files_seen => 0, statuses => [], zeroes => 0 }
        unless $cmp->{determined};

    # `present`, not a -f loop of this function's own. There must be ONE owner
    # of the word "present" for a phase file, and compare() is it — it
    # classifies on lstat, so a SYMLINKED expected name is malformed rather
    # than counted.
    #
    # The divergence this closes was real and sat directly under tranche 2's
    # correctness argument: a -f loop here would have called a symlinked
    # a-task-plan.md "seen" while compare() called it malformed, so files_seen —
    # the discriminator between D3's row 2 and row 3 — disagreed with the
    # subtask gate about the same file. Worse, status_get FOLLOWS the symlink,
    # so a planted link could inject a Finished status into the completion
    # metric: the same fail-open shape that -f opened in CWF::SubtaskGate.
    my @statuses;
    my $unparsed = 0;
    for my $file_name (@{ $cmp->{present} }) {
        my $status = status_get("$task_dir/$file_name");
        if ($status eq "Unknown") { $unparsed++; next }
        push @statuses, $status;
    }

    # files_seen counts what is ON DISK, which is not the same set as what is
    # readable. `present` alone would answer 0 for a directory whose expected
    # files are all there but none of them a regular file — every one a symlink,
    # say — and 0 files_seen with 0 statuses is row 2: "a fresh task, measure it
    # as 0%". That is the row D3 says must not move, and it would be moved by
    # the exact planted-symlink case the presence rule was tightened to catch.
    #
    # The discrimination row 2 needs is "is there anything here yet", so it must
    # count the entries compare() rejected as well as the ones it accepted —
    # everything except `absent`. A directory full of unreadable expected names
    # then reaches row 3 and answers undef: nothing to measure, which is true.
    my $on_disk = @{ $cmp->{present} }
                + grep { $_->{reason} ne 'absent' } @{ $cmp->{missing} };

    # zeroes (Task 285): the phases the set expects that count as not started —
    # missing (absent or not a regular file) or present with no parseable
    # status. Dropping them is how a task missing its retrospective read 100%.
    return {
        determined => 1,
        files_seen => $on_disk,
        statuses   => \@statuses,
        zeroes     => scalar(@{ $cmp->{missing} }) + $unparsed,
    };
}

# Check if status indicates step is intentionally ended (not a progress bottleneck)
sub _is_closed {
    my ($status) = @_;
    return status_is_terminal($status);
}

# Check if status indicates active work (In Progress, Testing)
sub _is_active_work {
    my ($status) = @_;
    return ($status eq 'In Progress' || $status eq 'Testing');
}

# Return maximum value from array
sub _max {
    my @vals = @_;
    my $max = shift @vals;
    for (@vals) {
        $max = $_ if $_ > $max;
    }
    return $max;
}

# Return minimum value from array
sub _min {
    my @vals = @_;
    my $min = shift @vals;
    for (@vals) {
        $min = $_ if $_ < $min;
    }
    return $min;
}

1;

__END__

=head1 DESIGN RATIONALE

TaskState separates two fundamentally different purposes for progress
measurement:

=head2 Why Two Functions?

During Task 32 implementation, discovered that progress scoring serves
two distinct purposes:

1. B<Retrospective>: "How far have we got?" (completion reporting)
   - Pessimistic MIN bottleneck - task held back by slowest step
   - Used by status-aggregator for project state visibility
   - Answers: "What's blocking us?"

2. B<Prospective>: "How much room to progress?" (work prediction)
   - Optimistic cliff function - momentum to complete
   - Used by task-context-inference for active work inference
   - Answers: "Where should we work?"

=head2 Why Cliff Function?

User insight: "The closer a task is to complete, the more we want to
complete it."

Cliff function creates linear ramp where higher completion = higher score,
with special handling:
- Blocked tasks score 0 (can't progress)
- Complete tasks score 0 (cliff - no work left)
- Active tasks score completion % (linear ramp)

This naturally deprioritizes blocked/complete tasks while emphasizing
tasks that are progressing and near completion.

=head2 Why MSB Naming?

MSB (Most Significant Byte) naming puts category first:
- state_* groups all state measurements
- status_* groups all status utilities
- Aids autocomplete and cognitive load
- Follows "Army naming" convention (Coat, Cold Weather, Field)

=head1 AUTHOR

Created for Task 32: task-tracking-using-inference-scoring

Co-developed with Claude Sonnet 4.5.

=head1 SEE ALSO

L<CWF::MarkdownParser>, L<CWF::WorkflowFiles>, L<TaskContextInference>

=cut
