# Exec size checked against stated trade-offs - Design
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 92062268101f351a9ded1f08748ca32386a8b3d2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Measure f-'s size with the review cap's own counting, compare it with d-'s
`**Expected size**`, and give j- a place for overrides, with the fewest new parts
(b- FR1–FR3).

## Key Decisions
### Existing code (from a-)
- `security-review-changeset`: changes — gains a read-only `--measure` mode (DD2).
  Spends some Simple in a large hash-recorded helper to buy Correct: one counting
  basis, no second counter to drift (b- NFR3).
- f- pool template: stays — the record moves to g- (DD1), so f- gains nothing.
- j- pool template: changes — `### Overrides` under `## Variance Analysis` (DD5).
- `implementation-execution.md`: stays — f- does nothing new (DD1).
- `retrospective.md`: changes — one `**Overrides**` paragraph (DD5).
- `cwf-implementation-exec` and `cwf-retrospective` skills: stay. The retrospective
  skill already reads `retrospective.md` at Step 5. Not named by a-, but in the same
  position: `cwf-testing-exec` stays too. It reads no phase doc, so for g- the
  template slot itself is the prompt (DD4). Not touching skills keeps the change out
  of the most-read files (Simple).
- d-'s `**Expected size**` slot: stays — read only, in the format
  `implementation-planning.md` defines.
- Found in c-, not named by a-: the g- pool template and `testing-execution.md`
  change (DD4); a new helper `cwf-exec-size` and its `script-hashes.json` entry
  (DD3).

### DD1 — The comparison is recorded in g-, over f-'s committed window
- **Decision**: the size block goes in g-'s `## Test Results`, written before g-'s
  review round. The window is f-'s recorded `**Review Anchor**` to the newest commit
  that touches f-'s wf file, which at g- time is f-'s closing checkpoint. Both ends are
  commits. g-'s own recorded anchor is not used: it is write-once and is carried
  forward when f- closes review-incomplete, so it can lag f-'s last checkpoint.
- **Rationale**: b- FR1 asks for the record "when f- closes". In f- itself it can only
  be written after f-'s last review round, and the closure gate refuses any wf-file
  content written after the round (`post-round-change`), so an f- record would block
  f- from closing. Measuring committed trees also removes b-'s end-tree, untracked-file,
  live-index and over-cap concerns at the source: nothing is staged, so nothing can
  reach the live index. g- is an exec phase, so a-'s "exec compares" holds, and the
  g- reviewers see the block.
- **Deviation from b-**: FR1's "its record" becomes g-'s record, and FR3's "f-'s
  `bought:` line" becomes g-'s. FR1's window and counting basis are unchanged: from
  f-'s anchor, every f- round included, to the commit that closes f-.
- **Trade-offs**: buys a lot of Correct and Simple (no post-round conflict, no
  working-tree measurement) for a little Useful: the number appears one phase later,
  still before g-'s review.

### DD2 — `security-review-changeset --measure`
- **Decision**: the helper's second read-only mode, after `--probe`, and modelled on
  it: the same `--task-num` guard, an early branch, one output line, nothing written,
  and a usage entry beside `--probe`'s. Invoked as `--measure --task-num=<n>`.
  - **Start**: the existing `resolve_anchor_recorded` on f-'s file, unchanged, with
    every one of its checks (format, ancestry, not too new, a checkpoint). Its
    cut-short Task Reference case keeps its exit 1, as in a normal run.
  - **End**: the newest commit that touches f-'s wf file, from the helper's own
    `capture_git` (with `@NO_HOOKS`) running `log -1 --format=%H HEAD --
    :(top,literal)<f- wf file>`. It must exist, and the start must be a strict
    ancestor of it, by the existing `merge-base --is-ancestor` call plus an inequality
    test. The strict-ancestor test alone rules out an empty or reversed window.
  - It then counts with the existing `count_production_lines` over the same cap specs a
    normal run builds, with no untracked files.
  - It prints exactly one line, already in the size record's wording, so the caller
    passes it through unchanged:
    - `measured <n> <start-sha> <end-sha>` (both 40 hex: the window counted);
    - `measurement failed: anchor missing` (no f- file, no recorded anchor, or no
      commit touching f-'s file);
    - `measurement failed: anchor rejected` (any other start check, or the ancestry
      check on the end, failed).
- **No side effects**: it stops before the scratch directory, the private index, the
  run boundary and the cap. It writes nothing, needs no index, and has no third-round
  stop.
- **Exit**: 0 for the lines above. As with `--probe`, a git failure, a cut-short Task
  Reference or a usage error exits 1, and the caller maps any non-zero exit to one
  token (DD3).
- **When to run it**: in g-, once f- is closed (DD3 checks this). A later run, after
  h- to j- have committed edits to f-'s file, would end the window later; the g-
  record is the one kept. Accepted residual: a g- commit that touches f-'s file moves
  the end past g-'s own commits, so they count as f-'s size. The printed end sha
  exposes it to the g- reviewers, and editing f- during g- is not the normal flow.
- **Departures from `--probe`**: the stem is fixed rather than passed, because the
  measure has one caller and one window; and its anchor failures are output lines,
  not `end-unusable`, because they are outcomes the record shows (b- FR2).
- **Rationale**: the exclusion rules (declared review and cap lists, derived stubs,
  upstream laydown) are assembled in the main flow. d- moves that assembly into one
  sub taking `(anchor, end, untracked)` that both paths call, so a change to what the
  cap counts changes the measure with no second edit (b- NFR3).
- **Trade-offs**: spends Simple, a refactor inside a 2700-line helper, to buy Correct,
  one basis. The alternative, a second counter in the new helper, costs less now and
  drifts later.

### DD3 — `cwf-exec-size`: compare and print
- **Decision**: a new helper, `.cwf/scripts/command-helpers/cwf-exec-size
  --task-num=<n>`, in core Perl, built from existing parts:
  - `--task-num` is checked with `CWF::TaskPath::validate` (a rejected value is not
    echoed), then resolved with `CWF::TaskPath::resolve_num`, before any file read or
    subprocess.
  - d- is read first. A d- failure is reported and the measure is not run, since its
    result could not be used.
  - f-'s status is then read with `CWF::TaskState::status_get`. If it is not
    `Finished`, the outcome is `no comparison: f- not closed` and the measure is not
    run, so an early run cannot measure to an intermediate f- commit.
  - d-'s `## Trade-offs` section is located with `CWF::MarkdownParser`
    (`fence_map`, `section_bounds`). A fence-skipping loop over it counts the
    `**Expected size**` lines, because the first-match field reader cannot see a
    duplicate. The value is parsed strictly: `\A(0|[1-9][0-9]*)\z` or `\Aunknown: `.
  - The measure is run as `"$FindBin::Bin/security-review-changeset"`, never through
    `$PATH`, with `CWF::IO::capture_cmd` (argument list, the shared env scrub), as
    `CWF::TaskState` runs `--probe`: the same call shape, with `chdir` and `unset =>
    \@CWF::Common::GIT_LOCATION_VARS`, the shared list, not a copy of it.
  - Only the three DD2 line forms are accepted, the two shas as 40 hex and shortened
    here for the block. A non-zero exit, any other stdout or extra lines give
    `measurement failed: helper error`, and the measure's stderr is discarded, never
    echoed; running the measure directly shows it. b- named this token `git error`;
    `helper error` is used because it also covers a cut-short Task Reference or a
    crash, which are not git failures.
  - It prints the block for the author to paste, and writes no file.
- **Outcome rule**: `within` if measured ≤ 1.5 × expected, tested in integers as
  `2 × measured ≤ 3 × expected`; `over` otherwise; else the `no comparison` token. The
  tokens are `d- unknown`, `d- missing`, `d- duplicate`, `d- not an integer`,
  `f- not closed`, or the measure's
  `measurement failed: <anchor missing | anchor rejected | helper error>`.
  The factor is one constant, whose comment cites `testing-execution.md`'s "Size
  against plan".
- **Exit**: 0 for every outcome; 1 for a usage error, or a task that does not resolve.
- **Rationale**: printing rather than writing removes the replace-on-re-run logic
  (b- FR1's re-run bullet). The g- template has one slot, and a re-run is a re-paste.
  Nothing from d- but the integer is printed (b- NFR4).
- **Trade-offs**: costs the author one paste (Simple to use, slightly down) to save
  the file-editing code and its tests (Efficient, Simple to understand).

### DD4 — g- template slot and `testing-execution.md`
- g- pool template: `### Size against plan` after `### Non-Functional Tests`, with a
  pointer comment, ``<!-- See `testing-execution.md`, "Size against plan". -->``, and
  the slot `<paste: cwf-exec-size --task-num=<num>>`. `cwf-testing-exec` reads no
  phase doc, so this slot is what makes the author run the helper. The skill's Step 7
  already says to finish the prose before Step 8, which covers the timing.
- `testing-execution.md` (hash-recorded) gains one `**Size against plan**` paragraph,
  the single home of two rules: the 1.5 factor (provisional), and that on `over` the
  reason slot is replaced with a `bought:` or `estimate:` line. It does not restate the
  timing.
- The printed block, at most four lines:
  ```
  - **Expected size**: <n> (d-)
  - **Measured size**: <n> production edit-lines (f-, <start7>..<end7>)
  - **Outcome**: within | over | no comparison: <token>
  - **Reason**: <bought: … | estimate: …>          (over only)
  ```
- **Trade-offs**: an unfilled slot is visible to the g- reviewers. That costs nothing
  new, whereas a skill edit to force the step would put text in the most-read files
  (Simple).

### DD5 — `### Overrides` in j-
- j- pool template: `### Overrides` as the last subsection of `## Variance Analysis`,
  with a pointer comment to `retrospective.md`, "Overrides", and the slot `<each
  override and its reason, or "none">`.
- `retrospective.md` (hash-recorded) gains one `**Overrides**` paragraph. It defines an
  override by linking [Applying the model](../../conventions/standing-requirements.md#applying-the-model)
  and leaves the judgement to the author. It names the two places to check: g-'s
  `bought:` line, where an `over` with its slot still unfilled is reported as such;
  and the waivers and declines Step 6a reports, cited by a link to
  `.cwf/docs/skills/retrospective-extras.md` and not restated.
- **Trade-offs**: one subsection and one paragraph (Simple, slightly down) buy a
  checked "none" (Useful).

## System Design
### Component Overview
- **`security-review-changeset --measure`**: f-'s production edit-lines, one line out.
- **`cwf-exec-size`**: d- parse, comparison, the printed block.
- **g- template + `testing-execution.md`**: where the block goes and how to fill it.
- **j- template + `retrospective.md`**: where overrides go and what to check.

### Data Flow
1. g- author runs `cwf-exec-size --task-num=<n>`.
2. It reads d-'s `**Expected size**`, then runs `security-review-changeset --measure`.
3. The measure resolves f-'s anchor and the newest commit touching f-'s file, and
   counts the window between them.
4. `cwf-exec-size` prints the block; the author pastes it into g- and, on `over`,
   writes the reason line; g-'s review round then sees it.
5. j- reads g-'s block and Step 6a's report for `### Overrides`.

## Interface Design
- `security-review-changeset --measure --task-num=<n>`: stdout one line as in DD2;
  exit 0, or 1 (usage, git failure, cut-short Task Reference).
- `cwf-exec-size --task-num=<n>`: stdout the DD4 block; exit 0 / 1 (usage, unknown
  task).

## Constraints
- Core Perl; hash entries refreshed in-diff for the edited helper, the new helper and
  the two phase docs (`hash-updates.md`).
- The cap, the review rounds and the normal run's output are unchanged (b-
  Constraints); the measure mode is additive.

## Decomposition Check
- [x] **Time**: >1 week? No.
- [x] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? No: measure, compare, two prose homes.
- [x] **Risk**: the refactor inside `security-review-changeset` is the one risk;
  existing tests cover the normal run, and d- runs them before and after.
- [x] **Independence**: separable, but small; no split.

## Validation
- [x] Each b- FR and AC maps to a decision: FR1 → DD1/DD2, FR2 → DD3/DD4, FR3 → DD5.

## Review: design

Run key: `a021d5390b8d-1795609222`

### Improvements Review

**State**: no findings

Summary: last round's overlapping end check was removed; the remaining end checks each catch a distinct empty or reversed window, and no smaller design than measure-mode plus print-only compare helper was found

### Misalignment Review

**State**: findings

Summary: the size helper would copy the shared git-location variable list instead of using the exported one; the measure's new end lookup is specified as a bare git log, not the changeset helper's own hook-free, literal-pathspec git calls

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.4-feature-exec-size-checked-against-stated-trade-offs/plan-reviews/design/a021d5390b8d-1795609222/misalignment.md`

### Robustness Review

**State**: findings

Summary: the measured window ends at whatever commit last touched f-'s file, with no check that f- is closed, so an early run under-counts and a g- edit to f-'s file over-counts; the outcome rule's expected-zero clause is already implied by the ratio test

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.4-feature-exec-size-checked-against-stated-trade-offs/plan-reviews/design/a021d5390b8d-1795609222/robustness.md`

### Security Review

**State**: no findings

Summary: last round's point applied: the printed window shas now come from the measure's own checked output; new end-of-window lookup, shared task-number validator and copied subprocess env scrub add no unaddressed attack surface

### Best-Practice Review

**State**: no findings

Summary: design follows the Perl sources: strict whole-string parses, shared task-number validator, the new mode mirrors the existing probe mode, and any failure of the measure subprocess maps to one fixed token

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
DD1–DD5 built as designed. d- made `match_end` measure-only, so the normal run is unchanged.

## Lessons Learned
Moving the record to g- avoided the post-round-change gate entirely.
