# review capture survives slow and lost rounds - Requirements
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
A real reviewer's verdict is neither lost nor credited to the wrong round, however long
the reviewer runs.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
**Correct over Simple, by a wide margin.** Every requirement here closes a way a real
verdict is lost or credited to the wrong round. A rule that tells a live round from a dead
one by something other than age is more to understand than a fixed lifetime, and that
cost is accepted. **Useful over Efficient**: the owner asked for breadth (eleven entries),
so the task pays more review-round cost than a single fix would. No task-specific
weighting factors.

## Functional Requirements
Terms (glossary entries in `.cwf/docs/glossary.md`: run marker, run key, launch ledger,
capture record, round record):
- a **round** is one launch of a phase's reviewers under one run marker; each round is of
  one review **family** (plan or changeset);
- a round is **open** from its marker being written until a later round of the **same
  family** opens (any phase), or its record is taken; then it has **ended**;
- a reviewer **joins** the open round of its own family at launch, and only within the
  **join limit**, an age bound that always exists (design sets its value; today's 2-hour
  lifetime is the default). A round past its join limit stays open for the reviewers that
  already joined it;
- a reviewer that joined a round **belongs** to it. Age never decides whether a reviewer
  that belongs to a round is captured into it;
- a **late report** is a report from a reviewer whose round ended before it arrived.

### Rounds keep their verdicts
- **FR1**: A reviewer that belongs to a round has its report captured and attributed to
  that round however long it runs, including past the lifetime.
  *AC*: a reviewer launched in round R whose report arrives 3 hours after R opened is
  captured, preserved under R's run key, and recorded with its own verdict.
- **FR2**: A late report is held for its own round: never attributed to a later round,
  never over a later round's capture of that lens. While held it is outside the committed
  review directory, changes no record or recorded state, and counts for nothing at the
  closure gate, the review anchor or a later round's prior-report input. It, and the
  evidence FR3 checks, survive later run boundaries of either family; they go only when
  FR3 takes them in or when they are discarded with a logged reason.
  *AC*: round R's slow reviewer hands back (a) after R+1 of the same phase opened, and
  (b) after a round of a later phase in the same family opened: the later round's record
  and capture for that lens are untouched. (c) After R's record was taken: R's record, the
  gate result and the anchor are unchanged. (d) A late report, then two more run
  boundaries: FR3 still admits it.
- **FR3**: A refresh of a round's record takes in its held late reports. It admits a held
  report only when its bytes match the capture record entry written when it was held
  (missing or unreadable provenance: refused and logged); it fills only a lens the round
  recorded as not captured, never one with a verdict; and it reads the held store with the
  marker's protections. It acts only on the latest round of its phase while that phase is
  not Finished; for a superseded round or a Finished phase it refuses, leaves the report
  held and reports it. Its output and the rewritten round record show which lenses it took
  in.
  *AC*: after (c), a refresh puts the reviewer's own verdict in R's record. A planted held
  report, and a held report whose bytes were altered, are each refused. A refresh of a
  superseded round, and of a Finished phase, each refuse and leave the report held.
- **FR4**: The record step and the closure gate report every held late report for the
  phase, naming its round and the refresh that takes it in.
  *AC*: a held report is named at record time and at the closure gate.
- **FR5**: A run boundary in one review family loses no launch record of the other
  family's open round, including one launched while the boundary runs; if a loss cannot
  be prevented it is detected and logged, never silent.
  *AC*: a changeset boundary while a plan round is open, and the reverse, each with a
  launch in the other family concurrent with the boundary: every reviewer is attributed
  to its round, or the loss is logged.

### Rounds stay their own
- **FR6**: A lens with no captured report is recorded `capture-absent`, and its record
  carries no summary, verdict or report pointer from any other round.
  *AC*: round 2 with security `capture-absent`, after a round 1 in which security had a
  summary: round 2's security record shows no round-1 text.
- **FR7**: A report pointer counts as review of a round only when it names that round's
  report; a pointer to another round's report leaves the lens not corroborated.
- **FR8**: Each lens's summary reaches the next phase's reviewers, and only when it passes
  the free-text check it passes today; one that fails reaches them as a report path with
  no summary text.
  *AC*: end to end, an exec phase with findings, then the next phase's changeset context:
  a clean summary arrives; a summary failing the free-text check does not, and its path
  does.

### Records are complete or say they are not
- **FR9**: A round's record is not taken as complete while any launched reviewer's capture
  is still in progress. A lens not captured when the record is taken never counts as
  reviewed and never advances the review anchor; its report, if it comes, is a late
  report (FR2–FR4). Any wait is bounded.
  *AC*: a reviewer whose capture never completes: the record step returns within its bound
  and the lens reads unreviewed at the closure gate.
- **FR10**: `security-review-classify` output cut short (e.g. a short write) is
  distinguishable from complete output and from a usage error, and the shipped skills
  treat it as an error, not a verdict.
  *AC*: stdout to a full device: a distinct exit status, and the skill text names it.
- **FR11**: A `**State**:` line in a phase file that the gate's own parser rejects is
  reported to the author, naming file and line, no later than the phase's checkpoint;
  nothing rewrites it. "Rejects" means exactly what the gate's parser rejects, so the
  report and the gate cannot disagree.

### Documentation and backlog
- **FR12**: The tmp-paths convention lists the run marker, and any other scratch-parent
  artefact this task adds or relies on (launch ledger, held late reports), in its
  exception list with the forcing constraint.
- **FR13**: The shipped docs list every path that discards a real reviewer's report, with
  its reason, and no doc calls a path fail-open where it loses a verdict.
- **FR14**: Each item of "Changeset-review capture hardening" is settled: item 1 shown
  fixed, items 2–6 each fixed or carried to a new entry with its reason.
- **FR15**: Every entry listed in a-'s "Backlog entries folded in" is retired under Task
  318, its note naming the test or commit that closes it, or the earlier task that already
  had.

### User Stories
- **As the** maintainer **I want** a slow reviewer's verdict kept **so that** a suspended
  laptop or a long round does not cost a re-review.
- **As a** later phase's reviewer **I want** each prior lens's own summary **so that** I
  review against what was actually found, in the round it was found.

## Non-Functional Requirements
### Performance (NFR1)
- The cost of one capture or ledger hook invocation does not grow with the number of
  rounds run, given NFR5's size bounds.

### Usability (NFR2)
- Every new refusal or report names the file, the round and what to do next, in plain
  words (no internal token as the whole message).

### Maintainability (NFR3)
- For the same marker, ledger and clock, the capture hook, the ledger hook, classify,
  preserve and ledger compaction reach the same decision about which round a reviewer
  belongs to and whether that round is open.

### Security (NFR4)
- No change silences a refusal or tampering signal that is logged or reported today.
- The capture hook stays fail-open: no failure of its own blocks a reviewer's stop.
- Capture paths stay derived from the marker and hook payload only, never reviewer text.
- A future-dated or forged marker is refused as it is today. A reviewer launched past the
  join limit of every round of its family (Task 273's stale-marker case) is refused and
  logged.
- Whatever decides which round a reviewer belongs to has at least the marker's
  protections: size-bounded read, no symlink following, strict format check, future-dated
  entries refused. One planted line in it cannot get a report attributed that is refused
  today.

### Reliability (NFR5)
- The launch ledger, capture records and held late reports stay bounded in size whatever
  rounds run; something other than age removes old entries if age no longer does, and
  every removal of a held report is logged.
- Closure verdicts of already-committed phases do not change (any new refusal is
  vintage-scoped to Task 318 onward).

## Constraints
- Surface security signals, never smooth them; no `recompute-hashes`, no `validate --fix`.
- Hash-tracked files refresh their sha256 in the same commit.
- Perl core modules only; `use utf8;` in every Perl file.
- Closed tasks' phase files are not edited (Task 273's e-testing-plan claim and TC-34/35/36
  are settled by current tests and stated in the retirement note).
- Design extends these existing mechanisms rather than building parallel ones, or says why
  not: `RUN_MARKER_TTL`; `read_run_marker` and its `ttl => 'exempt'` mode (already used by
  `preserved_run_dir` for slow rounds); the launch ledger and its compaction
  (`_compact_ledger`); the per-family capture record and the capture path's provenance and
  monotonic rules (`CWF::ReviewCapture`); `review-report-preserve`'s same-marker re-run
  (missing lenses only, then the `round` record), for FR3's refresh; `$RUN_KEY_RE`;
  `@ROUND_LENS_STATES` (any new lens state joins it, never a parallel marker);
  `$STATE_LINE_RE`; the checked-stdout pattern of `cwf-markdown-reader` and
  `CWF::IO::print_bytes`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes (lifetime, attribution,
  record completeness).
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Same two signals as a-; the recommendation stands (one task) and is the owner's call at
plan review.

## Acceptance Criteria
- [ ] AC1: each behaviour change (FR1–FR7, FR9–FR11) has a test that fails on the baseline
  commit and passes after. FR8, and any folded entry found already fixed, has a test that
  pins the behaviour, and its retirement note names the earlier fix.
- [ ] AC2: NFR4: the forged-marker refusal tests still pass; a reviewer launched past the
  join limit of an abandoned round, with no later round, is refused and logged; a forged
  and a future-dated ledger entry each attribute nothing; the capture hook's write-failure
  branch (backlog TC-5) exits 0 with empty stdout, one diagnostic line and no report.
- [ ] AC3: NFR5: a ledger and held store seeded with many ended rounds stay under their
  size caps and capture still works; the closure verdicts of Tasks 310–317's committed
  phases are unchanged.
- [ ] AC4: NFR3 by a test driving every listed component with one marker, ledger and
  clock; NFR1 and NFR2 at review.
- [ ] AC5: FR12–FR13 by a doc check at review; FR14 per item; FR15: the eleven entries
  retired under 318, `backlog-manager validate --all` clean, `prove -rQ t/` passes.

## Review: requirements

Run key: `cd3e4b3ca03f-1796635650`

### Improvements Review

**State**: findings

Summary: FR2's new explicit refresh has no named home, though the record helper's existing same-run-key re-run is the natural place for it and would make "same checks" and "itself recorded" true without a second writer

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/requirements/cd3e4b3ca03f-1796635650/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new explicit refresh that takes a late report into its round already has a near-equivalent in the preserve helper's same-marker re-run, which writes only missing lenses and then the round record, but the plan does not name it among the mechanisms design must extend

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/requirements/cd3e4b3ca03f-1796635650/misalignment.md`

### Robustness Review

**State**: findings

Summary: a late report held for refresh has no guaranteed survival, size bound or notice to the author, so its verdict can still be lost; a refresh's effect on a superseded round, a finished phase or the review anchor is undefined; ledger compaction at one family's run boundary can lose a concurrent launch in the other

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/requirements/cd3e4b3ca03f-1796635650/robustness.md`

### Security Review

**State**: findings

Summary: the new refresh that takes a late held report into an already-recorded round is not required to keep capture provenance or the never-overwrite rule, so a planted or altered held file could enter the record as a verdict no hook wrote

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/requirements/cd3e4b3ca03f-1796635650/security.md`

### Privacy Review

**State**: no findings

Summary: the requirements plan and its changeset name no people, hosts, accounts, private services or internal URLs, and hold no output copied from a local tool

### Best-Practice Review

**State**: findings

Summary: the time limit on joining a round is left optional yet the tests require it; a late report held for a manual refresh is never shown to anyone, so its verdict can still be lost; the hook-cost requirement describes how many times the code reads files, not behaviour a test can observe

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/requirements/cd3e4b3ca03f-1796635650/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Requirements met; AC1, AC3 and AC5 measured in g-.

## Lessons Learned
None.
