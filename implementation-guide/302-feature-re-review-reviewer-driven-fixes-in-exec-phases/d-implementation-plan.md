# Re-review reviewer-driven fixes in exec phases - Implementation Plan
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.1
- **Review Anchor**: b2e32b7fe53a4ef83b245cb4c71cd6fa69ccb4bc
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Re-review reviewer-driven fixes in exec phases following the approved design and requirements.

**Shape of this plan.** The parent is decomposed (owner decision, `a-`). This file plans the
**subtasks** — scope, files, order, the `b-` requirements each owns and its exit criteria —
and the parent's own `f-`/`g-` (integration). Each subtask writes its own `d-` at code level
from this file and the parent `c-`; it does not re-design. A subtask that finds the parent
`c-` wrong returns to the parent `c-`, it does not diverge locally.

**One home per artefact.** Requirements: the parent `b-`. Design: the parent `c-`. Test cases:
the parent `e-`, one section per subtask; the steps below point to it and each subtask's `e-`
references its section rather than copying it.

**Two reassignments from `c-`'s component table**, made here because they are sequencing, not
design: the exec skills' `Run key:` instruction moves from 302.4 to **302.2** (its reader lands
there, and 302.2/302.3's exits need it); the `j-` sweep covers the task's **subtasks' refs**
too (`refs/cwf/<n>/*` and `refs/cwf/<n>.*/*`), so 302.1–302.4's refs do not outlive the parent.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Subtasks

Created in order with `/cwf-new-subtask 302 302.<n> chore "<description>"`, each branching from
the previous subtask's tip (strict linear). Type `chore` (a, b, d, e, f, g, j): the design for
every subtask is the parent's `c-`. Each subtask marks its `b-` **`Skipped`** with a pointer to
its row below and to the parent `b-` (`.cwf/docs/workflow/workflow-steps.md`, "Requirements is
the exception": `R1`–`R4` stay spliced in; `Skipped` records no requirements of its own).

| # | Description (≤50 chars) | Owns (`b-`) | Depends on |
|---|---|---|---|
| 302.1 | Producer records the reviewed end tree | FR1–FR4, D-A, D-G | — |
| 302.2 | Round record and waiver end are recorded | FR6, FR7, FR7a, D-B, D-D | 302.1 |
| 302.3 | Review window starts at the last disposition | FR5, D-C, NFR5 tokens | 302.2 |
| 302.4 | Exec phases refuse closure over unreviewed fixes | FR8, FR9, FR14, FR15, D-E, D-F, D-I, D-J | 302.3 |
| 302.5 | Review coverage audit, terms and sweep | FR11–FR13, D-H | 302.4 |
| 302.6 | Shared review rounds for every reviewed phase | FR16, D-K; its own `b-` | 302.5 |

302.6 was added at 302.5's `d-` (owner decision 2026-10-12), from the evidence of that `d-`'s
21 rounds. It is created after 302.5 closes, from 302.5's tip.

*(Amended at 302.6's `c-`, owner decisions 2026-10-13.)* The chore 302.6 ("Plan fix rounds see
their previous round") was deleted and re-created from 302.5's tip as a **feature**, with its
own `b-` and `c-`: one round mechanism, closure rules and review-block format for every reviewed
phase in a new wf-file format v2.2, a configurable round limit, and the v2.1 → v2.2 migration
tool. Its plan is in its own `a-`–`d-`; the old chore's plan is kept at
`refs/archive/302.6-chore` until 302.6's `i-` deletes it. Any 302.6.X split must be created
before 302.6 switches the template pool to v2.2, because a v2.1 parent takes no subtasks after
that. The upgrade of this repo is task 303, after 302 closes.

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/security-review-changeset` — 302.1: end-tree build in the
  existing private index (excluded paths reset to start-tree entries), tree-to-tree diff,
  `--no-ext-diff --no-textconv` on every reviewer-facing diff, `# window-record` every run,
  `# breach` unchanged (owner decision, 302.1 `d-`), narrow clean-filter refusal before the first `git add`, keepalive
  `update-ref`, `# note keepalive-failed`. 302.3: step 0 via `latest_end`, `# credited`,
  decline reasons in `# anchor`. 302.4: `--probe --from-end` (worktree and index sides,
  record mask, `BACKLOG.md` entries named by the round's `backlog` flags masked); the `g-`
  third-round stop on review-opening runs only (`--probe` never stopped).
- `.cwf/lib/CWF/Common.pm` — 302.1: `run_marker_text` and `parse_run_marker` /
  `read_run_marker` gain `end`; 302.2: they gain `masked`. A ref-name builder `cwf_ref($task, $key)`
  — in `CWF::TaskPath` on `$TASK_NUM_RE`, not `Common.pm` (owner decision, 302.1 `d-`) — used by both
  the producer's `update-ref` (302.1) and the `j-` sweep (302.5).
- `.cwf/lib/CWF/ArtefactHelpers.pm` — 302.1: `begin_review_run` passes `end`. 302.2: the
  digest primitive moves here as `record_digest($identity, \@lines)` — both `CWF::TaskState`
  and `CWF::ReportPreserve` already import this module, so neither imports the other for it;
  `TaskState::_disposition_digest` becomes a thin wrapper (no behaviour change).
- `.cwf/lib/CWF/ReportPreserve.pm` — 302.2: write and stage the `round` file every round
  (beside `preserve_lens`, under `preserved_run_dir`), for the changeset family and for the
  plan family's `implementation` type (`masked` instead of `start`/`end`); the lens states are
  **passed in** by the caller, never classified here (`ReportPreserve` must not import
  `CWF::SecurityReview`, which already imports it); corroborate `end` against
  `# window-record`. Exports a `round_file_path` built on `preserved_run_dir`, the one
  derivation of that directory.
- `.cwf/scripts/command-helpers/review-report-preserve` — 302.2: pass its existing
  `classify_dir` result (`%state`, lines ~233–239) to the new round write — one classification
  per round, so preserved reports and `round` lens lines cannot disagree; print the `round`
  outcome.
- `.cwf/lib/CWF/TaskState.pm` — 302.2: `round` file reader (path via
  `CWF::Common::round_file_path`, beside `preserved_report_path` — moved from
  `ReportPreserve` at 302.2's `d-` review, so TaskState gains no edge to `ReportPreserve`)
  and consistency checks; exec `Run key:` accessor sharing
  `plan_review_header_get`'s line parse; waiver `window` grammar (`end`, `kind`; `reason`
  pending the owner's decision at 302.2's `d-`).
  302.2 also: `phase_round_records` (the one enumerator of a phase's round records, both
  families) and `review_record_masked` / `review_record_masked_hash` (deletion mask per the
  amended D-E: record lines, qualifier lines, the exec `Run key:` line, and the headings the
  round adds — a pure function, needed by 302.2's `masked=` producer). 302.3: `latest_end`
  (accept `mark` / `gate`). 302.4: `closure_refusal` clauses for D-E (`f`/`g`), D-I (`d`) and
  D-J (`d`/`g`), each also requiring that the wf file's run key names the latest round and
  that `round_record_of_wf` verifies it (amended D-E); refusal classes `POST_ROUND_CHANGE`, `ROUND_END_UNUSABLE`,
  `POST_ROUND_PROBE_FAILED`, `ROUND_NOT_TERMINAL`, `FINDING_UNRESOLVED`; `_disposition_locate`
  generalised to the plan owner-choice heading (and the mask extended to it); probe spawn (pattern of
  `CWF::SecurityReview::classify_message`, failing closed); POD revision of the "spawns no git"
  claim.
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition` — 302.2: `--waive`
  takes `end` from the `# window-record` line of the `--from-changeset` artefact (the over-cap
  route; `# breach` cross-check unchanged — owner decision, 302.1 `d-`); `--from-changeset`
  mandatory with `end`. 302.4: `--round=<run-key>` with `--waive` or the new
  `--re-review` (owner records, both phases; unseeded). **`--re-review` is a fifth member of
  the exactly-one route set** (`--halt`/`--waive`/`--defer`/`--clear`/`--re-review`), and
  `--round` is refused with `--halt`, so the seeded `--halt:*` grant can never carry an owner
  record. In-phase waivers go only through `--waive --round`.
- `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`
  — 302.2: `Run key:` recorded in Step 8b with the lens states. 302.4: finish wf prose before
  Step 8; fix-round instruction; a remedy for every refusal class (`post-round-change`,
  `round-end-unusable`, `post-round-probe-failed`, `round-not-terminal`,
  `finding-unresolved`, `third-round-needs-owner`). `cwf-testing-exec` only: record a flag per
  finding via `cwf-record-finding-resolution` and follow `control`'s line (as
  `cwf-implementation-plan` does for `d-`).
- `.cwf/scripts/command-helpers/plan-mechanical-check` — 302.2: `masked=` in the plan run
  marker for plan type `implementation`. 302.4: third-round stop (reads a `Re-review` owner
  record).
- `.cwf/scripts/command-helpers/plan-round-resolve` — 302.6: when HEAD's plan has no
  `## Plan Review` block, the previous round comes from the newest preserved run whose
  `round` record verifies; `plan_change_worktree` diffs from that round's stored blob;
  `none — first round` only with no preserved round (D-K). Its invariants stay in
  `t/plan-round-resolve.t`. 302.6 also has `plan-mechanical-check` write the reviewed blob.
  *(Amended at 302.6's `c-`: superseded; 302.6's own `d-` lists its files.)*
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` — **new**, 302.4: records a
  judgement as a digest-bound flag in the round's `resolutions` file. **Seeded by
  registration, not by hand**: its `script-hashes.json` entry is what makes
  `cwf-claude-settings-merge` generate `Bash(<path>:*)`; `.claude/settings.json` is
  regenerated by that merge, never hand-edited. `--re-review`/`--waive` stay unseeded through
  the existing `%ROUTE_SCOPED_GRANT` entry for `cwf-record-code-review-disposition`; a test
  asserts the generated grants contain no `--waive` or `--re-review` form.
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — 302.4: for `d`/`g`, call
  `closure_refusal` and map `finding-unresolved`, `round-not-terminal`,
  `third-round-needs-owner` to `ask-user` / `owner-choice: …`; any error → `ask-user`.
- `.claude/skills/cwf-implementation-plan/SKILL.md` — 302.4: after a review round, record a flag
  per finding via the helper; follow `control`'s line; owner answers only via the owner route.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — 302.5: `j-` deletes this task's and its
  subtasks' refs after its commit; a failure is a warning naming the refs left, never an exit.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — 302.5: per-phase round roll-up,
  `unverified`, `swept`; for `d-`/`g-`, every round's resolution flags and every owner record
  (`Waived`, `Re-review`) — the after-the-fact check for owner routes taken in a
  non-prompting permission mode.

### Supporting Changes
- `.cwf/docs/skills/security-review.md` — each subtask its own part: 302.1 record legend
  (`window-record`, `note`), 302.3 the anchor-ladder caveat (step 0 is narrower, retracting
  "each strictly wider") and `credited`, 302.4 the gate.
- `.cwf/docs/skills/plan-review.md` — 302.4: drop the "retain a superseded block as evidence"
  allowance and forbid round-history prose inside a block (amended D-E).
- `.cwf/docs/skills/retrospective-extras.md` — 302.5.
- `.cwf/docs/glossary.md` — 302.5: FR12 (present-tense terms, narrowed D8 deferral note,
  revised waiver-only sentences, inbound anchors repointed, `cwfref` + Index entry). The
  round-record and run-key terms state the NFR4 limit as the waiver and capture-record entries
  do: the digest is unkeyed — detection, not authentication; a verifying round is not evidence
  that the reviewers ran (owner, 2026-10-10, from 302.2 `f-`; `security-review.md` § "Preserving
  the reports" already says so).
- `BACKLOG.md` — 302.5: retire the three subsumed entries via `backlog-manager retire
  --task=302`, after restating the first entry's extra constraints (already in `b-` FR1/NFR4).
- `.cwf/security/script-hashes.json` — every subtask, same commit as the file it covers.
- Tests: `t/security-review-changeset.t` (302.1, 302.3, 302.4), `t/review-report-preserve.t`
  (302.2), `t/task-state.t` (302.2, 302.3), `t/closure-gate.t` (302.4),
  `t/cwf-record-code-review-disposition.t` (302.2, 302.4), `t/plan-mechanical-check.t` (302.2,
  302.4), `t/workflow-manager-control.t` (302.4), `t/cwf-record-finding-resolution.t` (new,
  302.4), `t/status-aggregator-walker.t` + golden (302.5), `t/checkpoint-commit-staging.t`
  (302.5).

No named symbol is deleted: Task 295 already removed what 276 D3 listed.

## Implementation Steps

**Applies to every step.** Skill edits and `.claude/settings.json` are session-cached: an exit
criterion that relies on new skill text or a new grant runs in a fresh session (after the
owner's settings merge, for a grant), or the author follows the new text by hand. Exit criteria
that need a terminal round re-run Step 8 until the round is terminal before judging. The gate
is tripped by **any** post-round edit; a reviewer finding is not required to exercise it.

### Step 1: 302.1 — Producer records the reviewed end tree
- [ ] Tests first: parent `e-` § 302.1.
- [ ] Implement; refresh hashes; doc legend.
- [ ] Exit: `prove -rQ t/` green; this subtask's own `f-` Step 8 emits `# window-record` and
      writes the ref.

### Step 2: 302.2 — Round record and waiver end
- [ ] Tests first: parent `e-` § 302.2.
- [ ] Implement (digest primitive move first, as its own green step); `Run key:` in both exec
      skills; refresh hashes.
- [ ] Exit: this subtask's own `f-` round leaves a verifying `round` file found through
      `Run key:`.

### Step 3: 302.3 — Window starts at the last disposition
- [ ] Tests first: parent `e-` § 302.3.
- [ ] Implement; ladder caveat in `security-review.md`; refresh hashes.
- [ ] A waiver or other disposition recorded after the phase's first checkpoint must narrow the
      next window: step 0 reads the latest end at review time, not the anchor written at that
      checkpoint. Retire or reword `cwf-record-code-review-disposition`'s `NON-NARROWING` exit-4
      message. A recorded disposition is a success: exit 0, on stdout, in plain words naming
      what the user will see (e.g. "g- will still review everything since <sha>"). It must not
      use internal terms like "narrowing" or "anchor". (302.2: the owner waived `f-` after its Pass 1 checkpoint
      and was told the window "will not narrow".)
- [ ] Task-record completeness, in code (owner decision, 2026-10-11). (302.2 closed with two
      split-review report dirs untracked, and its `f-`/`j-` said they were "not preserved".)
      - `checkpoints-branch-manager` refuses the squash, and `verify` fails, while
        `git ls-files --others --exclude-standard <task-dir>` is non-empty.
      - Every `changeset-reviews/<phase>/<run-key>/` dir on disk is named by its phase file
        (`Run key:` or a pointer line); an unnamed one is reported.
      - Exec and retrospective skills: a claim about what exists on disk or in git comes from a
        command run that turn, not from recollection.
- [ ] Exit: this subtask's own `g-` round is narrowed by its `f-` round, `# credited` shown.

### Step 4: 302.4 — Exec phases refuse closure over unreviewed fixes
- [ ] Tests first: parent `e-` § 302.4.
- [ ] Implement clause, probe, mask; update both exec skills; refresh hashes.
- [ ] A round is usable only if every `findings`/`error` lens passes `_lens_corroborated`
      (amended D-B; reason `reports-uncorroborated`). The records the helper supplies to
      `latest_end` carry that verdict, so `latest_end` stays pure. If 302.3 lands first, its
      `mark` set takes the same rule. Revise `security-review.md` § "What a refusal actually
      costs": in `f-`/`g-` an uncorroborated lens now refuses closure through D-E.
- [ ] Before the gate compares the masked hash: the masked free-text lines (`Summary:`, the
      `<state>: <reason>` qualifier, `**Status**:`) are not bound by it, so a post-round edit to
      one passes as unchanged (302.2 `f-` round 5, security 2). Give each a strict shape and
      length bound, or bind its content to the round record, or leave it unmasked when it fails
      the strict form.
- [ ] **Owner step**: after `cwf-record-finding-resolution`'s hash is registered, the owner
      runs `cwf-claude-settings-merge` (the sandbox denies the agent writes to
      `.claude/settings.json`), then starts a fresh session before 302.4's `g-`, so the
      seeded grant is live where FR15's no-question close is first exercised.
- [ ] Exit (AC3): in this subtask's own `f-`, an edit after the round → closure refused →
      fix round → closure succeeds. 302.4's own `d-` closes before this code exists, so FR14
      is first live in 302.5's `d-`. FR15's `g-` side is first live in **302.4's own `g-`**,
      which runs after its `f-` landed the clause — run that `g-` in a fresh session (new
      skill text), or follow the new text by hand.

### Step 5: 302.5 — Audit, terms and sweep
- [ ] Tests first: parent `e-` § 302.5.
- [ ] Glossary FR12 (round-record terms carry the NFR4 "nothing authenticates it" limit);
      retrospective-extras; backlog retirements; refresh hashes.
- [ ] Exit: `cwf-manage validate` clean; no broken glossary anchors; this subtask's own `d-`
      and `g-` close through FR14/FR15 (flags recorded, `control` followed); after the
      parent's `j-`, `git for-each-ref refs/cwf/302/ 'refs/cwf/302.*/*'` is empty (a `*` in a
      `for-each-ref` pattern does not cross `/`, so the trailing `/*` is required; the sweep
      enumerates with the same patterns).

### Step 6: Parent integration (parent `f-`/`g-`)
- [ ] Parent `f-`: record subtask outcomes; no new code unless integration reveals a gap.
      **Expected route**: the parent `f-` window starts at the parent `e-` checkpoint and so
      spans all five subtasks — over the cap, so it halts. `latest_end` walks only the parent's
      own wf files (subtask end adoption is 276 D5, deferred), so nothing narrows it. The
      owner takes a waiver with `end`, reason citing the five subtasks' own terminal rounds.
- [ ] Parent `g-`: full `prove -rQ t/`; AC3 end-to-end on the merged tree; trace every `b-`
      FR/NFR to its subtask's evidence.

## Test Coverage
**See e-testing-plan.md for complete test plan** (per-subtask sections are the only home of the
case lists).

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
Already decomposed into five subtasks (`a-`), each with its own exit criterion. 302.4 now
carries two related concerns (the exec gate and the `d-`/finding-resolution gate); splitting
it was weighed at review and rejected — it adds a subtask's overhead without reducing code.

## Plan Review — implementation

Plan revision reviewed: `a7c4be14827993975a23f2afc5365f89f23c829c`
Run key: `a7c4be148279-1791450298`

Round 4 — every lens `no findings`, so every finding of rounds 1–3 is fully resolved (fixed
and reviewed). Rounds 1 `aff70a76b4d0-1791446024`, 2 `4d27157fe3bf-1791448925` and 3
`7c5e56b21a0c-1791450014` are superseded; the owner chose re-review after rounds 2 and 3
(`b-` FR15, applied by hand before the mechanism exists). No edit to this file after round 4
other than this record.

### Improvements Review

**State**: no findings

Summary: implementation plan already reuses the existing classifier result, digest, run-directory, disposition routes and manifest-generated grants with one change per design component; last round's three simplifications are all applied and no smaller option remains

### Misalignment Review

**State**: no findings

Summary: implementation plan reuses the existing classifier result, digest, disposition locator, run-directory and settings-merge grant generation without duplicating them, and the module-import direction it claims holds; design-phase misalignment findings are all reflected

### Robustness Review

**State**: no findings

Summary: last round's two robustness fixes are in (a ref pattern that matches subtask keepalive refs, with a negative test, and an owner settings-merge step followed by a fresh session); lens states are now classified once and passed in, and the reader-to-preserve module dependency checks out as cycle-free

### Security Review

**State**: no findings

Summary: implementation plan stays sound for security: the round file reuses the preserve helper's single classification, owner-only re-review and waiver routes stay unseeded and cannot ride the scoped halt grant, the new helper's grant is generated from its hash registration with an owner merge step, and the ref sweep's patterns cannot match other tasks' refs

### Best-Practice Review

**State**: no findings

Summary: implementation plan stays test-first per subtask, removes a module import cycle by passing classified lens states in, generates allowlist grants from the hash manifest with owner routes unseeded and an owner merge plus fresh session before first use; consistent with the Perl and Claude Code best-practice sources

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–5 delivered as 302.1–302.5, Step 5a as re-scoped 302.6; Step 6 integration waived over cap as planned.

## Lessons Learned
None new; see j-.
