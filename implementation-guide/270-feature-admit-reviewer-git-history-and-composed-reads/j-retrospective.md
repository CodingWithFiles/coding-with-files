# Admit reviewer git history and composed reads - Retrospective
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-05

## Executive Summary
- **Duration**: 1 day (estimated 2–3 days; **−50% to −66%**)
- **Scope**: Both bound issues delivered. One planned deliverable — a permit for the
  absolute helper path — was **withdrawn by owner decision mid-plan**, and the capability
  it would have granted was replaced by a refusal that teaches the admitted form.
- **Outcome**: Success. 50 files changed (+5723/−75) at `g-`; suite 1895 → **1916 tests**
  across 103 files; `validate` OK. One gate remains open on the merge, not on a phase.

## Variance Analysis

### Time and Effort
Estimated 2–3 days, took 1. Every phase landed the same day. The estimate assumed the
history route would be **built**; `b-`'s "Measured before planning" block established
before requirements were written that `plan-round-resolve` already implemented the whole
hardening contract FR5 asked for, which turned the largest planned component into a
+438-line extension of an existing helper. That single measurement is most of the variance.

The rest came from the opposite direction to the usual: the **withdrawal** of D2/D2a/D3
and FR9 removed a generator, a project-local layer interaction, a deny-write rule and a
staleness detector from the build.

### Scope Changes

**Withdrawn** (owner decision, commit `2a7b7f0d`, taken after the implementation-plan
review round):
- **The absolute helper path is never admitted.** Admission had one viable home — the
  project-local layer, which is gitignored, highest-precedence, author-trusted and able to
  disarm the plugin — and a permit for one invocation shape does not justify electing that
  surface. D2, D2a, their generator, the deny-write rule and the untracked assertion went
  together.
- **FR9 and D3 dissolved with it.** `DENY_REASON` is a plugin constant shipped with the
  code, so nothing this task delivers travels the create-once seed channel a staleness
  detector would watch. The gap is real for a *future* task and was recorded in
  `BACKLOG.md` rather than lost.

**Added during exec**, none of it speculative:
- `t/agent-scope-lint.t` grew a red-path exercise for the corpus check, a behavioural
  stale-seed discriminator, and the fourteen-call replay — 637 → ~1200 lines.
- Two `SKILL.md` files corrected by hand after the misalignment reviewer found them
  instructing banned forms that the new check structurally could not read.
- A pre-existing defect fixed out of scope: `plan-round-resolve` called `File::Path` with
  no `error` slot, so an unwritable scratch leaf killed the helper at exit 13 with no
  dispositions — stripping five reviewers of every input. The degrade checks below it were
  already written and simply unreachable.

### Quality Metrics
- **Tests**: 1895 → 1916 (+21 subtests across three files). All pass.
- **Defects found by review**: seven reports across two exec rounds, every one returning
  `findings`; **two of the defects were in this task's own instruments**, and both were
  the phase's stated standard applied to the phase.
- **Defects found by the new instrument on first run**: four, none of which any existing
  test could see. Three were permits instructed nowhere; one was CwF's own control
  refusing CwF's own instruction.

## What Went Well

- **Measuring before planning collapsed the largest component.** `b-` recorded three facts
  taken from the tree rather than from a report, and the first of them — the hardening
  already exists in `plan-round-resolve` — converted "build a history route that survives
  a hostile clone" into "extend one that does".
- **The corpus↔permit check earned its keep on first run.** Four defects, all fixed on the
  **corpus** side. No permit was widened, and the diagnostic says so in the failure text,
  because widening the allowlist to satisfy a corpus check makes the loosest instruction
  in the tree set permit width.
- **The owner's withdrawal made the design better, not smaller.** Refusing the permit
  forced the self-correcting text into `DENY_REASON`, which is where allow-on-match
  semantics require it anyway — a refused call matches no rule, so no per-rule `guidance`
  is ever emitted. The withdrawn design would have put the text where the reviewer would
  never see it.
- **The review rounds caught what the author could not.** A comment contradicting its own
  code, an assertion that could not fail for its own condition, three silent `next`s that
  would have let the corpus shrink to one file while reading green.

## What Could Be Improved

- **The instruments were written to a lower standard than the subject, twice.**
  `t/agent-scope-lint.t`'s stale-seed subtest and `t/plan-round-resolve.t`'s TC-50 both
  shipped defective into review, in a file that already contained a subtest existing
  purely because "a green check whose red path is unreachable is not evidence". Knowing
  the failure mode did not prevent committing it.
- **The corpus check was built without first asking what the corpus excludes.** Membership
  is `script-hashes.json`, which was chosen because it needs no filename test and no
  exception list — a good property that also silently excluded every shipped `SKILL.md`.
  The gap was found by a reviewer, not by the design.
- **`.claude/agents/` still requires a sandbox bypass to edit**, and the compensating
  control is still the changeset diff. It ran this time (five reviewers read all five
  files); the structural half remains task 265's.

## Key Learnings

### Technical Insights
- **Allow-on-match forces the guidance into the fixed token.** `deny-on-match matched →
  deny(guidance)`; `allow-on-match matched → abstain, not matched → deny(token)`. Per-rule
  `guidance` is *never* emitted on a no-match deny. Any future attempt to make an
  agent-scope refusal more helpful by editing a permit's `guidance` will change an audit
  artefact and reach no reviewer.
- **An invocation shape is not a disarm recipe.** DD7 bans remediation text in a refusal
  aimed at the restricted party. Naming a form that the allowlist already admits names no
  layer file, no `activation` value and nothing writable, so it sits on the safe side of
  the same line — and `ALLOWS_REPEAT_BYPASS => 0` keeps it advisory by construction.
- **Per-occurrence beats per-file for a corpus check.** A per-file check would have been
  satisfied by the good copy of a form sitting next to the bad one in the same document.
- **`--follow` and `--reverse` emit nothing together.** Measured, not reasoned; the
  measurement and the choice are both recorded at the call site because the code reads
  like an omission.

### Process Learnings
- **Estimation was wrong in the useful direction because the measurement came first.**
  The 2–3 day estimate was made against a build; one hour of reading turned it into an
  extension. The generalisable move is `b-`'s "Measured before planning" block, not the
  estimate.
- **A withdrawal recorded as a decision costs less than a deferral.** D2/D2a/D3 and FR9
  went out together with the reason attached and the residual gap filed. Nothing about
  that had to be rediscovered later in the task.
- **The fourteen-call replay is now an assertion, not a record.** Task 257 measured it;
  this task asserts it. A later change to the permitted set or the gate order is scored
  against the run that motivated it, automatically.

### Risk Mitigation Strategies
- **The high-priority risk did not materialise, because the mitigation was "treat Task
  269's findings as settled input".** No time was spent re-deriving the config-exec
  question.
- **The medium risk "the instruction fix does not stick" materialised exactly as
  predicted**, and the mitigation held: the plan asked for a change that is *detectable by
  corpus grep* rather than one relying on model compliance. That preference is what became
  the D7 check — and the detectable change found two defects the fresh-session test would
  have had to be lucky to hit.
- **Unmitigated and still open**: the session cache. The plugin, agent definitions and
  skills all load at session start, so the producing session cannot confirm delivery. It is
  carried as a gate on the merge rather than folded into a pass.

## Recommendations

### Process Improvements
- **Ask what a new check cannot see, in the same breath as what it checks.** D7's
  coverage boundary is where two live defects sat. The check now prints its own blind spot
  in `diag`; make that the pattern rather than the exception.
- **Apply the phase's stated standard to the phase's own instruments before review.** Both
  instrument defects would have been caught by reading the new subtests with the question
  the file already asks of everything else: *can this fail?*

### Tool and Technique Recommendations
- The **behavioural discriminator** pattern is worth reusing: rather than comparing a
  seeded regex to the shipped one (which cannot tell a stale copy from a deliberate
  narrowing), run the shipped `examples` through the layer's own pattern and classify by
  what it admits. Set difference could not express the distinction; behaviour could.
- **`b-`'s "Measured before planning" block** should be standard for any task whose plan
  depends on what an existing helper already does.

### Future Work
Five entries recorded during this task, three from plan rounds and two from the `f-`
changeset round; the two rollout/maintenance items are folded into them rather than
duplicated:
1. **Shipped `SKILL.md` files are outside every hash-derived corpus check.** Feature,
   **High**. Settle the symlink and `update-cwf-skill-docs.sh` interaction before
   recording digests a rewrite would immediately invalidate.
2. **A seed-rule change never reaches an already-seeded operator, and nothing detects it.**
   Feature, **High**.
3. **`security-review-changeset` captures git with none of the hardening the other two
   call sites apply.** Bugfix, **High**.
4. **The reviewer input block is copied verbatim into five agent definitions.** Chore,
   **Medium** — drift is now caught by TC-29; the duplication is not addressed.
5. **The markdown-scrape guard refuses the plan-review report copy the procedure
   requires.** Chore, **Medium**.

Plus one item that is not a backlog entry but a **gate on the merge**: run one plan round
in a fresh session and read the artefacts by hand.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-05
**Sign-off**: Maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md`, with 15 preserved plan-review reports
  under `plan-reviews/`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`, with 7 preserved
  changeset-review reports under `changeset-reviews/`
- Deployment: `h-rollout.md`, `i-maintenance.md`
- Commits: `9d9321cd` … `75345f8d` (baseline `513614be`); exec commits `e24318f8`,
  `e9c2645b`; owner decision `2a7b7f0d`
- Evidence reused: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/cmds.txt`
