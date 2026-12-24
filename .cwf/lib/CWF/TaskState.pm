package CWF::TaskState;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(carp croak);
use Errno ();          # populates %! for the ENOENT tests in the round readers
use File::Basename;
use File::Spec;
use Scalar::Util ();
use CWF::WorkflowFiles qw(load_config config_file_present phase_letter_of
                          task_reference_locate);
use CWF::IO qw(decode_text encode_text read_text write_text);
use Digest::SHA qw(sha256_hex);
use List::Util ();
use CWF::TaskLayout ();
use CWF::TaskPath ();
use CWF::MarkdownParser qw(find_field_line find_field_line_lines fence_map
                           headings heading_extent section_bounds);
use CWF::ArtefactHelpers qw(record_identity record_digest one_line);
use CWF::Common qw($STATE_LINE_RE $SUMMARY_LINE_RE $REPORT_LINE_RE $WINDOW_PREFIX_RE
                   $SKIP_NAME_RE $SKIP_PAIR_RE skipped_text
                   record_free_text_ok masked_report_ok @GIT_LOCATION_VARS);

our @EXPORT_OK = qw(
    state_done
    state_achievable
    status_percent
    status_get
    status_set
    status_is_valid
    status_is_terminal
    anchor_get
    baseline_get
    reviewers_launched_get
    reviewers_skipped_get
    reviewers_overlap
    wf_lens_set
    review_wf_file
    phase_set_record_set
    task_type_header_set
    plan_review_header_get
    plan_review_states_get
    review_record_masked
    review_record_masked_hash
    exec_run_key_get
    round_letter
    round_phase
    round_phase_letter
    letter_family
    round_stem_of
    round_family
    review_states_of_lines
    status_of_lines
    check_named_args
    keeps_rounds
    shared_rounds
    records_windows
    resolves_findings
    stem_round
    backlog_uids
    deferred_security_flags
    rate_text
    resolutions_path
    known_to_git
    record_in_git
    waiver_cover
    round_record_read
    compose_round
    phase_round_records
    round_record_parse
    round_shape
    round_record_of_wf
    latest_end
    latest_run
    previous_round
    decline_reason_of
    is_decline_reason
    @DECLINE_REASONS
    off_record_evidence_get
    off_record_evidence_verify
    off_record_evidence_reseal
    disposition_seal_verifies
    disposition_reseal
    resolutions_parse
    code_review_disposition_set
    code_review_disposition_get
    ROUND_COMPLETE
    ROUND_EVIDENCE_FREE
    ROUND_PARTIAL
    ROUND_NONE
    ROUND_TERMINAL
    ROUND_UNDECIDABLE
    REFUSAL_ROUND_NOT_TERMINAL
    REFUSAL_FINDING_UNRESOLVED
    REFUSAL_THIRD_ROUND_NEEDS_OWNER
    REFUSAL_ROUND_LIMIT_REACHED
    REFUSAL_ROUND_LIMIT_INVALID
    round_limit
    max_review_rounds_invalid
    run_record_keys
    compose_run_record
    compose_blank_record
    parse_run_record
    migrate_round_record
    migrate_owner_record
    migrate_review_blocks
    template_version_lines
    finding_key
    compose_resolutions
    resolutions_read
    finding_resolution_refusal
    third_round_refusal
    owner_question
    at_limit
    limit_decision
    is_security_finding
    round_labels
    counted_rounds
);

our $VERSION = '1.0.0';

# The shapes a round's lens states can take.
use constant {
    ROUND_COMPLETE      => 'complete',        # every lens terminal AND corroborated
    ROUND_EVIDENCE_FREE => 'evidence-free',   # a round ran and produced NO terminal state
    ROUND_PARTIAL       => 'partial',         # some evidence, not all of it
    ROUND_NONE          => 'none',            # no round was launched at all
    ROUND_UNDECIDABLE   => 'undecidable',     # the record cannot be read as a round
    ROUND_TERMINAL      => 'terminal',        # round_shape: every launched lens terminal
};

use constant {
    REFUSAL_ROUND_NOT_TERMINAL      => 'round-not-terminal',
    REFUSAL_FINDING_UNRESOLVED      => 'finding-unresolved',
    # The run boundary's, not closure's: opening a third round needs the owner.
    REFUSAL_THIRD_ROUND_NEEDS_OWNER => 'third-round-needs-owner',
    # Task 302.6 (D6), the v2.2 forms: the configured limit reached, or a
    # max_review_rounds setting that is invalid, which stops every round.
    REFUSAL_ROUND_LIMIT_REACHED     => 'round-limit-reached',
    REFUSAL_ROUND_LIMIT_INVALID     => 'round-limit-invalid',
};

# Where the refusals that end with the owner's choice point (Task 319): one
# procedure, so no refusal prints a command whose form can drift from it.
my $OWNER_CHOICE_TEXT = "  How: \"Putting an owner choice\" in .cwf/docs/skills/security-review.md"
                      . " (ask with --question, record with --dialog).\n";

# The round limit's owner conditions (Task 305, c- D6), in glossary terms, for
# control's line and the gate's explanation; limit_decision names them.
our %LIMIT_OWNER_TEXT = (
    'uncountable' => 'whether the phase is at its round limit cannot be told',
    'unreadable'  => 'a review record cannot be read',
    'limit'       => 'the round limit is missing or changed',
    'no-verdict'  => 'a reviewer gave no verdict',
    'count'       => 'a finding count cannot be read',
    'flags'       => 'a flag does not match the round\'s findings',
    'raised'      => 'a finding is raised for the owner',
    'security'    => 'a security finding is not settled',
    'limit-config' => 'the max_review_rounds setting is invalid',
);

# What settles a condition no waiver or re-review can (neither is read before
# the failure), or undef for the rest. `uncountable`: a damaged round record
# may be tampering, so its repair is the owner's, never rewritten to get below
# the limit. `limit-config`: the setting is the agent's to fix, as before a
# round opens (`round-limit-invalid`). Control, the gate and validate all print
# it through limit_repair_text.
my %LIMIT_REPAIR = (
    'uncountable'  => 'put this to the owner: the round records named need repair (a waiver '
                    . 'or re-review cannot settle it; nothing rewrites them automatically)',
    'limit-config' => 'fix the max_review_rounds setting, then retry (a waiver or re-review '
                    . 'cannot settle it)',
);

sub limit_repair_text {
    my ($condition) = @_;
    return $LIMIT_REPAIR{ $condition // '' };
}

# _at_limit's tagged deaths: the condition each one means, and its prefix. The
# die sites build the prefix here (_at_limit_die) and _at_limit_failure reads it
# back, so the two cannot drift. An untagged death (the rounds cannot be
# counted) is `uncountable`.
my %AT_LIMIT_TAG = ('unreadable' => 'owner-record: ', 'limit-config' => 'limit-config: ');

sub _at_limit_die {
    my ($condition, $msg) = @_;
    # A plain die: an unknown condition is this module's defect, reported here.
    die(($AT_LIMIT_TAG{$condition} // die "_at_limit_die: no tag for '$condition'") . $msg);
}

# $err without its tag, and the condition the tag means.
sub _at_limit_failure {
    my ($err) = @_;
    for my $condition (sort keys %AT_LIMIT_TAG) {
        my $tag = $AT_LIMIT_TAG{$condition};
        return (substr($err, length $tag), $condition) if index($err, $tag) == 0;
    }
    return ($err, 'uncountable');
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

    my $map = _status_map();

    # Look up status (try exact match first, then case-insensitive)
    if (exists $map->{$status}) {
        return $map->{$status};
    }

    # Try lowercase
    my $lower = lc($status);
    for my $key (keys %$map) {
        if (lc($key) eq $lower) {
            return $map->{$key};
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

# status_get over lines already read (the migration reads files at HEAD).
sub status_of_lines {
    my ($lines) = @_;
    my ($line_idx, $value) = _find_status_line_lines($lines);
    return defined $line_idx ? $value : 'Unknown';
}

=head2 status_set($file_path, $new_status)

Updates the status value in a workflow markdown file.

Validates C<$new_status> against C<cwf-project.json> status-values.
Idempotent in content: returns 1 if the status line changed, 0 if it was already
at the target value. The zero case still rewrites the file once when its on-disk
terminators are not already LF, after which the early return holds forever.

The write is a whole-file rewrite through C<CWF::IO::write_text> -- same-directory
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
the entry's. C<CWF::IO::write_text>'s C<'preserve'> refuses a symlink for the same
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
is stated here rather than left to look like an oversight. C<CWF::IO::write_text>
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

    my $map = _status_map();
    unless (exists $map->{$new_status}) {
        my $list = join ', ', sort keys %$map;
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
    return exists _status_map()->{$status};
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
my $SKIPPED_KEY_RE  = qr/^- \*\*Reviewers skipped\*\*:\s*($SKIP_PAIR_RE(?:,$SKIP_PAIR_RE)*)\s*\z/;
my $SKIPPED_LOOSE_RE = qr/^- \*\*Reviewers skipped\*\*:/i;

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
our @REVIEW_LENSES = ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment',
                      'Privacy');
my %REVIEW_TERMINAL = ('no findings' => 1, 'findings' => 1);

# A DERIVATION over @REVIEW_LENSES, not a second copy of the names. Three jobs:
# section recognition, roster validation, and the lowercase→heading mapping the
# roster reader returns. All three must agree or the union below mixes
# vocabularies.
my %lens_of = map { lc($_) => $_ } @REVIEW_LENSES;

# The roster's one canonicaliser: a reviewer name trimmed and lowercased, or undef
# for one outside the vocabulary. Every roster and skipped-set comparison keys on it.
sub _roster_key {
    my ($name) = @_;
    return undef unless defined $name;
    my $key = lc($name =~ s/\A\s+|\s+\z//gr);
    return exists $lens_of{$key} ? $key : undef;
}

# Phases whose reviewer MAP is narrower than the canonical five. Every other
# phase uses @REVIEW_LENSES; NO phase may map to an empty list — review_complete
# enforces that rather than trusting this comment.
# The MAPs are declared in:
#   .claude/skills/cwf-implementation-exec/SKILL.md   (five)
#   .claude/skills/cwf-testing-exec/SKILL.md          (two — this override)
#   .cwf/docs/skills/plan-review.md                   (five, fifth conditional)
#   .cwf/docs/skills/retrospective-extras.md          (privacy only, Task 325)
# `our` for the same reason as @REVIEW_LENSES: unexported and outside the
# documented interface, but t/checkpoint-anchor.t must be able to `local` an
# empty entry to prove the empty-set guard actually fires.
our %PHASE_LENS_OVERRIDE = ( g => ['Security', 'Best-Practice', 'Privacy'], j => ['Privacy'] );

# The privacy lens (Task 317) is expected from the first task created after it
# shipped. A phase of an earlier task was reviewed before the lens existed, so
# requiring it there would make every earlier record read as incomplete; Task
# 317 itself runs the lens where it is available, which the union with the
# roster counts. An undeterminable vintage reads as earlier, as the preserve
# cutover's does.
use constant PRIVACY_LENS_CUTOVER => 318;

# The lenses a phase must record: the phase's set, less Privacy before the
# cutover. The one source _judge_round reads.
sub expected_lenses {
    my ($letter, $vintage) = @_;
    my $set = $PHASE_LENS_OVERRIDE{$letter} // \@REVIEW_LENSES;
    # j's only lens is Privacy: an adopter's task numbers may sit below the cutover.
    return $set if $letter eq 'j' || (defined $vintage && $vintage >= PRIVACY_LENS_CUTOVER);
    return [grep { $_ ne 'Privacy' } @$set];
}

my $ANCHOR_LOOSE_RE = qr/^- \*\*Review Anchor\*\*:/;

# The other record lines as their readers parse them (_collect_review_states,
# _run_key_value, _find_status_line), declared once so review_record_masked
# masks exactly the lines a reader takes and no other. The lens lines
# ($STATE_LINE_RE, $SUMMARY_LINE_RE, $REPORT_LINE_RE) are imported from
# CWF::Common, shared with security-review-changeset's verdict reader.
my $RUN_KEY_LINE_RE   = qr/^Run key:\s*(.+?)\s*$/;
my $STATUS_SECTION_RE = qr/^## (?:Current )?Status\s*$/i;
my $STATUS_KEY_RE     = qr/^\*\*Status\*\*:\s*(.+?)\s*$/;

sub anchor_get {
    my ($file_path) = @_;
    my @lines = _lines_or_none($file_path);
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
    my ($sha, $why) = baseline_from_lines([_lines_or_none($file_path)]);
    return ($sha, $why) if wantarray;
    croak "baseline_get: $file_path: $why" if defined $why && $why ne 'absent' && $why ne 'malformed';
    return $sha;
}

# baseline_from_lines(\@lines) - baseline_get's parse, on lines already read
# (split /^/, newlines kept): ($sha, $why), list context only. CWF::Upstream
# reads the task plan from a commit, not from disk (Task 309).
sub baseline_from_lines {
    my ($lines) = @_;
    my $loc = task_reference_locate($lines, $BASELINE_LOOSE_RE);
    return (undef, $loc->{cut}) if defined $loc->{cut};
    my (undef, $sha) = find_field_line_lines($lines, $REF_SECTION_RE, $BASELINE_KEY_RE);
    return ($sha, undef) if defined $sha;
    return (undef, defined $loc->{in_idx} ? 'malformed' : 'absent');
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
        my $key = _roster_key($tok);
        return ([], '<unknown reviewer name>') unless defined $key;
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

Returns C<($found_block, $run_key)> for the B<last> review block in
C<$content>: C<## Plan Review> at format version 2.1 (the default), C<## Review:>
at 2.2, selected by the optional second argument. C<$found_block> is 1 when a block exists at all; C<$run_key> is the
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
    my ($content, $version) = @_;
    $version //= '2.1';
    return (0, undef) unless defined $content && length $content;

    my @lines = split /^/, $content;
    my $fence = scalar fence_map(\@lines);
    my ($from, $to) = _last_plan_review_range(\@lines, $fence, $version);
    return (0, undef) unless defined $from;

    for my $i ($from .. $to) {
        next if $fence->[$i];
        chomp(my $t = $lines[$i]);
        my ($is, $key) = _run_key_value($t);
        next unless $is;
        return (1, length $key ? $key : undef);
    }
    return (1, undef);
}

# The one parse of a `Run key:` line, shared by the plan block's accessor and the
# exec one (Task 302.2). Returns (1, $key) — backticks stripped, possibly empty —
# for a Run key line, else (0).
sub _run_key_value {
    my ($t) = @_;
    return (0) unless $t =~ $RUN_KEY_LINE_RE;
    my $key = $1;
    $key =~ s/\A`\s*//;
    $key =~ s/\s*`\z//;
    return (1, $key);
}

=head2 exec_run_key_get(\@lines)

C<($found, $key)> for an exec wf file's own C<Run key:> line (Task 302.2): the one
unfenced C<Run key:> line outside every C<## Plan Review> block, which the exec
skills write beside the lens states to name the round. C<(0, undef)> when there is
none; C<(1, undef)> when there is more than one, or its value is empty, or a
C<# x> heading cut a plan block short (so which side of that block a line sits on
cannot be told) — a round whose name cannot be read, which is never the same as
no round. Same line parse as C<plan_review_header_get>.

=cut

sub exec_run_key_get {
    my ($lines) = @_;
    my $fence = scalar fence_map($lines);
    my ($found, $key) = _exec_run_key($lines, $fence,
                                      [_plan_review_spans($lines, headings($lines, $fence))]);
    return ($found, $key);
}

# exec_run_key_get's rule, shared with review_record_masked so the line the mask
# deletes is exactly the line the reader takes: ($found, $key, $index), $key and
# $index defined only for a readable key.
sub _exec_run_key {
    my ($lines, $fence, $plan) = @_;
    my @at;
    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        next if grep { $i >= $_->[0] && $i <= $_->[1] } @$plan;
        chomp(my $t = $lines->[$i]);
        my ($is, $key) = _run_key_value($t);
        push @at, [$i, $key] if $is;
    }
    return (0, undef, undef) unless @at;
    return (1, undef, undef) if @at > 1 || !length $at[0][1] || grep { $_->[2] } @$plan;
    return (1, $at[0][1], $at[0][0]);
}

# --- The round record (Task 302.2) -------------------------------------------
#
# Which phase's rounds carry a `round` record, and the letter of its phase file:
# CWF::WorkflowFiles holds the one statement of the table (Task 306, D2); this
# is this module's private copy of it. A test asserts each changeset entry
# against phase_letter_of, so the table cannot drift from the file names.
my %ROUND_LETTER = %{ CWF::WorkflowFiles::round_table() };

# Which letters keep rounds, by format version (Task 302.6, D1/D8). Private to
# round_family and round_letter, so no caller can get a family for a letter its
# task's version does not round-keep.
my %KEEPS_ROUNDS = (
    '1.0' => {}, '2.0' => {},
    '2.1' => { map { $_ => 1 } qw(d f g) },
    '2.2' => { map { $_ => 1 } qw(b c d f g j) },
);

# D13 (Task 302.6): the v2.1 path is deprecated. Once per process, on stderr
# only (stdout is unchanged), when a dispatch point meets a v2.1 task while the
# pool is newer, so nothing is said before there is a version to migrate to.
my $DEPRECATION_SAID;
sub _deprecation_notice {
    my ($version) = @_;
    return if $DEPRECATION_SAID || ($version // '') ne '2.1';
    my $pool = eval { CWF::WorkflowFiles::pool_version() } // return;
    return unless CWF::Common::version_cmp($pool, $version) > 0;
    $DEPRECATION_SAID = 1;
    print STDERR "[CWF] notice: v2.1 task files are deprecated and will be removed in the next"
               . " large release; migrate with .cwf/scripts/migrations/migrate-v2.1-to-v2.2\n";
    return;
}

# Whether $version keeps rounds for $letter; throws format-version-unknown for a
# version outside the table. The explicit-version form, for a writer composing
# for a target version (the migration) rather than reading a task's.
sub keeps_rounds {
    my ($version, $letter) = @_;
    my $set = defined $version ? $KEEPS_ROUNDS{$version} : undef;
    CWF::TaskPath::format_version_refusal('format-version-unknown',
        'format version ' . ($version // '(none)') . ' has no round rules')
        unless $set;
    return $set->{ $letter // '' } ? 1 : 0;
}

# The letter of a family's phase in a task at $path (a task directory or a wf
# file in it), or undef where the task's format version keeps no rounds for it.
# Rethrows detect_format's typed refusal (a missing path included).
sub round_letter {
    my ($family, $phase, $path) = @_;
    my $letter = round_phase_letter($family, $phase) // return undef;
    my $version = CWF::TaskPath::detect_format($path);
    _deprecation_notice($version);
    return keeps_rounds($version, $letter) ? $letter : undef;
}

# The pure table lookups, used after a gate or where a gate has already read
# the version: none reads a task or says the deprecation notice.
sub round_phase {
    my ($family, $letter) = @_;
    return undef unless defined $family && defined $letter && $ROUND_LETTER{$family};
    my %by = reverse %{ $ROUND_LETTER{$family} };
    return $by{$letter};
}

sub round_phase_letter {
    my ($family, $phase) = @_;
    return undef unless defined $family && defined $phase && $ROUND_LETTER{$family};
    return $ROUND_LETTER{$family}{$phase};
}

sub letter_family {
    my ($letter) = @_;
    my ($family) = grep { defined round_phase($_, $letter) } sort keys %ROUND_LETTER;
    return $family;
}

# The review family whose round records a phase letter keeps in the task at
# $path (`plan` for b-d, `changeset` for f and g), or undef where the task's
# format version keeps no rounds for the letter. Throws as round_letter does.
sub round_family {
    my ($letter, $path) = @_;
    my $version = CWF::TaskPath::detect_format($path);
    _deprecation_notice($version);
    return undef unless keeps_rounds($version, $letter);
    return letter_family($letter);
}

# The round a phase stem's review keeps in the task at $path:
# ($family, $phase, $letter), or the empty list when its format version keeps
# none for the stem. The review token comes from CWF::TaskLayout::review_token_of,
# the one statement of the `<type>-plan` rule. Throws as round_letter does.
sub stem_round {
    my ($stem, $path) = @_;
    my $token = CWF::TaskLayout::review_token_of($stem) // return ();
    my $version = CWF::TaskPath::detect_format($path);
    _deprecation_notice($version);
    my $family = $token eq $stem ? 'changeset' : 'plan';
    my $letter = round_phase_letter($family, $token) // return ();
    return keeps_rounds($version, $letter) ? ($family, $token, $letter) : ();
}

# Whether the phase's findings must be resolved before closure (D-J): v2.1 asks
# it of d- and g- only, v2.2 of every phase that keeps rounds (Task 302.6, D5).
# The one statement of that rule, for the closure gate, control and the
# resolution helper. Throws as round_family does.
sub resolves_findings {
    my ($letter, $path) = @_;
    # The headers only: the status path reads no git (t/phase-set-status-no-git.t).
    # A 2.2 task read as 2.1 is refused by history where it decides something
    # (Task 326 D9): control's first check, closure and the producer.
    return version_resolves_findings(CWF::TaskPath::detect_format($path), $letter);
}

# The rule itself, for a caller that already holds the version.
sub version_resolves_findings {
    my ($version, $letter) = @_;
    return 0 unless keeps_rounds($version, $letter);
    return $version eq '2.1' ? ($letter eq 'd' || $letter eq 'g' ? 1 : 0) : 1;
}

my $ROUND_MAX_BYTES = 4096;

# The digest line closing a digest-bound record — the round file's last line and
# the disposition block's — sealed by record_digest (12 hex).
my $DIGEST_LINE_RE = qr/\Adigest ([0-9a-f]{12})\z/a;

=head2 round_record_read($task_dir, family => $f, letter => $x, key => $k)

C<(\%rec, undef)> for the verified C<round> record of one preserved run, or
C<(undef, $reason)>. C<%rec>: C<task>, C<phase> (the letter), C<start> and C<end>
(changeset) or C<masked> (plan), C<lenses> (reviewer =E<gt> state), C<lens_order>,
C<skipped> (reviewer =E<gt> skip reason, for a lens recorded without an agent),
C<digest>, C<family>, C<key>.

An unknown family or letter croaks — a caller fault; a key failing C<$RUN_KEY_RE> is
C<run-key-unreadable>; both before any path is formed. The run directory is
reached by C<CWF::DirWalk::in_dir> (from the git root when the task directory is
under it, else from the task directory), so no level below the anchor is a
symlink. Then C<record-absent> (no C<round> file), C<record-unreadable> (a
symlink, not a regular file, larger than 4096 octets, or any other read failure,
including a run directory the walk refused), C<record-field-invalid> (the
grammar), C<identity-unavailable> (the task directory's name carries no task
number, so there is no identity to verify against), C<digest-unverified> (the digest does not verify against
C<task E<lt>nE<gt> phase E<lt>xE<gt>> taken B<from the path> — the task directory's
number and the letter argument, never the file — so a record copied to another
task's or phase's run directory fails), C<phase-mismatch> (its own identity line
names another task or phase).

=cut

sub round_record_read {
    my ($task_dir, %args) = @_;
    check_named_args('round_record_read', \%args, [qw(family letter key)], []);
    my ($family, $letter, $key) = @args{qw(family letter key)};
    my $phase = round_phase($family, $letter);
    croak "round_record_read: no round record for family '$family' letter '$letter'"
        unless defined $phase;
    my $rel = CWF::Common::preserved_rel(family => $family, phase => $phase, key => $key);
    return (undef, 'run-key-unreadable') unless defined $rel;

    my ($octets, $why) = _round_file_octets($task_dir, $rel);
    return (undef, $why) unless defined $octets;

    # _task_num_of_path reads the number of the directory a file sits in.
    my $num = _task_num_of_path(File::Spec->catfile($task_dir, 'round'));
    return _round_parse($octets, family => $family, num => $num, letter => $letter,
                        key => $key, version => CWF::TaskPath::detect_format($task_dir));
}

# The anchor and the path below it a read walks: the git root when the task
# directory is under it (every level then refused as a symlink), else the task
# directory itself.
sub _round_anchor {
    my ($task_dir, $rel) = @_;
    my $root = CWF::Common::find_git_root();
    if (defined $root && length $root && index($task_dir, "$root/") == 0) {
        return ($root, substr($task_dir, length($root) + 1) . (length $rel ? "/$rel" : ''));
    }
    return ($task_dir, $rel);
}

# The `round` file's octets from inside its run directory, or (undef, $reason).
# $name and $max select another record of the run directory (`resolutions`).
sub _round_file_octets {
    my ($task_dir, $rel, $name, $max) = @_;
    ($name, $max) = ('round', $ROUND_MAX_BYTES) unless defined $name;
    require CWF::DirWalk;
    my ($ok, $octets, $why) = CWF::DirWalk::in_dir(_round_anchor($task_dir, $rel), sub {
        my ($o, $rwhy) = CWF::IO::read_bytes($name, max => $max);
        return ($o, undef) if defined $o;
        return (undef, $rwhy eq 'absent' ? 'record-absent' : 'record-unreadable');
    });
    return (undef, 'record-unreadable') unless $ok;
    return ($octets, $why);
}

# The family's tree fields and the grammar each value must meet, in record order:
# the writer below and the parser after it share them, as CWF::Common's marker
# writer and parser share theirs, so the two halves of the grammar cannot drift.
#
# By format version (Task 302.6, D3): v2.2 records a plan round by its reviewed
# start and end, as a changeset round, so every family has one record shape.
my $REV_TREES = [[start => $CWF::Common::REV_RE], [end => $CWF::Common::REV_RE]];
my %ROUND_TREES = (
    '2.1' => { changeset => $REV_TREES, plan => [[masked => $CWF::Common::MASKED_RE]] },
    # Task 324: a v2.2 round records no window, the seal commit is the range.
    # A record written before it carries start and end; the parser still reads them.
    '2.2' => { changeset => [], plan => [] },
);

# The tree spec for $family at $version, or undef for a version without one.
sub _round_trees {
    my ($version, $family) = @_;
    my $by = $ROUND_TREES{ $version // '' } or return undef;
    return $by->{ $family // '' };
}

# Whether $version is the one with the same round mechanics for every reviewed
# phase (v2.2, D0). Named by the version, never "not 2.1", so a version the
# tables do not know is never taken for it.
sub shared_rounds {
    my ($version) = @_;
    return ($version // '') eq '2.2' ? 1 : 0;
}

# Whether the producer owns the boundary of $family's rounds at $version: in
# v2.2 every family (the seal commit is the window, Task 324), in v2.1 those
# whose records carry an end. The one statement of that rule.
sub records_windows {
    my ($family, $version) = @_;
    return 1 if shared_rounds($version) && _round_trees($version, $family);
    my $t = _round_trees($version, $family) or return 0;
    return (grep { $_->[0] eq 'end' } @$t) ? 1 : 0;
}
my %ROUND_STATE_OK = map { $_ => 1 } @CWF::Common::ROUND_LENS_STATES;
my $NOT_RECORDED = 'not recorded';

=head2 compose_round(family => …, task => …, letter => …, lenses => [[lens, state], …], skipped => [[lens, reason], …], start => …, end => … | masked => …)

C<($octets, undef)> — the C<round> file's bytes, sealed with C<record_digest> over
the C<task E<lt>nE<gt> phase E<lt>xE<gt>> identity C<round_record_read> verifies —
or C<(undef, $why)>. Every field is validated against the grammar C<_round_parse>
enforces, so a record this writes always reads back. C<start>/C<end> for the
changeset family, C<masked> for the plan family. The lens states are passed in:
the caller holds C<classify_dir>'s answer. C<skipped> (optional) names the lenses
recorded without an agent, each written C<lens E<lt>nameE<gt> skipped
E<lt>reasonE<gt>> after the launched ones; no lens may be in both, and each pair
must be one C<CWF::Common::skip_admitted> admits.

=cut

my %ROUND_ARGS = map { $_ => 1 } qw(family task letter lenses skipped start end masked version
                                    limit ignored head refreshed);

# The lenses a refresh took in (Task 318, D4): v2.2 only, the record's last
# line before the digest, each a launched lens now holding a verdict.
my $ROUND_REFRESHED_RE = qr/\Arefreshed ([a-z-]+(?:,[a-z-]+)*)\z/a;

# A lens the round recorded without launching it, and the reason (CWF::Common's
# closed set): written after the launched lenses, inside the digest.
my $ROUND_SKIPPED_RE = qr/\Alens ($SKIP_NAME_RE) skipped ($SKIP_NAME_RE)\z/a;

# The `findings` lens fields (Task 305, c- D4): the reviewer's count, its
# security designations, and the kept report's body bound (the octets after the
# header's Author Response stub, as preserved). Every field is optional on read.
my $LENS_DETAIL_RE =
    qr/\Afindings(?: ([1-9][0-9]{0,3}))?(?: security ([1-9][0-9]{0,3}(?:,[1-9][0-9]{0,3})*))?(?: body ([0-9]{1,9}) ([0-9a-f]{12}))?\z/a;
my $ROUND_LIMIT_RE   = qr/\Alimit ([1-9][0-9]{0,2})\z/a;
my $ROUND_IGNORED_RE = qr/\Aignored ([0-9a-f]{12}|unreadable)\z/a;
# The HEAD commit when the round was recorded (Task 305 f- round 4): the record
# otherwise holds trees only, so a commit made after the round, with the working
# tree reverted to the reviewed copy, would leave no trace the decision can see.
my $ROUND_HEAD_RE    = qr/\Ahead ([0-9a-f]{40})\z/a;

# The `lens <name> findings …` line text for one lens's detail, or undef when a
# field fails the grammar.
sub _lens_detail_text {
    my ($d) = @_;
    my $t = 'findings';
    $t .= " $d->{count}" if defined $d->{count};
    $t .= ' security ' . join(',', @{ $d->{security} }) if @{ $d->{security} // [] };
    $t .= " body $d->{body}[0] $d->{body}[1]" if $d->{body};
    return $t =~ $LENS_DETAIL_RE ? $t : undef;
}

sub compose_round {
    my (%f) = @_;
    my @unknown = grep { !$ROUND_ARGS{$_} } sort keys %f;
    return (undef, "unknown field(s): @unknown") if @unknown;
    my $family  = $f{family} // '';
    my $version = $f{version} // '2.1';
    my $trees   = _round_trees($version, $family);
    return (undef, "no round record for family '$family' phase '" . ($f{letter} // '')
                   . "' at format version $version")
        unless defined round_phase($family, $f{letter}) && $trees
            && $KEEPS_ROUNDS{$version}{ $f{letter} };
    my $identity = record_identity($f{task}, $f{letter});
    return (undef, 'no task identity') unless defined $identity;

    my @l = ($identity);
    for my $t (@$trees) {
        my ($k, $re) = @$t;
        # v2.2's `<field> not recorded` (Task 302.6, D10): the migration's form
        # for a field an old record never had; it reads back as no value.
        if (shared_rounds($version) && defined $f{$k} && $f{$k} eq $NOT_RECORDED) {
            push @l, "$k $NOT_RECORDED";
            next;
        }
        return (undef, "bad $k") unless defined $f{$k} && $f{$k} =~ $re;
        push @l, "$k $f{$k}";
    }
    my %seen;
    return (undef, 'no lenses') unless ref $f{lenses} eq 'ARRAY' && @{ $f{lenses} };
    for my $pair (@{ $f{lenses} }) {
        my ($lens, $state, $detail) = @$pair;
        return (undef, 'bad lens')
            unless CWF::Common::is_changeset_reviewer($lens) && !$seen{$lens}++;
        return (undef, "bad state for $lens") unless defined $state && $ROUND_STATE_OK{$state};
        if ($detail && $state eq 'findings') {
            my $t = _lens_detail_text($detail) // return (undef, "bad findings detail for $lens");
            push @l, "lens $lens $t";
            next;
        }
        push @l, "lens $lens $state";
    }
    return (undef, 'bad skipped') unless ref($f{skipped} // []) eq 'ARRAY';
    return (undef, 'a lens both launched and skipped')
        if defined reviewers_overlap([map { $_->[0] } @{ $f{lenses} }], $f{skipped} // []);
    for my $pair (@{ $f{skipped} // [] }) {
        my ($lens, $reason) = @$pair;
        return (undef, 'bad skipped lens')
            unless CWF::Common::is_changeset_reviewer($lens) && !$seen{$lens}++;
        return (undef, "bad skip reason for $lens")
            unless CWF::Common::skip_admitted($lens, $reason);
        push @l, "lens $lens skipped $reason";
    }
    # `limit`, `ignored` and `head` (Task 305), v2.2 only, each optional.
    if (defined $f{limit} || defined $f{ignored} || defined $f{head}) {
        return (undef, 'limit, ignored and head are v2.2 fields') unless shared_rounds($version);
    }
    if (defined $f{limit}) {
        return (undef, 'bad limit') unless "limit $f{limit}" =~ $ROUND_LIMIT_RE;
        push @l, "limit $f{limit}";
    }
    if (defined $f{ignored}) {
        return (undef, 'bad ignored') unless "ignored $f{ignored}" =~ $ROUND_IGNORED_RE;
        push @l, "ignored $f{ignored}";
    }
    if (defined $f{head}) {
        return (undef, 'bad head') unless "head $f{head}" =~ $ROUND_HEAD_RE;
        push @l, "head $f{head}";
    }
    if (defined $f{refreshed}) {
        return (undef, 'refreshed is a v2.2 field') unless shared_rounds($version);
        my %state = map { $_->[0] => $_->[1] } @{ $f{lenses} };
        my %once;
        return (undef, 'bad refreshed')
            unless ref $f{refreshed} eq 'ARRAY' && @{ $f{refreshed} }
                && !grep { !defined $state{$_} || $state{$_} eq 'capture-absent' || $once{$_}++ }
                         @{ $f{refreshed} };
        push @l, 'refreshed ' . join(',', @{ $f{refreshed} });
    }
    return (join('', map { "$_\n" } @l, 'digest ' . record_digest($identity, \@l)), undef);
}

# The record's grammar, whole-line anchored and in order, then its digest, then
# its identity line against the identity the path gives ($num, $letter): that
# line is composed by record_identity alone, so it is compared, never re-parsed.
sub _round_parse {
    my ($octets, %a) = @_;
    check_named_args('_round_parse', \%a, [qw(family letter key version)], ['num']);
    my ($family, $num, $letter, $key) = @a{qw(family num letter key)};
    my $trees = _round_trees($a{version}, $family);
    return (undef, 'record-field-invalid')
        unless $trees && length $octets && $octets =~ /\n\z/ && $octets !~ /\r/;
    my @lines = map { s/\n\z//r } split /^/, $octets;
    my @body  = @lines[0 .. $#lines - 1];
    my %rec = (family => $family, key => $key, lenses => {}, lens_order => [], skipped => {},
               lens_detail => {});
    my $bad = sub { (undef, 'record-field-invalid') };

    my $id = shift @lines // '';
    my @trees = @$trees;
    @trees = @$REV_TREES if shared_rounds($a{version}) && ($lines[0] // '') =~ /\Astart /;
    for my $t (@trees) {
        my ($k, $re) = @$t;
        my ($v) = (shift(@lines) // '') =~ /\A\Q$k\E (.*)\z/s;
        # v2.2: a field the migration could not supply reads as no value, so
        # no reader can take it for a tree (Task 302.6, D10).
        if (defined $v && shared_rounds($a{version}) && $v eq $NOT_RECORDED) {
            $rec{$k} = undef;
            $rec{not_recorded}{$k} = 1;
            next;
        }
        return $bad->() unless defined $v && $v =~ $re;
        $rec{$k} = $v;
    }
    # Launched lenses, then skipped ones, each lens once across both.
    while (@lines > 1) {
        my $l = shift @lines;
        # Nothing follows `refreshed` but the digest (Task 318).
        return $bad->() if exists $rec{refreshed};
        if (shared_rounds($a{version}) && $l =~ $ROUND_REFRESHED_RE) {
            my %once;
            my @r = split /,/, $1;
            return $bad->() if grep { ($rec{lenses}{$_} // 'capture-absent') eq 'capture-absent'
                                      || $once{$_}++ } @r;
            $rec{refreshed} = \@r;
            next;
        }
        # `limit`, `ignored`, `head`, in that order, after every lens line (Task 305).
        if (shared_rounds($a{version}) && $l =~ /\A(?:limit|ignored|head) /) {
            return $bad->() if exists $rec{head};
            if ($l =~ $ROUND_LIMIT_RE) {
                return $bad->() if exists $rec{limit} || exists $rec{ignored};
                $rec{limit} = $1 + 0;
                next;
            }
            if ($l =~ $ROUND_HEAD_RE) {
                $rec{head} = $1;
                next;
            }
            return $bad->() unless $l =~ $ROUND_IGNORED_RE && !exists $rec{ignored};
            $rec{ignored} = $1;
            next;
        }
        return $bad->() if exists $rec{limit} || exists $rec{ignored} || exists $rec{head};
        if ($l =~ $ROUND_SKIPPED_RE) {
            my ($lens, $reason) = ($1, $2);
            return $bad->() unless CWF::Common::skip_admitted($lens, $reason);
            return $bad->() if exists $rec{lenses}{$lens} || exists $rec{skipped}{$lens};
            $rec{skipped}{$lens} = $reason;
            next;
        }
        return $bad->() if %{ $rec{skipped} } || $l !~ /\Alens ([a-z-]+) (.+)\z/a;
        my ($lens, $state) = ($1, $2);
        if ($state ne 'findings'
            and my ($count, $sec, $blen, $bsha) = $state =~ $LENS_DETAIL_RE) {
            $rec{lens_detail}{$lens} = { count => defined $count ? $count + 0 : undef,
                security => [defined $sec ? map { $_ + 0 } split /,/, $sec : ()],
                body => defined $blen ? [$blen + 0, $bsha] : undef };
            $state = 'findings';
        }
        return $bad->() unless CWF::Common::is_changeset_reviewer($lens) && $ROUND_STATE_OK{$state};
        return $bad->() if exists $rec{lenses}{$lens};
        $rec{lenses}{$lens} = $state;
        push @{ $rec{lens_order} }, $lens;
    }
    return $bad->() unless @{ $rec{lens_order} } && @lines == 1
                        && $lines[0] =~ $DIGEST_LINE_RE;
    $rec{digest} = $1;

    # The path named no task, so there is nothing to verify the digest against.
    my $identity = record_identity($num, $letter);
    return (undef, 'identity-unavailable') unless defined $identity;
    return (undef, 'digest-unverified') unless record_digest($identity, \@body) eq $rec{digest};
    return (undef, 'phase-mismatch') unless $id eq $identity;
    @rec{qw(task phase)} = ($num, $letter);
    return (\%rec, undef);
}

=head2 round_record_parse($octets, family => …, num => …, letter => …, key => …, version => …)

The record grammar, digest and identity checks of C<round_record_read>, over
octets the caller already holds (a blob read from a commit, Task 317):
C<(\%rec, undef)> or C<(undef, $why)> with C<round_record_read>'s tokens.

=cut

sub round_record_parse {
    my ($octets, %a) = @_;
    check_named_args('round_record_parse', \%a, [qw(family num letter key version)], []);
    return _round_parse($octets, %a);
}

=head2 phase_round_records($task_dir, family => $f, letter => $x)

C<(\@runs, undef)> — every preserved run directory of the phase, in run-key epoch
order, each C<< { key, epoch, record => \%rec|undef, why => $reason|undef } >> from
C<round_record_read>, an unusable one returned B<with> its reason rather than
dropped — or C<(undef, 'enumeration-failed')>. Only an absent
C<E<lt>familyE<gt>-reviews/E<lt>phaseE<gt>/> is the empty list: a symlinked level, a
refused walk or an unreadable directory is never mistaken for "no rounds".

Exported with no gate caller yet, deliberately: the window narrowing and the
closure clause that follow are its consumers, and every "latest" or "count" they
need is to come from here.

=cut

sub phase_round_records {
    my ($task_dir, %args) = @_;
    check_named_args('phase_round_records', \%args, [qw(family letter)], []);
    my ($family, $letter) = @args{qw(family letter)};
    my $phase = round_phase($family, $letter);
    croak "phase_round_records: no round record for family '$family' letter '$letter'"
        unless defined $phase;
    my ($entries) = _review_run_names($task_dir,
                                      CWF::Common::preserved_rel(family => $family, phase => $phase));
    return (undef, 'enumeration-failed') unless $entries;

    my @runs;
    for my $key (grep { $_ =~ $CWF::Common::RUN_KEY_RE } map { $_->{name} } @$entries) {
        my ($rec, $why) = round_record_read($task_dir, family => $family, letter => $letter,
                                            key => $key);
        push @runs, { key => $key, epoch => CWF::Common::run_key_epoch($key) // 0,
                      record => $rec, why => $why };
    }
    return ([sort { $a->{epoch} <=> $b->{epoch} || $a->{key} cmp $b->{key} } @runs], undef);
}

=head2 round_shape(\%rec)

A round record's shape from its launched lens states, judged on
C<%REVIEW_TERMINAL>: C<ROUND_TERMINAL> (C<terminal>: every lens terminal), C<ROUND_PARTIAL>, or
C<ROUND_EVIDENCE_FREE> (no terminal lens). An empty lens set is evidence-free,
never a vacuous C<terminal>: the parser refuses one, but the callers narrow a
window and must not rely on that. C<terminal> is not C<ROUND_COMPLETE>, which
also needs corroboration; C<_judge_round> keeps that tally over the phase file.

=cut

sub round_shape {
    my ($rec) = @_;
    my @states = values %{ $rec->{lenses} };
    my $done = grep { $REVIEW_TERMINAL{$_} } @states;
    return !$done ? ROUND_EVIDENCE_FREE : $done == @states ? ROUND_TERMINAL : ROUND_PARTIAL;
}

# --- Finding resolutions (Task 302.4, parent c- D-J) ------------------------

=head2 compose_resolutions(task => …, letter => …, key => …, flags => [[lens, finding, resolution, uid], …])

C<($octets, undef)> — a round's C<resolutions> record, sealed with
C<record_digest> over C<task E<lt>nE<gt> phase E<lt>xE<gt>> — or C<(undef, $why)>:

    task <n> phase <x> run <run-key>
    finding <lens> <label-sha12> applied|backlog <UID>|raised
    …
    digest <12hex>

C<finding> is C<finding_key> of the author's label. One line per (lens, finding);
a duplicate is refused here and by the reader. Paired with C<resolutions_read> as
C<compose_round> is with C<round_record_read>.

=cut

my $RESOLUTIONS_MAX_BYTES = 65536;
# `dropped` is the pre-312.3 spelling of `declined`: still read, never newly written.
my %RESOLUTION = map { $_ => 1 } qw(applied backlog raised declined dropped);
my $RESOLUTION_LINE_RE =
    qr/\Afinding (?<lens>[a-z][a-z-]*) (?<finding>[0-9a-f]{12}) (?:(?<res>applied|raised|declined|dropped)|(?<res>backlog) (?<uid>[A-Za-z0-9_-]{22}(?:-(?:[2-9]|[1-9][0-9]+))?))\z/a;
# The author's security designation of one finding (Task 305, c- D3): raise-only.
my $SECURITY_LINE_RE = qr/\Asecurity (?<lens>[a-z][a-z-]*) (?<finding>[0-9a-f]{12})\z/a;

# The finding key: the first 12 hex of sha256 over the author's label.
sub finding_key {
    my ($label) = @_;
    my $o = $label // '';
    $o = encode_text($o, 'a finding label') if utf8::is_utf8($o);
    return substr(Digest::SHA::sha256_hex($o), 0, 12);
}

# Where a round's `resolutions` record lives: its run directory below the task
# directory, or undef. The one statement of that layout, for the reader, the
# writer and the deletion check.
sub resolutions_run_rel {
    my ($task_dir, $letter, $key) = @_;
    my $family = round_family($letter, $task_dir) // return undef;
    return CWF::Common::preserved_rel(family => $family, phase => round_phase($family, $letter),
                                      key => $key);
}

sub resolutions_path {
    my ($task_dir, $letter, $key) = @_;
    my $rel = resolutions_run_rel($task_dir, $letter, $key) // return undef;
    return "$task_dir/$rel/resolutions";
}

sub compose_resolutions {
    my (%f) = @_;
    check_named_args('compose_resolutions', \%f, [qw(task letter key flags)], ['security']);
    my $identity = record_identity($f{task}, $f{letter});
    return (undef, 'no task identity') unless defined $identity;
    return (undef, 'bad run key') unless $f{key} =~ $CWF::Common::RUN_KEY_RE;
    my @l = ("$identity run $f{key}");
    my %seen;
    for my $flag (@{ $f{flags} }) {
        my ($lens, $finding, $res, $uid) = @$flag;
        return (undef, 'bad lens') unless CWF::Common::is_changeset_reviewer($lens);
        return (undef, 'bad finding') unless defined $finding && $finding =~ /\A[0-9a-f]{12}\z/a;
        return (undef, "duplicate finding $lens $finding") if $seen{"$lens $finding"}++;
        return (undef, 'bad resolution') unless defined $res && $RESOLUTION{$res};
        my $line = "finding $lens $finding $res" . ($res eq 'backlog' ? " " . ($uid // '') : '');
        return (undef, 'bad backlog uid') unless $line =~ $RESOLUTION_LINE_RE;
        push @l, $line;
    }
    my %sec;
    for my $s (@{ $f{security} // [] }) {
        my ($lens, $finding) = @$s;
        my $line = 'security ' . ($lens // '') . ' ' . ($finding // '');
        return (undef, 'bad security designation')
            unless $line =~ $SECURITY_LINE_RE && CWF::Common::is_changeset_reviewer($lens);
        return (undef, "duplicate security designation $lens $finding") if $sec{"$lens $finding"}++;
        push @l, $line;
    }
    return (join('', map { "$_\n" } @l, 'digest ' . record_digest($identity, \@l)), undef);
}

=head2 resolutions_read($task_dir, family => $f, letter => $x, key => $k)

C<(\%rec, undef)> for the verified C<resolutions> record of one preserved run, or
C<(undef, $reason)>. C<%rec>: C<task>, C<phase>, C<key>, C<flags> (in file
order, each C<< { lens, finding, resolution, uid } >>) and C<by> (C<"lens
finding"> =E<gt> flag). Reasons: C<resolutions-absent> (no file: no flags yet),
and, for a file that is present but cannot be trusted, C<record-unreadable> (a
symlink, not a regular file, too large, a symlinked run directory),
C<record-field-invalid> (the grammar, or a duplicate finding), C<digest-unverified>,
C<phase-mismatch> (another task, phase or run). The path is reached as
C<round_record_read> reaches the C<round> file.

=cut

sub resolutions_read {
    my ($task_dir, %args) = @_;
    check_named_args('resolutions_read', \%args, [qw(family letter key)], []);
    my ($family, $letter, $key) = @args{qw(family letter key)};
    croak "resolutions_read: no round record for family '$family' letter '$letter'"
        if (round_family($letter, $task_dir) // '') ne $family;
    my $rel = resolutions_run_rel($task_dir, $letter, $key);
    return (undef, 'run-key-unreadable') unless defined $rel;
    my ($octets, $why) = _round_file_octets($task_dir, $rel, 'resolutions', $RESOLUTIONS_MAX_BYTES);
    return (undef, $why eq 'record-absent' ? 'resolutions-absent' : $why) unless defined $octets;
    my $num = _task_num_of_path(File::Spec->catfile($task_dir, 'resolutions'));
    return resolutions_parse($octets, num => $num, letter => $letter, key => $key);
}

=head2 resolutions_parse($octets, num => $n, letter => $x, key => $k)

C<resolutions_read>'s judgement over bytes a caller already holds (Task 317: a
record read from a commit has no path): C<(\%rec, undef)> or C<(undef, $reason)>,
the same record and the same reasons, C<resolutions-absent> and
C<record-unreadable> aside.

=cut

sub resolutions_parse {
    my ($octets, %args) = @_;
    check_named_args('resolutions_parse', \%args, [qw(num letter key)], []);
    my ($num, $letter, $key) = @args{qw(num letter key)};
    my $bad = sub { (undef, 'record-field-invalid') };
    return $bad->() unless defined $octets;
    return $bad->() unless length $octets && $octets =~ /\n\z/ && $octets !~ /\r/;
    my @lines = map { s/\n\z//r } split /^/, $octets;
    my $digest_line = pop @lines;
    return $bad->() unless @lines && $digest_line =~ $DIGEST_LINE_RE;
    my $digest = $1;
    my ($id, @body) = @lines;
    my %rec = (key => $key, flags => [], by => {}, security => {});
    for my $l (@body) {
        # Designations follow every flag line, as compose_resolutions writes them.
        if ($l =~ $SECURITY_LINE_RE) {
            my $k = "$+{lens} $+{finding}";
            return $bad->() unless CWF::Common::is_changeset_reviewer($+{lens});
            return $bad->() if $rec{security}{$k}++;
            next;
        }
        return $bad->() if %{ $rec{security} };
        return $bad->() unless $l =~ $RESOLUTION_LINE_RE;
        my ($lens, $finding, $res, $uid) = @+{qw(lens finding res uid)};
        return $bad->() unless CWF::Common::is_changeset_reviewer($lens);
        return $bad->() if exists $rec{by}{"$lens $finding"};
        my $flag = { lens => $lens, finding => $finding, resolution => $res, uid => $uid };
        push @{ $rec{flags} }, $flag;
        $rec{by}{"$lens $finding"} = $flag;
    }
    my $identity = record_identity($num, $letter);
    return (undef, 'identity-unavailable') unless defined $identity;
    return (undef, 'digest-unverified') unless record_digest($identity, \@lines) eq $digest;
    return (undef, 'phase-mismatch') unless $id eq "$identity run $key";
    @rec{qw(task phase)} = ($num, $letter);
    return (\%rec, undef);
}

# Every entry of one directory below the task directory — a review family's
# directory, or one of its phase directories — as ([{name, kind}, …]), kind
# `dir`, `symlink`, `other` or `unreadable` from lstat; ([]) when it is absent;
# (undef, $why) when it cannot be listed, $why `symlink` (a level is a link),
# `malformed` (a level is not a directory) or `unreadable`. Each level is looked
# at before it is entered, so ENOENT is told from a symlink or a read error, and
# only ENOENT is "nothing here". The one walk of the reviews tree:
# phase_round_records reads it (Task 302.3).
sub _review_run_names {
    my ($task_dir, $rel) = @_;
    require CWF::DirWalk;
    my @parts = split m{/}, $rel;
    my ($ok, $state, @entries) = CWF::DirWalk::in_dir(_round_anchor($task_dir, ''), sub {
        for my $at (map { join '/', @parts[0 .. $_] } 0 .. $#parts) {
            my @st = lstat $at;
            return ('absent') if !@st && $!{ENOENT};
            return ('unreadable') unless @st;
            return ('symlink') if -l _;
            return ('malformed') unless -d _;
        }
        my ($in, @got) = CWF::DirWalk::in_dir('.', $rel, sub {
            opendir(my $dh, '.') or return ('unreadable');
            my @e;
            for my $n (sort grep { $_ ne '.' && $_ ne '..' } readdir $dh) {
                my @st = lstat $n;
                push @e, { name => $n, kind => !@st ? 'unreadable' : -l _ ? 'symlink'
                                             : -d _ ? 'dir' : 'other' };
            }
            closedir $dh;
            return ('ok', @e);
        });
        return $in ? @got : ('unreadable');
    });
    return (undef, 'unreadable') unless $ok && defined $state;
    return ([]) if $state eq 'absent';
    return (undef, $state) unless $state eq 'ok';
    return (\@entries);
}

# The run key a wf file's `Run key:` line names, read once: ($found, $key,
# $octets) as exec_run_key_get (changeset) or plan_review_header_get (plan)
# answer, with the file's octets; the empty list when the file cannot be read (a
# symlink included). The one reader of a wf file's own key (Task 302.3); a
# caller outside this module takes the key from round_record_of_wf's third value.
#
# In v2.2 every phase names its round inside its `## Review:` block (D3a).
sub _wf_run_key {
    my ($wf, $family) = @_;
    my ($octets) = CWF::IO::read_bytes($wf);
    return () unless defined $octets;
    my $version = CWF::TaskPath::detect_format($wf);
    my ($found, $key) = ($family eq 'plan' || _block_for_every_letter($version))
                      ? plan_review_header_get($octets, $version)
                      : exec_run_key_get([split /^/, $octets]);
    return ($found, $key, $octets);
}

=head2 round_record_of_wf($wf_file)

The verified round record a wf file names, or C<(undef, $reason)>: its run key
from C<exec_run_key_get> (C<f>, C<g>) or C<plan_review_header_get> (C<d>), the
record from C<round_record_read> (read for the file's own letter, so its
C<phase-mismatch> covers the phase), and then the file's agreement with it — the
record's lens set is the C<Reviewers launched> roster and each record state is
the file's state for that lens; the record's skipped lenses and reasons are the
file's C<Reviewers skipped> line, and each skipped lens's section carries the
state its reason implies and no C<Report:> line; and the file has no section for
a lens neither launched nor skipped (all C<lens-mismatch>); every C<Report:> pointer's run-key segment is the run
key (C<report-key-mismatch>). C<wf-unreadable> when the file cannot be read (or is
a symlink); C<state-undecidable> when C<_collect_review_states> cannot decide
the file's states; C<run-key-absent> / C<run-key-unreadable> when the file names
no round, or names one unreadably. A verified answer checks pointers by their
tail only: it does not ask whether a pointed-to report exists. Like
C<phase_round_records>, exported ahead of the closure clause that consumes it.
Once the key is read and well-formed, a third value carries it, verified or not,
so a caller can tell which run the answer is about.

=cut

sub round_record_of_wf {
    my ($wf_file) = @_;
    my $abs    = File::Spec->rel2abs($wf_file);
    my $letter = phase_letter_of(basename($abs));
    my $family = round_family($letter, $abs);
    return (undef, 'run-key-absent') unless defined $family;

    # An unread file is never one that names no round.
    my ($found, $key, $octets) = _wf_run_key($abs, $family);
    return (undef, 'wf-unreadable') unless defined $found;
    my @lines = split /^/, $octets;
    return (undef, 'run-key-absent') unless $found;
    return (undef, 'run-key-unreadable')
        unless defined $key && $key =~ $CWF::Common::RUN_KEY_RE;
    # From here every answer also carries the key it was judged for, so a caller
    # matching runs to the file needs no second read (Task 302.3).
    my ($rec, $why) = _round_agrees(\@lines, dirname($abs), $family, $letter, $key);
    return ($rec, $why, $key);
}

# The verified round $key names, read from $task_dir, and its agreement with the
# wf file's @$lines: ($rec, undef) or (undef, $why). round_record_of_wf's body.
sub _round_agrees {
    my ($lines, $task_dir, $family, $letter, $key) = @_;
    my ($rec, $why) = round_record_read($task_dir, family => $family, letter => $letter,
                                        key => $key);
    return (undef, $why) unless $rec;

    my ($roster, $skipped) = wf_lens_set($lines);
    return (undef, 'lens-mismatch') unless $roster;
    my %launched = map { lc($_) => $_ } @$roster;
    return (undef, 'lens-mismatch')
        unless join(',', sort keys %launched) eq join(',', sort keys %{ $rec->{lenses} });
    my %skip = map { @$_ } @$skipped;
    return (undef, 'lens-mismatch') unless skipped_text($skipped) eq skipped_text($rec->{skipped});
    my (undef, $states, $undecidable) =
        _collect_review_states($lines, CWF::TaskPath::detect_format($task_dir));
    return (undef, 'state-undecidable') if defined $undecidable;
    # A section for a lens the round neither launched nor skipped is no part of
    # its record.
    return (undef, 'lens-mismatch')
        if grep { !$launched{ lc $_ } && !$skip{$_} } keys %$states;
    for my $lens (sort keys %launched) {
        my $s = $states->{ $launched{$lens} };
        return (undef, 'lens-mismatch')
            unless $s && defined $s->{state} && $s->{state} eq $rec->{lenses}{$lens};
    }
    # A skipped lens carries the one state its reason implies, and no report.
    for my $lens (sort keys %skip) {
        my $s = $states->{$lens};
        return (undef, 'lens-mismatch')
            unless $s && defined $s->{state} && !defined $s->{report}
                && $s->{state} eq CWF::Common::skip_reason_state($skip{$lens});
    }
    for my $s (values %$states) {
        next unless defined $s->{report};
        return (undef, 'report-key-mismatch')
            unless $s->{report} =~ m{(?:\A|/)$CWF::Common::REPORT_TAIL_RE}
                && $+{family} eq $family && $+{key} eq $key;
    }
    return ($rec, undef);
}

# --- The window's start: step 0 (Task 302.3, parent c- D-C) -----------------

=head2 @DECLINE_REASONS

Every reason step 0 can give for not narrowing a window, the one closed set (276
C<c-> D6, parent C<b-> NFR5). C<security-review-changeset> prints from it, and a
waiver's C<reason> and C<cwf-record-code-review-disposition> validate against it.

=cut

our @DECLINE_REASONS = qw(
    record-absent record-unreadable record-field-invalid digest-unverified
    end-uncorroborated end-malformed end-not-a-tree tree-absent start-not-the-mark
    phase-too-new probe-failed end-ambiguous no-terminal-round reports-uncorroborated
    record-deleted
);
my %DECLINE_REASON = map { $_ => 1 } @DECLINE_REASONS;

# Whether $token is in @DECLINE_REASONS: the one membership test.
sub is_decline_reason { my ($t) = @_; return defined $t && $DECLINE_REASON{$t} ? 1 : 0 }

# A record reader's own reason, mapped onto the closed set, so the token a
# reviewer sees is always one of @DECLINE_REASONS. round_record_read's and
# round_record_of_wf's reasons, and code_review_disposition_get's classes
# (`<duplicated>` among them).
my %DECLINE_OF = (
    'identity-unavailable' => 'digest-unverified',
    'phase-mismatch'       => 'digest-unverified',
    'run-key-unreadable'   => 'record-unreadable',
    'run-key-absent'       => 'record-absent',
    'wf-unreadable'        => 'record-unreadable',
    'enumeration-failed'   => 'record-unreadable',
    'lens-mismatch'        => 'record-field-invalid',
    'state-undecidable'    => 'record-field-invalid',
    'report-key-mismatch'  => 'record-field-invalid',
    '<unreadable>'         => 'record-unreadable',
    '<duplicated>'         => 'record-field-invalid',
    '<malformed>'          => 'record-field-invalid',
    '<no digest>'          => 'record-field-invalid',
    '<no identity>'        => 'digest-unverified',
    '<digest mismatch>'    => 'digest-unverified',
);

=head2 decline_reason_of($why)

C<$why> — a record reader's reason or a disposition class — as a member of
C<@DECLINE_REASONS>. A member maps to itself; anything unknown maps to
C<record-field-invalid>, never to nothing.

=cut

sub decline_reason_of {
    my ($why) = @_;
    return 'record-field-invalid' unless defined $why;
    return $why if is_decline_reason($why);
    return $DECLINE_OF{$why} // 'record-field-invalid';
}

=head2 previous_round($task_dir, family => $f, phase => $p)

THE selector of a phase's previous round (Task 302.6, D4): the latest listed
run, never skipped. C<< {kind => 'round', key, record} >>; C<< {kind =>
'none'} >> when the phase has no run; C<< {kind => 'migrated'} >> when every
listed run is named in the phase's migrated-rounds record; or C<< {kind =>
'unusable', reason} >>, C<reason> in C<@DECLINE_REASONS>, with C<key> whenever the
latest run is known: no verifying record
(an aborted or interrupted round included), an end the record grammar refuses,
or an end C<git cat-file -e> cannot find. It reads the records and probes the
end, never the run marker, so the producer calls it before writing the next
marker. Step 0's narrowing (through C<latest_end>, which credits a first round
from the previous letter's end) declines when this is C<unusable>, so the
window and the C<prior_round_lens_review> dispositions come from one answer.

=cut

sub previous_round {
    my ($task_dir, %args) = @_;
    check_named_args('previous_round', \%args, [qw(family phase)], []);
    my $letter = round_phase_letter($args{family}, $args{phase});
    croak "previous_round: no round record for family '$args{family}' phase '$args{phase}'"
        unless defined $letter;
    # The phase's newest review seal, a waiver after it notwithstanding (Task 326).
    my ($c) = _round_count($task_dir, $args{family}, $letter, "$task_dir/round",
                           CWF::TaskPath::detect_format($task_dir));
    return {kind => 'unusable', reason => 'record-unreadable'} unless $c;
    my $latest = $c->{runs}[-1] or return {kind => 'none'};
    return {kind => 'unusable', reason => 'record-unreadable', key => $latest->{key}}
        unless $latest->{record};
    return {kind => 'round', key => $latest->{key}, record => $latest->{record}};
}

=head2 latest_run(\@runs, \%migrated)

The one latest-run rule (Task 303.5, D2): the last of C<phase_round_records>'
runs, or undef when there is none or every run is named in C<%migrated>. Pure;
C<previous_round> and the closure gate's record builders both call it, so the
gate, the mark and the reviewers' prior-round input share one ordering.

=cut

sub latest_run {
    my ($runs, $migrated) = @_;
    return undef unless grep { !$migrated->{ $_->{key} } } @$runs;
    return $runs->[-1];
}

=head2 latest_end(\@records, phase => $x, accept => 'mark'|'gate', ladder => \%tree_by_letter)

The tip a review window may start from, C<($tip, $kind, $letter)>, or
C<(undef, $reason)> with C<$reason> in C<@DECLINE_REASONS>. Pure: the caller reads
the records and probes the trees, and passes the answers in.

Each record: C<< { letter, kind => 'reviewed'|'waived', start, end, round, decline } >>
— C<start> and C<end> as tree ids, C<round> C<terminal>, C<partial> or C<evidence-free> (C<round_shape>) for
a C<reviewed> one, C<decline> a reason when the record or its probe is unusable.

C<accept =E<gt> 'mark'>: a terminal round, or a waiver with an end. C<'gate'> also
takes a partial round, and takes the tip from the current letter only; the
earlier letters are walked, under C<'mark'>, only for the current letter's mark
(Task 302.4), so a C<g-> round step 0 narrowed from C<f->'s end can close.

The tip rule (276 C<c-> D6): among one letter's candidates, the end that is no
other candidate's start; none or several is C<end-ambiguous>. The tip's chain,
followed back through starts that are another candidate's end, must begin at that
letter's mark: the previous letter's tip, or C<ladder>'s tree for the letter
(the steps 1–3 start, which is never narrower than the mark). Otherwise
C<start-not-the-mark>.

The latest letter at or before C<phase> that has a candidate decides. A record
for a later letter is never used (C<phase-too-new>).

Two optional fields, set by the record builder (Task 303.5): C<< latest => 1 >>
on the round C<latest_run> names, and on the current disposition's waiver of it
(or that waiver's decline); C<< phase => 1 >> on a decline that stands for the
whole letter. Per letter, in order:

=over

=item 1. a C<phase> decline refuses with its reason;

=item 2. with no C<reviewed> record flagged C<latest> (waivers only, or every run
migrated), the tip rule above, unchanged;

=item 3. otherwise the latest-chain rule, which supersedes 276 D6's tip rule for
that letter. The latest round C<L> must be usable: declined, it refuses with its
reason; not accepted under the mode, it is accepted (kind C<waived>) only by a
C<waived> record flagged C<latest>. The chain is walked back from C<L>'s start
through accepted records ending there (self-loops skipped) until a mark is met,
else C<start-not-the-mark>, or the previous letter's refusal when that letter
gave no mark. It is walked forward from C<L>'s end through accepted records that
start there, are not on the back walk and do not start at a tree it visited; two
distinct ends, or an end met twice, is C<end-ambiguous>. Older rounds off that
chain are never judged.

=back

=cut

sub latest_end {
    my ($records, %args) = @_;
    check_named_args('latest_end', \%args, [qw(phase accept)], ['ladder']);
    my ($phase, $accept, $ladder) = (@args{qw(phase accept)}, $args{ladder} // {});
    croak "latest_end: accept must be 'mark' or 'gate'"
        unless $accept eq 'mark' || $accept eq 'gate';

    my (%by, $reason);
    for my $r (@$records) {
        if ($r->{letter} gt $phase) { $reason = 'phase-too-new'; next }
        push @{ $by{ $r->{letter} } }, $r;
    }

    # Gate mode (Task 302.4): an earlier letter is walked only as the current
    # letter's mark, under the mark's acceptance, and the tip comes only from the
    # current letter. Its declines are not the gate's reason.
    if ($accept eq 'gate') {
        return (undef, 'record-absent') unless $by{$phase};
        my $cur = delete $by{$phase};
        # The current letter is judged as the mark walk would judge its next
        # letter (FR7), so a mark kept across a phase decline is the gate's too.
        my $w = _mark_walk(\%by, accept => 'mark', ladder => $ladder);
        my ($tip, $why, $how) = _letter_decide($cur, accept => 'gate',
            marks => [grep { defined } $w->{prev}, $ladder->{$phase}],
            prev_why => $w->{prev_why} // (defined $w->{prev} ? undef : $w->{reason}));
        return (undef, $why // $reason // 'no-terminal-round') if $how eq 'empty';
        return defined $tip ? ($tip->{end}, $tip->{kind}, $phase) : (undef, $why);
    }

    my $w = _mark_walk(\%by, accept => $accept, ladder => $ladder, reason => $reason);
    return @{ $w->{tip} } if @{ $w->{tip} };
    return (undef, $w->{reason} // 'record-absent');
}

# latest_end's walk over the letters in order: {prev, prev_why, tip, reason}.
# prev is the mark the next letter is judged against, prev_why always the
# immediately previous letter's refusal (D6), tip the result for the last.
sub _mark_walk {
    my ($by, %args) = @_;
    check_named_args('_mark_walk', \%args, [qw(accept ladder)], ['reason']);
    my ($accept, $ladder, $reason) = @args{qw(accept ladder reason)};
    my ($prev, $prev_why, @tip);
    for my $letter (sort keys %$by) {
        my ($tip, $why, $how) = _letter_decide($by->{$letter}, accept => $accept,
            marks => [grep { defined } $prev, $ladder->{$letter}], prev_why => $prev_why);
        if ($how eq 'empty') {
            # Today's skip of a letter with no candidate: the mark carries over.
            $reason = $why if defined $why;
            $reason //= 'no-terminal-round';
            next;
        }
        if ($how eq 'phase') {
            # Keeps $prev, as the skip above does, so a following letter under
            # today's rule is judged against the same mark as today (FR8).
            @tip = (undef, $why);
            $prev_why = $why;
        }
        elsif (defined $tip) {
            $prev = $tip->{end};
            @tip = ($tip->{end}, $tip->{kind}, $letter);
            undef $prev_why;
        }
        else {
            undef $prev;
            @tip = (undef, $why);
            $prev_why = $why;
        }
    }
    return {prev => $prev, prev_why => $prev_why, tip => \@tip, reason => $reason};
}

sub _end_accepted {
    my ($r, $accept) = @_;
    return 0 unless defined $r->{end} && $r->{end} =~ $CWF::Common::REV_RE;
    return 1 if $r->{kind} eq 'waived';
    return 0 unless $r->{kind} eq 'reviewed';
    my $round = $r->{round} // ROUND_NONE;
    return $round eq ROUND_TERMINAL || ($accept eq 'gate' && $round eq ROUND_PARTIAL);
}

# One letter's decision (D4): ($tip, $why, $how), $how naming the rule that
# gave it: 'phase', 'chain' (the latest round's), 'tip' (today's), or 'empty'
# (today's rule, no candidate; $why the letter's last decline, if any). Both
# lookups run over the full list, before the decline/acceptance split, so a
# declined or partial latest round still decides the letter.
sub _letter_decide {
    my ($recs, %args) = @_;
    check_named_args('_letter_decide', \%args, [qw(accept marks)], ['prev_why']);
    my ($accept, $marks) = @args{qw(accept marks)};
    if (my $p = List::Util::first { $_->{phase} } @$recs) {
        return (undef, decline_reason_of($p->{decline}), 'phase');
    }
    if (my $l = List::Util::first { $_->{latest} && $_->{kind} eq 'reviewed' } @$recs) {
        my ($tip, $why) = _latest_chain($recs, $l, %args);
        return ($tip, $why, 'chain');
    }
    my (@c, $why);
    for my $r (@$recs) {
        if (defined $r->{decline}) { $why = decline_reason_of($r->{decline}); next }
        push @c, $r if _end_accepted($r, $accept);
    }
    return (undef, $why, 'empty') unless @c;
    my ($tip, $twhy) = _letter_tip(\@c, $marks);
    return ($tip, $twhy, 'tip');
}

# The latest-chain rule (D5): ({end, kind}) or (undef, $reason). Records off
# L's chain, declined ones included, are never judged.
sub _latest_chain {
    my ($recs, $L, %args) = @_;   # _letter_decide's arguments, checked there
    my ($accept, $marks, $prev_why) = @args{qw(accept marks prev_why)};
    return (undef, decline_reason_of($L->{decline})) if defined $L->{decline};
    return (undef, 'end-malformed')
        unless defined $L->{end} && $L->{end} =~ $CWF::Common::REV_RE;
    my $kind = $L->{kind};
    unless (_end_accepted($L, $accept)) {
        # Only the current disposition's waiver of L is flagged; a superseded
        # one never accepts it.
        my $w = List::Util::first { $_->{latest} && $_->{kind} eq 'waived' } @$recs
            or return (undef, 'no-terminal-round');
        return (undef, decline_reason_of($w->{decline})) if defined $w->{decline};
        $kind = 'waived';
    }
    my @acc = grep { $_ != $L && !defined $_->{decline} && _end_accepted($_, $accept)
                     && defined $_->{start} && $_->{start} ne $_->{end} } @$recs;
    my %mark = map { $_ => 1 } @$marks;

    my (%back_tree, %back_rec, $reached);
    my @work = grep { defined } $L->{start};
    while (@work) {
        my $t = shift @work;
        next if $back_tree{$t}++;
        $reached = 1 if $mark{$t};
        for my $r (grep { $_->{end} eq $t } @acc) {
            $back_rec{$r} = 1;
            push @work, $r->{start};
        }
    }
    return (undef, $prev_why // 'start-not-the-mark') unless $reached;

    my ($cur, %walked) = ($L->{end});
    $walked{$cur} = 1;
    while (1) {
        my $at = $cur;
        my @next = grep { !$back_rec{$_} && $_->{start} eq $at && !$back_tree{$at} } @acc;
        last unless @next;
        my %ends = map { $_->{end} => 1 } @next;
        return (undef, 'end-ambiguous') if keys %ends > 1;
        $cur = $next[0]{end};
        return (undef, 'end-ambiguous') if $walked{$cur}++;
        $kind = $next[-1]{kind};
    }
    return ({end => $cur, kind => $kind});
}

# One letter's tip and its chain back to a mark, or (undef, $reason).
sub _letter_tip {
    my ($cands, $marks) = @_;
    my %ends = map { $_->{end} => 1 } @$cands;
    my @tips = grep {
        my $e = $_;
        List::Util::none { defined $_->{start} && $_->{start} eq $e && $_->{end} ne $e } @$cands
    } sort keys %ends;
    return (undef, 'end-ambiguous') unless @tips == 1;

    my $tip = List::Util::first { $_->{end} eq $tips[0] } @$cands;
    my ($cur, %seen) = ($tip);
    while (!$seen{$cur}++) {
        my $start = $cur->{start} // last;
        my $back = List::Util::first { $_ != $cur && $_->{end} eq $start } @$cands;
        last unless $back;
        $cur = $back;
    }
    my $root = $cur->{start};
    return (undef, 'start-not-the-mark')
        unless defined $root && List::Util::any { $_ eq $root } @$marks;
    return ($tip);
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

=head2 review_record_masked($content, $letter, $task) / review_record_masked_hash($content, $letter, $task)

C<$content> with its review record B<deleted> (never blanked), as octets, and the
sha256 hex of that. The one mask and the one hash: C<plan-mechanical-check>
records the plan's masked identity with it, and the closure gate that compares
against that record calls the same function. C<$task> is the file's task number,
which the disposition section is verified against; without it no disposition is
masked.

Deleted, each only where it is unfenced, and each line only in the shape its
reader parses (the same patterns, case and all):

=over 4

=item * the phase's own lens sections' record lines — the lens heading itself, its
C<**State**:> line, its C<Summary:> line and its backticked C<Report:> line, and,
for the states the skills qualify (C<no findings>, C<error>, C<capture-absent>),
the qualifier line beneath the State (C<< <state>: <reason> >>, restating the
state as written). The free text is masked only in a strict form (Task 302.4): a
C<Summary:> or qualifier of valid UTF-8, at most C<$MASKED_FREE_TEXT_MAX> octets,
with neither a fence nor C<< <!-- >>, and no control, invisible, reordering or
unassigned character (C<record_free_text_ok>), and a C<Report:> naming a path-safe repo-relative report
path (C<masked_report_ok>). Lenses are C<%PHASE_LENS_OVERRIDE>'s set for the letter, else
the canonical five, and of those only the ones the C<Reviewers launched> roster
or the C<Reviewers skipped> line names; C<## E<lt>LensE<gt> Review> for an exec letter,
C<### E<lt>LensE<gt> Review> inside the plan block for C<b>, C<c>, C<d>;

=item * the C<## Plan Review — E<lt>typeE<gt>> heading, exactly so for the letter's
plan type (C<b> requirements, C<c> design, C<d> implementation), and its block's
C<Run key:> line and C<Plan revision reviewed:> line, the latter only as
C<plan-review.md> writes it: a backticked revision id, or C<missing>;

=item * the exec C<Run key:> line outside any plan block;

=item * the C<Reviewers launched>, C<Reviewers skipped> and C<Review Anchor>
lines of the Task Reference section the readers find, the skipped line and the
anchor only in the strict shape their readers take;

=item * the code-review disposition record, heading through its block's closing
fence (its digest's scope), and only when that digest verifies for C<$task> and
C<$letter>: an edited record, or text after the fence, stays in the hash;

=item * the C<**Status**:> line of the Status section the reader finds, when it
names a valid status (C<status_is_valid>);

=item * the blank lines bounding any of those: each run of deleted and blank lines
becomes one blank line, or none when it held no blank line.

=back

B<Never any other line.> Prose, or a new C<###>, under a lens or plan-review
heading counts, as do C<**Next Action**:> and C<## Actual Results>. B<A duplicate
is not masked>, heading or line: two C<## Plan Review> blocks (a superseded block
kept), a block a C<# x> cut short, two sections for one lens, two exec C<Run key:>
lines, or two of any one record line in its section leave all of them in place,
so the hash differs and the gate refuses rather than choosing one — a reader takes
only the first, and a second would otherwise be unread text the hash ignores.

B<Octets in, octets out.> A string carrying Perl's UTF-8 flag is taken as
characters and encoded on entry; any other is taken as octets. So one file masks
the same whichever way it was read, and no C</i> pattern can fold a non-ASCII
character (U+017F) onto an ASCII one.

=cut

# The states the skills write a `<state>: <reason>` qualifier line under.
my %QUALIFIED_STATE = map { $_ => 1 } ('no findings', 'error', 'capture-absent');

# No code reads the revision line, so only plan-review.md's written forms are
# masked: the backticked `git hash-object` id (SHA-1 or SHA-256), or the line
# recorded as missing when step 0e failed.
my $PLAN_REVISION_LOOSE_RE = qr/^Plan revision reviewed:/;
my $PLAN_REVISION_LINE_RE  = qr/^Plan revision reviewed: (?:`(?:[0-9a-f]{40}|[0-9a-f]{64})`|missing)\s*$/a;

# The one unfenced line in $from..$to that $re takes — the line a reader would
# parse — or undef. A second one is unread text, so neither is returned: both
# stay, and the hash differs. With $strict (a pattern, or a code ref given the
# line's text), that one line is returned only when it also has the exact shape
# the reader accepts.
sub _the_reader_line {
    my ($lines, $fence, $from, $to, $re, $strict) = @_;
    my @hit = grep { !$fence->[$_] && _line_text($lines->[$_]) =~ $re } $from .. $to;
    return undef unless @hit == 1;
    if (defined $strict) {
        my $text = _line_text($lines->[$hit[0]]);
        return undef unless ref $strict eq 'CODE' ? $strict->($text) : $text =~ $strict;
    }
    return $hit[0];
}

# The strict free-text forms the mask hides (Task 302.4 Decision 2); any other
# form of these lines stays in the hash.
my $SUMMARY_STRICT = sub { $_[0] =~ $SUMMARY_LINE_RE && _octets_free_text_ok($1) };

# The mask reads octets; record_free_text_ok takes characters (Task 303.1.1). A line
# that is not UTF-8, or that the writer would refuse, stays in the hash.
sub _octets_free_text_ok {
    my ($octets) = @_;
    my $text = eval { decode_text($octets, 'a summary line') };
    return record_free_text_ok($text);
}
my $REPORT_STRICT  = \&masked_report_ok;
my $STATUS_STRICT  = sub { $_[0] =~ $STATUS_KEY_RE && status_is_valid($1) };

# The strict `**Next Action**:` form v2.2's mask hides (Task 302.6, D3): the
# whole value a skill name, optionally one space and one task number. Lexical,
# so it does not depend on what is installed; anything else is a change.
my $NEXT_ACTION_LOOSE_RE  = qr/^\*\*Next Action\*\*:/;
my $NEXT_ACTION_STRICT_RE = qr{\A\*\*Next Action\*\*: /cwf-[a-z][a-z-]*(?: [0-9]+(?:\.[0-9]+)*)?\z}a;

sub review_record_masked {
    my ($content, $letter, $task, $version) = @_;
    croak 'review_record_masked requires a phase letter a-j'
        unless defined $letter && $letter =~ /\A[a-j]\z/;
    return '' unless defined $content && length $content;
    $content = encode_text($content, 'a workflow file') if utf8::is_utf8($content);
    my $every = _block_for_every_letter($version);

    my @lines = split /^/, $content;
    my $fence = scalar fence_map(\@lines);
    my $list  = headings(\@lines, $fence);
    my %mask;
    my $mask_one = sub {
        my ($from, $to, $re, $strict) = @_;
        my $i = _the_reader_line(\@lines, $fence, $from, $to, $re, $strict);
        $mask{$i} = 1 if defined $i;
        return $i;
    };

    # The block: exactly one, not cut short by a `# x`, headed exactly as it is
    # written for this letter, or none of it is masked. v2.1: plan-review.md's
    # `## Plan Review — <type>` for a plan letter; v2.2: `## Review: <round
    # phase>` for every round-keeping letter, with no revision line.
    my @plan = _plan_review_spans(\@lines, $list, $version);
    my $family = letter_family($letter);
    my $plan_type = CWF::WorkflowFiles::plan_type_of_letter($letter);
    my $title = $every ? (defined $family ? 'Review: ' . round_phase($family, $letter) : undef)
              : defined $plan_type ? "Plan Review \xE2\x80\x94 $plan_type"
              : undef;
    my @block;
    if (@plan == 1 && !$plan[0][2] && defined $title
        && _line_text($lines[ $plan[0][0] ]) =~ /\A## \Q$title\E\s*\z/a) {
        @block = @{ $plan[0] }[0, 1];
        $mask{ $block[0] } = 1;
        $mask_one->($block[0] + 1, $block[1], $RUN_KEY_LINE_RE);
        $mask_one->($block[0] + 1, $block[1], $PLAN_REVISION_LOOSE_RE, $PLAN_REVISION_LINE_RE)
            unless $every;
    }

    # The lens sections: the plan block's `###` ones for a plan letter, top-level
    # `##` ones for an exec letter.
    # Only a lens the roster launched or the skipped line names: round_record_of_wf
    # checks no other, so a section for any other lens stays in the hash. An
    # unusable roster or skipped line contributes none.
    my ($roster)  = reviewers_launched_get(\@lines);
    my ($skipped) = reviewers_skipped_get(\@lines);
    my %recorded = map { $_ => 1 } @$roster, map { $_->[0] } @$skipped;
    my %want = map { $_ => 1 } grep { $recorded{$_} }
                                @{ $PHASE_LENS_OVERRIDE{$letter} // \@REVIEW_LENSES };
    my $in_block = $every || defined $plan_type;
    my ($lens_level, @in) = $in_block ? (3, @block) : (2, 0, $#lines);
    my (%at, %count);
    if (@in) {
        for my $n (0 .. $#$list) {
            my $h = $list->[$n];
            next unless $h->{level} == $lens_level && $h->{idx} >= $in[0] && $h->{idx} <= $in[1];
            next unless $h->{title} =~ /\A(.+?) Review\s*\z/a;
            my $lens = $lens_of{ lc $1 };
            next unless defined $lens && $want{$lens};
            next if !$in_block
                 && grep { $h->{idx} >= $_->[0] && $h->{idx} <= $_->[1] } @plan;
            $count{$lens}++;
            $at{$lens} = $n;
        }
    }
    for my $lens (grep { $count{$_} == 1 } keys %at) {
        my $n    = $at{$lens};
        my $from = $list->[$n]{idx};
        # The section's record lines run to the next heading of ANY level, so a
        # `###` written under a lens heading is content, never masked.
        my $to = $n < $#$list ? $list->[$n + 1]{idx} - 1 : $#lines;
        $mask{$from} = 1;
        $mask_one->($from + 1, $to, $SUMMARY_LINE_RE, $SUMMARY_STRICT);
        $mask_one->($from + 1, $to, $REPORT_LINE_RE, $REPORT_STRICT);
        my $s = $mask_one->($from + 1, $to, $STATE_LINE_RE);
        next unless defined $s;
        # The qualifier: the next non-blank line, for a state the skills qualify,
        # when it restates that State's token as written (`no findings: <reason>`).
        my ($state) = _line_text($lines[$s]) =~ $STATE_LINE_RE;
        next unless $QUALIFIED_STATE{ lc $state };
        my ($q) = grep { _line_text($lines[$_]) =~ /\S/a } $s + 1 .. $to;
        next unless defined $q && !$fence->[$q];
        $mask{$q} = 1 if _line_text($lines[$q]) =~ /\A\Q$state\E\s*:(.*)\z/a
                      && _octets_free_text_ok($1);
    }

    unless ($every) {
        my (undef, undef, $key_at) = _exec_run_key(\@lines, $fence, \@plan);
        $mask{$key_at} = 1 if defined $key_at;
    }

    if (my ($from, $to) = section_bounds(\@lines, $REF_SECTION_RE, $fence)) {
        $mask_one->($from + 1, $to, $ROSTER_LOOSE_RE);
        $mask_one->($from + 1, $to, $SKIPPED_LOOSE_RE, $SKIPPED_KEY_RE);
        $mask_one->($from + 1, $to, $ANCHOR_LOOSE_RE, $ANCHOR_KEY_RE);
    }
    if (my ($from, $to) = section_bounds(\@lines, $STATUS_SECTION_RE, $fence)) {
        $mask_one->($from + 1, $to, $STATUS_KEY_RE, $STATUS_STRICT);
        $mask_one->($from + 1, $to, $NEXT_ACTION_LOOSE_RE, $NEXT_ACTION_STRICT_RE) if $every;
    }

    my ($dfrom, $dto) = _disposition_sealed_span(\@lines, record_identity($task, $letter));
    if (defined $dfrom) {
        $mask{$_} = 1 for $dfrom .. $dto;
    }

    my @out;
    my $i = 0;
    while ($i <= $#lines) {
        unless ($mask{$i} || $lines[$i] =~ /\A\s*\z/a) { push @out, $lines[$i++]; next }
        my ($j, $hit, $blank) = ($i, 0, undef);
        while ($j <= $#lines && ($mask{$j} || $lines[$j] =~ /\A\s*\z/a)) {
            if ($mask{$j}) { $hit = 1 } else { $blank //= $lines[$j] }
            $j++;
        }
        push @out, $hit ? (defined $blank ? $blank : ()) : @lines[$i .. $j - 1];
        $i = $j;
    }
    return join '', @out;
}

sub review_record_masked_hash {
    return sha256_hex(review_record_masked(@_));
}

=pod

The optional fourth argument is the file's format version (default 2.1; Task
302.6, D3/D3a). At 2.2 the block is C<## Review: E<lt>round phaseE<gt>> for
every round-keeping letter, its lens sections at level 3 and its C<Run key:>
inside it; no revision line and no exec C<Run key:> outside a block are
masked; and the Status section's C<**Next Action**:> line is masked in its
strict form only.

=cut

=head2 reviewers_skipped_set($file_path, \@pairs) / reviewers_skipped_get(\@lines)

The lenses a phase recorded B<without launching> an agent (Task 302.2), as
C<< - **Reviewers skipped**: <lens>:<reason>[,…] >> in C<## Task Reference>,
beside the roster: C<CWF::Common::parse_skipped>'s grammar and closed reason set.
C<\@pairs> is C<[[lens, reason], …]>; an empty list B<removes> the line, so a
round that skips nothing never inherits an earlier round's skip. Same
single-key rule as C<reviewers_launched_set>; croaks on an invalid pair. Returns
1 when the file changed, else 0.

C<reviewers_skipped_get> returns C<(\@pairs, $why)> from already-slurped lines,
with C<reviewers_launched_get>'s posture: B<canonical headings>
(C<< [['Best-Practice', 'no-applicable'], …] >>), C<< ([], undef) >> for an absent
line; otherwise a failure class — C<< <cut-short Task Reference> >>,
C<< <outside Task Reference> >>, C<< <malformed> >>, or C<parse_skipped>'s class
in angle brackets — never the text.

=head2 reviewers_overlap(\@names, \@pairs)

The first reviewer named both in C<\@names> (a roster, any case) and in
C<\@pairs> (C<[[lens, reason], …]>, any case), lowercased, or C<undef>. A lens
launched and skipped has no one state; every writer of the two sets asks this.

=cut

sub reviewers_overlap {
    my ($names, $pairs) = @_;
    my %launched = map { (_roster_key($_) // '') => 1 } @$names;
    my ($both) = grep { $launched{$_} } map { _roster_key($_->[0]) // () } @$pairs;
    return $both;
}

=head2 wf_lens_set(\@lines)

A wf file's round lens set as C<cwf-record-reviewers> wrote it, from
already-slurped lines: C<(\@roster, \@skipped, undef)> — the C<Reviewers
launched> roster and the C<Reviewers skipped> pairs, both in canonical headings,
an absent skipped line being none — or C<(undef, undef, $why)>, C<$why> naming
the unusable line and its class, or the lens both launched and skipped; never the
file's text. C<round_record_of_wf> and C<review-report-preserve> read the set
through this one sequence.

=cut

sub wf_lens_set {
    my ($lines) = @_;
    my ($roster, $rwhy) = reviewers_launched_get($lines);
    return (undef, undef, 'the Reviewers launched line is ' . ($rwhy // '<absent>'))
        if defined $rwhy || !@$roster;
    my ($skipped, $swhy) = reviewers_skipped_get($lines);
    return (undef, undef, "the Reviewers skipped line is $swhy") if defined $swhy;
    my $both = reviewers_overlap($roster, $skipped);
    return (undef, undef, "'$both' is both launched and skipped") if defined $both;
    return ($roster, $skipped, undef);
}

sub reviewers_skipped_get {
    my ($lines) = @_;
    my $loc = task_reference_locate($lines, $SKIPPED_LOOSE_RE);
    return ([], $loc->{cut}) if defined $loc->{cut};
    unless (defined $loc->{in_idx}) {
        return ([], defined $loc->{out_idx} ? '<outside Task Reference>' : undef);
    }
    chomp(my $line = $lines->[ $loc->{in_idx} ]);
    my ($raw) = $line =~ $SKIPPED_KEY_RE;
    return ([], '<malformed>') unless defined $raw;
    my ($got, $why) = CWF::Common::parse_skipped($raw);
    return ([], "<$why>") unless $got;
    return ([map { [$lens_of{ $_->[0] }, $_->[1]] } @$got], undef);
}

=head2 review_wf_file($task_dir, family => $f, phase => $p)

C<($path, undef)> — the wf file of the step whose review MAP the family's phase
names, where C<cwf-record-reviewers> wrote its roster: C<f>/C<g> for the changeset
family's exec phases, the plan type's letter for the plan family — or
C<(undef, $why)>, C<$why> E<isin> {C<no-wf-letter>, C<task-dir-unreadable>,
C<wf-absent>, C<wf-symlink>, C<wf-ambiguous>}. Found by its letter
(C<phase_letter_of>) among C<CWF::TaskPath::list_md_files>, never by a composed
name; a symlink with the letter (C<list_md_links>) is never the file, and is named
as such.

=cut

sub review_wf_file {
    my ($task_dir, %args) = @_;
    check_named_args('review_wf_file', \%args, [qw(family phase)], []);
    # The table alone: which file holds the roster does not depend on the version.
    my $letter = round_phase_letter($args{family}, $args{phase});
    return (undef, 'no-wf-letter') unless defined $letter;
    require CWF::TaskPath;
    my $of_letter = sub { grep { (phase_letter_of(basename $_) // '') eq $letter } @_ };
    my (@hit, @link);
    unless (eval { @hit = $of_letter->(CWF::TaskPath::list_md_files($task_dir));
                   @link = $of_letter->(CWF::TaskPath::list_md_links($task_dir)) unless @hit;
                   1 }) {
        CWF::TaskPath::trap_unreadable($@);
        return (undef, 'task-dir-unreadable');
    }
    return (undef, @link ? 'wf-symlink' : 'wf-absent') unless @hit;
    return (undef, 'wf-ambiguous') if @hit > 1;
    return ($hit[0], undef);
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
the file is never touched. All or nothing, through C<CWF::IO::write_text> with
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

# --- The round's own gates (Task 302.4, parent c- D-E, D-I, D-J) -------------


# A die message as one line, by the one sanitiser for this sink: refusal details
# and control's line 2 reach a terminal and a transcript.
sub _one_cause { return one_line(defined $_[0] ? "$_[0]" : 'unknown') }

# The phase's run directories, latest last, or (undef, 'enumeration-failed').
sub _phase_runs {
    my ($file_path, $letter) = @_;
    my $abs = File::Spec->rel2abs($file_path);
    return phase_round_records(dirname($abs), family => round_family($letter, $abs),
                               letter => $letter);
}

# Whether a phase's latest round must be terminal before its findings are
# judged: v2.1 asks it of g- only, v2.2 of every round-keeping phase (D5).
sub _terminal_round_owed {
    my ($letter, $path) = @_;
    return _block_for_every_letter(CWF::TaskPath::detect_format($path)) || $letter eq 'g' ? 1 : 0;
}

=head2 finding_resolution_refusal($file_path, $letter)

D-J for C<d> and C<g> (Task 302.4): the empty list when the phase's latest round
leaves nothing to resolve, else C<(REFUSAL_ROUND_NOT_TERMINAL, {})> (C<g> only: a
launched lens not terminal) or C<(REFUSAL_FINDING_UNRESOLVED, {route =E<gt> …})>.
Every C<findings> lens needs at least one flag in the round's C<resolutions>
record, and every flag must be C<backlog> with its UID in C<BACKLOG.md>. The one
route, decided here: C<flag> (some C<findings> lens has no flag yet), C<owner> (a
C<raised> flag, or an open flag that is not C<applied>), C<fix> (every open flag
is C<applied>). A round holding a C<declined> (or legacy C<dropped>) or C<backlog>
flag is judged per finding instead: every finding of C<round_labels> flagged, each
C<declined> (never a security finding) or C<backlog> with its entry, else
C<owner> (an unmapped flag, C<raised>, a missing entry, a declined security
finding), C<flag>, C<rate> (a security finding whose entry has no security impact;
the detail's C<uids> name the entries) or C<fix>, in that order; an uncounted lens
is C<fix> when any flag is C<applied>, else C<owner>. C<past =E<gt> 1> is for a phase
that closed earlier, which stays closed under the rule before Task 340: a
C<backlog> flag does not select the per-finding route, and C<rate> is never answered.
A verified Waived owner record naming the round clears both
classes. No round, or a latest round with no usable record, is the empty list:
the other clauses govern those. A C<resolutions> record that is present but does
not verify B<dies> naming its cause, as does an owner record that cannot be read.
C<commit =E<gt> $sha> reads C<BACKLOG.md> as that commit holds it.
C<closure_refusal> and C<workflow-manager control> both call this.

=cut

sub finding_resolution_refusal {
    my ($file_path, $letter, %o) = @_;
    croak "finding_resolution_refusal: phase '" . ($letter // '') . "' resolves no findings"
        . " in this task's format version" unless resolves_findings($letter, $file_path);
    # The tip seal's round (Task 324, c- D8): its round file from the seal's own
    # commit; only the resolutions come from the working tree. No review tip
    # (a waiver, or none) leaves nothing to resolve.
    my $seal = $o{seal};
    return () unless $seal && ($seal->{kind} // '') eq 'review';
    my $rec = _sealed_round($file_path, $letter, $seal, $o{root});
    my $latest = { key => $seal->{key}, record => $rec };

    my $every_terminal = _terminal_round_owed($letter, $file_path);
    return (REFUSAL_ROUND_NOT_TERMINAL, {}) if $every_terminal && round_shape($rec) ne ROUND_TERMINAL;
    my @findings = _flags_owed_round($letter, [$latest], $every_terminal);
    return () unless @findings;
    # Every j finding is the owner's (Task 325, c- D6): j's text is the one
    # read for private data, so no agent flag closes it.
    return (REFUSAL_FINDING_UNRESOLVED, {route => 'owner'}) if $letter eq 'j';

    my $task_dir = dirname(File::Spec->rel2abs($file_path));
    my ($res, $rwhy) = resolutions_read($task_dir, family => round_family($letter, $task_dir),
                                        letter => $letter, key => $latest->{key});
    die "the resolutions record of round $latest->{key} cannot be trusted ($rwhy)\n"
        if !$res && $rwhy ne 'resolutions-absent';
    # Absent from disk but known to git is a deletion, which would otherwise
    # erase a `raised` flag unseen. Detection only: see known_to_git's limit.
    die "the resolutions record of round $latest->{key} was deleted after it was staged\n"
        if !$res && known_to_git($task_dir, resolutions_path($task_dir, $letter, $latest->{key}));
    my @flags = $res ? @{ $res->{flags} } : ();
    my $uids  = grep({ $_->{resolution} eq 'backlog' } @flags) ? backlog_uids($file_path, $o{commit}) : {};

    # A round holding a decline (Task 312.3, c- DD4) or a deferral (Task 340) is
    # settled finding by finding: one such flag must not close a lens with other
    # findings open. A round with neither is judged per lens.
    if (grep { _is_declined_resolution($_->{resolution})
               || !$o{past} && $_->{resolution} eq 'backlog' } @flags) {
        my ($route, $unrated) = _per_finding_route($rec, $res, \@flags, $uids, $o{past});
        return defined $route ? (REFUSAL_FINDING_UNRESOLVED, {route => $route, uids => $unrated}) : ();
    }

    my ($unflagged, @open);
    for my $lens (@findings) {
        my @mine = grep { $_->{lens} eq $lens } @flags;
        unless (@mine) { $unflagged = 1; next }
        push @open, grep { !($_->{resolution} eq 'backlog' && $uids->{ $_->{uid} }) } @mine;
    }
    return () unless $unflagged || @open;
    my $route = $unflagged                                         ? 'flag'
              : (grep { $_->{resolution} ne 'applied' } @open)      ? 'owner'
              :                                                      'fix';
    return (REFUSAL_FINDING_UNRESOLVED, {route => $route});
}

# The verified round record a seal commits, read from the seal's commit; dies
# when it cannot be read or does not parse, so closure refuses.
sub _sealed_round {
    my ($file_path, $letter, $seal, $root) = @_;
    return $seal->{record} if $seal->{record};    # verified by CWF::Seal::records
    my $task_dir = dirname(File::Spec->rel2abs($file_path));
    $root //= CWF::Common::find_git_root();
    my ($octets, $code) = CWF::Common::pinned_git($root, 'cat-file', 'blob', "$seal->{sha}:$seal->{dir}/round");
    die "the round file of seal $seal->{sha} cannot be read\n" if $code;
    my ($rec, $why) = _round_parse($octets, family => round_family($letter, $task_dir),
        num => _task_num_of_path(File::Spec->catfile($task_dir, 'round')), letter => $letter,
        key => $seal->{key}, version => CWF::TaskPath::detect_format($task_dir));
    die "the round file of seal $seal->{sha} does not verify ($why)\n" unless $rec;
    return $rec;
}

# The backlog flags on security findings of one round (Task 340), as
# [name, uid]: `<lens>-<n>`, or the lens alone when its report cannot be counted,
# so that the flag matches no finding. Such a flag counts by its lens or by the
# author's designation.
sub deferred_security_flags {
    my ($rec, $res) = @_;
    my ($label) = round_labels($rec);
    my @out;
    for my $f (grep { $_->{resolution} eq 'backlog' } @{ $res->{flags} }) {
        my $k = "$f->{lens} $f->{finding}";
        my $l = $label->{$k};
        next unless $l ? is_security_finding(@$l, $rec, $res)
                       : $f->{lens} eq 'security' || $res->{security}{$k};
        push @out, [$l ? "$l->[0]-$l->[1]" : $f->{lens}, $f->{uid}];
    }
    return @out;
}

# What the author does about route `rate`, for control, the closing gate and the
# recorder alike.
sub rate_text {
    my (@uids) = @_;
    return 'a deferred security finding needs a backlog entry with a security impact: run '
         . join(' and ', map { ".cwf/scripts/command-helpers/backlog-manager modify --uid=$_"
                               . ' --security-impact=LEVEL' } @uids)
         . ', where LEVEL is Low, Medium or High (.cwf/docs/glossary.md#security-impact)';
}

# The route for a below-limit round settled finding by finding, or () when every
# finding is settled. Owner first (fail closed), then flag, rate and fix: flagging
# cannot clear an owner condition, so the author is not sent to flag first. A
# lens whose count cannot be read takes another round when an applied flag gives
# that round something to review. `rate` comes with the UIDs to rate; $past skips it.
sub _per_finding_route {
    my ($rec, $res, $flags, $uids, $past) = @_;
    my ($label, $uncounted) = round_labels($rec);
    my %uncounted = map { $_ => 1 } @$uncounted;
    my %flagged;
    for my $f (@$flags) {
        next if $uncounted{ $f->{lens} } && $f->{resolution} ne 'raised';
        my ($condition) = _flag_owner_cause($f, $label, $rec, $res, $uids);
        return 'owner' if defined $condition;
        $flagged{"$f->{lens} $f->{finding}"} = $f->{resolution};
    }
    return 'flag' if grep { !exists $flagged{$_} } keys %$label;
    unless ($past) {
        my %unrated = map { $_->[1] => 1 } grep { !defined(($uids->{ $_->[1] } // {})->{impact}) }
                      deferred_security_flags($rec, { %$res, flags => $flags });
        return ('rate', [sort keys %unrated]) if %unrated;
    }
    return 'fix'  if grep { $_->{resolution} eq 'applied' } @$flags;
    return @$uncounted ? 'owner' : ();
}

# The owner checks one flag must pass in both gates, so the below-limit route
# and the at-limit decision cannot drift: (condition, detail) when the flag
# needs the owner, else (undef, [lens, n]). $uids undef skips the backlog-entry
# check, which the at-limit decision makes later, and only outside records_only.
# $key, when given, names the round in the detail.
sub _flag_owner_cause {
    my ($f, $label, $rec, $res, $uids, $key) = @_;
    my $l = $label->{"$f->{lens} $f->{finding}"}
        or return ('flags', "a $f->{lens} flag names no finding of "
                            . (defined $key ? "round $key" : 'the round'));
    my ($lens, $n) = @$l;
    my $how = $f->{resolution};
    return ('raised', "$lens-$n") if $how eq 'raised';
    return ('flags', "$lens-$n is a security finding flagged declined")
        if _is_declined_resolution($how) && is_security_finding($lens, $n, $rec, $res);
    return ('flags', "$lens-$n names backlog UID $f->{uid}, not in BACKLOG.md")
        if $uids && $how eq 'backlog' && !$uids->{ $f->{uid} };
    return (undef, $l);
}

# The lenses of the round the gate requires a resolution record for, sorted, or
# the empty list: the latest run of a d-/g- phase, with a usable record and a
# `findings` lens, not cleared by a binding Waived $owner, and for g- terminal
# (a non-terminal g- round is asked to re-run, not to be resolved). Shared by
# finding_resolution_refusal and phase_review_audit, so the walk's `flags`
# clause cannot drift from the gate.
#
# $terminal_owed: the round must be terminal (v2.1 g-; every v2.2 letter).
# Callers have already asked resolves_findings.
sub _flags_owed_round {
    my ($letter, $runs, $terminal_owed) = @_;
    return () unless $runs && @$runs;
    my $rec = $runs->[-1]{record} or return ();
    return () if $terminal_owed && round_shape($rec) ne ROUND_TERMINAL;
    my @lenses = sort grep { $rec->{lenses}{$_} eq 'findings' } keys %{ $rec->{lenses} };
    return @lenses;
}

=head2 phase_review_audit($wf_file)

The status walk's roll-up of one phase's review rounds (Task 302.5, FR11):
C<(\@rounds, undef, $limit)> in run order, or C<(undef, 'enumeration-failed')>.
C<$limit> is C<limit_decision>'s answer, or undef when it is C<not-at-limit>. Pure
over the records: it spawns no git. Croaks on a phase letter C<round_family>
gives no family.

Each round: C<< { key, shape, why, resolutions, resolutions_why, flags_owed } >>.
C<shape> is C<round_shape>'s value, undef with C<why> set when the record does
not verify. C<resolutions> is C<< { applied => n, backlog => [uids], raised => n, declined => n } >>,
or undef: absent (no C<resolutions_why>), or unreadable (C<resolutions_why> its
reason). C<flags_owed> is true only on the round the gate requires a record for
(C<_flags_owed_round>).

=cut

sub phase_review_audit {
    my ($wf_file) = @_;
    my $letter = phase_letter_of(basename($wf_file)) // '';
    croak "phase_review_audit: no round family for phase '$letter'"
        unless defined round_family($letter, $wf_file);
    my ($runs, $why) = _phase_runs($wf_file, $letter);
    return (undef, $why) unless $runs;

    my $task_dir = dirname(File::Spec->rel2abs($wf_file));
    my @owed = resolves_findings($letter, $wf_file)
        ? _flags_owed_round($letter, $runs, _terminal_round_owed($letter, $wf_file))
        : ();
    my $owed = @owed;
    my @rounds;
    for my $i (0 .. $#$runs) {
        my $run = $runs->[$i];
        my %r = (key => $run->{key}, why => $run->{why}, flags_owed => ($owed && $i == $#$runs) ? 1 : 0,
                 shape => $run->{record} ? round_shape($run->{record}) : undef);
        my ($res, $rwhy) = resolutions_read($task_dir, family => round_family($letter, $task_dir),
                                            letter => $letter, key => $run->{key});
        if ($res) {
            my @f = @{ $res->{flags} };
            $r{resolutions} = { applied => scalar(grep { $_->{resolution} eq 'applied' } @f),
                                raised  => scalar(grep { $_->{resolution} eq 'raised' } @f),
                                declined => scalar(grep { _is_declined_resolution($_->{resolution}) } @f),
                                backlog => [map { $_->{uid} } grep { $_->{resolution} eq 'backlog' } @f] };
        }
        elsif ($rwhy ne 'resolutions-absent') {
            $r{resolutions_why} = $rwhy;
        }
        push @rounds, \%r;
    }
    # The limit decision from the records alone (Task 305, c- D8): no git.
    my $limit;
    if (@$runs && resolves_findings($letter, $wf_file)
        && shared_rounds(CWF::TaskPath::detect_format($task_dir))) {
        my @ld = limit_decision($task_dir, round_family($letter, $task_dir), $letter,
                                File::Spec->rel2abs($wf_file), records_only => 1);
        $limit = \@ld unless $ld[0] eq 'not-at-limit';
    }
    return (\@rounds, undef, $limit);
}

# The UIDs of BACKLOG.md's entries, each with { impact } (undef: no security
# issue), at the root of the wf file's own working tree (not the process's cwd).
# Dies when there is none: a flag's entry that cannot be looked up is not resolved.
#
# Exported as backlog_uids: cwf-record-finding-resolution checks a flag's UID
# against the same file, found the same way, as the gate that reads it.
sub backlog_uids {
    my ($file_path, $commit) = @_;
    require CWF::Backlog;
    my ($root, $code) = CWF::Common::capture_git(
        { chdir => dirname(File::Spec->rel2abs($file_path)), stderr => 'discard',
          unset => [@CWF::Common::GIT_LOCATION_VARS] },    # set in a commit hook
        'rev-parse', '--show-toplevel');
    chomp $root;
    die "no repository root to find BACKLOG.md in\n" unless $code == 0 && length $root;
    my $path = "$root/BACKLOG.md";
    my $octets;
    if (defined $commit) {
        require CWF::Seal;
        $octets = CWF::Seal::blob_at($root, $commit, 'BACKLOG.md') // return {};
    }
    elsif (!-e $path) { return {} }
    my ($tree, $errs) = eval {
        defined $octets ? CWF::Backlog::parse_tree_string($octets, 'backlog', $path)
                        : CWF::Backlog::parse_backlog_tree($path);
    };
    die 'BACKLOG.md cannot be read (' . one_line($@) . ")\n" unless $tree;
    die "BACKLOG.md does not parse (" . scalar(@$errs) . " error(s))\n" if @$errs;
    return { map { my $uid = CWF::Backlog::valid_uid($_);
                   defined $uid ? ($uid => { impact => CWF::Backlog::entry_impact($_) }) : () }
             @{ $tree->{entries} } };
}

# Whether $abs, a path below $task_dir, is known to git — 'index', 'HEAD' or 0
# (callers may read it as a boolean) — so that its absence from disk is a
# deletion, not "never written". Dies when git cannot say.
#
# Asked from the task directory, through pinned_git (literal pathspecs, no
# replace objects or grafts), with the inherited git location variables removed,
# so git finds the repository by discovery from there. Two checks raise the bar
# on that discovery: a `.git` in the task directory or any directory below it on
# the way to $abs is refused (the review tree is outside the changeset, so
# nothing else would see one), and the repository found must track the task
# directory's own files, which a freshly planted one does not.
#
# Detection, not prevention. An agent that can write the tree can still mislead
# discovery (a `.git` planted above the task directory and populated with the
# task's files, or removed again before anything looks), and a record removed
# from disk AND index before it was ever committed (`git rm -f`) is
# indistinguishable from one never written. `git log -p` shows neither.
sub known_to_git {
    my ($task_dir, $abs) = @_;
    my $rel = File::Spec->abs2rel($abs, $task_dir);
    croak "known_to_git: $abs is not below $task_dir" if $rel =~ m{\A\.\.(?:/|\z)};
    # The task directory and every directory below it on the way to $abs.
    my @dirs = ($task_dir);
    for my $part (grep { length && $_ ne '.' } split m{/}, dirname($rel)) {
        push @dirs, "$dirs[-1]/$part";
    }
    for my $at (@dirs) {
        die "a nested repository at $at answers for the task's records\n" if lstat "$at/.git";
    }
    delete local @ENV{@GIT_LOCATION_VARS};
    # One listing answers both: does this repository track the task, and is the
    # record in its index (ls-files prints paths relative to where it runs).
    my ($own, $ocode) = CWF::Common::pinned_git($task_dir, 'ls-files', '-z', '--', '.');
    die "cannot list what git tracks in $task_dir\n" if $ocode;
    my @tracked = grep { length } split /\0/, $own;
    die "the repository git finds from $task_dir does not track the task\n" unless @tracked;
    return 'index' if List::Util::any { $_ eq $rel } @tracked;
    # CWF::CommittedStore's order: ls-tree first; only its failure asks whether
    # HEAD is unborn (nothing committed), and any other failure is no answer.
    my ($head, $hcode) = CWF::Common::pinned_git($task_dir, 'ls-tree', '-z', 'HEAD', '--', $rel);
    return length $head ? 'HEAD' : 0 unless $hcode;
    my (undef, $born) = CWF::Common::pinned_git($task_dir, 'rev-parse', '--verify', '-q', 'HEAD');
    return 0 if $born == 1;
    die "cannot read HEAD for $rel\n";
}

=head2 waiver_cover($file_path, \@runs, %opt)

What the owner's waiver of the phase's latest round settles (Task 322, D4): the
one rule every consumer reads. C<\@runs> is C<phase_round_records>' answer for the
phase. Returns C<undef> unless the latest run has a record and a verified current
C<waived> record names it, bound to that record's digest as in
C<owner_round_record>. Otherwise one of:

    { kind => 'cover',   key, covered => [keys] }
    { kind => 'blocked', key, why }        # an earlier run is not record-absent
    { kind => 'deleted', key, rel, at }    # git still holds an earlier run's record

C<covered> lists every earlier run with no record; each must be C<record-absent>,
else the answer is C<blocked>, naming the first such run, and there is no cover.
C<deleted> names the first covered run whose C<round> file git still holds
(C<record_in_git>), C<rel> repo-relative. A latest run with no record is never
covered: the review step is re-run for it.

With C<< key => $k >> it judges a waiver of round C<$k> not yet recorded (the
recorder's check), reading no disposition. With C<< records_only => 1 >> it
spawns no git and never answers C<deleted>. Dies when git cannot say.

=cut

sub waiver_cover {
    my ($file_path, $runs, %opt) = @_;
    check_named_args('waiver_cover', \%opt, [], [qw(key records_only)]);
    return undef unless $runs && @$runs;
    my $L = $runs->[-1];
    my $rec = $L->{record} or return undef;
    if (defined $opt{key}) {
        return undef unless $opt{key} eq $L->{key};
    }
    else {
        my $d = code_review_disposition_get($file_path);
        return undef unless $d && $d->{verified} && ($d->{kind} // '') eq 'waived'
                         && defined $d->{round} && $d->{round} eq $L->{key}
                         && defined $d->{round_digest} && $d->{round_digest} eq $rec->{digest};
    }
    my @covered = grep { !$_->{record} } @$runs;
    if (my $b = List::Util::first { $_->{why} ne 'record-absent' } @covered) {
        return { kind => 'blocked', key => $L->{key}, why => "round $b->{key}: $b->{why}" };
    }
    unless ($opt{records_only}) {
        my $abs = File::Spec->rel2abs($file_path);
        my $task_dir = dirname($abs);
        my $letter = phase_letter_of(basename($abs));
        my $family = round_family($letter, $abs);
        my $phase_rel = CWF::Common::preserved_rel(family => $family,
                                                   phase => round_phase($family, $letter));
        for my $run (@covered) {
            my $in = record_in_git($task_dir, "$task_dir/$phase_rel/$run->{key}/round") or next;
            return { kind => 'deleted', key => $run->{key}, rel => $in->{rel}, at => $in->{at} };
        }
    }
    return { kind => 'cover', key => $L->{key}, covered => [map { $_->{key} } @covered] };
}

=head2 record_in_git($task_dir, $abs)

Whether git still holds the record at C<$abs>, a path below C<$task_dir>:
C<undef>, or C<< { at, rel } >> with C<at> C<index>, C<HEAD> or the last commit
since the task's baseline that added or changed the file, and C<rel> its
repo-relative path. A record git holds was deleted, not never written (Task 322).
Dies when the baseline cannot be read, or git cannot say or answers outside its
grammar.

=cut

sub record_in_git {
    my ($task_dir, $abs) = @_;
    my $known = known_to_git($task_dir, $abs);
    delete local @ENV{@GIT_LOCATION_VARS};
    my ($prefix, $pcode) = CWF::Common::pinned_git($task_dir, 'rev-parse', '--show-prefix');
    die "cannot find $task_dir in its repository\n" if $pcode;
    chomp $prefix;
    my $below = File::Spec->abs2rel($abs, $task_dir);
    my $rel = $prefix . $below;
    return { at => $known, rel => $rel } if $known;
    # The derived start where seals judge the task (Task 326 D7), else the line.
    require CWF::Seal;
    my ($base, $bwhy);
    if (CWF::Seal::seals_judge({ full_path => $task_dir })) {
        $base = CWF::Seal::task_context({ full_path => $task_dir,
            num => _task_num_of_path(File::Spec->catfile($task_dir, 'round')) })->{baseline};
    }
    else { ($base, $bwhy) = baseline_get("$task_dir/a-task-plan.md") }
    die "the task's baseline commit cannot be read (" . ($bwhy // 'absent') . ")\n"
        unless defined $base;
    # Pathspecs are literal and relative to the task directory git runs from.
    my ($out, $code) = CWF::Common::pinned_git($task_dir, 'log', '-1', '--format=%H',
        '--no-renames', '--diff-filter=AM', "$base..HEAD", '--', $below);
    die "git cannot search the history for $rel\n" if $code;
    return undef if $out eq '';
    my ($at) = $out =~ /\A([0-9a-f]{40})\n\z/a
        or die "git answered the history search for $rel outside its grammar\n";
    return { at => $at, rel => $rel };
}

=head2 owner_question(\@dj, $dj_error, \&third_round)

C<workflow-manager control>'s routing for C<d-> and C<g-> (Task 302.4), pure so
every combination of its inputs can be tested: C<undef> (no D-J question, so the
status branch answers as before) or the two output lines. C<\@dj> is
C<finding_resolution_refusal>'s answer, C<$dj_error> what it died with, and
C<\&third_round> is called only for the C<fix> route and returns
C<third_round_refusal>'s answer (or dies).

=over 4

=item * an error → C<ask-user> / C<owner-choice: a review record cannot be read: …>

=item * route C<flag> → C<continue> / record a flag for each finding

=item * route C<rate> → C<continue> / C<rate_text>

=item * route C<fix> → C<continue> / fix round, when another round may open, with
C<limit_decision>'s reason when it gave one, or record a flag when it names a finding
with none; otherwise C<ask-user> / owner-choice naming the stop or the failed count

=item * C<round-not-terminal> or route C<owner> → C<ask-user> / C<owner-choice:
the owner waives the range (E<lt>classE<gt>)>

=back

Line 2 is always one line. Nothing here ever answers C<continue> for a question
it cannot read.

=cut

sub owner_question {
    my ($dj, $dj_err, $third, $ld) = @_;
    # Any answer of limit_decision's but `not-at-limit` decides (Task 305, c- D7).
    if ($ld && @$ld && $ld->[0] ne 'not-at-limit') {
        my ($ans, $d) = @$ld;
        return ['continue', 'agent close: flag each finding (applied, declined, or backlog), then '
                          . 'commit the phase; still to flag: '
                          . _one_cause(join(', ', @{ $d->{labels} // [] }))]
            if $ans eq 'flags-pending';
        return ['continue', 'agent close: every finding is flagged; commit the phase '
                          . "(cwf-checkpoint-commit), then apply the fixes; the next reviewed phase reviews them"]
            if $ans eq 'agent-close';
        my $text = limit_owner_text($d->{condition});
        # Neither owner answer is read before these fail: name the repair.
        if (my $repair = limit_repair_text($d->{condition})) {
            return ['ask-user', "$repair ($text: " . _one_cause($d->{detail}) . ')'];
        }
        return ['ask-user', "owner-choice: the owner waives the range ($text: "
                          . _one_cause($d->{detail}) . ')'];
    }
    return ['ask-user', 'owner-choice: a review record cannot be read: ' . _one_cause($dj_err)]
        if defined $dj_err;
    return undef unless $dj && @$dj && defined $dj->[0];
    my ($class, $detail) = @$dj;
    my $route = ($detail && $detail->{route}) // 'owner';
    # Below the limit (Task 338): what limit_decision says keeps the phase open.
    my $open = $ld && $ld->[1] || {};
    $route = 'flag' if $route eq 'fix' && $open->{labels};
    return ['continue', 'record a flag for each finding (cwf-record-finding-resolution)'
                      . ($open->{labels} ? '; still to flag: ' . _one_cause(join ', ', @{ $open->{labels} }) : '')]
        if $route eq 'flag';
    return ['continue', rate_text(@{ $detail->{uids} })] if $route eq 'rate';
    if ($route eq 'fix') {
        my ($stop, $sd) = eval { $third->() };
        $stop = 'count-failed' if $@;
        return ['continue', 'apply the fixes, then re-run Step 8 (fix round)'
                          . (defined $open->{why} ? ': ' . _one_cause($open->{why}) : '')]
            unless defined $stop;
        return ['ask-user', 'fix the round limit: ' . _one_cause(_round_limit_problem($sd))]
            if $stop eq REFUSAL_ROUND_LIMIT_INVALID;
        $class = $stop eq 'count-failed' ? 'third-round count failed'
               : $stop eq REFUSAL_ROUND_LIMIT_REACHED
               ? "round limit $sd->{limit} reached, set by "
                 . ($sd->{source} eq 'default' ? 'the default' : $sd->{source})
               : $stop;
    }
    return ['ask-user', "owner-choice: the owner waives the range ($class)"];
}

=head2 max_review_rounds_invalid($stem, $value)

THE validity rule for C<phase_config.E<lt>stemE<gt>.max_review_rounds> (and the old C<wf_step_config>) (Task
302.6, D6), shared by C<round_limit> and C<cwf-manage validate>: C<undef> when
valid, else why not. C<$stem> must be C<review> (every reviewed phase) or one
round-keeping phase stem; the value a JSON integer of at least 1 (a string C<"3"> is
not one).

=cut

# The phases a setting may name: `review`, or a stem whose phase keeps rounds in
# some format version, derived from the round table with no template read, so a
# round limit gains no failure path from an unreadable pool.
sub _round_limit_stems {
    return ('review', sort map { CWF::TaskLayout::stem_of_review_token($_) }
                               CWF::TaskLayout::review_tokens());
}

sub max_review_rounds_invalid {
    my ($stem, $value) = @_;
    my @stems = _round_limit_stems();
    return "'" . CWF::Common::printable($stem // '') . "' is not a reviewed phase (one of: @stems)"
        unless defined $stem && grep { $_ eq $stem } @stems;
    # A JSON number decodes with an integer flag; a JSON string never does, so
    # "3" is told from 3 without re-reading the file.
    require B;
    my $int = defined $value && !ref $value
           && (B::svref_2object(\$value)->FLAGS & B::SVp_IOK())
           && "$value" =~ /\A[1-9][0-9]*\z/a;
    return 'must be a whole number of at least 1, written without quotes' unless $int;
    return undef;
}

# The phase stem a round-keeping letter's rounds review (`<type>-plan` for a
# plan round, the phase itself for an exec round), or the empty list: the config
# key its round-limit setting is under, and the producer's --phase-stem.
# stem_round is its inverse.
sub round_stem_of {
    my ($letter) = @_;
    my $family = letter_family($letter) // return;
    return CWF::TaskLayout::stem_of_review_token(round_phase($family, $letter)) // return;
}

=head2 round_limit($letter)

The round limit for phase C<$letter> (Task 302.6, D6): C<{limit, source}> —
C<E<lt>keyE<gt>.E<lt>stemE<gt>.max_review_rounds>, else
C<E<lt>keyE<gt>.review.max_review_rounds>, else C<{limit =E<gt> 3, source =E<gt>
'default'}> — or C<{error, key}> when any C<max_review_rounds> setting is invalid,
or C<{error, file}> when the config file cannot be parsed, so a mistyped setting
stops every round rather than one. E<lt>keyE<gt> is C<phase_config>, or the old C<wf_step_config> (merged per leaf by C<CWF::Versioning::phase_config>, the new key winning); every block of both is checked, and C<source> names the key the value came from. Config through C<load_config>: no C<cwf-project.json>, or none setting the key,
is the default.

=cut

# The one wording of an invalid round limit, from round_limit's error (the
# refusal's detail): the setting and why, or the file that cannot be parsed.
sub _round_limit_problem {
    my ($rl) = @_;
    # The key carries a config step name, so it is echoed escaped.
    return CWF::Common::printable($rl->{file} // $rl->{key}) . " $rl->{error}";
}

sub round_limit {
    my ($letter) = @_;
    # The first config file present must parse: a setting is never taken from a
    # fallback file behind a broken one.
    my ($broken, $why) = CWF::WorkflowFiles::first_config_unparseable();
    return {error => (CWF::IO::is_content_fault($why) ? 'cannot be parsed' : "cannot be read ($why)"),
            file => CWF::TaskPath::diag_path($broken)}
        if defined $broken;
    my $cfg = load_config();
    require CWF::Versioning;
    # Every block of both keys is checked before the merge, so an invalid value
    # stops every round even where the other key's value would shadow it.
    for my $ckey (CWF::Versioning::phase_config_keys()) {
        my $blocks = ref $cfg eq 'HASH' ? $cfg->{$ckey} : undef;
        next unless ref $blocks eq 'HASH';
        for my $stem (sort keys %$blocks) {
            my $block = $blocks->{$stem};
            next unless ref $block eq 'HASH' && exists $block->{max_review_rounds};
            my $why = max_review_rounds_invalid($stem, $block->{max_review_rounds});
            return {error => $why, key => "$ckey.$stem.max_review_rounds"} if defined $why;
        }
    }
    my ($merged, $source) = CWF::Versioning::phase_config($cfg);
    for my $stem (round_stem_of($letter), 'review') {
        my $v = $merged->{$stem}{max_review_rounds} // next;
        my $from = $source->{"$stem.max_review_rounds"};
        return {limit => 0 + $v, source => "$from.$stem.max_review_rounds"};
    }
    return {limit => 3, source => 'default'};
}

=head2 third_round_refusal($task_dir, $family, $letter, $file_path)

The run boundary's stop (Task 302.4, parent c- D-J; Task 302.6, D6): the empty
list when another review round may open, else the refusal. The limit and class
are chosen by the task's format version: v2.1 stops at two rounds with
C<(REFUSAL_THIRD_ROUND_NEEDS_OWNER, {rounds =E<gt> n})>; v2.2 at C<round_limit>
with C<(REFUSAL_ROUND_LIMIT_REACHED, {rounds, limit, source})>, or
C<(REFUSAL_ROUND_LIMIT_INVALID, {error, key|file})>, C<round_limit>'s own
answer, at any count when the setting is invalid.
C<('count-failed', {cause =E<gt> …})> when the rounds cannot be counted. A round
is a review seal of the phase, passing or not, so a damaged record pushes
towards asking; the count starts after the chain's newest passing waiver or
start seal (Tasks 324, 326). Throws the task's format-version refusal.

=cut

sub third_round_refusal {
    my ($task_dir, $family, $letter, $file_path) = @_;
    my $version = CWF::TaskPath::detect_format($task_dir);
    keeps_rounds($version, $letter);    # throws for a version with no round rules
    my ($limit, $class, $source) = (2, REFUSAL_THIRD_ROUND_NEEDS_OWNER, undef);
    if (shared_rounds($version)) {
        my $rl = round_limit($letter);
        return (REFUSAL_ROUND_LIMIT_INVALID, $rl) if defined $rl->{error};
        ($limit, $class, $source) = ($rl->{limit}, REFUSAL_ROUND_LIMIT_REACHED, $rl->{source});
    }
    my ($c, $cause) = _round_count($task_dir, $family, $letter, $file_path, $version);
    return ('count-failed', {cause => $cause}) unless $c;
    return () if $c->{counted} < $limit;
    return ($class, {rounds => $c->{counted},
                     (defined $source ? (limit => $limit, source => $source) : ())});
}

# third_round_refusal's answer in words, ending in the route (Task 324: at the
# limit the owner's route is a waiver seal). $waive is the printed `!` line.
sub round_limit_text {
    my ($class, $detail, $waive) = @_;
    return 'the round limit cannot be read: ' . _round_limit_problem($detail)
         . ".\n  No review round opens until it is fixed.\n"
        if $class eq REFUSAL_ROUND_LIMIT_INVALID;
    my $n = $detail->{rounds} // '?';
    my $limit = $detail->{limit} // 2;
    my $src = ($detail->{source} // 'default') eq 'default' ? 'the default' : $detail->{source};
    return "this phase has had $n review rounds, and the round limit is $limit (set by $src).\n"
         . "  Launch no reviewer. The owner waives the range"
         . (defined $waive ? ":\n  $waive\n" : " with cwf-seal waive.\n");
}

# The phase's round count, the one count the run boundary and the limit rule
# share (Task 305): ({runs, counted_runs, counted}, undef) or (undef, $cause).
# seals => count these (CWF::Seal::records' answer at a commit), not HEAD's;
# reads => as limit_decision's.
sub _round_count {
    my ($task_dir, $family, $letter, $file_path, $version, %o) = @_;
    # Task 324 (c- D4): every review seal of the phase, passing or not, since the
    # chain's newest passing waiver seal (at the signing level in force: a
    # failing waiver lifts no limit); oldest first, each with its round record
    # (undef when it does not read), so a damaged round still counts.
    # Task 326: `runs` is every review round of the phase, so a waiver does not
    # hide the previous phase's reports from the next phase's reviewers;
    # `counted_runs` stops at the newest passing waiver or start seal, so the
    # limit still counts from it. No start is derived: a start refusal is not
    # "rounds uncountable", and a task not yet committed has no rounds.
    require CWF::Seal;
    my $num = _task_num_of_path(File::Spec->catfile($task_dir, 'round'));
    my $recs = $o{seals} // eval {
        my @reads = (reads => $o{reads});
        my $ctx = CWF::Seal::task_context({ full_path => $task_dir, num => $num }, start => 0, @reads);
        CWF::Seal::records($ctx, CWF::Seal::chain_of($letter), CWF::Seal::level($ctx->{root}, @reads));
    };
    if (!$recs) {
        my $e = $@;
        return ({ runs => [], counted_runs => [], counted => 0 }, undef)
            if is_refusal($e) && $e->kind eq 'uncommitted';
        return (undef, _one_cause($e));
    }
    my (@runs, @counted, $superseded);
    for my $s (@$recs) {
        $superseded ||= ($s->{kind} // '') =~ /\A(?:waiver|start)\z/ && $s->{pass};
        next unless ($s->{kind} // '') eq 'review' && $s->{phase} eq $letter && defined $s->{key};
        my $run = { key => $s->{key}, seal => $s,
                    record => scalar eval { _sealed_round($file_path, $letter, $s) } };
        unshift @runs, $run;
        unshift @counted, $run unless $superseded;
    }
    return ({ runs => \@runs, counted_runs => \@counted, counted => scalar @counted }, undef);
}

=head2 at_limit($task_dir, $family, $letter, $file_path)

The one test of "at the limit" (Task 305, c- D5): 1 when the phase's counted
rounds are at least the C<limit> recorded with its latest round (the current
C<round_limit> when that round records none); else 0. A v2.1 task is never at
the limit. B<Dies> with a one-line cause when the rounds cannot be counted or
the limit cannot be read.

=cut

# The tag is the decision's, so the caller's message never carries it.
sub at_limit {
    my @r = eval { _at_limit(@_) };
    die((_at_limit_failure($@))[0]) if $@;
    return $r[0];
}

# at_limit's answer with what it read: ($at, \%count), so the decision reads
# the rounds once. Croaks when $family is not the
# letter's own: two adjacent string arguments are easily swapped.
sub _at_limit {
    my ($task_dir, $family, $letter, $file_path, %o) = @_;
    my $version = CWF::TaskPath::detect_format($task_dir);
    return (0) unless shared_rounds($version) && keeps_rounds($version, $letter);
    croak "at_limit: family '$family' is not phase $letter\'s"
        unless ($family // '') eq (round_family($letter, $task_dir) // '');
    my ($c, $cause) = _round_count($task_dir, $family, $letter, $file_path, $version, %o);
    die "the rounds cannot be counted ($cause)\n" unless $c;
    return (0, $c) unless @{ $c->{counted_runs} };
    my $rec = $c->{counted_runs}[-1]{record};
    my $limit = $rec && defined $rec->{limit} ? $rec->{limit} : do {
        my $rl = round_limit($letter);
        _at_limit_die('limit-config',
                      'the round limit cannot be read (' . _round_limit_problem($rl) . ")\n")
            if defined $rl->{error};
        $rl->{limit};
    };
    return (0, $c) if $c->{counted} < $limit;
    return (1, $c);
}

=head2 is_security_finding($lens, $n, \%rec, \%resolutions)

Whether finding C<E<lt>lensE<gt>-E<lt>nE<gt>> of a round is a security finding
(b- FR4): the lens is C<security>, or the round record's lens line lists C<$n>
among its security designations, or the C<resolutions> record (undef: none)
carries the author's C<security> line for it. The only test of the term.

=cut

sub is_security_finding {
    my ($lens, $n, $rec, $res) = @_;
    return 1 if $lens eq 'security';
    my $d = $rec && $rec->{lens_detail}{$lens};
    return 1 if $d && grep { $_ == $n } @{ $d->{security} };
    return 1 if $res && $res->{security}{ "$lens " . finding_key("$lens-$n") };
    return 0;
}

# The one place the legacy alias is known (Task 312.3, c- DD2): a `dropped` flag
# written before 312.3 means what `declined` means now.
sub _is_declined_resolution {
    my ($r) = @_;
    return defined $r && ($r eq 'declined' || $r eq 'dropped') ? 1 : 0;
}

=head2 round_labels(\%rec)

The round's findings by label (Task 312.3, c- DD4): C<(\%label, \@uncounted)>.
C<%label> maps C<"E<lt>lensE<gt> E<lt>sha12E<gt>"> (a C<resolutions> flag's key)
to C<[lens, n]> for C<n> in 1 .. the lens's recorded C<findings:> count, over
every C<findings> lens with a readable count; C<@uncounted> lists, sorted, the
C<findings> lenses whose count cannot be read.

=cut

sub round_labels {
    my ($rec) = @_;
    my (%label, @uncounted);
    for my $lens (sort grep { $rec->{lenses}{$_} eq 'findings' } keys %{ $rec->{lenses} }) {
        my $d = $rec->{lens_detail}{$lens};
        unless ($d && defined $d->{count}) { push @uncounted, $lens; next }
        $label{ "$lens " . finding_key("$lens-$_") } = [$lens, $_] for 1 .. $d->{count};
    }
    return (\%label, \@uncounted);
}

=head2 counted_rounds($task_dir, $family, $letter, $file_path)

The phase's counted rounds, the count C<at_limit> compares with the limit:
migrated runs and non-terminal runs with a usable record do not count. Unlike
C<at_limit>, a v2.1 phase is counted too: the step back applies wherever
findings are flagged. B<Dies> with a one-line cause when the rounds cannot be
counted; croaks when C<$family> is not the letter's own.

=cut

sub counted_rounds {
    my ($task_dir, $family, $letter, $file_path) = @_;
    croak "counted_rounds: family '" . ($family // '') . "' is not phase $letter\'s"
        unless ($family // '') eq (round_family($letter, $task_dir) // '');
    my ($c, $cause) = _round_count($task_dir, $family, $letter, $file_path,
                                   CWF::TaskPath::detect_format($task_dir));
    die "the rounds cannot be counted ($cause)\n" unless $c;
    return $c->{counted};
}

=head2 limit_decision($task_dir, $family, $letter, $file_path, %opt)

The one decision on whether a round ends its phase, at the round limit (Task 305,
c- D1, D6) and below it (Task 338): C<('not-at-limit')>,
C<('flags-pending', {labels})>, C<('agent-close', {round, fixed, declined})> or
C<('owner', {condition, detail})>, the first owner condition that holds. Every
failure is an C<owner> answer with a one-line C<detail>: condition C<uncountable>
when the rounds cannot be counted, C<limit-config> when the C<max_review_rounds>
setting is invalid (both before any owner answer is read; C<limit_repair_text>
names their repair), and C<unreadable> for a record the decision needs once it
is at the limit. C<agent-close> also carries C<security>, the security findings
flagged C<applied> (fixed unreviewed). C<records_only =E<gt> 1> skips the backlog
lookup and the deleted-record check (no git is spawned): the status walk and
C<validate> run that way. At g-, any C<applied> flag is an owner C<flags> answer;
C<closed_under_old_rule =E<gt> 1> limits that to security findings. C<validate>
passes it for every g- phase, so g- phases closed before Task 327 stay valid; the
closure gate applies the new rule when a phase closes. C<seals> and C<commit>
judge the phase as of a commit (Task 333): the chain's seals read there, and the
C<BACKLOG.md> it holds. C<reads> is a hash of answers shared by one check that
writes nothing (C<validate>). Any other C<%opt> key dies.

A clean round at the limit, or a binding owner waiver, is C<not-at-limit>: the
existing rules govern both.

Below the limit, in b-, c-, d- and f-, the answer is C<agent-close> when the round
led to a fix and every fix is minor (C<.cwf/docs/glossary.md#agent-close>), else
C<not-at-limit>. That carries C<{labels}>, the findings with no flag, or C<{why}>,
one line naming what else keeps the phase open, unless the round applied and raised
nothing and every reviewer with findings has a flag. Below the limit no failure is ever an
C<owner> answer: it means another round.

=cut

sub limit_decision {
    my ($task_dir, $family, $letter, $file_path, %opt) = @_;
    check_named_args('limit_decision', \%opt, [], [qw(records_only closed_under_old_rule seals commit reads)]);
    my ($at, $c) = eval { _at_limit($task_dir, $family, $letter, $file_path,
                                  seals => $opt{seals}, reads => $opt{reads}) };
    if ($@) {
        my ($e, $condition) = _at_limit_failure($@);
        return ('owner', {condition => $condition, detail => _one_cause($e)});
    }
    my %arg = (task_dir => $task_dir, family => $family, letter => $letter,
               file_path => $file_path, records_only => $opt{records_only},
               commit => $opt{commit},
               closed_under_old_rule => $opt{closed_under_old_rule}, count => $c);
    unless ($at) {
        return ('not-at-limit') unless $letter =~ /\A[bcdf]\z/ && $c && $c->{counted};
        my @r = eval { _below_limit(%arg) };
        return $@ ? ('not-at-limit', {why => _one_cause($@)}) : @r;
    }
    my @r = eval { _limit_decision(%arg) };
    return ('owner', {condition => 'unreadable', detail => _one_cause($@)}) if $@;
    $r[1]{detail} = _one_cause($r[1]{detail}) if $r[0] eq 'owner';
    return @r;
}

# Below the limit (Task 338): the limit's own checks, with one before them (did
# the round lead to a fix?) and one after (is every fix minor?). Dies when a
# record cannot be read; the caller keeps the phase open.
sub _below_limit {
    my (%arg) = @_;
    my ($task_dir, $family, $letter) = @arg{qw(task_dir family letter)};
    my $latest = $arg{count}{counted_runs}[-1];
    my $rec = $latest->{record};
    my ($res) = resolutions_read($task_dir, family => $family, letter => $letter, key => $latest->{key});
    if ($rec && $res) {
        my %has = map { $_->{lens} => 1 } @{ $res->{flags} };
        return ('not-at-limit')
            unless (grep { $rec->{lenses}{$_} eq 'findings' && !$has{$_} } keys %{ $rec->{lenses} })
                || (grep { $_->{resolution} =~ /\A(?:applied|raised)\z/ } @{ $res->{flags} });
    }

    my ($ans, $d) = _limit_decision(%arg, any_limit => 1);
    return ('not-at-limit', {labels => $d->{labels}}) if $ans eq 'flags-pending';
    return ('not-at-limit', $d ? {why => limit_owner_text($d->{condition}) . ": $d->{detail}"} : ())
        if $ans ne 'agent-close';
    # The closing gate judges the tip, which such a round is not.
    return ('not-at-limit', {why => "the round does not pass: $latest->{seal}{problem}"}) unless $latest->{seal}{pass};
    return ('not-at-limit', {why => "$d->{security}[0] is a security finding"}) if @{ $d->{security} };

    require CWF::ReportPreserve;
    require CWF::SecurityReview;
    my %report;
    for my $f (@{ $d->{applied} }) {
        my ($lens, $n) = @$f;
        my $label = "$lens-$n";
        my $bound = $rec->{lens_detail}{$lens}{body};
        my $r = $report{$lens} //= _kept_report($task_dir, $family, $letter, $latest->{key}, $lens, $bound)
            // return ('not-at-limit', {why => "$label: its report cannot be read"});
        # Privacy findings are not weighed by their reviewer.
        my $holds = $lens eq 'privacy' ? undef
                  : CWF::SecurityReview::grade_holds_open($r->{body}, $n);
        return ('not-at-limit', {why => "$label $holds"}) if defined $holds;
        my ($line) = CWF::ReportPreserve::author_response_line($r->{octets}, $label, $bound);
        return ('not-at-limit', {why => "$label is important, by its author's weight"})
            if $line && (CWF::ReportPreserve::judged_weight($line->{reason}) // '') eq 'important';
    }
    return ($ans, $d);
}

# A kept report as { octets, body }, its body still the one the round recorded;
# undef when it cannot be read or is not.
sub _kept_report {
    my ($task_dir, $family, $letter, $key, $lens, $bound) = @_;
    my $path = CWF::Common::preserved_report_path($task_dir, $family, round_phase($family, $letter),
                                                  $key, $lens) // return undef;
    my ($octets) = CWF::IO::read_bytes($path);
    return undef unless defined $octets;
    my (undef, $to) = CWF::ReportPreserve::author_response_region($octets, $bound);
    return undef unless defined $to;
    my $body = eval { decode_text(substr($octets, $to), 'the report') };
    return defined $body ? { octets => $octets, body => $body } : undef;
}

# The owner condition's text, in glossary terms: the one lookup, one fallback.
sub limit_owner_text {
    my ($condition) = @_;
    return $LIMIT_OWNER_TEXT{ $condition // '' } // 'an unknown condition';
}

# any_limit => 1 skips the checks of the limit's value, which mean nothing
# below it. agent-close also carries `applied`, the applied findings as [lens, n].
sub _limit_decision {
    my (%arg) = @_;
    check_named_args('_limit_decision', \%arg, [qw(task_dir family letter file_path count)],
                     [qw(records_only closed_under_old_rule commit any_limit)]);
    my ($task_dir, $family, $letter, $file_path, $records_only, $c, $closed_old)
        = @arg{qw(task_dir family letter file_path records_only count closed_under_old_rule)};
    my $owner = sub { ('owner', {condition => $_[0], detail => $_[1]}) };
    my $latest = $c->{counted_runs}[-1];
    my $rec = $latest->{record}
        or return $owner->('unreadable', "round $latest->{key}: " . ($latest->{why} // 'unusable'));
    my @findings = sort grep { $rec->{lenses}{$_} eq 'findings' } keys %{ $rec->{lenses} };
    return ('not-at-limit') unless @findings;
    return $owner->('raised', "a retrospective finding is the owner's: @findings") if $letter eq 'j';

    # Step 1: every record the decision reads.
    my ($first) = @{ $c->{counted_runs} };
    my $frec = $first && $first->{record}
        or return $owner->('unreadable', 'the first counted round has no usable record');
    my ($res, $rwhy) = resolutions_read($task_dir, family => $family, letter => $letter,
                                        key => $latest->{key});
    return $owner->('unreadable', "the resolutions record of round $latest->{key} ($rwhy)")
        if !$res && $rwhy ne 'resolutions-absent';
    if (!$res && !$records_only
        && known_to_git($task_dir, resolutions_path($task_dir, $letter, $latest->{key}))) {
        return $owner->('unreadable', "the resolutions record of round $latest->{key} was deleted");
    }

    # Step 2: the limit recorded, at least 3, and the first round's.
    unless ($arg{any_limit}) {
        return $owner->('limit', "round $latest->{key} records no limit") unless defined $rec->{limit};
        return $owner->('limit', "round $latest->{key} records limit $rec->{limit}, below 3")
            if $rec->{limit} < 3;
        return $owner->('limit', "the first round recorded limit "
                                 . ($frec->{limit} // 'none') . ", the latest $rec->{limit}")
            unless defined $frec->{limit} && $frec->{limit} == $rec->{limit};
    }

    # Step 4: every lens a verdict. (Steps 3 and 8-10 went with Task 324: a
    # change after the round is the closure gate's, against the seal.)
    if (my @bad = grep { $rec->{lenses}{$_} ne 'findings' && $rec->{lenses}{$_} ne 'no findings' }
                  @{ $rec->{lens_order} }) {
        return $owner->('no-verdict', join(', ', map { "$_ $rec->{lenses}{$_}" } @bad));
    }

    # Step 5: a readable count for every findings lens.
    my ($lab, $uncounted) = round_labels($rec);
    return $owner->('count', "lens $uncounted->[0] of round $latest->{key}") if @$uncounted;
    my %label = %$lab;

    # Steps 6-7: the flags.
    my @flags = $res ? @{ $res->{flags} } : ();
    my (%flagged, $declined);
    for my $f (@flags) {
        my $k = "$f->{lens} $f->{finding}";
        my ($condition, $l) = _flag_owner_cause($f, \%label, $rec, $res, undef, $latest->{key});
        return $owner->($condition, $l) if defined $condition;
        my ($lens, $n) = @$l;
        # No reviewed phase follows g- (Task 327 c- D1): any fix applied there is
        # unreviewed. A g- closed before that rule is judged by the old one.
        return $owner->('flags', "$lens-$n is flagged applied in g-; no later phase reviews the fix")
            if $f->{resolution} eq 'applied' && $letter eq 'g'
            && (!$closed_old || is_security_finding($lens, $n, $rec, $res));
        $flagged{$k} = $f;
    }
    my (@applied, @sec_fixed);
    for my $k (sort keys %flagged) {
        my ($lens, $n) = @{ $label{$k} };
        my $how = $flagged{$k}{resolution};
        my $sec = is_security_finding($lens, $n, $rec, $res);
        return $owner->('security', "$lens-$n is flagged backlog") if $sec && $how eq 'backlog';
        push @applied, [$lens, $n] if $how eq 'applied';
        $declined++ if _is_declined_resolution($how);
        push @sec_fixed, "$lens-$n" if $sec && $how eq 'applied';
    }

    unless ($records_only) {
        # Step 7, measured: a backlog flag's entry exists.
        if (grep { $_->{resolution} eq 'backlog' } values %flagged) {
            my $uids = backlog_uids($file_path, $arg{commit});
            if (my ($f) = grep { $_->{resolution} eq 'backlog' && !$uids->{ $_->{uid} } }
                          values %flagged) {
                my ($lens, $n) = @{ $label{"$f->{lens} $f->{finding}"} };
                return $owner->('flags', "$lens-$n names backlog UID $f->{uid}, not in BACKLOG.md");
            }
        }
    }

    my @missing = map { join '-', @{ $label{$_} } }
                  sort { $label{$a}[0] cmp $label{$b}[0] || $label{$a}[1] <=> $label{$b}[1] }
                  grep { !$flagged{$_} } keys %label;
    return ('flags-pending', {labels => \@missing}) if @missing;
    @applied = sort { $a->[0] cmp $b->[0] || $a->[1] <=> $b->[1] } @applied;
    return ('agent-close', {round => $latest->{key}, fixed => scalar @applied, declined => $declined // 0,
                            security => \@sec_fixed, applied => \@applied});
}

=head2 run_record_keys($task_dir, $letter, kind => 'migrated'|'discarded')

C<(\%keys, undef)>: the run keys the phase's run record of that kind lists; an
empty set when the phase has no such record. C<(undef, $why)> when one is present
but cannot be trusted. Two kinds, one record shape, in the phase's review
directory:

=over

=item C<migrated> (the default)

The runs present when the v2.1 → v2.2 migration ran (Task 302.6, D10). They
count zero towards the round limit.

=item C<discarded>

The rounds the owner discarded because a preserved report held private text
(Task 317, D-O8). Each still counts one towards the round limit, so a discard
never buys an extra round.

=back

=cut

my $MIGRATED_MAX_BYTES = 65536;
my $MIGRATION_REASON = 'reason v2.2 migration backfill';
my $MIGRATED_LINE    = 'rounds before this were migrated from v2.1';
my $BLANK_LINE       = 'this record intentionally blank';
# The same record shape names the rounds the owner discarded (Task 317, D-O8):
# a round whose preserved reports held a private term, removed and redone. A
# migrated round counts zero towards the limit; a discarded one still counts
# one, so a discard can never buy an extra round. Kind => [file, line, reason].
my %RUN_RECORD_KIND = (
    migrated  => ['migrated',  $MIGRATED_LINE, $MIGRATION_REASON],
    discarded => ['discarded', 'rounds listed here were discarded by the owner',
                  'reason a preserved report held a private term'],
);

# The phase-level file names of the run-record kinds (Task 322, D6).
sub run_record_files {
    my @n = sort map { $_->[0] } values %RUN_RECORD_KIND;
    return @n;
}

# Every phase-level run-record file name: each kind's file and the migration's
# `blank`. The one list the phase-directory readers, the probe exclusion and
# the write protections are built from (Task 322, D6).
sub run_record_names {
    my @n = (run_record_files(), 'blank');
    @n = sort @n;
    return @n;
}

sub _run_record_kind {
    my ($who, $kind) = @_;
    $kind //= 'migrated';
    croak "$who: unknown kind '$kind'" unless $RUN_RECORD_KIND{$kind};
    return @{ $RUN_RECORD_KIND{$kind} };
}

sub run_record_keys {
    my ($task_dir, $letter, %o) = @_;
    my ($name) = _run_record_kind('run_record_keys', $o{kind});
    my $family = letter_family($letter) // return ({}, undef);
    my $rel = CWF::Common::preserved_rel(family => $family, phase => round_phase($family, $letter));
    return (undef, 'record-unreadable') unless defined $rel;
    # A phase that never ran a round has no review directory, and no record.
    return ({}, undef) if !lstat("$task_dir/$rel") && $!{ENOENT};
    my ($octets, $why) = _round_file_octets($task_dir, $rel, $name, $MIGRATED_MAX_BYTES);
    return ({}, undef) if !defined $octets && $why eq 'record-absent';
    return (undef, $why) unless defined $octets;
    my ($keys, $pwhy) = parse_run_record($octets, num => _task_num_of_path("$task_dir/x"),
                                              letter => $letter, kind => $o{kind});
    return ($keys, $pwhy);
}

=head2 compose_run_record(task => $n, letter => $x, keys => [...], kind => 'migrated'|'discarded') / compose_blank_record(task => $n, letter => $x)

C<($octets, undef)> or C<(undef, $why)>, each sealed by C<record_digest> over
C<task E<lt>nE<gt> phase E<lt>xE<gt>>. C<compose_run_record> writes a run record
of C<kind> (default C<migrated>; see C<run_record_keys> for what each kind means
for the round count): C<migrated> names every run present at migration
(Task 302.6, D10; C<previous_round> answers C<migrated> while every listed run is
named), C<discarded> the rounds the owner discarded (Task 317). C<blank> marks a
finished reviewed phase that ran rounds with no record. None grants anything.
Run keys must match C<$RUN_KEY_RE>, so no key can carry a path.
C<parse_run_record($octets, num => $n, letter => $x, kind => …)> reads a run
record back as C<(\%keys, undef)> or C<(undef, $why)>, under the same C<kind>.

=cut

sub compose_run_record {
    my (%a) = @_;
    check_named_args('compose_run_record', \%a, [qw(task letter keys)], ['kind']);
    my (undef, $line, $reason) = _run_record_kind('compose_run_record', $a{kind});
    my $id = record_identity($a{task}, $a{letter}) // return (undef, 'no task identity');
    my @keys = sort @{ $a{keys} };
    return (undef, 'bad run key') if grep { !/$CWF::Common::RUN_KEY_RE/ } @keys;
    my @l = ($id, $line, (map { "run $_" } @keys), $reason);
    return (join('', map { "$_\n" } @l, 'digest ' . record_digest($id, \@l)), undef);
}

sub compose_blank_record {
    my (%a) = @_;
    check_named_args('compose_blank_record', \%a, [qw(task letter)], []);
    my $id = record_identity($a{task}, $a{letter}) // return (undef, 'no task identity');
    my @l = ($id, $BLANK_LINE, $MIGRATION_REASON);
    return (join('', map { "$_\n" } @l, 'digest ' . record_digest($id, \@l)), undef);
}

# A run record's keys (kind migrated, the default, or discarded) as a set,
# verified against the identity the path gives: (\%keys, undef) or (undef, $why).
# Pure, so the migration checks what it composes before any header says 2.2, and
# the history scrub checks a record read from a commit.
sub parse_run_record {
    my ($octets, %a) = @_;
    my (undef, $line, $reason) = _run_record_kind('parse_run_record', $a{kind});
    my $id = record_identity($a{num}, $a{letter}) // return (undef, 'identity-unavailable');
    return (undef, 'record-field-invalid')
        unless defined $octets && $octets =~ /\n\z/ && $octets !~ /\r/;
    my @l = map { s/\n\z//r } split /^/, $octets;
    my ($digest) = (pop @l) =~ $DIGEST_LINE_RE;
    return (undef, 'record-field-invalid')
        unless defined $digest && @l >= 3 && $l[1] eq $line && $l[-1] eq $reason;
    my %keys;
    for my $line (@l[2 .. $#l - 1]) {
        my ($k) = $line =~ /\Arun (\S+)\z/;
        return (undef, 'record-field-invalid')
            unless defined $k && $k =~ $CWF::Common::RUN_KEY_RE && !$keys{$k}++;
    }
    return (undef, 'digest-unverified') unless $digest eq record_digest($id, \@l);
    return (undef, 'phase-mismatch') unless $l[0] eq $id;
    return (\%keys, undef);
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

=head2 off_record_evidence_verify(\@lines) / off_record_evidence_reseal(\@new, \@old)

The marker's binding over lines a caller already holds (Task 317: a phase file
read from a commit, which has no path to read). C<off_record_evidence_verify>
returns C<undef> when the lines carry no well-formed marker in C<## Task
Reference> (nothing the closure gate would rely on), else 1 when its digest
matches the lines and 0 when it does not; the closure gate uses it.

C<off_record_evidence_reseal> writes C<@new>'s digest into its marker, in place:
C<undef>, or why it could not. B<It refuses (C<< <original-unverified> >>) unless
C<@old>, the lines before the change, carried a marker that verified>: a reseal
carries a valid binding across a change, and must never turn a stale or
hand-edited marker into one that verifies.

=cut

sub off_record_evidence_verify {
    my ($lines) = @_;
    my ($value) = off_record_evidence_get($lines);
    return undef unless defined $value;
    return substr($value, 0, 12) eq _marker_digest($lines) ? 1 : 0;
}

sub off_record_evidence_reseal {
    my ($lines, $old) = @_;
    return '<original-unverified>' unless ref $old eq 'ARRAY' && off_record_evidence_verify($old);
    return _off_record_evidence_reseal_acknowledged($lines);
}

# The owner-acknowledged reseal of a marker that did NOT verify; see
# _disposition_reseal_acknowledged for who may call it.
sub _off_record_evidence_reseal_acknowledged {
    my ($lines, $note) = @_;
    if (defined $note) {
        # The marker's digest covers every other line, so the note at the end is sealed too.
        $lines->[-1] .= "\n" if @$lines && $lines->[-1] !~ /\n\z/;
        push @$lines, "\n", "$note\n";
    }
    my ($value, $why) = off_record_evidence_get($lines);
    return $why // '<absent>' unless defined $value;
    my $i = task_reference_locate($lines, $MARKER_LOOSE_RE)->{in_idx};
    my $digest = _marker_digest($lines);
    $lines->[$i] =~ s/\A(- \*\*Off-record evidence\*\*:\s*)[0-9a-f]{12}/$1$digest/i
        or return '<malformed>';
    return undef;
}

# The scalar-or-pair shape for off_record_evidence_get, in one place. Scalar
# context gets the VALUE — the answer to "is there a usable marker?" — never the
# $why, which is what a bare `return ($v, $w)` would hand it.
sub _marker {
    my ($value, $why) = @_;
    return wantarray ? ($value, $why) : $value;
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
C<clear>. A C<waived> window must end C<< end <40-hex> kind waived >>, the end
tree the owner accepted unread; a C<halted> or C<deferred> window must not carry
that suffix. A conditionally-absent positional would be an C<undef> placeholder at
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

Task 326 adds the seal chain's start refusals, each with a C<route>: the one way
past it, holding only validated shas and the task number.
C<start>: the start cannot be derived or does not hold; C<closure>, C<control>,
C<cwf-seal> and the producer print the owner's C<cwf-seal waive E<lt>numE<gt> start>
line. C<format>: the history reads 2.2 but the headers 2.1; the route is to
restore them. C<uncommitted>: the task has no commit yet; C<_round_count> reads
it as no rounds. C<history>: git history cannot be read, or the clone is
shallow; reported as an error, never waived.

The object stringifies to its message, then its route, so an uncaught refusal still prints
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
    use overload '""' => sub { $_[0]->{message} . (defined $_[0]->{route} ? "\n  route: $_[0]->{route}" : '') . "\n" },
        fallback => 1;

    sub new     { my ($class, %a) = @_; return bless {%a}, $class }
    sub kind    { return $_[0]->{kind} }
    sub message { return $_[0]->{message} }
    sub route   { return $_[0]->{route} }
}

# Whether $x is a Refusal. No eval: a caller passing $@ passes it by alias, and
# an eval would clear it.
sub is_refusal { return Scalar::Util::blessed($_[0]) && $_[0]->isa('CWF::TaskState::Refusal') ? 1 : 0 }

# The heading family. ONE pattern, used only by _disposition_locate, which every
# writer, the reader and the closure gate go through — so none of them can
# disagree about what a disposition section is or which kind it names.
#
# `/aai`: `/i` is kept for legacy records written in other cases, and `/aa` is
# what makes keeping it safe — without it a non-ASCII character case-folds onto
# an ASCII one (U+017F onto `s`), and `\b` is Unicode.
#
# Two heading families since Task 302.4: the changeset one, and `d-`'s owner
# choice, `## Plan Review — Owner Choice (Waived|Re-review)`, which carries only
# the two owner records (parent c- D-J). The family is captured so the reader can
# refuse a heading in the wrong file.
#
# A third since Task 302.6 (D3a): v2.2's one owner heading for every family and
# kind, `## Review: Owner Choice (<Kind>)`, captured as `owner`.
my $OWNER_CHOICE_TITLE_RE = qr/\A(?:Plan Review\b.*\b|Review: )Owner Choice\b/aai;
my $DISPOSITION_HEAD_RE =
    qr/\A\#\# (?:(?<changeset>Changeset Review)|(?<owner>Review: Owner Choice)|Plan Review\b.*\bOwner Choice)\b.*\b(?<kind>Halted|Waived|Deferred|Reviewed|Re-review)(?![\w-])/aai;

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
#
# ONE PREFIX, TWO WHOLE-LINE FORMS (Task 302.2). A waiver also records the end
# tree it accepted unread, as ` end <40-hex> kind waived` after the window, so
# "waived" and "reviewed" can be told apart from the record alone. Only a waiver
# carries it: a halt or a deferral decides nothing about an end. Both forms are
# built from the one prefix so they cannot disagree about the window itself.
# A waiver written before Task 302.2 has no suffix and still reads, with no end.
# The prefix is the artefact records' own (CWF::Common), so a recorded window and
# the record it was copied from cannot be two grammars.
my $WINDOW_RE        = qr/\A$WINDOW_PREFIX_RE\z/a;
# A waiver may also carry ` reason <token>` (Task 302.3): the step-0 decline the
# window it waived was measured under, copied from the changeset's `# credited
# none` line, and a member of @DECLINE_REASONS or the record is malformed.
my $WAIVER_WINDOW_RE = qr/\A$WINDOW_PREFIX_RE end (?<end>[0-9a-f]{40}) kind (?<kind>waived)(?: reason (?<reason>[a-z-]+))?\z/a;

# The record's other two machine fields, read only from inside its fenced block
# ($DIGEST_LINE_RE is declared with the round record, which shares it).
#
# A superseded WAIVER keeps what made it a step-0 candidate (Task 302.4 Decision
# 4): an over-cap waiver its window's start commit and its end, a round waiver its
# run key and the round record's digest. Otherwise a later round that started from
# that end would lose its chain link.
my $SUPERSEDED_LINE_RE = qr/\Asuperseded (?<kind>halted|waived|deferred|reviewed|re-review)(?<tag> unverified)?(?: from (?<from>[0-9a-f]{40}) end (?<end>[0-9a-f]{40})| round (?<round>$CWF::Common::RUN_KEY_ATOM) digest-of-round (?<rd>[0-9a-f]{12}))?\z/a;

# An owner record names a round (Task 302.4, parent c- D-J): `round <key>`, with
# the round record's digest when it verified. A Waived record always has one; a
# Re-review may name an unusable run directory, which has none.
my $ROUND_LINE_RE = qr/\Around (?<key>$CWF::Common::RUN_KEY_ATOM)(?: digest-of-round (?<rd>[0-9a-f]{12}))?\z/a;

# How the owner's choice reached the record (Task 319, D5): `path owner-route`,
# or `path dialog session <uuid> call <tool-use-id>` for an answer verified from
# the session transcript. Sealed by the digest. A line beginning `path ` that
# matches neither form makes the record malformed, so a writer bug never reads
# as a pre-task record (which has no path line at all).
my $PATH_LINE_RE = qr/\Apath (?:(?<route>owner-route)|(?<route>dialog) session (?<session>\S+) call (?<call>\S+))\z/a;

# _parse_path_line($t) -> {route[, session, call]}, or nothing for a line that
# is not a well-formed path line.
sub _parse_path_line {
    my ($t) = @_;
    return unless $t =~ $PATH_LINE_RE;
    my ($route, $session, $call) = @+{qw(route session call)};
    return { route => $route } if $route eq 'owner-route';
    return unless $session =~ $CWF::Common::SESSION_ID_RE && $call =~ $CWF::Common::TOOL_USE_ID_RE;
    return { route => $route, session => $session, call => $call };
}

# The kinds `set` writes. `reviewed` is written only by clear; `re-review` only
# with a round.
my %DISPOSITION_KIND = map { $_ => 1 } qw(halted waived deferred re-review);

# What a round record (Waived or Re-review) may replace: none, or a verified
# waiver, re-review or discharge (Decision 4). A halt or a deferral is an
# over-cap bar on an unreviewed window, which a round's owner record does not
# discharge; they keep today's transitions.
my %ROUND_RECORD_REPLACES = map { $_ => 1 } qw(waived re-review reviewed);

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
    're-review' => {halted => 1},
);

# The two writers' argument sets, named ONCE each. The hash slice that unpacks
# them and the membership test that refuses the rest read the same list, so a key
# cannot be admitted by one and rejected by the other — the defect this pair of
# subs exists to stop being possible for `phase` is not worth reintroducing one
# level down as a regex alternation transcribed beside a `qw()`.
my @SET_ARGS   = qw(kind window reason round round_digest path);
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

    my ($kind, $window, $reason, $round, $round_digest, $path) = @args{@SET_ARGS};
    _refuse_unknown_args('code_review_disposition_set', \%args, \@SET_ARGS);
    if (defined $path) {
        _refuse(usage => 'a halt records no path') if defined $kind && $kind eq 'halted';
        _refuse(usage => 'path must be `owner-route` or `dialog session <uuid> call <tool-use-id>`')
            unless _parse_path_line("path $path");
    }

    _refuse(usage => 'file path is required')
        unless defined $file_path && length $file_path;
    _refuse(usage => "kind must be one of: "
                   . join(', ', sort keys %DISPOSITION_KIND))
        unless defined $kind && $DISPOSITION_KIND{$kind};
    return _owner_round_set($file_path, $kind, $round, $round_digest, $reason, $window, $path)
        if defined $round || $kind eq 're-review';
    _refuse(usage => 'round_digest is given only with round') if defined $round_digest;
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
        my $grammar = '`window <40-hex> phase <a-j> production <n> cap <n> files <n>`';
        # %+ is block-scoped, so the phase is read inside the branch that matched.
        if ($kind eq 'waived') {
            _refuse(usage => "a waiver window does not match $grammar"
                           . ' followed by ` end <40-hex> kind waived [reason <token>]`')
                unless defined $window && $window =~ $WAIVER_WINDOW_RE;
            $window_phase = $+{phase};
            _refuse(usage => 'a waiver reason token is not a step-0 decline reason')
                if defined $+{reason} && !is_decline_reason($+{reason});
        }
        else {
            _refuse(usage => "window does not match $grammar"
                           . ' (only a waiver records an end)')
                unless defined $window && $window =~ $WINDOW_RE;
            $window_phase = $+{phase};
        }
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
                                      (defined $path ? (path => $path) : ()),
                                      head => _disposition_head($file_path, 0),
                                      digest => '0' x 12);
    _disposition_splice($lines, $start, $end, \@section);
    _disposition_seal($lines, $file_path);

    eval { _write_normalised($file_path, $lines); 1 }
        or _refuse(io => "cannot write $file_path");

    return 1;
}

# The owner's answer for one round (Task 302.4, parent c- D-J, Decisions 3-4):
# `waived` or `re-review` naming the round by run key, bound to its record's
# digest when it has one. Which round is the latest, and its digest, are the
# caller's to look up (cwf-record-code-review-disposition); this checks the
# grammar, the letter and the transition, and writes.
sub _owner_round_set {
    my ($file_path, $kind, $round, $round_digest, $reason, $window, $path) = @_;
    _refuse(usage => "a round record is waived or re-review, not '$kind'")
        unless $kind eq 'waived' || $kind eq 're-review';
    _refuse(usage => 'round must be a run key')
        unless defined $round && $round =~ $CWF::Common::RUN_KEY_RE;
    _refuse(usage => 'round_digest must be 12 hex')
        if defined $round_digest && $round_digest !~ /\A[0-9a-f]{12}\z/a;
    _refuse(usage => 'a round record takes no window') if defined $window;
    _refuse(usage => 'a round waiver needs the digest of a verifying round record')
        if $kind eq 'waived' && !defined $round_digest;
    # Required for a waiver, optional for a re-review.
    _validate_disposition_reason($reason, 'code_review_disposition_set')
        if $kind eq 'waived' || defined $reason;

    my $lines = _disposition_read($file_path);
    _disposition_require_identity($file_path);
    my $letter = phase_letter_of(basename($file_path)) // '';
    _refuse(usage => basename($file_path) . ' keeps no round records in this task\'s format'
                   . ' version (v2.1: d, f and g; v2.2: b, c, d, f and g)')
        unless defined round_family($letter, $file_path);

    my ($start, $end, $existing, undef, undef, $unclosed) =
        _disposition_locate($lines, $file_path);
    _disposition_require_closed_fence($unclosed, $file_path);
    my @superseded;
    if (defined $existing) {
        my $state = _disposition_state($lines, $file_path);
        _disposition_require_verified($state, $file_path);
        _refuse(transition => "a '$existing' disposition is already recorded; a round"
                            . " record may not replace it")
            unless $ROUND_RECORD_REPLACES{$existing};
        @superseded = _disposition_carry($state);
    }

    my @section = _disposition_render(kind => $kind, reason => $reason,
                                      round => "round $round"
                                             . (defined $round_digest ? " digest-of-round $round_digest" : ''),
                                      head => _disposition_head($file_path, $letter eq 'd'),
                                      (defined $path ? (path => $path) : ()),
                                      superseded => \@superseded, digest => '0' x 12);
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

    { kind       => 'halted'|'waived'|'deferred'|'reviewed'|'re-review'|undef,
      window     => <the window record>|undef,
      end        => <the 40-hex end tree a waiver accepted>|undef,
      end_kind   => 'waived'|undef,
      end_reason => <a @DECLINE_REASONS token the waiver's window carries>|undef,
      round      => <the run key an owner record names>|undef,
      round_digest => <that round record's 12-hex digest>|undef,
      phase      => <the path's phase letter>|undef,
      why        => <a class>|undef,
      verified   => 1|0,
      superseded => [ { kind => <kind>, verified => 1|0, from, end,
                        round, round_digest }, ... ] }

An owner record (Task 302.4) is C<waived> or C<re-review> with a C<round>: the
owner's answer for that round, written by C<code_review_disposition_set> with
C<round> (and C<round_digest>, required for a waiver). In C<d-> its heading is
C<< ## Plan Review — Owner Choice (Waived|Re-review) >>. A superseded waiver keeps
C<from>/C<end> (an over-cap waiver's window start commit and end) or
C<round>/C<round_digest>, so step 0 can still read it as a candidate.

B<An unparsable or unverified section is reported AS such, never skipped.>
Silent omission is the failure that matters for a surfacing feature: a waiver
that does not appear in the retrospective has, for every practical purpose, not
been recorded. C<why> names a B<class> — C<< <unreadable> >>,
C<< <duplicated> >>, C<< <no identity> >>, C<< <no digest> >>,
C<< <malformed> >>, C<< <digest mismatch> >> (each with C<verified> 0), or
C<< <no window> >> or C<< <no end> >> (informational) — and never the offending text, which is
model-written markdown read by an agent. B<No reason text is ever returned>, so
no projection of this value can carry one.

C<end> and C<end_kind> come only from a waiver's window line, which records
C<< end <40-hex> kind waived >> after the window (Task 302.2); a waiver written
before that has neither, and reads with C<why> C<< <no end> >>: its undef C<end>
accepts no end at all. Every other kind never has them: one that carries the
suffix is C<< <malformed> >>, with neither.

C<phase> comes from the path, not from the record: the digest binds the record
to its path, so a verified record's phase is the path's by construction. Every
C<superseded> entry of an unverified record is C<verified> 0, whatever it says.

=cut

sub code_review_disposition_get {
    my ($file_path) = @_;

    # A file that is not there carries no disposition; a file that IS there and
    # cannot be read is a diagnostic. _lines_or_none returns the empty list for
    # both, so the two are separated before it is called rather than after.
    return undef unless -e $file_path;
    return undef if -z _;

    my @lines = _lines_or_none($file_path);
    return {kind => undef, window => undef, phase => phase_letter_of(basename($file_path)),
            why => '<unreadable>', verified => 0, superseded => []}
        unless @lines;

    my $state = _disposition_state(\@lines, $file_path) or return undef;
    return {map { $_ => $state->{$_} }
            qw(kind window end end_kind end_reason round round_digest path phase why verified
               superseded)};
}

=head1 THE v2.1 TO v2.2 CONVERTERS (Task 302.6, D10)

Pure functions over bytes or lines, with the target version explicit: the
migration composes v2.2 forms on a tree whose headers still read 2.1, and
checks them before anything is written. Each takes what the v2.1 readers read
and returns the v2.2 form; none reads the disk for a version.

=head2 migrate_round_record($octets, family => …, num => …, letter => …, key => …)

C<($octets, $status, $old_digest, $new_digest)>, C<$status> one of
C<unchanged> (already in the v2.2 shape, digest unchanged), C<resealed>
(rewritten in v2.2 form: a plan record's C<masked> becomes C<start>/C<end> C<not
recorded>), or C<unverifiable> (it did not verify under v2.1: its body is
replaced so it grants nothing, its identity line and run key kept).

=cut

my $UNVERIFIABLE_LINE = 'this record could not be verified';

sub migrate_round_record {
    my ($octets, %a) = @_;
    check_named_args('migrate_round_record', \%a, [qw(family num letter key)], []);
    my ($old) = ($octets // '') =~ /^digest ([0-9a-f]{12})$/m;
    my ($rec) = _round_parse($octets // '', family => $a{family}, num => $a{num},
                             letter => $a{letter}, key => $a{key}, version => '2.1');
    unless ($rec) {
        my $id = record_identity($a{num}, $a{letter}) // 'task ? phase ?';
        return ("$id\nrun $a{key}\n$UNVERIFIABLE_LINE\n", 'unverifiable', $old, undef);
    }
    my %trees = $a{family} eq 'plan' ? (start => $NOT_RECORDED, end => $NOT_RECORDED)
                                     : (start => $rec->{start}, end => $rec->{end});
    my ($new, $why) = compose_round(family => $a{family}, task => $a{num}, letter => $a{letter},
        version => '2.2', %trees,
        # The per-lens detail (count, security list, body bound) comes over from
        # the verified v2.1 record; recomputing it from disk would approve an edit.
        lenses  => [map { [$_, $rec->{lenses}{$_}, $rec->{lens_detail}{$_}] } @{ $rec->{lens_order} }],
        skipped => [map { [$_, $rec->{skipped}{$_}] } sort keys %{ $rec->{skipped} }]);
    die "migrate_round_record: cannot compose a verified record ($why)\n" unless defined $new;
    my ($digest) = $new =~ /^digest ([0-9a-f]{12})$/m;
    return ($new, $new eq $octets ? 'unchanged' : 'resealed', $old, $digest);
}

=head2 migrate_owner_record(\@lines, $file_path)

The wf file's owner record in v2.2 form: C<(\@lines, $status, $old, $new)>,
C<$status> C<none> (no record), C<resealed> (it verified: its heading becomes
C<## Review: Owner Choice (E<lt>KindE<gt>)> and it is re-sealed), or
C<unverifiable> (it did not: the heading changes, a line saying so is added,
and the old digest no longer verifies, so it grants nothing; kind, round and
phase are kept). C<$file_path> gives the identity, as for every writer.

=cut

sub migrate_owner_record {
    my ($lines, $file_path) = @_;
    my @l = @$lines;
    my ($start, $end, $kind, $why, $fence, $unclosed) = _disposition_locate(\@l, $file_path, 1);
    die "migrate_owner_record: $file_path: $why\n" if $why;
    return (\@l, 'none') unless defined $start;
    my $block = _disposition_block(\@l, $start, $end, $fence, $unclosed);
    my $fail  = _disposition_fail(\@l, $start, $block, _disposition_identity($file_path));
    my ($old) = defined $block->{digest} ? _line_text($l[ $block->{digest} ]) =~ $DIGEST_LINE_RE : ();
    $l[$start] = '## Review: Owner Choice (' . ucfirst($kind) . ")\n";
    if (defined $fail) {
        splice @l, $start + 1, 0, "\n", "$UNVERIFIABLE_LINE\n";
        return (\@l, 'unverifiable', $old, undef);
    }
    _disposition_seal(\@l, $file_path);
    my (undef, undef, undef, undef, $f2, $u2) = _disposition_locate(\@l, $file_path, 1);
    my ($s2, $e2) = CWF::MarkdownParser::section_bounds(\@l, $DISPOSITION_HEAD_RE, $f2);
    my $b2 = _disposition_block(\@l, $s2, $e2, $f2, $u2);
    my ($new) = _line_text($l[ $b2->{digest} ]) =~ $DIGEST_LINE_RE;
    return (\@l, 'resealed', $old, $new);
}

=head2 migrate_review_blocks(\@lines, $letter)

The wf file's review record in the v2.2 block form (D3a): C<(\@lines, undef)>,
or C<(undef, $why)> for text the converter cannot classify. A plan file's last
C<## Plan Review — E<lt>typeE<gt>> block becomes C<## Review: E<lt>typeE<gt>>
(its revision line dropped); an exec file's top-level lens sections and its
C<Run key:> line become C<## Review: E<lt>phaseE<gt>>, lens headings at level 3.
Earlier plan blocks move, in order, under C<## Earlier reviews (migrated from
v2.1)>, which no v2.2 reader takes for a review. Every state, summary and report
pointer is kept; the result is checked to read the same lens states under v2.2
as the input does under v2.1.

=cut

my $EARLIER_HEADING = "## Earlier reviews (migrated from v2.1)\n";

sub migrate_review_blocks {
    my ($lines, $letter) = @_;
    my @l = @$lines;
    my $family = letter_family($letter);
    return (\@l, undef) unless defined $family;
    my $phase = round_phase($family, $letter);
    my $fence = scalar fence_map(\@l);
    my $list  = headings(\@l, $fence);
    my (undef, $before) = _collect_review_states(\@l, '2.1');
    my $out;

    if ($family eq 'plan') {
        my @spans = _plan_review_spans(\@l, $list, '2.1');
        return (\@l, undef) unless @spans;
        return (undef, 'a review block is cut short by a heading') if grep { $_->[2] } @spans;
        my $convert = sub {
            my ($span, $title, $depth) = @_;
            my @b;
            for my $i ($span->[0] .. $span->[1]) {
                my $t = $l[$i];
                if ($i == $span->[0]) { push @b, "$title\n"; next }
                next if !$fence->[$i] && _line_text($t) =~ $PLAN_REVISION_LOOSE_RE;
                $t =~ s/^### (.+? Review\s*)$/#### $1/ if $depth && !$fence->[$i];
                push @b, $t;
            }
            return @b;
        };
        my @earlier = map { $convert->($spans[$_], "### Earlier review: $phase", 1) } 0 .. $#spans - 1;
        my @last = $convert->($spans[-1], "## Review: $phase", 0);
        my @new = @l;
        splice @new, $_->[0], $_->[1] - $_->[0] + 1 for reverse @spans;
        my $at = $spans[0][0];
        splice @new, $at, 0, (@earlier ? ($EARLIER_HEADING, "\n", @earlier) : ()), @last;
        $out = \@new;
    }
    else {
        my @sections;
        for my $n (0 .. $#$list) {
            my $h = $list->[$n];
            next unless $h->{level} == 2 && $h->{title} =~ /\A(.+?) Review\s*\z/a
                     && defined $lens_of{ lc $1 };
            push @sections, [$h->{idx}, heading_extent($list, $n, $#l)];
        }
        my (undef, $key, $key_at) = _exec_run_key(\@l, $fence, []);
        return (\@l, undef) unless @sections || defined $key_at;
        return (undef, 'lens sections under a heading the converter does not know')
            if !@sections && grep { $_->{level} == 3 && $_->{title} =~ / Review\s*\z/ } @$list;
        my @block = ("## Review: $phase\n", "\n", (defined $key_at ? ($l[$key_at], "\n") : ()));
        for my $s (@sections) {
            for my $i ($s->[0] .. $s->[1]) {
                my $t = $l[$i];
                $t = "#$t" if $i == $s->[0];
                push @block, $t;
            }
        }
        my %drop = map { my $s = $_; map { $_ => 1 } $s->[0] .. $s->[1] } @sections;
        $drop{$key_at} = 1 if defined $key_at;
        my $at = @sections ? $sections[0][0] : $key_at;
        my @new;
        for my $i (0 .. $#l) {
            push @new, @block if $i == $at;
            push @new, $l[$i] unless $drop{$i};
        }
        $out = \@new;
    }

    my (undef, $after) = _collect_review_states($out, '2.2');
    my $same = join('|', map { "$_=" . ($before->{$_}{state} // '') . '=' . ($before->{$_}{report} // '') }
                         sort keys %$before)
            eq join('|', map { "$_=" . ($after->{$_}{state} // '') . '=' . ($after->{$_}{report} // '') }
                         sort keys %$after);
    return (undef, 'the converted block does not read the same lens states') unless $same;
    return ($out, undef);
}

=head2 template_version_lines(\@lines, $version)

The lines with the Task Reference's C<Template Version> set to C<$version>,
replaced where it is and inserted where the section's keys end when absent.
Dies on a section a heading or fence cuts short.

=cut

sub template_version_lines {
    my ($lines, $version) = @_;
    my @l = @$lines;
    my $loc = task_reference_locate(\@l, qr/^- \*\*Template Version\*\*:/);
    die "template_version_lines: $loc->{cut}\n" if defined $loc->{cut};
    my $new = "- **Template Version**: $version\n";
    if (defined $loc->{in_idx}) { _replace_keeping_terminator(\@l, $loc->{in_idx}, $new) }
    elsif (defined $loc->{insert}) { splice @l, $loc->{insert}, 0, $new }
    else { die "template_version_lines: no ## Task Reference section\n" }
    return \@l;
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

# ($start, $end, $kind, $why, $fence, $unclosed, $head) for the file's one
# disposition section; $head is its heading family, 'changeset' or 'plan'. The fence map is returned so the block inside the section is found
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
        push @heads, [$i, lc $+{kind}, defined $+{changeset} ? 'changeset'
                                     : defined $+{owner}     ? 'owner' : 'plan']
            if $t =~ $DISPOSITION_HEAD_RE;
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
    return ($start, $end, $heads[0][1], undef, $fence, $unclosed, $heads[0][2]);
}

# A line's text without its terminator, CR included. The disposition digest, its
# field matches and the review-record mask go through this, so a file whose
# terminators were rewritten reads the same, and a closing fence that gained a
# terminator on an append hashes the same.
sub _line_text {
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
    my $abs = File::Spec->rel2abs($file_path);
    return record_identity(_task_num_of_path($abs), phase_letter_of(basename($abs)));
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

    my @digest = grep { _line_text($lines->[$_]) =~ $DIGEST_LINE_RE }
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
#
# The hash itself is CWF::ArtefactHelpers::record_digest (Task 302.2), shared
# with the round record; this sub owns only the record's slice.
sub _disposition_digest {
    my ($lines, %args) = @_;
    check_named_args('_disposition_digest', \%args,
                            [qw(start end skip identity)], []);
    return record_digest($args{identity},
                         [map  { _line_text($lines->[$_]) }
                          grep { $_ != $args{skip} } $args{start} .. $args{end}]);
}

# Croak on a missing required argument or on any argument not named.
sub check_named_args {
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
    # Undef when the version cannot be read: the heading check below then
    # cannot pass, so the record reads unverified rather than trusted.
    my $version = defined $file_path ? eval { CWF::TaskPath::detect_format($file_path) } : undef;
    if (defined $file_path && !defined $version) {
        my $e = $@;
        die $e unless CWF::TaskPath::is_format_version_refusal($e) || CWF::TaskPath::is_unreadable($e);
    }
    my ($start, $end, $kind, $why, $fence, $unclosed, $head) =
        _disposition_locate($lines, $file_path, 1);
    return {kind => undef, why => $why, verified => 0, window => undef,
            phase => $phase, superseded => []}
        if $why;
    return undef unless defined $kind;

    my $block = _disposition_block($lines, $start, $end, $fence, $unclosed);

    my ($window, $win_end, $end_kind, $end_reason, $round, $round_digest, @superseded);
    my ($path, $path_bad);
    for my $run (@{ $block->{runs} }) {
        for my $i ($run->[0] .. $run->[1]) {
            my $t = _line_text($lines->[$i]);
            # `end` and its kind come only from the waiver form; a pre-302.2
            # waiver reads with its window and no end.
            if (@{ $block->{runs} } == 1 && !defined $window && !defined $round) {
                if ($t =~ $WAIVER_WINDOW_RE) {
                    ($window, $win_end, $end_kind, $end_reason) = ($t, @+{qw(end kind reason)});
                }
                elsif ($t =~ $WINDOW_RE)     { $window = $t }
                elsif ($t =~ $ROUND_LINE_RE) { ($round, $round_digest) = @+{qw(key rd)} }
            }
            if ($t =~ /\Apath /) {
                my $p = defined $path ? undef : _parse_path_line($t);
                if ($p) { $path = $p } else { $path_bad = 1 }
                next;
            }
            next unless $t =~ $SUPERSEDED_LINE_RE;
            my ($was, $tagged, @ends) = ($+{kind}, defined $+{tag}, @+{qw(from end round rd)});
            # The untagged form names a ROUTE; a halt or a discharge superseded
            # while verified leaves no line, so an untagged one is not grammar.
            next unless $tagged || $was eq 'waived' || $was eq 'deferred' || $was eq 're-review';
            push @superseded, [$was, $tagged, @ends];
        }
    }

    my $fail = _disposition_fail($lines, $start, $block, _disposition_identity($file_path));
    # The owner-choice grammar (Task 302.4). A round line belongs only to a waiver
    # or a re-review, a re-review needs one and a round waiver its digest; the
    # plan heading carries only those, and only in `d-`; a superseded line's ends
    # only on an untagged waiver. The digest is unkeyed, so these are refused here
    # as well as by the writer.
    # Task 319: a malformed or repeated `path ` line, or one on a halt.
    $fail //= '<malformed>' if $path_bad || (defined $path && $kind eq 'halted');
    $fail //= '<malformed>'
        if (defined $round && $kind ne 'waived' && $kind ne 're-review')
        || ($kind eq 're-review' && !defined $round)
        || ($kind eq 'waived' && defined $round && !defined $round_digest)
        || (defined $head && $head eq 'plan'
            && (!defined $round || ($phase // '') ne 'd'))
        # The heading family is the file's format version's (Task 302.6, D3a):
        # `owner` in v2.2, the two v2.1 headings in v2.1.
        || (defined $head && defined $file_path
            && (!defined $version || (($head eq 'owner') xor _block_for_every_letter($version))))
        || (grep { defined $_->[2] || defined $_->[4] } grep { $_->[1] || $_->[0] ne 'waived' }
            @superseded);
    # Only a waiver records an end, as the writer enforces. The digest is unkeyed,
    # so a halt or deferral carrying one is refused here too, and never read as a
    # waiver of that end.
    if (defined $win_end && ($kind ne 'waived'
                             || (defined $end_reason && !is_decline_reason($end_reason)))) {
        $fail //= '<malformed>';
        ($win_end, $end_kind, $end_reason) = (undef, undef, undef);
    }
    my $verified = $fail ? 0 : 1;
    # A suffixless waiver is marked so no consumer can take its undef end as
    # accepting any end; it still verifies, as pre-302.2 waivers must.
    my $info = defined $round                         ? undef
             : !defined $window                       ? '<no window>'
             : $kind eq 'waived' && !defined $win_end ? '<no end>'
             :                                          undef;

    return {
        kind         => $kind,
        why          => $fail // $info,
        verified     => $verified,
        window       => $window,
        end          => $win_end,
        end_kind     => $end_kind,
        end_reason   => $end_reason,
        round        => $round,
        round_digest => $round_digest,
        phase        => $phase,
        path         => $path,
        # A superseded waiver's kept ends are reported only when they can be
        # trusted, and only those it has.
        superseded   => [map { _superseded_entry($_, $verified) } @superseded],
    };
}

# One parsed `superseded` line as the reader reports it: its kind, whether it
# verified, and — only when it did — whichever kept ends it carries.
sub _superseded_entry {
    my ($line, $record_verified) = @_;
    my ($kind, $tagged, @v) = @$line;
    my %e = (kind => $kind, verified => ($record_verified && !$tagged) ? 1 : 0);
    return \%e unless $e{verified};
    my %kept = (from => $v[0], end => $v[1], round => $v[2], round_digest => $v[3]);
    for my $k (grep { defined $kept{$_} } keys %kept) {
        $e{$k} = $kept{$k};
    }
    return \%e;
}

# Why the record whose section starts at $start and whose block is $block does
# not verify under $identity, or undef when it does.
sub _disposition_fail {
    my ($lines, $start, $block, $identity) = @_;
    return '<no identity>' unless defined $identity;
    return $block->{why} if $block->{why};
    my ($recorded) = _line_text($lines->[ $block->{digest} ]) =~ $DIGEST_LINE_RE;
    return undef if $recorded eq _disposition_digest($lines,
                                                     start    => $start,
                                                     end      => $block->{close},
                                                     skip     => $block->{digest},
                                                     identity => $identity);
    return '<digest mismatch>';
}

# The disposition record's digest scope — heading through its block's closing
# fence — when it verifies under $identity, else (). For review_record_masked,
# which may hide a record only where an edit to it would be caught.
sub _disposition_sealed_span {
    my ($lines, $identity) = @_;
    my ($start, $end, $kind, $why, $fence, $unclosed) = _disposition_locate($lines, undef, 1);
    return () if $why || !defined $kind;
    my $block = _disposition_block($lines, $start, $end, $fence, $unclosed);
    return () if defined _disposition_fail($lines, $start, $block, $identity);
    return ($start, $block->{close});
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
#
# A verified waiver keeps what made it a step-0 candidate (Task 302.4 Decision 4):
# an over-cap waiver its window's start commit and end, a round waiver its key
# and round digest. A verified re-review is an owner route, so it is kept too.
sub _disposition_carry {
    my ($state) = @_;
    my @out = map { "superseded $_->{kind}" . ($_->{verified} ? _superseded_ends($_) : ' unverified') }
              @{ $state->{superseded} };
    if (!$state->{verified}) {
        push @out, "superseded $state->{kind} unverified";
    }
    elsif ($state->{kind} eq 'waived') {
        my $from;
        $from = $+{window}
            if defined $state->{end} && $state->{window} =~ /\A$WINDOW_PREFIX_RE/;
        push @out, 'superseded waived'
                 . _superseded_ends({kind => 'waived', from => $from,
                                     end => $state->{end}, round => $state->{round},
                                     round_digest => $state->{round_digest}});
    }
    elsif ($state->{kind} eq 'deferred' || $state->{kind} eq 're-review') {
        push @out, "superseded $state->{kind}";
    }
    return @out;
}

# A superseded waiver's kept ends, as its line's suffix, or ''.
sub _superseded_ends {
    my ($e) = @_;
    return '' unless $e->{kind} eq 'waived';
    return " from $e->{from} end $e->{end}" if defined $e->{from} && defined $e->{end};
    return " round $e->{round} digest-of-round $e->{round_digest}"
        if defined $e->{round} && defined $e->{round_digest};
    return '';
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
    _refuse(usage => 'reason may not begin with `window `, `digest `, `path `, `round `'
                   . " or `superseded `, the record's field names")
        if $reason =~ /\A[ ]{0,3}(?:window|digest|path|round|superseded) /a;
    return 1;
}

# The section's lines, terminator-carrying, in the shape c-design-plan.md fixes.
# NAMED, CHECKED ARGUMENTS: `kind` and `digest` required; `window`, `reason` and
# `superseded` optional. No phase line: the phase is the path's, and a rendered
# copy would be a second source that could disagree with it.
my %DISPOSITION_HEADING = (
    changeset => '## Changeset Review — Code (',
    plan      => '## Plan Review — Owner Choice (',
    owner     => '## Review: Owner Choice (',
);

# The heading family a writer uses for $file_path: v2.2's one owner heading,
# else v2.1's plan heading for a d- round record, else the changeset one.
sub _disposition_head {
    my ($file_path, $plan_round) = @_;
    return 'owner' if _block_for_every_letter(CWF::TaskPath::detect_format($file_path));
    return $plan_round ? 'plan' : 'changeset';
}

sub _disposition_render {
    my (%args) = @_;
    check_named_args('_disposition_render', \%args,
                            [qw(kind digest head)], [qw(window reason superseded round path)]);
    my ($kind, $window, $reason) = @args{qw(kind window reason)};
    $window //= $args{round};

    my @out = ($DISPOSITION_HEADING{ $args{head} } . ucfirst($kind) . ")\n",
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
    push @out, "path $args{path}\n" if defined $args{path};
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

    # Not soft: a duplicated section refuses here, naming the file.
    my ($start) = _disposition_locate($lines, $file_path);
    die "_disposition_seal: no disposition record to seal in $file_path\n"
        unless defined $start;
    my $identity = _disposition_identity($file_path);
    die "_disposition_seal: no record identity for $file_path\n"
        unless defined $identity;
    # A writer's fresh record has no prior seal to check: the unchecked seal.
    my $why = _disposition_seal_lines($lines, $identity);
    die "_disposition_seal: the placed record is not sealable ($why)\n" if defined $why;
    return;
}

=head2 disposition_seal_verifies(\@lines, $identity) / disposition_reseal(\@new, \@old, $identity)

The disposition record's seal over lines a caller already holds, under an
identity it supplies (Task 317: a phase file read from a commit has no path to
take its identity from). C<_disposition_seal> and C<_disposition_state> use the
same locate, block and digest rules.

C<disposition_seal_verifies> checks B<the seal only>: that the digest matches the
record's lines and identity. It does not apply the owner-choice grammar that
C<_disposition_state> also applies before it calls a record verified (a round
line only on a waiver or re-review, and so on), so a sealed but malformed record
passes here and is still refused at closure. It returns C<undef> when the lines
hold no disposition section, else C<< { verified => 1 } >> or
C<< { verified => 0, why => $class } >> (a duplicated section is
C<< <duplicated> >>).

C<disposition_reseal> recomputes C<@new>'s digest line in place and returns
C<undef>, or why it could not: no section, a duplicated one, a block with no
single digest line, or no identity. B<It refuses (C<< <original-unverified> >>)
unless C<@old>, the lines before the change, carried a seal that verified under
C<$identity>>: a reseal carries a valid binding across a change, and must never
turn a hand-edited record into one that verifies. The one exception is
C<_disposition_reseal_acknowledged> (and its marker twin), for records the owner
names to C<cwf-history-scrub --reseal-broken>, its one sanctioned caller. The
leading underscore marks it as not for general use and makes a call from outside
this module read as a reach-in; it restricts no caller.

=cut

sub disposition_seal_verifies {
    my ($lines, $identity) = @_;
    my ($start, $end, $kind, $why, $fence, $unclosed) = _disposition_locate($lines, undef, 1);
    return { verified => 0, why => $why } if $why;
    return undef unless defined $kind;
    my $block = _disposition_block($lines, $start, $end, $fence, $unclosed);
    my $fail = _disposition_fail($lines, $start, $block, $identity);
    return defined $fail ? { verified => 0, why => $fail } : { verified => 1 };
}

sub disposition_reseal {
    my ($lines, $old, $identity) = @_;
    my $was = ref $old eq 'ARRAY' ? disposition_seal_verifies($old, $identity) : undef;
    return '<original-unverified>' unless $was && $was->{verified};
    return _disposition_seal_lines($lines, $identity);
}

# The owner-acknowledged reseal: seals a record whose old seal did NOT verify.
# Only the owner may decide that (cwf-history-scrub's --reseal-broken, which the
# owner runs and which names each file); every other caller uses the guarded
# disposition_reseal above. The underscore is a convention, not a guard.
sub _disposition_reseal_acknowledged {
    my ($lines, $identity, $note) = @_;
    my ($start, undef, $kind, $why) = _disposition_locate($lines, undef, 1);
    return $why if $why;
    return '<absent>' unless defined $kind;
    # The note sits under the heading, inside the span the new seal covers.
    splice @$lines, $start + 1, 0, "\n", "$note\n";
    return _disposition_seal_lines($lines, $identity);
}

# The seal itself, with no check of what it replaces: for a writer's fresh
# record (_disposition_seal), and for disposition_reseal once it has checked.
sub _disposition_seal_lines {
    my ($lines, $identity) = @_;
    my ($start, $end, $kind, $why, $fence, $unclosed) = _disposition_locate($lines, undef, 1);
    return $why if $why;
    return '<absent>' unless defined $kind;
    my $block = _disposition_block($lines, $start, $end, $fence, $unclosed);
    return $block->{why} if $block->{why};
    return '<no identity>' unless defined $identity;
    # The digest line is never the last of the section (the closing fence is),
    # so its terminator is not the one an end-of-file append may have moved.
    $lines->[ $block->{digest} ] = 'digest '
        . _disposition_digest($lines, start => $start, end => $block->{close},
                              skip => $block->{digest}, identity => $identity)
        . "\n";
    return undef;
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

# A workflow file's lines for a READ-ONLY caller, or () on any failure. Every
# caller already treats an empty list as "nothing to read / unreadable", so a
# symlink, a non-regular file and invalid UTF-8 take that branch as an absent
# file does (Task 303.1, D6).
sub _lines_or_none {
    my ($file_path) = @_;
    my ($text) = read_text($file_path);
    return defined $text ? split(/^/, $text) : ();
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
    $buf = encode_text($buf, 'a marker') if utf8::is_utf8($buf);
    return substr(sha256_hex($buf), 0, 12);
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
#      write_bytes's `mode => 'preserve'` is the one home for the rule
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

    # read_text: bytes, then one strict decode, whatever the process's layers.
    # Strict, not substituting: this is a write path, and turning a malformed
    # byte into U+FFFD would rewrite the document with the damage baked in.
    my ($text, $why, undef, $detail) = read_text($file_path);
    croak "Cannot decode $file_path as UTF-8" if !defined $text && $why eq 'invalid-utf8';
    defined $text or croak "Cannot read $file_path: $detail";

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
# write_text writes through a same-directory temp file and renames, so a failure
# leaves the target byte-identical rather than truncated — which matters now
# that the write re-emits every line of the document instead of one line. The
# lines are characters (_read_normalised_for_write decodes), encoded once there.
sub _write_normalised {
    my ($file_path, $lines) = @_;
    # 'preserve' IS the rule this sub used to hand-roll: the target's own mode,
    # unchanged. It now lives in one place instead of two.
    write_text($file_path, join('', @$lines), mode => 'preserve');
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
    my ($lines, $fence, $version) = @_;
    my @spans = _plan_review_spans($lines, headings($lines, $fence), $version);
    return () unless @spans;
    my ($at, $to, $level1) = @{ $spans[-1] };
    return ($at + 1, $to, $level1);
}

# The review block's heading by format version (Task 302.6, D3a): v2.1's plan
# block `## Plan Review — <type>`, v2.2's `## Review: <round phase>` for every
# round-keeping letter. The owner-choice record shares each prefix but is no
# review block, and a heading the migration keeps earlier blocks under (`##
# Earlier reviews …`) matches neither.
my %BLOCK_TITLE_RE = (
    '2.1' => qr/\APlan Review\b/,
    '2.2' => qr/\AReview: /,
);

sub _block_title_re { return $BLOCK_TITLE_RE{ $_[0] // '2.1' } // $BLOCK_TITLE_RE{'2.1'} }

# A version that has the v2.2 block shape for every letter.
sub _block_for_every_letter { return shared_rounds($_[0]) }

# Every review block, in order, as [heading index, last index, level1]: level1
# is the 1-based line of a `# x` that ended the block early, else 0. The one
# locator for every reader that bounds a block (Task 302.2), so none of them
# disagrees with the others about where a block ends or whether it was cut
# short. $version selects the heading (default 2.1).
sub _plan_review_spans {
    my ($lines, $list, $version) = @_;
    my $title_re = _block_title_re($version);
    my @spans;
    for my $n (grep { $list->[$_]{level} == 2 && $list->[$_]{title} =~ $title_re
                      && $list->[$_]{title} !~ $OWNER_CHOICE_TITLE_RE }
               0 .. $#$list) {
        my $level1 = 0;
        for my $j ($n + 1 .. $#$list) {
            last if $list->[$j]{level} == 2;
            if ($list->[$j]{level} == 1) { $level1 = $list->[$j]{idx} + 1; last }
        }
        push @spans, [$list->[$n]{idx}, heading_extent($list, $n, $#$lines), $level1];
    }
    return @spans;
}

# Returns ($shape, \%states, $undecidable) where $shape is 'plan', 'exec', or
# undef (no review record at all) and %states maps a canonical lens name to
# { state => $token, report => $repo_relative_path_or_undef, summary => $text_or_undef }.
# A fourth value carries run_key, the rejected State lines and the lens order. $undecidable is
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
#
# $version (default 2.1) selects the block (Task 302.6, D3a). In v2.2 every
# round-keeping phase records its round in one `## Review: <round phase>`
# block, lens level 3, and the shape is 'block', which corroborates as exec
# does: the same rules for every phase.
#
# review_states_of_lines is its public name, for a caller outside this module
# that has the lines and the version (the migration, which reads at HEAD).
sub review_states_of_lines { return _collect_review_states(@_) }

sub _collect_review_states {
    my ($lines, $version) = @_;
    my $every = _block_for_every_letter($version);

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
    if (my ($block_from, $block_to, $level1) = _last_plan_review_range($lines, $fence, $version)) {
        $shape = $every ? 'block' : 'plan';
        $from  = $block_from;
        $to    = $block_to;
        $undecidable = "level1-in-block at line $level1" if $level1;
    }
    elsif ($every) {
        return (undef, {}, undef);    # v2.2 records a round only in its block
    }
    else {
        $shape = 'exec';
        $from  = 0;
        $to    = $#$lines;
    }

    # Heading depth differs by shape: `### <Lens> Review` inside a block,
    # `## <Lens> Review` at top level for v2.1 exec.
    my ($head_re, $lens_level) = $shape ne 'exec' ? (qr/^### (.+?) Review\s*$/, 3)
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
    # @order: the lenses as their headings stand, for a caller that rewrites
    # the block (the refresh).
    my ($current, $strands, $seen_lens, $run_key, @rejected, @order);
    my %round_state = map { $_ => 1 } @CWF::Common::ROUND_LENS_STATES;
    for my $i ($from .. $to) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);

        # The record's own round (Task 318, FR7): the first `Run key:` line.
        if (!defined $run_key && $t =~ /\ARun key: `($CWF::Common::RUN_KEY_ATOM)`\s*\z/) {
            $run_key = $1;
            next;
        }

        if ($t =~ $head_re) {
            my $name = $lens_of{ lc $1 };
            $current = $name;                       # undef for an unknown lens
            if (defined $name) {
                push @order, $name unless $states{$name};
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

        if ($t =~ $STATE_LINE_RE) {
            # FR11 (Task 318): a token outside the round's vocabulary is not read
            # as a state the gate can credit; it is reported, by line, from this
            # same pass, so the report and the gate cannot disagree.
            my $tok = lc $1;
            unless ($round_state{$tok} || $REVIEW_TERMINAL{$tok}) {
                push @rejected, [$i + 1, 'unknown-token'];
            }
            $states{$current}{state} //= $tok;
        }
        elsif ($t =~ /\A\*\*state\*\*/i) {
            push @rejected, [$i + 1, 'malformed'];
        }
        elsif ($t =~ $REPORT_LINE_RE) {
            $states{$current}{report} //= $1;
        }
        elsif ($t =~ $CWF::Common::SUMMARY_LINE_RE) {
            $states{$current}{summary} //= $1;
        }
    }

    $_->{round_key} = $run_key for values %states;
    my %about = (run_key => $run_key, rejected => \@rejected, order => \@order);
    return (undef, {}, $undecidable, \%about) unless %states;
    return ($shape, \%states, $undecidable, \%about);
}

# The status map: the config's, or the default.
sub _status_map {
    my $config = load_config();
    return ($config && $config->{workflow} && $config->{workflow}{'status-values'}) || \%DEFAULT_STATUS_MAP;
}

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
