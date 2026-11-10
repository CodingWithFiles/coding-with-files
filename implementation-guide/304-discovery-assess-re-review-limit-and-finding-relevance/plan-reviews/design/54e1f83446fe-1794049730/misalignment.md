<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 304
     Window start: 54e1f83446fe847719ee2822a1827681c76b1114   Run key: 54e1f83446fe-1794049730
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: 1 new-code (round-3 fix named the wrong field); 2 new-code (round-3 era-limit table); 3 old-code.

- misalignment-1: applied — D7 takes the start commit from `$WINDOW_PREFIX_RE`'s `window` capture on the current record, `from` on superseded entries.
- misalignment-2: applied — each waiver's recorded `cap` cross-checks D5's era table; disagreements counted.
- misalignment-3: applied — D2 names `run_key_epoch` and `$RUN_KEY_RE`; D7 and D12 use them.

**Misalignment review: Task 304 design plan**

What I checked:
- The plan file and the alignment set (18 entries, 0 dropped, 1 defect). The defect is a truncated `applies-when` on `.cwf/docs/abstractions/central-template-pool.md`, and that entry does not bear on this plan.
- The alignment entries that apply: `docs/conventions/perl.md` (only in spirit, because the scripts are task-local and not under `.cwf/`), `docs/conventions/git-path-output.md` (D12 already uses `-z`), `.cwf/docs/conventions/tmp-paths.md` (D12 uses `scratch_dir`) and `.cwf/docs/conventions/standing-requirements.md`.
- `.cwf/docs/dead-code-audit.md` § Plan-time heuristics.
- Whether every library sub named in D2 exists. All of them do, in TaskState, SecurityReview, ReportPreserve, Common, MarkdownParser, Backlog, ActiveHours and IO.

Predecessors:
- The requirements-phase predecessor raised AC3, a `b-` matter, and it was applied. It does not bear on this file.
- The last design round's misalignment finding is addressed in D7. That finding was that over-cap waivers with no run key had no pairing rule. D7 now gives them a commit-window rule and a `no-round-key` tag.
- `prior_round_lens_review` was not supplied, so I did not read that report itself.

The plan is broadly aligned: it reuses the existing readers rather than parsing records again. Three gaps remain, all in the same direction.

**Findings**

1. **D7 names the wrong field for the waiver window, and leaves its parsing to a raw match.** D7 says an older over-cap waiver has "a `window` commit". In `code_review_disposition_get`'s return (`.cwf/lib/CWF/TaskState.pm:4439-4450`, `_disposition_carry` at 5127-5142), the two cases differ:
   - **Current record:** `window` is the whole window-record line, not a commit.
   - **`superseded` entries:** the start commit is carried as `from`, not `window`. `from` is kept only when the waiver has an `end`.

   As written, the extractor would look for `window` in superseded entries, find nothing, and mis-tag those waivers `no-round-key`. Extracting the commit from the current record's line is also not in D2's list of allowed raw matches.
   *Fix:* in D7, name `from` for superseded entries. For the current record, take the commit from the `window` line with `CWF::Common`'s exported `$WINDOW_PREFIX_RE` (named capture `window`). Add that regex to D2's reader list.

2. **D5 ignores a recorded source for the round limit.** `$WINDOW_PREFIX_RE` (`.cwf/lib/CWF/Common.pm:1234`) also captures `cap`, the round cap in force when an over-cap waiver was written. D5 builds the era × phase limit only from code history and skill docs.
   *Fix:* in D5, use each window record's `cap` to cross-check the era table, and count disagreements in `inventory.md`. It is first-hand evidence of the limit the subsystem actually applied.

3. **Run-key handling could rebuild existing primitives (Parallel implementation heuristic).** D7 needs "that run key's epoch", and D12 validates run keys against "its pattern". `CWF::Common` already exports `run_key_epoch`, `$RUN_KEY_RE` and `run_key`.
   *Fix:* in D2's reader list, name `run_key_epoch` for D7 windowing and `$RUN_KEY_RE` for D12's run-key validation, so neither is re-derived by hand.

```cwf-review
state: findings
summary: owner-waiver matching reads the waiver window from a field superseded entries do not carry and leaves its commit to a hand-written match, though an exported window-record pattern parses it and also records the historical round cap the era table ignores; run-key epoch and validation helpers already exist
```