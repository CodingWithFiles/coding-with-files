package CWF::TaskState;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(carp croak);
use File::Basename;
use CWF::WorkflowFiles qw(load_config);
use CWF::TaskLayout ();
use CWF::MarkdownParser qw(find_field_line);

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
    review_complete
);

our $VERSION = '1.0.0';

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
Idempotent: returns 1 if changed, 0 if already at target value.
Dies on invalid status, missing file, or missing status field.

=cut

sub status_set {
    my ($file_path, $new_status) = @_;

    _ensure_status_map();
    unless (exists $_status_map_cache->{$new_status}) {
        my $list = join ', ', sort keys %$_status_map_cache;
        die "Invalid status \"$new_status\" — valid: $list\n";
    }

    my ($line_idx, $current, @lines) = _find_status_line($file_path);
    die "No **Status**: field found in $file_path\n" unless defined $line_idx;
    return 0 if $current eq $new_status;    # idempotent no-op

    $lines[$line_idx] = "**Status**: $new_status\n";

    open my $wfh, '>', $file_path or die "Cannot write $file_path: $!\n";
    print $wfh @lines;
    close $wfh;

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

    my @lines = _read_lines($file_path);
    return 0 unless @lines;

    # A deferred code review is decisive on its own: it says the code was not
    # reviewed. Checked first so no lens tally can outvote it.
    return 0 if _has_deferred_code_review(\@lines);

    my ($shape, $states) = _collect_review_states(\@lines);
    return 0 unless $shape;

    # `//`, not `||`: behaviourally identical today, but it is what makes a
    # future empty entry take the guard below instead of silently falling back
    # to the five-lens default.
    my $expected = $PHASE_LENS_OVERRIDE{$phase_letter} // \@REVIEW_LENSES;

    # The empty-set prohibition, enforced rather than commented. `[]` is truthy
    # in Perl, so without this a phase mapped to an empty list would iterate no
    # expected lenses, iterate no recorded ones, and return TRUE for a file with
    # no review record at all — the worst reachable value.
    return 0 unless @$expected;

    my ($recorded, $why) = reviewers_launched_get(\@lines);
    if ($why) {    # $why is a CLASS, never the offending text
        carp "review_complete: unusable **Reviewers launched** line in $file_path: $why";
        return 0;
    }

    # Judge the union of "what this phase must record", "what it recorded that it
    # launched" and "what it did record". A lens outside the phase's set is not
    # required, but a non-terminal one is evidence of an incomplete review
    # wherever it appears — and running the SAME body over all three keeps the
    # shape-specific `Report:` corroboration applied to it. A separate second
    # pass checking only the state token would drop that, and a dangling pointer
    # on an out-of-set lens would newly pass.
    my %want = map { $_ => 1 } (@$expected, @$recorded, keys %$states);
    for my $lens (sort keys %want) {
        my $rec = $states->{$lens};
        return 0 unless $rec && defined $rec->{state};
        return 0 unless $REVIEW_TERMINAL{ $rec->{state} };

        if ($shape eq 'plan') {
            next unless $rec->{state} eq 'findings';
            return 0 unless defined $repo_root && defined $rec->{report};
            return 0 unless -f "$repo_root/$rec->{report}";
            next;
        }

        # Exec shape: BEST-EFFORT corroboration. A recorded `Report:` pointer
        # that does not resolve makes the lens non-terminal.
        #
        # This is weaker than the plan shape's rule and deliberately so — exec
        # reports are swept scratch files, so REQUIRING one would make `f` and
        # `g` permanently incomplete. But the earlier "no corroboration at all"
        # rule left the only NARROWING path in the design: a `**State**: no
        # findings` line typed into an exec file with no review behind it
        # advances the anchor and drops that phase's content out of every later
        # window. Everything else here fails wide; this was the exception.
        #
        # Residual, stated rather than left to be found: a state recorded with
        # NO `Report:` line at all still counts as terminal, because that is the
        # legitimate shape for a phase whose scratch has been swept. What is
        # closed is the case where a pointer is recorded and does not resolve.
        next unless defined $rec->{report};
        my $path = $rec->{report} =~ m{\A/}
                 ? $rec->{report}
                 : (defined $repo_root ? "$repo_root/$rec->{report}" : $rec->{report});
        return 0 unless -e $path;
    }
    return 1;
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

    my ($line_idx, $current, @lines) =
        find_field_line($file_path, $REF_SECTION_RE, $strict_re);

    if (defined $line_idx) {
        return 0 if $current eq $value;             # idempotent no-op
        $lines[$line_idx] = $new;
    }
    else {
        @lines = _read_lines($file_path);
        # SECTION-SCOPED and fence-aware. An unscoped whole-file grep was the
        # defect: a wf file quoting this field in a fenced example had that
        # quoted line silently rewritten, `## Task Reference` got nothing, and
        # the reader then reported the phase incomplete forever with no way
        # back. A line outside the section is never touched — it is the
        # reader's job to call that invalid, not this writer's to relocate it.
        my ($loose) = _task_reference_key_scan(\@lines, $loose_re);
        if (defined $loose) {
            $lines[$loose] = $new;
        }
        else {
            my $insert = _task_reference_insert_point(\@lines);
            croak "No ## Task Reference section in $file_path" unless defined $insert;
            splice @lines, $insert, 0, $new;
        }
    }

    open my $wfh, '>', $file_path or croak "Cannot write $file_path: $!";
    # `open '>'` truncates immediately, so an unchecked write can leave a
    # truncated or empty wf file while this sub still returns success. It is
    # the one path in this mechanism where failure destroys the artefact
    # rather than widening the window; everything else here fails wide.
    print   $wfh @lines or croak "Cannot write $file_path: $!";
    close   $wfh        or croak "Cannot write $file_path: $!";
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
    my ($in_code, $in_section, $seen_section) = (0, 0, 0);

    for my $i (0 .. $#$lines) {
        chomp(my $t = $lines->[$i]);
        if ($t =~ /^```/) { $in_code = !$in_code; next }
        next if $in_code;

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
    my $in_code = 0;
    my $insert;
    for my $i (0 .. $#$lines) {
        my $line = $lines->[$i];
        chomp(my $t = $line);
        if ($t =~ /^```/) { $in_code = !$in_code; next }
        next if $in_code;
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
    my $in_code = 0;
    for my $line (@$lines) {
        chomp(my $t = $line);
        if ($t =~ /^```/) { $in_code = !$in_code; next }
        next if $in_code;
        return 1 if $t =~ /^## Changeset Review\b.*\bDeferred\b/i;
    }
    return 0;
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
    my $last_plan_block;
    my $in_code = 0;
    for my $i (0 .. $#$lines) {
        chomp(my $t = $lines->[$i]);
        if ($t =~ /^```/) { $in_code = !$in_code; next }
        next if $in_code;
        $last_plan_block = $i if $t =~ /^## Plan Review\b/;
    }

    my ($shape, $from, $to);
    if (defined $last_plan_block) {
        $shape = 'plan';
        $from  = $last_plan_block + 1;
        $to    = $#$lines;
        # Bound the block at the next top-level heading so a later `## Status`
        # section cannot contribute states.
        my $code = 0;
        for my $i ($from .. $#$lines) {
            chomp(my $t = $lines->[$i]);
            if ($t =~ /^```/) { $code = !$code; next }
            next if $code;
            if ($t =~ /^## /) { $to = $i - 1; last }
        }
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
    $in_code = 0;
    for my $i ($from .. $to) {
        chomp(my $t = $lines->[$i]);
        if ($t =~ /^```/) { $in_code = !$in_code; next }
        next if $in_code;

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
