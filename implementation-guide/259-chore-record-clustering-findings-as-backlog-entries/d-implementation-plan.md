# Record clustering findings as backlog entries - Implementation Plan
**Task**: 259 (chore)

## Task Reference
- **Task ID**: internal-259
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/259-record-clustering-findings-as-backlog-entries
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Convert Task 258's clustering evidence into `BACKLOG.md` records: seven core entries, one
consolidated test entry replacing two existing ones, one artefact-caveat entry, and four
amendments to entries the measurement re-scopes. Nothing executable changes.

The owner settled five open decisions — four at the end of planning, one after plan review
— recorded below.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Read literally for a records-only task: "patterns first" is Step 1's inventory (know the
whole set before writing any of it), "test" is the Step 0 baseline plus
`backlog-manager validate --all --strict` after **each** write, and "minimal impl" is
decision 5 — reuse the validated diff that already exists rather than re-typing it.

## Decisions taken (owner)
1. **Test findings become one consolidated entry**, not per-cluster entries and not
   rescopes. The two existing `CWFTest::Fixtures` entries are merged into it.
2. **Straddling clusters get one entry spanning production and test**, not a split.
3. **Existing bodies are amended by guarded hand-edit**, re-validated afterwards.
   Extending `backlog-manager modify` is explicitly *not* in scope for this task.
4. **The `__ANON__` subtest clusters are recorded once, with the artefact caveat.**
5. **(Post-review) Apply the existing validated diff rather than re-authoring it.**
   `0d4db064` on `chore/backlog-258-clustering-followups` already carries C1–C6 and U1–U4
   as 403 insertions / 16 deletions in the helper's own output format. Steps 2–3 apply and
   then verify it; Steps 4–6 add only what it lacks. The improvements reviewer raised this
   and escalated it rather than deciding it; the plan's earlier "not merged, cherry-picked,
   or deleted by this task" was an **inference**, not an owner constraint. The stated
   constraints were "branch from `main`" and "don't delete the current branch" — a
   file-scoped `git apply` violates neither and leaves the branch standing.
6. **(Post-review) Widen the goal to admit C8**, the shell-quoting hazard found by the
   plan review itself. This is a **deliberate goal expansion**, surfaced to the owner and
   approved rather than folded in silently: `a-task-plan.md`'s goal is scoped to Task 258's
   *clustering* findings, and C8 did not come from the clustering. The alternative — record
   it standalone or defer it to its own task — was offered and declined. Recorded here
   because `planning.md` § "Goal ownership" requires a scope change in either direction to
   be an owner decision, not an author's.

**Consolidation mechanism.** The merge in decision 1 is a **union survivor inside
`BACKLOG.md`**, not a `retire` to `CHANGELOG.md`. `retire` records delivered work; these
two entries are not delivered, and filing them under Task 259's `### Retired Backlog
Items` would state that they were. Precedent: Task 212 "merged 7 duplicate/related entries
into 3 union survivors" and Task 130 coalesced two entries the same way, both inside
`BACKLOG.md`. The survivor carries both originals' provenance so far as it exists — see
Step 5 for the one that has none.

## Shell quoting rule (binds every command in this plan)
**Every `--title=`, `--exact-title=` and `--identified-in=` argument is single-quoted,
verbatim.** `backlog-manager` is invoked through the Bash tool's shell, so there is no
list form at that boundary: an unquoted or double-quoted backtick is command substitution.
Several titles here legitimately contain backticks (C3, C4, C6, U4, and the live title at
`BACKLOG.md:726`), and the failure is silent — the shell splices command output into the
title and the entry is recorded mangled. Single quotes are the fix; the ledger in Step 7
counts entries, not titles, so it would not catch this.

Raised independently by the security and robustness reviewers, from opposite directions
(the `add` titles and the `delete` target).

## Files to Modify
### Primary Changes
- `BACKLOG.md` — eleven entries added, two removed, four amended.

### Supporting Changes
- `implementation-guide/259-chore-record-clustering-findings-as-backlog-entries/evidence/inventory.md`
  — **new file this task creates.** The cluster-by-cluster accounting that makes "all
  identified items" auditable rather than asserted.

### Transient, not committed
Ten `--body-file` drafts live in the task scratch leaf,
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/`, per
`.cwf/docs/conventions/tmp-paths.md`. They are **kept for the duration of the task** so
Step 7's revert-and-replay recovery is possible, and are never committed —
`evidence/inventory.md` is the committed artefact, body drafts are not.

### Not modified
No file under `.cwf/`, `t/`, or `scripts/`. This task records work; it does not do it. In
particular `backlog-manager` itself is untouched (decision 3).

<!-- No named symbol is deleted by this task. Two BACKLOG entries are removed, but an
     entry title is prose, not a symbol, so no Deletes line is declared: a repo-wide grep
     for a sentence-shaped title would return noise, not references. Step 6 carries the
     title/slug reference check that actually applies. -->

## Implementation Steps

### Step 0: Capture baselines before any write
- [ ] `prove t/backlog-roundtrip-live.t` — record PASS/FAIL. This test reads the **live**
      `BACKLOG.md`, and there is an open entry "`t/backlog-roundtrip-live.t` CHANGELOG
      round-trip fails". Captured **now** because afterwards, establishing whether it
      failed before the edits would require stashing the very file under edit.
- [ ] `backlog-manager validate --all --strict` — record the pre-edit result, so a later
      failure is attributable rather than assumed to be ours.
- [ ] `backlog-manager list --all-items` — record the active-entry count for Step 7's
      ledger.

### Step 1: Build the inventory artefact
- [ ] Write `evidence/inventory.md` before any `BACKLOG.md` edit, so the completeness
      claim rests on a committed artefact rather than on conversation state.
- [ ] **Every row carries: cluster name, classification** (`core` / `test` / `straddling` /
      `not-a-defect` / `already-covered` / `stale`) **and disposition** — which entry it
      lands in, or why none. These are new information and exist nowhere else.
- [ ] **Metrics columns only for rows `report.md` does not already hold.** The `pure`
      top-10, `mixed` top-10 and Perl top-20 re-rankings derive from the uncommitted
      `labels.json` / `units.jsonl` under the **task-258 scratch leaf**
      (`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-258/perl/`), which a
      reaper can remove and which cannot be regenerated without six live embedding
      endpoints — those figures are captured here. Rows drawn from `report.md`'s two
      top-12 lists **cite `report.md` by cluster name** and do not restate its score,
      cosine or Jaccard: that file is tracked, and copying committed numbers is the
      second-copy-to-drift this plan refuses to create for entry bodies.
- [ ] State the scope boundary and what it excludes: the union of `report.md`'s two top-12
      lists, the Perl top-20 re-ranking, and the `pure`/`mixed` top-10 re-rankings, against
      143 live Perl clusters in total. Below the union the score curve has already fallen
      off a cliff (`pure` rank 10 scores 1.777 against rank 1's 167.750). Name the
      boundary; do not silently stop at 20.

### Step 2: Apply the existing validated diff
- [ ] `git show 0d4db064 -- BACKLOG.md | git apply` — brings in C1–C6 and U1–U4.
- [ ] Confirm it applied cleanly. `BACKLOG.md` has not changed on `main` since that commit
      branched from it, but a conflict here means it has: stop and re-derive rather than
      forcing.
- [ ] `backlog-manager validate --all --strict`.

### Step 3: Verify every symbol in the applied text, and correct in place
- [ ] For each cluster cited in the applied entries, confirm the named subs still exist;
      capture current line numbers.
- [ ] Anchor entry text on **sub names**; treat `file:line` as supporting detail
      (`a-task-plan.md` Risk 4). Do **not** trust line numbers copied from `report.md` —
      its numbers are unit-start lines including a leading comment block, so they differ
      from the `sub` line. Already observed: `capture_git_z` (report 386, `sub` at 391) and
      `capture_git_soft` (750 → 760).
- [ ] **A symbol that has gone is classified `stale` in the inventory, and the entry is
      rescoped rather than the citation quietly dropped.** `report.md` was computed on a
      Task-258-era tree. Without this rule the "every symbol verified to exist" criterion
      is satisfiable by deleting the inconvenient citation.

### Step 4: Add the four entries the diff lacks
Via `backlog-manager add`, one call per entry, titles single-quoted per the shell quoting
rule above.

| # | Title (working) | Type | Priority |
|---|---|---|---|
| C7 | Two `slurp` families across lib and tests, differing in IO layer | chore | Medium |
| C8 | Documented helper invocations interpolate free text into double quotes, and the stated mitigation names a mechanism the Bash tool does not have | bugfix | High |
| T1 | Suite-wide shared test idioms: seven helpers reimplemented across the suite | chore | Medium |
| T2 | Repeated `subtest` bodies dominate several clusters — probably an extraction artefact | chore | Very Low |

- [ ] **C8 is the plan review's own finding, turned on the repository.** Three documented
      templates interpolate free text into a shell command:
      `.claude/skills/cwf-new-task/SKILL.md:108` (`--description="{description}"` — user
      free text, at task creation), `.cwf/docs/skills/checkpoint-commit.md:13`
      (`"{why-message}"` — on every phase commit), and
      `.claude/skills/cwf-backlog-manager/SKILL.md`.
- [ ] The `backlog-manager` case is the subtle one and must be recorded precisely, because
      the file contains **both** the right reason and the wrong one. Its worked example
      (`:42`) is single-quoted and safe, and `:47` states the load-bearing reason correctly
      ("the title is a single Bash word (single-quoted)"). But the binding rule at `:20`
      and the success criterion at `:88` attribute that safety to **"list-form arguments
      (separate Bash array elements)"** — a mechanism that does not exist at the Bash-tool
      boundary, where the only channel is one shell string. An agent that follows the
      stated rule faithfully, keeping arguments "separate" while dropping the quotes, gets
      command substitution and a silently mis-recorded entry. The defect is that the
      **checkable criterion is the wrong property**.
- [ ] Scope it as one entry across all three plus the wrong-mechanism rule: one defect
      class, one fix — single-quote interpolated free text, and state the reason that is
      actually load-bearing. Do not scope it to `backlog-manager` alone; the two
      double-quoted templates are the ones that can actually execute something.
- [ ] Priority **High**: it is latent in templates agents follow literally, the corruption
      is silent, and `--description` reaches it from user-supplied text. Same-uid and
      self-inflicted, so not Very High.

- [ ] **C7** is the `_slurp` straddler (2 lib + 7 test) in one entry (decision 2). It must
      state that the `:raw` and `:encoding(UTF-8)` families are **not** interchangeable —
      the layer choice is load-bearing for any test that writes bytes back. The
      best-practice reviewer corroborated this against
      `perl-best-practices/best-practice-analysis/io.md` guidelines 132–134 ("byte-exact
      binary work — use `slurp_raw`/`read_binary`, not the UTF-8 variants"), so it is a
      supported practice, not a bookkeeping preference.
- [ ] **T1** covers `run` / `run_helper` / `run_checkpoint` / `run_helper_binary`,
      `build_upstream`, `git_in` / `git_ok`, `write_tmp`, `write_md`, the UTF-8 `slurp`
      family, and the `new_repo` / `make_repo` fixture builders. Priority **Medium** — the
      higher of the two originals (Low and Medium); measured extent is wider than either
      claimed, so the lower does not survive.
- [ ] **T1 must not claim the `:raw` `_slurp` cluster** — that belongs to C7. Double-counting
      one cluster across two entries fails Step 7's ledger.
- [ ] **T2** names `t/validate-config.t` (9 units, 1 file), `t/security-review-changeset.t`
      (23 units, 1 file), and the multi-file shapes in `t/scratch.t` /
      `t/find-git-root-worktree.t` / `t/common-resolve-head-sha.t` and
      `t/cwf-version-tag.t` / `t/versioning.t`, with the caveat that this is most likely an
      artefact of treating an anonymous `subtest` block as a unit of extraction rather than
      a defect in the tests.
- [ ] C6 (in the applied diff) and T2 both record a verdict of "correct as it stands".
      Deliberate, not filler: an omitted finding is re-raised by the next clustering run,
      and `a-task-plan.md` Risk 2 is that filing a boundary as a defect is worse than not
      filing it.

### Step 5: Content-conservation check, then remove the two originals
- [ ] **Order: T1 exists and validates before either delete runs.** If the add failed, the
      deletes must not run — otherwise two recorded findings are lost with nothing
      recording them.
- [ ] **Check content, not just count.** Step 7's ledger conserves entry *numbers* and would
      pass whether or not T1 carries the originals' substance. Before deleting, confirm T1
      contains each original's distinguishing detail — for
      `Promote the temp-git-repo fixture builder into CWFTest::Fixtures`: the
      `t/validate-template-refs.t:27-41` and `t/validate-section-refs.t` citations, that
      `create_git_repo` already exists in `t/lib/CWFTest/Fixtures.pm`, and the
      "three builders, Task 248's is a superset" analysis including the planted-executable
      property.
- [ ] **Resolve each original to its slug via `backlog-manager list`, record both slugs in
      `f-implementation-exec.md`, and delete by `--id=SLUG`.** Not by prose title: `--id`
      carries no backticks, which sidesteps the quoting hazard entirely, and it removes the
      risk that a near-miss title silently matches a *different* entry.
- [ ] The two live titles are **not** symmetrical and this is how the error gets made:
      `` Lift backlog-manager test scaffolding to `CWFTest::Fixtures` `` (`BACKLOG.md:726`)
      has backticks; `Promote the temp-git-repo fixture builder into CWFTest::Fixtures`
      (`:5368`) does not. An earlier draft of this plan quoted the first without them,
      which would have died mid-sequence after T1 was already added.
- [ ] **Provenance fallback**: `:5368` has **no `### Identified in:` field at all** — only
      Task-Type and Priority. "Carries both originals' provenance" is therefore not
      literally satisfiable. T1's `--identified-in` records Task 132 (the first original's
      provenance), Task 248 derived from the second's body text, and Task 258 for the
      measurement — with the derivation noted rather than presented as a recorded field.

### Step 6: Correct and extend the four amendments the diff carries
The applied diff already contains U1–U4's text. This step verifies and corrects it.

| # | Live title (verbatim) | Amendment |
|---|---|---|
| U1 | `Versioned command-helpers duplicate their Core module: template-copier and status-aggregator both carry three implementations` (`:7708`) | Adds `context-inheritance` as a third family; records that five of the ten highest-scoring non-test clusters are this one defect; **retitles** |
| U2 | `Implement Interface-Based Version Dispatch for status-aggregator` (`:1313`) | Adds the *neither entry retires the other* note — this one carries TC-F11, a correctness bug no de-duplication fixes |
| U3 | `Unify implementation-guide directory-scan helpers across CWF::Backlog and CWF::TaskContextInference` (`:1633`) | Adds the twelve-sub `TaskPath.pm` cluster; Task 235's consolidation moved the drift surface rather than shrinking it |
| U4 | `` `CWF::MarkdownParser` mis-parses nested fences — status extraction reads a decoy `` (`:147`) | Records that the clustering independently recovered two rows of its disposition table, and that `security-review-classify` did **not** cluster with them — the result its carve-out predicts |

- [ ] U1 changes a **title**, which changes the derived slug. Check whether any other entry
      or wf file cites it by the old title or slug — a `modify --id=` in a later task would
      break silently otherwise. The **verbatim before-title** is in the table above; the
      check needs it, which is why the abbreviated forms an earlier draft used were a
      defect and not a presentational choice.
- [ ] **Name the boundary this step crosses.** `.claude/skills/cwf-backlog-manager/SKILL.md:12`
      states it explicitly: "**Not this step**: Editing `BACKLOG.md` or `CHANGELOG.md`
      directly with `Edit` / `Write` (the helper enforces the heading-tree contract; direct
      edits skip validation…)". Decision 3 is owner-settled and the per-write
      `validate --all --strict` guard reinstates the property the boundary protects — but
      the deviation must be stated as a deviation, here and again in
      `f-implementation-exec.md`, or a later reader reads it as an oversight.

### Step 7: Validate, reconcile, and the abort path
- [ ] `backlog-manager validate --all --strict` after **each** write.
- [ ] **Stop on first failure. Do not continue the sequence.** The recovery is
      revert-and-replay from the retained body drafts; `git checkout -- BACKLOG.md`
      discards every earlier successful write, so it is only safe while those drafts still
      exist — which is why they are retained for the task's duration rather than cleaned up
      per-step.
- [ ] **Conservation ledger**, Task 212 style: active count before, added, removed, count
      after, arithmetic shown.
- [ ] **Title byte-check**: re-read each added entry's title from `BACKLOG.md` and compare
      against the intended string. This is what catches a shell-mangled title, which the
      count-based ledger cannot.
- [ ] Re-read each new entry **as rendered**, not as drafted, to confirm the helper did not
      mangle a table or fenced block in the body.

### Step 8: Commit
- [ ] `git status --untracked-files=all` first, so `evidence/inventory.md` is not left
      untracked — `a-task-plan.md` names it a deliverable, and an untracked deliverable is
      a lost one. (Eyeballed, not parsed; if any of it is ever fed to a script,
      `docs/conventions/git-path-output.md`'s `-z` rule binds.)
- [ ] Single commit; message explains why the consolidation is a union survivor rather than
      a retirement, and that the core entries came from an applied diff rather than fresh
      authorship.

## Reference input, and how it is treated
`chore/backlog-258-clustering-followups` (commit `0d4db064`) is a **git branch, not a
path** — `plan-mechanical-check` flagged it as an unresolved path, the known false-positive
class already recorded as "plan-mechanical-check false-positives on path:line references".

Under decision 5 its `BACKLOG.md` diff is **applied**, then verified by Step 3. The branch
itself is not merged and not deleted; it stays as the reference point.

This resolves the best-practice reviewer's advisory rather than triggering it. That
advisory was that substance parked on an unmerged branch is invisible to a later reviewer
holding only `Read`/`Grep`/`Glob`. Applying the diff moves the content into `BACKLOG.md`
where any reader can see it; leaving it on the branch as the content of record is the case
the advisory warned about.

## Code Changes
None. This task adds no executable code, so the template's before/after pair has no
subject. The `BACKLOG.md` content is specified by the applied diff (Step 2) and Steps 4–6;
reproducing it here would create a second copy to drift.

## Test Coverage
**See e-testing-plan.md for complete test plan**

No unit tests: this task adds no executable code. Verification is the Step 0 baseline plus
`backlog-manager validate --all --strict` after each write, and the manual checks in
Step 7. `t/backlog-roundtrip-live.t` reads the live `BACKLOG.md`, which is why its result
is captured **before** the first edit rather than compared after.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

- [ ] Step 0 baselines recorded before the first write
- [ ] `evidence/inventory.md` accounts for every cluster in the stated scope boundary, with
      a disposition for each and an explicit count of what the boundary excludes
- [ ] `0d4db064`'s `BACKLOG.md` diff applied cleanly; every symbol it cites verified, and
      any `stale` one rescoped rather than dropped
- [ ] Eleven entries present (C1–C8, T1, T2 and the applied diff's set); two removed by
      `--id=`; four amended
- [ ] Each added entry's title byte-matches the intended string when re-read
- [ ] T1 carries each original's distinguishing detail, checked **before** the deletes ran
- [ ] No cluster recorded in two entries (checked against the inventory)
- [ ] `backlog-manager validate --all --strict` exits 0 after every write
- [ ] Conservation ledger balances and is recorded in `f-implementation-exec.md`
- [ ] The `cwf-backlog-manager` skill boundary crossed in Step 6 is named in
      `f-implementation-exec.md`, with the guard that substitutes for it
- [ ] `prove -r t/` outcome recorded and compared against the Step 0 baseline
- [ ] No file outside `BACKLOG.md` and this task's directory is modified

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

The live deferral risk here is C6 and T2 — the two entries whose verdict is "probably not
a defect". Dropping them because they feel like filler is a deferral, not a simplification:
their whole purpose is to stop the next clustering run re-raising a settled question.

## Decomposition Check
- [ ] **Time**: >1 week? No — one session.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one concern (records against one file).
- [ ] **Risk**: high-risk components needing isolation? No — nothing executable changes.
- [ ] **Independence**: separable parts? Not usefully — all edits contend for `BACKLOG.md`.

**0 of 5 triggered — no decomposition.** Unchanged from `a-task-plan.md`.

## Plan Review — implementation

Plan revision reviewed: `838651cc77b325e0a10288826f108cf97d14ff49`
Run key: `838651cc77b3`

**Amended after this review.** Decision 6 and entry C8 were added to the plan *after* the
revision above was reviewed, so the five States below do not cover them. They are recorded
here rather than by re-running the MAP because the change is additive — one entry, no step
reordered, no reviewed claim invalidated — and a re-run would replace this block wholesale,
discarding five accurate States to re-derive four of them unchanged. C8's own content came
*from* this review (the security and robustness findings, generalised to the repository),
so the lens that would most likely have raised it already has. If a later phase reworks
Steps 2–7, that is a re-run, not an amendment.

### Security Review

**State**: findings

Summary: Backticked entry titles (C3/C4/C6/U4) reach a shell via the Bash tool and will be command-substituted — require single-quoting plus a title byte-check; also name the scratch dir for --body-file drafts and delete by slug not prose title.

Report: `implementation-guide/259-chore-record-clustering-findings-as-backlog-entries/plan-reviews/implementation/838651cc77b3/security.md`

### Best-Practice Review

**State**: no findings

Summary: Records-only plan; the claude-code authoring sources and the Go/Postgres sources do not bind, and where session-token-economics.md (audit-text purpose, transitive cost) and perl io.md (:raw vs :encoding(UTF-8) slurp families, guidelines 132-134) do apply the plan is consistent with them.

### Improvements Review

**State**: findings

Summary: Steps 3 and 6 re-author a 403-line validated BACKLOG.md diff that already exists at 0d4db064 (apply it and verify instead); Step 1's inventory re-tabulates metrics report.md already commits — scope it to disposition plus the non-reproducible re-rankings.

Report: `implementation-guide/259-chore-record-clustering-findings-as-backlog-entries/plan-reviews/implementation/838651cc77b3/improvements.md`

### Robustness Review

**State**: findings

Summary: delete target title omits backticks so the removal step dies mid-sequence; merge conserves entry counts but not entry content; no abort path once a per-write validation fails, and the test baseline is captured after the edits it must be compared against

Report: `implementation-guide/259-chore-record-clustering-findings-as-backlog-entries/plan-reviews/implementation/838651cc77b3/robustness.md`

### Misalignment Review

**State**: findings

Summary: two backlog entry titles quoted non-verbatim will make the exact-title delete calls fail, four amendment titles are abbreviated, the direct-hand-edit step never names the skill boundary it crosses, draft body-file locations are unstated, and the new inventory recopies metrics already committed in the task-258 report

Report: `implementation-guide/259-chore-record-clustering-findings-as-backlog-entries/plan-reviews/implementation/838651cc77b3/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All eight steps executed as planned; results in `f-implementation-exec.md`. No step was
skipped, deferred or reordered. Both anticipated blockers (task-258 scratch artefacts
reaped; diff conflict on apply) failed to materialise — the artefacts were intact and the
patch applied cleanly, so decision 5 held.

Decision 5 (apply the existing validated diff) saved re-authoring 403 insertions.
Decision 3 (guarded hand-edit for body amendments) held under its guard: `validate --all
--strict` after every write, 8 of 8.

## Lessons Learned
**The plan was specified correctly and still under-specified the verification.** Step 3
asked "does every cited symbol still exist?" and got 154 of 154 clean. It never asked "is
the cited set complete?", and four call-site sets were wrong — each found by a changeset
reviewer reading the tree, not by the step. Recorded as backlog entry C9.

**The shell-quoting rule this plan carries was worth its length, and was still a floor
rather than a fix.** Single-quoting stops the backtick case the reviewers raised; it does
not stop free text containing two apostrophes, which rebalances the quoting and executes
what follows. Proved with a probe during exec, not assumed.

**Decision 3's constraint is now the seam.** Four entries amended by hand-edit across the
`cwf-backlog-manager` skill boundary, guarded by a check that is structural only —
`validate` would have passed on every content defect the reviewers found. This is the
third task to route around `backlog-manager`'s missing body-amendment path.
