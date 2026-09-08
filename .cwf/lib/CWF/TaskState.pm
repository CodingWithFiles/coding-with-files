package CWF::TaskState;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(carp croak);
use File::Basename;
use CWF::WorkflowFiles qw(load_config config_file_present);
use Digest::SHA qw(sha256_hex);
use CWF::TaskLayout ();
use CWF::MarkdownParser qw(find_field_line find_field_line_lines fence_map);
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
    reviewers_launched_get
    reviewers_launched_set
    plan_review_header_get
    plan_review_states_get
    review_complete
    review_round_state
    closure_refusal
    closure_refusal_explain
    off_record_evidence_get
    off_record_evidence_set
    ROUND_COMPLETE
    ROUND_EVIDENCE_FREE
    ROUND_PARTIAL
    ROUND_NONE
    ROUND_UNDECIDABLE
    REFUSAL_EVIDENCE_FREE
    REFUSAL_UNDECIDABLE_FENCE
    REFUSAL_UNDECIDABLE_ROSTER
    REFUSAL_MARKER_UNUSABLE
    REFUSAL_CONFIGURED_STATE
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
    REFUSAL_EVIDENCE_FREE      => 'evidence-free',
    REFUSAL_UNDECIDABLE_FENCE  => 'undecidable-fence',
    REFUSAL_UNDECIDABLE_ROSTER => 'undecidable-roster',
    REFUSAL_MARKER_UNUSABLE    => 'marker-unusable',
    REFUSAL_CONFIGURED_STATE   => 'configured-state',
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
    $_cutover_cache = REVIEW_PRESERVE_CUTOVER;
    my $config = load_config();
    my $v = $config && $config->{workflow} && $config->{workflow}{closure}
          ? $config->{workflow}{closure}{'preserve-cutover-task'} : undef;
    $_cutover_cache = $v + 0 if defined $v && !ref $v && $v =~ /\A[0-9]+\z/a;
    return $_cutover_cache;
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

    my @percentages = grep { defined $_ } map { _is_closed($_) ? 100 : status_percent($_) } @statuses;

    # The fourth zero-return, reached when every status parsed but none maps to
    # a percentage — a value outside the project's workflow.status-values. D3's
    # table has no row for it; it folds into row 3 by that table's own
    # rationale, which is "nothing to measure against".
    return undef unless @percentages;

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

=cut

sub status_percent {
    my ($status) = @_;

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

    # Unknown status
    return 0;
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

Returns the C<**Review Anchor**: E<lt>shaE<gt>> value recorded in C<$file_path>'s
C<## Task Reference> section, or C<undef> when there is none.

The anchor is the commit a reviewer's changeset diffs B<from>: the checkpoint that
ended the previous wf phase. It is recorded in the file of the phase it applies to,
written there by the I<previous> phase's checkpoint — a commit cannot contain its own
sha, so the record goes forward rather than backward.

This is the single definition of where the field lives. Readers call it rather than
re-deriving the section and key, which C<**Baseline Commit**> did not do and which is
why that field is parsed by three separate inline regexes today.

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
my $REF_SECTION_RE = qr/^## Task Reference\s*$/i;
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

sub anchor_get {
    my ($file_path) = @_;
    my ($line_idx, $value) = find_field_line($file_path, $REF_SECTION_RE, $ANCHOR_KEY_RE);
    return undef unless defined $line_idx;
    return $value;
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
                               qr/^- \*\*Review Anchor\*\*:/, $sha);
}

=head2 reviewers_launched_get(\@lines)

Returns C<(\@canonical_lens_headings, $why)> for the C<**Reviewers launched**>
line in the already-slurped C<\@lines>. C<$why> is C<undef> when the line is usable
or absent, and otherwise names a failure B<class> — C<< <empty> >>,
C<< <unknown reviewer name> >>, C<< <outside Task Reference> >> — never the
offending text, which is model-written markdown read by an agent.

Takes the lines rather than a path, like C<_collect_review_states> and
C<_has_deferred_code_review>, so the roster and the states are never judged from
two different reads of the file.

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
    my ($in_idx, $out_idx) = _task_reference_key_scan($lines, $ROSTER_LOOSE_RE);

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
    my ($shape, $states) = _collect_review_states(\@lines);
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
corroboration>: exec reports are swept scratch files, never preserved, so requiring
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

=item * C<ROUND_UNDECIDABLE> — the record cannot be read as a round: an empty or
unreadable file, an unclosed fence, an empty declared lens set, or an unusable
roster. It B<gates>; a record that cannot be parsed is not a clean one.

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
five C<REFUSAL_*> classes when it may not.

B<Context-sensitive return, deliberately.> In scalar context the class; in list
context C<($class, \%detail)>, where C<%detail> carries what a message needs and
a bare class cannot hold — the roster for C<REFUSAL_EVIDENCE_FREE>, the failure
class for C<REFUSAL_MARKER_UNUSABLE>, the lens and token for
C<REFUSAL_CONFIGURED_STATE>. Both enforcement points take the list form; the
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

    my ($round, $lines, $states) = _judge_round($file_path, undef, $phase_letter);

    # --- The floor -------------------------------------------------------
    if ($round eq ROUND_UNDECIDABLE) {
        # Both classes come from the SAME read the judgement used. Re-reading
        # the file to tell them apart would let the two answers disagree.
        return _refusal(REFUSAL_UNDECIDABLE_FENCE)
            if @$lines && (fence_map($lines))[1];
        # Everything else undecidable — an empty or unreadable file, an empty
        # declared lens set, an unusable roster — lands here. The message says
        # so rather than naming only the roster, which would send an operator
        # looking for a line that may not exist.
        return _refusal(REFUSAL_UNDECIDABLE_ROSTER);
    }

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

    # `deferred` is never a lens state: both exec SKILLs write it under
    # `## Changeset Review — Code (Deferred)`, a heading that does not end in
    # " Review" and so is never collected as one. Without this clause the token
    # is dead and the over-cap case — the one an operator configuring it means —
    # still closes.
    if (grep { $_ eq 'deferred' } @$listed) {
        return _refusal(REFUSAL_CONFIGURED_STATE,
                        {token => 'deferred',
                         where => '## Changeset Review — Code (Deferred)'})
            if _has_deferred_code_review($lines);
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
        REFUSAL_MARKER_UNUSABLE() => sub {
            my $why = $detail->{class} // '<unusable>';
            return "an off-record evidence marker is present but unusable ($why).\n"
                 . "  It is not being read as an exemption. A marker is bound to the file as\n"
                 . "  it stood when it was recorded, so any later edit invalidates it.\n";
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
(C<< <outside Task Reference> >>, C<< <empty> >>, C<< <malformed> >>), never the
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

    my ($in_idx, $out_idx) = _task_reference_key_scan($lines, $MARKER_LOOSE_RE);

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

    croak 'off_record_evidence_set: reason is required'
        unless defined $reason;
    # One anchored class covers the line-forging case (\n, \r), the ANSI-escape
    # variants (\e) and the Unicode line/paragraph separators in one stroke.
    croak 'off_record_evidence_set: reason contains a control character'
        if $reason =~ /[\x00-\x1f\x7f\x{2028}\x{2029}]/;
    croak 'off_record_evidence_set: reason may not look like a Task Reference key'
        if $reason =~ /\A- \*\*/;
    croak 'off_record_evidence_set: reason must not be blank'
        unless $reason =~ /\S/;
    croak 'off_record_evidence_set: reason exceeds 200 characters'
        if length($reason) > 200;

    my ($lines) = _read_normalised_for_write($file_path);
    my $digest = _marker_digest($lines);

    return _task_reference_set($file_path, 'Off-record evidence', $MARKER_KEY_RE,
                               $MARKER_LOOSE_RE, "$digest $reason");
}

=head1 PRIVATE FUNCTIONS

=cut

sub _read_lines {
    my ($file_path) = @_;
    open my $fh, '<', $file_path or return ();
    my @lines = <$fh>;
    close $fh;
    return @lines;
}

# The round taxonomy, in one walk. Returns ($round, \@lines, \%states) so that
# closure_refusal can consult the marker, the fence and the recorded states from
# the SAME read that produced the judgement. Two reads is the defect this shape
# exists not to introduce: they can disagree, and the disagreement is invisible.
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

    my ($shape, $states) = _collect_review_states(\@lines);

    # `//`, not `||`: behaviourally identical today, but it is what makes a
    # future empty entry take the guard below instead of silently falling back
    # to the five-lens default.
    my $expected = $PHASE_LENS_OVERRIDE{$phase_letter} // \@REVIEW_LENSES;
    return (ROUND_UNDECIDABLE, \@lines, $states) unless @$expected;

    my ($recorded, $why) = reviewers_launched_get(\@lines);
    if ($why) {    # $why is a CLASS, never the offending text
        carp "review round: unusable **Reviewers launched** line in $file_path: $why";
        return (ROUND_UNDECIDABLE, \@lines, $states);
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
    return (ROUND_NONE, \@lines, $states) unless $launched;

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
    return (ROUND_EVIDENCE_FREE, \@lines, $states) if $members == 0;

    # `deferred` bars COMPLETE only. It used to short-circuit the whole function,
    # which would now make a deferred round with non-terminal lenses read PARTIAL
    # instead of EVIDENCE_FREE — and so close.
    return (ROUND_COMPLETE, \@lines, $states)
        if $full == $seen && !_has_deferred_code_review(\@lines);

    return (ROUND_PARTIAL, \@lines, $states);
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
    # swept scratch files, so requiring one would have made `f` and `g`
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
        # legitimate shape for a phase whose scratch has been swept. What is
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
    return undef unless defined $file_path;
    # parse_dirname owns the `<num>-<type>-<slug>` grammar, and its own comment
    # records why: "a third reader in a third file is exactly what D6 of Task 265
    # removed". An inline regex here would have been that reader. Only $num is
    # consumed, so parse_dirname's wider `\w+` type class changes no answer.
    require CWF::TaskPath;
    my ($num) = CWF::TaskPath::parse_dirname(basename(dirname($file_path)));
    return undef unless defined $num && $num =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa;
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
my %REFUSE_VOCABULARY = map { $_ => 1 } ('findings', 'error', 'capture-absent', 'deferred');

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
        my ($loose) = _task_reference_key_scan($lines, $loose_re);
        if (defined $loose) {
            _replace_keeping_terminator($lines, $loose, $new);
        }
        else {
            my $insert = _task_reference_insert_point($lines);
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

# ONE fence-aware scan for a `- **Key**: …` line over already-slurped lines,
# reporting both positions the callers need: ($in_section_idx, $out_of_section_idx).
# Either may be undef; the first hit of each kind wins.
#
# Every other markdown scanner in reach carries the ``` toggle
# (find_field_line, _has_deferred_code_review, both loops of
# _collect_review_states). A scanner without it reads documentation as data —
# and CwF wf files routinely quote the very contracts they implement.
sub _task_reference_key_scan {
    my ($lines, $loose_re) = @_;

    my ($in_idx, $out_idx);
    my ($in_section, $seen_section) = (0, 0);
    my $fence = scalar fence_map($lines);

    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);

        if (!$in_section && !$seen_section && $t =~ $REF_SECTION_RE) {
            ($in_section, $seen_section) = (1, 1);
            next;
        }
        if ($in_section && $t =~ /^## /) { $in_section = 0; next }

        next unless $t =~ $loose_re;
        if ($in_section) { $in_idx  //= $i }
        else             { $out_idx //= $i }
    }

    return ($in_idx, $out_idx);
}

# Index at which a new `- **Key**: Value` line belongs: just past the last such
# line of the `## Task Reference` section. Falls back to just past the heading
# when the section carries no fields at all.
sub _task_reference_insert_point {
    my ($lines) = @_;

    my $in_section = 0;
    my $insert;
    my $fence = scalar fence_map($lines);
    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);
        if (!$in_section) {
            next unless $t =~ $REF_SECTION_RE;
            $in_section = 1;
            $insert = $i + 1;
            next;
        }
        last if $t =~ /^## /;
        $insert = $i + 1 if $t =~ /^- \*\*/;
    }
    return $insert;
}

# True when the file carries a deferred code-review section. Matched on the
# heading rather than on a bare `**State**: deferred` so an unrelated section
# using the word cannot make a phase look unreviewed, and so a heading present
# with no state still counts (a section that exists at all means the deferral
# happened).
sub _has_deferred_code_review {
    my ($lines) = @_;
    my $fence = scalar fence_map($lines);
    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);
        return 1 if $t =~ /^## Changeset Review\b.*\bDeferred\b/i;
    }
    return 0;
}

# Returns ($from, $to) — the line range of the LAST `## Plan Review` block,
# starting AFTER its own heading and bounded at the next top-level heading so a
# later `## Status` section cannot contribute to it. The empty list when the
# file carries no such block; a caller distinguishes the two by list length.
#
# $fence is passed IN rather than recomputed: both callers already hold the
# whole-file map, and a second walk here is how the block bounds and the section
# scan come to disagree about what is inside a fence.
sub _last_plan_review_range {
    my ($lines, $fence) = @_;

    my $last_plan_block;
    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);
        $last_plan_block = $i if $t =~ /^## Plan Review\b/;
    }
    return () unless defined $last_plan_block;

    my $from = $last_plan_block + 1;
    my $to   = $#$lines;
    for my $i ($from .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);
        if ($t =~ /^## /) { $to = $i - 1; last }
    }
    return ($from, $to);
}

# Returns ($shape, \%states) where $shape is 'plan', 'exec', or undef (no review
# record at all) and %states maps a canonical lens name to
# { state => $token, report => $repo_relative_path_or_undef }.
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

    my ($shape, $from, $to);
    if (my ($block_from, $block_to) = _last_plan_review_range($lines, $fence)) {
        $shape = 'plan';
        $from  = $block_from;
        $to    = $block_to;
    }
    else {
        $shape = 'exec';
        $from  = 0;
        $to    = $#$lines;
    }

    # Heading depth differs by shape: `### <Lens> Review` inside a plan block,
    # `## <Lens> Review` at top level for exec.
    my $head_re = $shape eq 'plan' ? qr/^### (.+?) Review\s*$/ : qr/^## (.+?) Review\s*$/;

    my %states;
    my $current;
    for my $i ($from .. $to) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);

        if ($t =~ $head_re) {
            my $name = $lens_of{ lc $1 };
            $current = $name;                       # undef for an unknown lens
            $states{$name} ||= {} if defined $name;
            next;
        }
        # A heading of any depth ends the current lens, so a state written under
        # a following section cannot be attributed to the preceding lens.
        if ($t =~ /^#{2,4} /) { $current = undef; next }
        next unless defined $current;

        if ($t =~ /^\*\*State\*\*:\s*(.+?)\s*$/) {
            $states{$current}{state} //= lc $1;
        }
        elsif ($t =~ /^Report:\s*`(.+?)`\s*$/) {
            $states{$current}{report} //= $1;
        }
    }

    return (undef, {}) unless %states;
    return ($shape, \%states);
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
#     statuses   => [...] } # parsed, 'Unknown' dropped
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

    return { determined => 0, files_seen => 0, statuses => [] }
        unless -d $task_dir;

    # The type sniff, the version detection and the backend choice were all
    # done here by hand. They are now one call to the owner (Task 265), which
    # is also where the "no default to feature" rule lives — a directory name
    # that does not parse is undeterminable rather than silently measured
    # against the feature set.
    my $cmp = CWF::TaskLayout::compare($task_dir);

    return { determined => 0, files_seen => 0, statuses => [] }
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
    for my $file_name (@{ $cmp->{present} }) {
        my $status = status_get("$task_dir/$file_name");
        push @statuses, $status if $status ne "Unknown";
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

    return {
        determined => 1,
        files_seen => $on_disk,
        statuses   => \@statuses,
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

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>

=head1 SEE ALSO

L<CWF::MarkdownParser>, L<CWF::WorkflowFiles>, L<TaskContextInference>

=cut
