# Re-review reviewer-driven fixes in exec phases - Testing Plan
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.1
- **Review Anchor**: dd9709745370d561884413c4fa760d8b0b658015

## Goal
Define test strategy and validation approach for Re-review reviewer-driven fixes in exec phases.

**This file is the one home of the test cases** (`d-`). Each subtask's `e-` references its
section here and adds only cases its own `d-` uncovers; a case changed here is changed once.
Case IDs are `TC-<subtask>.<n>`; each names the `b-` requirement it discharges, so AC1's
"every FR's acceptance holds" is checkable by grep.

## Test Strategy
### Test Levels
- **Unit (pure functions, constructed inputs, no git)** — the three seams `b-` NFR3 requires:
  `latest_end` (window start / gate reference), the mark-advance predicate, the FR8 closure
  decision; plus record grammars and readers. Narrowing defects are silent, so these carry
  the weight.
- **Integration (throwaway git repo per test, `File::Temp`)** — the producer, `review-report-
  preserve`, the disposition helper, `closure_refusal` via both entry points, the `j-` sweep.
  Existing harness style in `t/security-review-changeset.t` and `t/closure-gate.t`.
- **System (live, this repo)** — each subtask's own exec phases exercise what it built (`d-`
  exit criteria); AC3 end-to-end in 302.4 and again in the parent `g-`.

### Test Coverage Targets
- **Every `b-` acceptance clause** maps to at least one case below (AC1).
- **Every token in `b-` NFR5's closed set** is driven and shown to widen or refuse (AC2).
- **Every narrowing path** has a positive case (it does narrow) and a negative case (it
  declines), so "always declines" cannot pass as correct.
- **Regression**: `prove -rQ t/` green at every subtask checkpoint.

## Test Cases

### 302.1 — Producer records the reviewed end tree
- **TC-1.1** (FR2) Given start tree S, a worktree changing tracked file A and excluded stub X;
  When the end tree E is built; Then E's blob for A is the worktree's, E's blob for X equals S's.
- **TC-1.2** (FR2) Re-entry of excluded content is TC-3.9: it only matters once narrowing lands.
- **TC-1.3** moved to § 302.3 as TC-3.12 (owner decision, 302.1 `d-`): shape 4 needs the start
  to be the last recorded end, which 302.3 introduces.
- **TC-1.4** (FR3) Deletion, rename (`--no-renames`: delete + add), mode change, untracked
  file, staged-only change: each appears.
- **TC-1.5** (FR4) Given a measurement; When SIGINT, then separately SIGTERM, is delivered
  mid-build; Then the real index and the worktree are byte-identical to before.
- **TC-1.6** (FR4) The private index lives under `scratch_dir(<n>)`; `GIT_INDEX_FILE` is unset
  in the caller after the helper exits.
- **TC-1.7** (security) Given `diff.external` and a `textconv` driver configured for a path;
  When the changeset is built; Then the patch text is the raw diff (drivers not applied).
- **TC-1.8** (D-G) Given a path whose `filter` attribute names a configured `clean` driver;
  Then exit 1 `clean-filter-configured`, naming path and driver, before any `git add`.
- **TC-1.9** (D-G) Given a global `filter.lfs.clean`/`.process` and **no** path using it; Then
  no refusal.
- **TC-1.10** (FR1) Given a round; When `git gc --prune=now`; Then the ref keeps E and its
  blobs readable (`git show E:<path>`).
- **TC-1.11** (D-A) Given `update-ref` fails (locked ref); Then exit 0 and
  `# note keepalive-failed` in the context block.
- **TC-1.12** (D-A) `# window-record` emitted on under-cap and breach runs; on a breach,
  `# breach` is unchanged (no `end`) and its window fields equal `# window-record`'s; marker
  `end=` equals `# window-record`'s `end`.
- **TC-1.13** (D-A) Ref names: task `302.1` and run key accepted; a run key outside
  `$RUN_KEY_ATOM` refused before any git call.

### 302.2 — Round record and waiver end
- **TC-2.1** (FR6/D-B) Given an all-`no findings` round; Then a `round` file is written and
  staged.
- **TC-2.2** (D-B) Lens lines equal the tokens `review-report-preserve` already classified for
  the launched roster (passed in; `ReportPreserve` does not call the classifier).
- **TC-2.3** (D-B) Given the marker `end` ≠ the artefact's `# window-record` end, or either
  absent; Then no `round` file, named cause, lens reports still preserved.
- **TC-2.4** (NFR4) The digest binds `task <n> phase <x>`: a `round` file copied to another
  phase's or task's run dir does not verify; an edited `end` does not verify.
- **TC-2.5** (D-B) Reader rejects as unusable: phase mismatch; lens lines ≠ wf states;
  `Report:` run-key segment ≠ `Run key:`; `Run key:` failing `$RUN_KEY_ATOM`; symlinked
  `round` file or run dir; path escaping the task tree.
- **TC-2.6** (D-B) `Run key:` accessor: backticked and bare forms; "no line" distinct from
  "unreadable key"; a `Run key:` inside a fence ignored.
- **TC-2.7** (FR6) Given a breached round with `$members == 0` and a verified waiver; Then
  its end is recorded with kind `waived`, never `reviewed`.
- **TC-2.8** (FR7a) No degraded-path case in this file or §302.1/§302.3 produces a waiver
  record (asserted by scanning each such fixture after the run).
- **TC-2.9** (D-D) `--waive` with `end` (over-cap route): accepted with `--from-changeset`
  against `# breach` (unchanged); `end` taken from `# window-record`; refused without
  `--from-changeset`, and when `# window-record` is absent or its window differs from
  `# breach`'s; `kind`/`reason` outside the closed set refused.
- **TC-2.10** (`b-` Constraints, forward-only) A pre-design `window` line (no `end`) still parses and contributes no
  end.
- **TC-2.11** (refactor) `_disposition_digest` output unchanged after the primitive moves to
  `CWF::ArtefactHelpers` (golden digests from existing fixtures).
- **TC-2.12** (FR14/D-I) `review_record_masked`: a first-round file (no record, no review
  headings) and the same file with its round recorded hash equal, for the `d-` plan block and
  for exec lens sections with their `Run key:` line; a re-run (old block replaced) hashes
  equal; a degraded lens (qualifier line) and a skipped Best-Practice section hash equal; a
  `**Status**:`-only change hashes equal. A re-run **keeping** a superseded block hashes
  **unequal** (amended D-E: superseded blocks are no longer kept).
- **TC-2.13** (FR14/security) Mask negatives: new prose or a new `###` under a lens or
  plan-review heading changes the hash; `**Next Action**:` change changes it; a duplicated
  lens heading, and a lens heading inside a fence with content beneath, are not masked.
- **TC-2.14** (FR14/D-I) `plan-mechanical-check` writes `masked=` for `implementation` only;
  `review-report-preserve --family=plan` writes a verifying plan `round` file every round
  (all-`no findings` included).
- **TC-2.15** (D-I/D-J) `phase_round_records`: epoch order; an unusable run directory (missing
  `round`, bad digest, phase mismatch, symlink) is returned with its reason, not dropped.

### 302.3 — Window starts at the last disposition
- **TC-3.1** (FR5) Given a terminal `f-` round with end E1; When `f-` is re-entered; Then the
  window is `[E1, now)` only (276 shape 1).
- **TC-3.2** (FR6) `accept => 'mark'`: four terminal lenses + one `error` ⇒ not a candidate;
  PARTIAL ⇒ not a candidate; `$members == 0` without waiver ⇒ not a candidate; a verified waiver
  reading `why => '<no end>'` (pre-design, or a current one hand-written without the suffix) ⇒
  not a candidate, and the window stays wide (D-C "a verified waiver with an `end`"; NFR5).
- **TC-3.3** (D-C) `accept => 'gate'`: PARTIAL with a usable `round` ⇒ candidate, current
  letter only.
- **TC-3.4** (D-C) Waiver end after a round end ⇒ the waiver is the tip.
- **TC-3.5** (D-C) Two candidates neither of which is the other's start ⇒ `end-ambiguous`,
  falls through to steps 1–3.
- **TC-3.6** (D-C) Phase bound: re-entering `f-` after `g-` recorded an end never takes `g-`'s.
- **TC-3.7** (NFR5/AC2) Each decline token (`record-absent`, `record-unreadable`,
  `record-field-invalid`, `digest-unverified`, `end-uncorroborated`, `end-malformed`,
  `end-not-a-tree`, `tree-absent`, `start-not-the-mark`, `phase-too-new`, `probe-failed`,
  `end-ambiguous`, and the `<duplicated>` mapping) driven from constructed records ⇒ wider
  window and the token in `# anchor`.
- **TC-3.8** (D-C) Positive: constructed multi-end input **does** advance (guards against
  "always declines").
- **TC-3.9** (FR2) Given X excluded in `f-` (start-tree content in E1) and edited; When `g-`
  narrows to E1; Then X appears in `g-`'s changeset.
- **TC-3.10** (NFR2) A narrowed window emits `# credited <tree12> reviewed|waived …`; a decline
  emits `# credited none <reason>`.
- **TC-3.11** (NFR1) `latest_end` reads at most one record per wf file (counted via the seam).
- **TC-3.12** (FR3, was TC-1.3) Given 276's shape-4 repro (amended file whose content is in the
  anchor commit, after a terminal round whose end lacks it); When re-measured; Then the file is
  in the changeset.

### 302.4 — Exec phases refuse closure over unreviewed fixes
Each case asserts the class from `closure_refusal` **and** exit 4 from both
`cwf-checkpoint-commit` and `cwf-set-status`.
- **TC-4.1** (FR8) Round with findings → code edit → refuse `post-round-change`.
- **TC-4.2** (FR8/FR9) Then a fix round → closure succeeds; the fix round's window contains only
  the edit; its roster equals the phase's MAP (five in `f-`, two in `g-`).
- **TC-4.3** (FR8) Then instead an owner waiver (`--waive --round=<run-key>`) → closure
  succeeds; recorded as a waiver; no `.out` artefact needed.
- **TC-4.4** (FR8) Round → record lens states, `Run key:`, `**Status**:` → closure succeeds with
  no second round.
- **TC-4.5** (FR8) Recording plus a non-record wf edit (`**Next Action**:`, `## Actual
  Results`) → refuse.
- **TC-4.6** (FR8/security) New prose under a lens heading → refuse; duplicated lens heading →
  refuse; **lens heading inside a fence with content beneath** → refuse.
- **TC-4.7** (FR8) Edited excluded later-lettered stub only → closure succeeds.
- **TC-4.8** (FR8) Staged at state X, worktree edited to Y, round reviews Y → refuse (index
  side).
- **TC-4.9** (FR8) Deleted `round` file after a terminal round → refuse `round-end-unusable`.
- **TC-4.10** (FR8) Round predating recorded ends (lens states, no `round` file) → refuse
  `round-end-unusable`; one more round clears it.
- **TC-4.11** (FR8) PARTIAL round then edit → refuse.
- **TC-4.12** (FR8) No round run; every lens `error`/`capture-absent`; halted → this clause adds
  nothing; existing classes still fire as today.
- **TC-4.13** (FR9) Constructed over-cap fix → the fix round halts; closure stays refused.
- **TC-4.14** (security) Probe killed by a signal; probe exit 0 with stdout outside its grammar;
  probe helper missing → refuse `post-round-probe-failed`.
- **TC-4.15** (NFR2) Each refusal message names phase, reason and its remedy — all six classes.
- **TC-4.16** (FR14) `d-`: edit after the round refuses `post-round-change` at both entry
  points; a further round clears it; recording alone passes; `**Status**:`-only passes; an
  edited `Plan revision reviewed:` line changes nothing.
- **TC-4.17** (FR14/security) `d-`: a run directory with reports but no `round` file refuses
  `round-end-unusable`; a deleted block with records present refuses; a stale `Run key:`
  refuses; a tampered record refuses; no run directory at all → existing gates only; `b-`/`c-`
  unaffected.
- **TC-4.18** (FR15) A round whose findings are all flagged `backlog` (UIDs present) closes with
  no question — in `g-` too, with the backlog entries masked out of the probe; a backlogged UID
  later removed refuses `finding-unresolved`; a finding with no flag refuses; a `raised` flag
  refuses; a verified `Waived` owner record naming the round clears it.
- **TC-4.19** (FR15) `g-`: a PARTIAL latest round refuses `round-not-terminal`.
- **TC-4.20** (FR15) Third-round stop, `d-` and `g-`: with two terminal rounds, opening a third
  refuses `third-round-needs-owner`; a verified `Re-review` owner record naming the latest
  round allows it; an unusable run directory counts as a round; `--probe` is never stopped.
- **TC-4.21** (security) Owner routes: `--halt --re-review --round=K` and `--halt --round=K`
  refuse with a usage error and write nothing; `--round` failing `$RUN_KEY_ATOM` or not naming
  the latest round refuses before any path is built.
- **TC-4.22** (security) `cwf-record-finding-resolution`: `--run-key` failing `$RUN_KEY_ATOM`
  refuses before any path is built; a symlinked `resolutions` file or run directory refuses;
  re-recording a finding replaces its line; a file with duplicate keys is refused by the reader;
  `raised` prints the `ask-user` line.
- **TC-4.23** (FR15) `control`: maps `finding-unresolved`, `round-not-terminal`,
  `third-round-needs-owner` to line 1 `ask-user`, line 2 `owner-choice: …`; when
  `closure_refusal` dies or a record is unreadable, prints `ask-user`, never `continue`.
- **TC-4.24** (NFR4) Generated grants (`cwf-claude-settings-merge`) include
  `cwf-record-finding-resolution` and contain no `--waive` or `--re-review` form.
- **TC-4.25** (amended D-B) A verifying round whose `findings` lens's `Report:` file is missing,
  lies outside this task's reviews tree, or names `README.md` is unusable,
  `reports-uncorroborated`. Closure in `f-`/`g-` refuses `round-end-unusable` even with no
  edit after the round, and `mark` credits nothing, so the window stays wide. Re-running
  `review-report-preserve` to restore the report clears it. A `no findings` lens needs no
  report.

### 302.5 — Audit, terms and sweep
- **TC-5.1** (FR11) Aggregator golden: one reviewed, one partial, one waived, one tampered
  (`unverified` with reason), one swept round; for `d-`/`g-`, every round's resolution flags
  and every owner record (`Waived`, `Re-review`) listed.
- **TC-5.2** (FR1/D-H) `j-` of task 302 deletes `refs/cwf/302/*` and `refs/cwf/302.*/*` only
  after its commit; `refs/cwf/3020/*` untouched; a deletion failure warns naming the refs left
  and exits 0. Negative: a `refs/cwf/302.1/<key>` ref left in place makes
  `git for-each-ref refs/cwf/302/ 'refs/cwf/302.*/*'` non-empty (guards against a `*`-only
  pattern, which never crosses `/`).
- **TC-5.3** (FR12) No glossary sentence claims the `manual`/attestation route as built; every
  inbound link to the old notice heading resolves; `cwfref` in the Index; the round-record
  entry states that nothing authenticates it (NFR4), as the waiver and capture-record entries do.
- **TC-5.4** (FR13) The three subsumed entries are retired under 302 (`backlog-manager`
  check).

### 302.6 — Plan fix rounds see their previous round

*(Added at 302.5's `d-`, owner decision 2026-10-12: 302.5's `d-` ran 21 review rounds; every fix round read as a first round, and about one finding in five reversed an earlier fix.)*

*(Amended at 302.6's `c-`, owner decisions 2026-10-13: **superseded**. 302.6 was re-scoped to
shared review rounds for every reviewed phase in wf-file format v2.2, with the v2.1 → v2.2
migration tool; its test cases are in its own `e-testing-plan.md`, against its own `b-`.
TC-6.1–6.3 below are kept as the record of the chore's plan and are not run. The parent's
integration (below) runs the v2.1 path, which 302 and its subtasks keep.)*

- **TC-6.1** (FR16) In a throwaway repo with an uncommitted `d-` and two preserved rounds,
  `plan-round-resolve` names round 2's run key, each lens's round-2 report and a
  `plan_change_worktree` diff from round 2's stored blob.
- **TC-6.2** (FR16) No preserved round: `none — first round on this plan file`. A preserved
  round whose `round` record does not verify, or whose blob is missing: `not supplied — <why>`,
  never `none`.
- **TC-6.3** (FR16) A committed plan with a review block: today's behaviour unchanged; a
  committed block naming a different key from the newest preserved run: `not supplied`.

### Parent integration
- **TC-P.1** (AC3) On the merged tree, in a fresh session: an exec phase with a post-round edit
  refuses, a fix round clears it.
- **TC-P.2** (AC1) Grep: every `b-` FR/NFR acceptance has a TC above with a PASS in its
  subtask's `g-`.

### Non-Functional Test Cases
- **Performance**: TC-3.11 (bounded reads); producer runtime on this repo recorded before and
  after 302.1 in its `g-` (no target; a regression over 2× is a finding).
- **Security**: TC-1.7, 1.8, 1.13, 2.4, 2.5, 2.8, 2.9, 2.13, 4.6, 4.14, 4.17, 4.21, 4.22,
  4.24.
- **Usability**: TC-3.10, 4.15.
- **Reliability**: TC-1.5, 1.11, 3.7, 4.9, 4.12, 5.2.

## Test Environment
### Setup Requirements
- Throwaway git repos via `File::Temp` (tempdir under the test scratch), never the live repo;
  git identity set per repo; `core.autocrlf=false`.
- Constructed wf files and run dirs for pure-function cases; no live reviewer.
- git ≥ 2.20 behaviours only (no `--attr-source`).

### Automation
- `prove -rQ t/` at every subtask checkpoint; no CI beyond that.

## Validation Criteria
- [ ] All test cases passing
- [ ] Every `b-` acceptance clause and NFR5 token covered (TC-P.2)
- [ ] AC3 observed live in 302.4 and in the parent `g-`
- [ ] Regression suite green

## Decomposition Check
Cases are partitioned by subtask; no further split.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Subtask cases pass in their g-; TC-P.1 and TC-P.2 pass at parent g-; TC-6.x superseded.

## Lessons Learned
None new; see j-.
