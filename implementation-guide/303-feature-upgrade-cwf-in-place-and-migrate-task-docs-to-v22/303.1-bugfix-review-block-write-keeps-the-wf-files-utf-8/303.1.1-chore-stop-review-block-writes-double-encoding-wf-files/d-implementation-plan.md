# Stop review-block writes double-encoding wf files - Implementation Plan
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Template Version**: 2.2
- **Review Anchor**: 6cd165661eb7e7feb140aa013963c9c0ca62020f
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Carry out 303.1 d- Step 1: the review-block write reads and writes the phase file as
UTF-8 once, transcribes a decoded summary only when it holds no invisible, reordering or
unassigned character, refuses a phase file it cannot round-trip, and leaves 303's trees
with no multiply-encoded text (b- FR1–FR6).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm` — new `our $INVISIBLE_OR_UNASSIGNED =
  qr/[\p{Cf}\p{Default_Ignorable_Code_Point}\p{Co}\p{Cn}]/` beside `$LINE_BREAKING`
  (`:23`), exported the same way (FR4; the one definition, so 303.1.2's `scrub_summary`
  row reuses it).
- `.cwf/lib/CWF/TaskState.pm` — `review_block_set` (`:1892`): read with
  `_read_normalised_for_write` instead of `_read_lines` (`:1913`); keep the empty-file
  refusal; add `$INVISIBLE_OR_UNASSIGNED` to the summary gate (`:1907`); POD names the
  three refusals and that `summary` is decoded characters.
- `.cwf/scripts/command-helpers/review-report-preserve` — `:396`: decode each report's
  bytes with `decode('UTF-8', …, FB_CROAK | LEAVE_SRC)` before `verdict_summary`; a
  report that does not decode gets `undef` (FR3). POD `block-unwritable` (`:792-795`)
  names the three FR5 causes and their hand fixes (Step 2).

### Supporting Changes
- `t/v22-rounds.t` — the AC1–AC3 tests (Step 1).
- `.cwf/security/script-hashes.json` — refresh `Common.pm`, `TaskState.pm` and
  `review-report-preserve` (all three are registered: `:221`, `:293`, `:494`).
- `site-inventory.md` in 303.1's directory (`../site-inventory.md`) — the `review-report-preserve`
  `:396` row records the decode and the FR4 set; a new `security-review-changeset`
  `scrub_summary` row records that 303.1.2 applies `$LINE_BREAKING` plus
  `$INVISIBLE_OR_UNASSIGNED` there, to the line decoded first, and names it in the
  byte-layer table of `.cwf/docs/skills/cwf-agent-shared-rules.md` (b- Constraints).

## Implementation Steps
### Step 1: Failing tests first (AC1–AC3)
- [ ] `one_round` (`t/v22-rounds.t:311`) gains an optional `reports => {lens => bytes}`
      argument, defaulting to today's single security report: it writes one report and
      one capture-record line per lens (all lines in one write; today's write
      overwrites), passes the lens list to `reviewers_launched_set` (`:317`, today
      `['security']`) and `--expect` as the same joined list, so the helper's roster
      check (`review-report-preserve:432`) holds. A second optional argument,
      `before_preserve => sub`, runs after the roster write and the reports, just before
      `review-report-preserve`. Existing callers are unchanged; there is no second round
      driver. Reports are
      written with the imported `write_file` and files compared with
      `CWFTest::Fixtures::read_file`, both `:raw`, so a test sees exact bytes.
- [ ] **AC1**: the phase file holds `—`, `–`, `§` and `→` in its body; the security
      report's summary holds `—`. The baseline bytes are read in `before_preserve`, after
      the roster write. After the round, the file's bytes outside the block equal that
      baseline, and the block's `Summary:` line equals the summary's
      UTF-8 bytes. Run it against the unfixed code and record that it fails.
- [ ] **AC2**: one five-lens round through `review-report-preserve`: `\xFF` in security's
      report, U+202E, U+E0041 and U+FDD0 in three others' summaries, and a clean fifth.
      The four bad lenses keep `**State**` and `Report:` with no `Summary:`; the clean
      one's `Summary:` is present. Then a table over all eleven code points (U+202E,
      2066, 200E, 200B, FEFF, E0041, 3164, 034F, FE0F, E000, FDD0) as direct
      `review_block_set` calls on a temp phase file, each with a bad lens and a clean
      lens, with the same assertions. The path a code point takes through the helper
      does not vary by code point, and the five-lens round already covers it.
- [ ] **AC3**: `review_block_set` called directly on an empty file, a file holding
      `\xFF`, and a symlink to a valid phase file: each dies naming the path, and the
      target's bytes (the link's target for the symlink) are unchanged. Through
      `review-report-preserve`, a phase file that gets `\xFF` appended in
      `before_preserve` (after the roster write, which itself refuses non-UTF-8) gives
      `block: refused (block-unwritable)` and exit 3, with the file byte-identical. The
      helper stops a symlinked phase file earlier (`wf-unreadable`) and an empty one
      too (`roster-unreadable`), so those two are tested only directly.

### Step 2: The fix
- [ ] `Common.pm`: add and export `$INVISIBLE_OR_UNASSIGNED`. Its comment says it
      applies to decoded characters only (on raw UTF-8 bytes it misses every character
      it exists to refuse), and that `\p{Cn}` depends on the Unicode version and fails
      closed.
- [ ] `TaskState.pm` `review_block_set`: `my ($lines) = _read_normalised_for_write($file_path);`
      then `croak "review_block_set: $file_path is empty" unless @$lines;`, and splice
      into `@$lines`. The symlink and decode refusals are that reader's own croaks (they
      name the file). Summary gate gains `&& $summary !~ $CWF::Common::INVISIBLE_OR_UNASSIGNED`.
      POD: `summary` must be decoded characters.
- [ ] `review-report-preserve:396`: `my $text = defined $body ? eval { decode('UTF-8',
      $body, FB_CROAK | LEAVE_SRC) } : undef;` and `verdict_summary($text)` when `$text`
      is defined. `use Encode qw(decode FB_CROAK LEAVE_SRC);` added to the imports.
- [ ] POD `block-unwritable`: "(two blocks, a block a heading cuts short, a wf file that
      is not valid UTF-8, or the write failed). Re-save the file as UTF-8 or fix the
      block by hand, then re-run: the round is re-staged. A wf file that became empty
      or a symlink after the roster was read is refused here too: restore its content,
      or replace the link with the file it points to." `wf-unreadable` already names a
      symlink and `roster-unreadable` an absent roster; neither changes.
- [ ] AC1–AC3 pass; `prove -rQ t/` passes (AC5).
- [ ] Hashes refreshed per `hash-updates.md` (pre-refresh `git log` per file, then
      `sha256sum`, then validate).

### Step 3: Inventory rows
- [ ] Update `site-inventory.md` as listed under Supporting Changes.

### Step 4: Repair 303's trees (FR6, AC4)
- [ ] `LC_ALL=C grep -lP '\xC3[\x80-\xBF]\xC2[\x80-\xBF]'` over the phase files
      (`[a-j]-*.md`) of 303, 303.1 and 303.1.1 only, not the preserved reports. Today it
      lists none (each round was repaired by the scratch `fix-enc.pl`, which undoes one
      layer of encoding on each line that is wholly double-encoded and leaves other
      lines alone).
- [ ] Any listed file gets one `fix-enc.pl` pass. A file still listed after that pass,
      or a match on a line holding a digest, seal or recorded hash, stops for the owner;
      the repair never loops and never touches a bound line.
- [ ] `git diff` over the repair shows no changed bound line; `cwf-manage validate`
      passes.
- [ ] The scratch repair stops: f-'s own round is the first written by the fixed code,
      and its block is checked with the same grep.

## Code Changes
### Before (`TaskState.pm:1913`)
```perl
my @lines = _read_lines($file_path);
croak "review_block_set: cannot read $file_path" unless @lines;
```

### After
```perl
my ($lines) = _read_normalised_for_write($file_path);
croak "review_block_set: $file_path is empty" unless @$lines;
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
No signals: three files, about 2 h (303.1 d- estimate).

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `73aad29358f7-1792041135`

### Improvements Review

**State**: no findings

Summary: the round-3 edits make the existing one-lens test driver set the reviewer roster from its lens list and add one optional hook that both the baseline test and the bad-byte refusal test need; no smaller way to get the same coverage exists, so the plan remains the smallest option

### Misalignment Review

**State**: no findings

Summary: the fix gives the existing round driver a lens roster and a pre-run hook, both shaped like the preserve tests' existing roster and report helpers, and a v2.2 block test belongs in the rounds test file, so nothing is duplicated

### Robustness Review

**State**: no findings

Summary: the round-2 gaps are closed: the multi-lens test round now sets the reviewer roster to match the lens list, and a hook before the review-block write lets the invalid-UTF-8 phase-file case and the byte-equality baseline run at the correct point; the error handling and repair limits still hold

### Security Review

**State**: no findings

Summary: this round's edits are test-harness only (the roster is written per lens, and a hook injects a bad byte after the roster write); the strict reader's symlink and invalid-UTF-8 refusals and the fail-closed report decode are unchanged, so no new attack surface

### Best-Practice Review

**State**: no findings

Summary: round-3 test-helper changes follow Perl best practice: optional named arguments on the existing helper, byte-exact raw comparisons, and failing tests written first that now reach the invalid-UTF-8 refusal; Go, Postgres and Claude Code sources do not apply

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
