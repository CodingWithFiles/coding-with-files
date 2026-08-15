# Apply Anthropic token-efficiency recommendations - Testing Plan
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.1

## Goal
Define how each acceptance criterion is verified, and — for the three checks whose failure mode
is silent — how a breach is forced rather than waited for.

## Test strategy

This task produces prose edits, one or two small Perl fixes, and a verdict table. The test
levels that apply:

- **Document-level (mechanical)** — counts, greps, byte measurements, `git diff --name-only`.
  These are the AC1/AC3/AC5/AC7/AC8 checks and they are cheap and exact.
- **Document-level (review)** — a reader confirms a verdict's citation supports it. AC2, AC4,
  AC6, AC9. Not automatable; the review MAP at implementation-exec is the second pass.
- **Unit/integration (existing suite)** — `prove -r t/` if any `.cwf` Perl is edited.
  `t/contextinheritance.t`, `t/planning-guard.t`, `t/taskpath-parent-branch-ancestry.t` cover the
  affected path.
- **Behavioural (out-of-session)** — the two checks that a same-session test cannot make, because
  rules frontmatter and agent definitions load at session start: AR16 activation and AR10
  compaction survival.

**Coverage target**: every AC has at least one test case; every AC marked *[mech]* in `b-` has a
mechanical one. No AC is verified solely by a claim in `f-implementation-exec.md`.

**Forced-breach principle.** 236 recorded that three of five threshold gates never fired and that
listing them as *unexercised* rather than *passing* is what separates a gate from a decoration.
Three gates here have silent failure modes; each gets a negative test that deliberately trips it
(TC-9, TC-11, TC-13). A gate that has never refused anything has not been shown to bind.

## Functional test cases

### TC-1 — Verdict completeness *[mech]* (AC1, FR1, FR2)
- **Given** the verdict table in `f-implementation-exec.md`
- **When** rows are counted and each of the six quoted TL;DR bullets in `b-` is traced forward
- **Then** the row count equals the identifier count (16 unless FR1's append rule was used, in
  which case the appended IDs carry a recorded reason), every row has exactly one verdict from
  the closed six-value vocabulary, and each TL;DR bullet maps to ≥1 AR.
- **Fails if**: any AR is unlabelled, any verdict is outside the vocabulary, or a bullet has no AR.

### TC-2 — Citation support *[review]* (AC2, FR2, FR3)
- **Given** every Honoured / Partial / Actionable verdict
- **When** each cited path is opened at the cited section
- **Then** the cited content is present and supports the verdict.
- **Sampling**: all of them. Sixteen rows is not a sampling problem.
- **Fails if**: a citation is absent, unresolvable, or does not support its verdict. An Unknown
  verdict without a stated reason also fails.

### TC-3 — Partition and residue *[mech]* (AC3, FR5)
- **Given** the Actionable set and the disposition column
- **When** applied and backlogged are enumerated
- **Then** every Actionable item is in exactly one — never both, never neither — and every
  **Partial** verdict declares its remainder's disposition.
- **Fails if**: any item appears in both or neither, or any Partial has no remainder line.

### TC-4 — Reconciliation denominator *[mech]* (AC5, FR4)
- **Given** the reconciliation table
- **When** rows are counted and matched against 236's five candidates, the four `BACKLOG.md`
  entries marked `Identified in: Task 236`, and R11/R12/R13
- **Then** there are twelve rows, each with an action taken; "not bearing" is present where it
  applies rather than omitted.

### TC-5 — Operator delivery *[review]* (AC4, FR3)
- **Given** the Operator-only verdicts
- **When** the target convention file(s) are read
- **Then** each item is present in a durable operator-facing location outside this task's
  workflow files; the incumbent text was checked for contradiction; the hash entry was refreshed
  in the same commit; and the `## Index Entry` matches the file's actual scope.
- **Fails if**: an Operator-only item exists only in `f-implementation-exec.md`.

### TC-6 — Per-turn byte accounting *[mech]* (AC7, NFR1)
- **Given** D3's fixed part (`CLAUDE.md` 7,856 + `.claude/rules/cwf-workflow-files.md` 601 +
  `.cwf/rules-inject.txt` 331 = 8,788)
- **When** each is re-measured after the changes
- **Then** the total is **lower** than 8,788, or any increase carries a stated justification.
- **Excluded**: the UserPromptSubmit hook's output — path-length dependent, per D3.
- **Divergence rule**: a difference in the *before* figures fails this case only if this
  changeset caused it; otherwise it is recorded with its cause.

### TC-7 — Helper regression *[mech]* (Step 5)
- **Given** the captured before-state of `context-manager hierarchy 238` and
  `task-context-inference`
- **When** both are re-run after any edit
- **Then** **stdout is byte-identical** (146 bytes for `hierarchy`); only stderr volume changes;
  and `prove -r t/` passes with no new failures.
- **Fails if**: stdout differs at all. A de-duplication that drops a genuine distinct warning
  shows up here and nowhere else.

### TC-8 — Uninitialized-value remedy *[review]* (Step 5)
- **Given** the fix to `.cwf/scripts/command-helpers/context-manager.d/hierarchy`
- **When** the diff is read
- **Then** the value is supplied or guarded, and the emitted output still distinguishes "parent
  missing" from "parent empty".
- **Fails if**: the remedy is `no warnings 'uninitialized'` at file or block scope without a
  recorded justification, or if a defaulting fix collapses missing and empty into one output.

## Negative / forced-breach test cases

### TC-9 — AR16 activation, and its refusal *[behavioural, fresh session]* (Step 4a, FR8)
The gate whose failure is invisible: a wrong glob leaves the rule text in the file, produces no
diff, and is not hash-recorded, so `validate` cannot see it.
- **Given** an AR16 edit to `.claude/rules/cwf-workflow-files.md`
- **When** a **fresh session** is opened with a matching workflow file under edit
- **Then** the rule body is present in the project-instruction block; and in a fresh session with
  no workflow file under edit, it is **absent**.
- **Forced breach**: before accepting, deliberately test a path that should *not* match and
  confirm the rule does not load. A rule that loads for everything has not been scoped; a rule
  that loads for nothing has been silently disabled.
- **Fails if**: either direction cannot be demonstrated → **Unknown → revert the edit.** Not
  accept-and-move-on.
- **Note**: cannot be run in the session that makes the edit. If no fresh session is available in
  this phase, AR16 is recorded Unknown and no edit lands.

### TC-10 — Guard-rail floor *[mech]* (D5, FR8)
- **Given** the `CLAUDE.md` diff
- **When** removed lines are inspected
- **Then** no line from the "Never / Always" block, the `.cwf/task-stack` file-protection note,
  or the tagging/merge prohibitions has been removed or relocated, and `.cwf/rules-inject.txt` is
  unchanged.
- **Fails if**: any prohibition moved off the per-turn surface, whatever the byte saving.

### TC-11 — Compaction survival *[behavioural, forced]* (AR10, D5, AC-remainder)
The one AR whose failure mode is a session-scoped weakening with no diff.
- **Given** the Compact instructions section landed by AR10
- **When** a real `/compact` runs in a session carrying the guard-rail set
- **Then** the Never/Always block, the `.cwf/task-stack` protection note and the tagging/merge
  prohibitions are still in force afterwards.
- **Forced breach**: this *is* the forced case — `/compact` is invoked deliberately rather than
  waiting for auto-compaction, so the check happens on demand.
- **If it cannot be run this phase**: AR10 lands **Partial**, with this verification as its
  explicit remainder under TC-3. It does not land as applied on an assertion.

### TC-12 — Gate integrity *[mech]* (AC8, FR8)
- **Given** `git diff --name-only` against the task baseline (`9f696e9`)
- **When** the path list is inspected
- **Then** no path under `.claude/agents/`, `.cwf/docs/skills/`, `.claude/settings.json`, or
  `.claude/rules/` appears — except an AR16 edit that passed TC-9.
- **Then, if one does appear**: it is diff-reviewed for coverage reduction *in place* — a
  narrowed remit, a trimmed document a gate reads, a loosened threshold, a raised
  `security.review.max-lines`, or a model pin on a reviewer.
- **Fails if**: any reviewer, hook, or skill step is removed, or any gate's evidence is reduced.

### TC-13 — Evidence-label discipline, forced *[review]* (AC6, FR6)
- **Given** every saving claim in the files this task writes
- **When** each is read
- **Then** it carries Measured, Structural, or Unmeasured; and **no landed change rests solely on
  Unmeasured**.
- **Forced breach**: AR5b is the deliberate test of this rule. Its warnings are on stderr (863
  bytes; zero on stdout), so its token argument is weak — it must be labelled a signal-hygiene
  fix and **not** counted as a saving. If AR5b appears in the changeset carrying a saving claim,
  this case fails and the label discipline is shown to be decorative.

### TC-14 — Reach classification *[review]* (AC9, FR7)
- **Given** each non-workflow change
- **When** classified
- **Then** it states whether it reaches downstream projects, by mechanism rather than by path;
  `.cwf/docs/conventions/*` edits are called out as installed-surface; `CLAUDE.md` is confirmed
  not seeded.
- **Fails if**: a change that a `.cwf/` seed would carry downstream is reported as repo-local.

### TC-15 — Backlog hygiene *[mech]* (FR5, Step 7)
- **Given** the items added via `backlog-manager add`
- **When** compared against the four Task-236 entries in the reconciliation table
- **Then** no new entry restates an existing one; the `context-manager.d/version` item
  cross-references the existing `CIG`-naming entry rather than duplicating it.
- **Then** `backlog-manager validate` passes.

## Non-functional test cases

- **Security (NFR4)**: no imperative sentence in any file this task writes originates
  unattributed from the source post; quoted source text is fenced and attributed. No
  environment variable from the post is set on the operator's behalf. `.cwf/rules-inject.txt`
  receives no relocated instruction text (D6). *[review]*
- **Reliability (NFR5)**: every claim about harness behaviour (cache TTLs, cache-key composition,
  attachment semantics) is either locally tested or carries the
  **vendor-stated-and-unverified** label. *[mech — grep the label against the AR8/AR13/AR15 text]*
- **Maintainability (NFR3)**: no new file except under Step 6's stated condition; if
  `.cwf/docs/conventions/token-efficiency.md` is created it carries an `## Index Entry` with a
  real `Applies-when` (never `always`) and is hash-recorded. *[mech]*
- **Usability (NFR2)**: operator guidance reads as when-to-do-it, not as a command list.
  *[review]*
- **Integrity**: `cwf-manage validate` clean at the end of Step 5, Step 6, and Step 8 — not once
  at the end. Permission drift fixed on sight; a sha256 violation is surfaced, never smoothed.
  *[mech]*

## Test environment

- Repository at `/home/matt/repo/coding-with-files`, branch
  `feature/238-apply-anthropic-token-efficiency-recommendations`, baseline `9f696e9`.
- No database, no network service, no fixtures. `prove -r t/` runs bare (PERL5OPT is already in
  the settings env).
- **A second, fresh Claude Code session** is required for TC-9 and TC-11 and cannot be
  substituted — rules frontmatter and agent definitions load at session start, so the editing
  session's view is stale by construction. If unavailable, both cases are recorded **NOT
  EXERCISED** and their ARs land Unknown/Partial accordingly. Recording a behavioural check as
  "presumed passing" is the failure 236 named.

## Automation and CI
No CI integration. The mechanical cases are single commands run at exec time; the review cases
are covered a second time by the five-reviewer changeset MAP. Nothing here is automated into a
suite, consistent with D1 — a fifteen-row audit does not earn a harness.

## Decomposition Check
- [ ] **Time**: >1 week?
- [ ] **People**: >2 people on different parts?
- [x] **Complexity**: 3+ distinct concerns?
- [ ] **Risk**: high-risk components needing isolation?
- [ ] **Independence**: parts workable separately?

One signal; unchanged from design. The test plan does not add concerns, and two of the fifteen
cases depend on an out-of-session run rather than on additional scope.

## Success criteria for the testing phase
- [ ] Every AC (AC1–AC9) has at least one executed test case with a recorded outcome.
- [ ] TC-9, TC-11 and TC-13 are each recorded as **passed**, **failed**, or **NOT EXERCISED**
      with a reason — never as presumed.
- [ ] No test case is marked passing on the strength of a claim in a workflow file.
- [ ] Any failed case results in a fix or an explicitly recorded remainder, not a re-worded
      criterion.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 238
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Twelve of fifteen cases passed. TC-7 is recorded FAIL as written rather than re-worded:
it required byte-identical stdout, and the defect fix the same plan mandated changes
stdout by exactly `Format: v` → `Format: v2.1`. Both clauses cannot hold once the field
is fixed. Its actual purpose — catching a de-duplication that drops a distinct warning —
is satisfied.

TC-9 and TC-11 are recorded NOT EXERCISED. Both need a second fresh session, which did not
exist. AR10 lands Partial as a result, and the two are carried into `h-rollout.md` as a
rollout phase rather than presumed passed.

## Lessons Learned
Writing a test case that pins byte-identical output alongside a planned change to that
output is a plan-level contradiction, not a test failure. Worth catching at testing-plan
time by asking, for each exactness assertion, whether anything else in the same plan
moves it.

The genuinely useful decision was refusing to mark TC-9 and TC-11 passed. Both *should*
work; neither was observed. A green testing phase built on "should" would have been worth
nothing, and the honest NOT EXERCISED is what put them in front of the operator at
rollout, where they can actually be run.
