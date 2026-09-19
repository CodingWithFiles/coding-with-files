# What belongs in the review cap denominator - Testing Plan
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.1

## Goal
Define test strategy and validation approach for What belongs in the review cap denominator.

**What is testable here, and what is not.** This task ships **documents**: `BACKLOG.md`
dispositions and two new entries, plus glossary terms and their hash refresh. There is no Perl to
unit-test and no behaviour to exercise. The `t/` suite for the *mechanism* belongs to the
follow-on task, and its seam is already specified in
[D6](c-design-plan.md#d6--every-degraded-path-widens-nfr5).

**Realigned 2026-09-18** after `c-` was rewritten. TC-2 and TC-3 track the changed scope (D5+D8
deferred together, D9 reduced, four glossary terms and five revisions); TC-7's stated expectation
is corrected — it predicted a decline for a reason the current design does not hold.

So this plan tests two things:

1. **Artefact presence and correctness** — did the (D) requirements actually produce what their
   `*Acceptance*` clauses name? This is the gap the `d-` robustness lens identified: `c-`'s `[x]`
   against FR7 and FR8 records *intent*, and those artefacts do not exist until `f-` creates them.
2. **The one measurement `c-` deferred** — FR5(a)'s post-design window for Task 275, which `c-`
   marked `[~]` and assigned here as execution work.

A test plan that invented unit tests for a documents-only task would be gold-plating; one that
skipped straight to "review the diff" would leave both of the above unchecked.

## Test Strategy
### Test Levels
- **Artefact tests**: assert the shipped documents contain what the requirements name. Executed
  by `g-` with `grep`/`cwf-markdown-reader` against the working tree — deterministic, re-runnable
  by anyone, no session context needed.
- **Integrity tests**: `cwf-manage validate` and `backlog-manager validate --all`, both of which
  gate on machine-checkable properties of the files this task edits.
- **Measurement**: the FR5(a) re-measurement, which produces a number, not a pass/fail — recorded
  as a result.
- **Not applicable**: unit, integration, system and acceptance levels in the code sense. Stated
  rather than silently dropped, so a reader can tell the omission from an oversight.

### Test Coverage Targets
- **Every (D) requirement**: one artefact test each, citing where the artefact is. This is AC1's
  second conjunct — the citation half — which `d-` assigned here.
- **Every (M) requirement**: no test; they are discharged as stated answers in `c-` and inherited
  by the follow-on, per `b-`'s (D)/(M) split.
- **Regression**: `prove -r t/` must stay green. This task changes no Perl, so any failure is
  either pre-existing or caused by the glossary/hash edits — both worth knowing.

## Test Cases
### Functional Test Cases

- **TC-1**: FR7's dispositions are recorded.
  - **Given**: `f-` has completed Step 1.
  - **When**: `BACKLOG.md` is read at the three entry headings named in `d-` Step 1
    (`:11572`, `:2092`, `:11024` at plan time — match by title, not line, since earlier edits
    shift them).
  - **Then**: each carries its disposition (subsumed by D4 / subsumed by D3 / narrowed to the
    capture path), and **all three are still active** — none moved to `CHANGELOG.md`.

- **TC-2**: The two new backlog entries exist and carry their bodies.
  - **Given**: as TC-1.
  - **When**: `backlog-manager list` is run and the two new titles located.
  - **Then**: the follow-on entry's body cites Key Decisions **D1–D4, D6, D7, D9** *and*
    Adversarial Cases, and carries **the producer rule** (sole producer, emits on every run, no
    `git write-tree` elsewhere), the `CWF::TaskState.pm` site, the ordering constraint, the
    `Deletes` declaration and the allowlist posture. The deferred entry covers **D5 and D8**, with
    the entry condition "a task that creates a subtask at its own mark", D5's path constraints, and
    D8's new-disposition-state plus `%REFUSE_VOCABULARY` requirement.
  - These facts exist nowhere a follow-on planner will read. The producer rule is the one whose
    absence costs most: an implementer who rebuilds the tree at write time records content no
    reviewer saw, which is the defect three rounds of review converged on.

- **TC-3**: FR8's glossary work is complete.
  - **Given**: `f-` has completed Step 2.
  - **When**: `.cwf/docs/glossary.md` is searched.
  - **Then**: **four** new terms are defined — *review window*, *mark*, *review end*,
    *disposition coverage* — and all four appear in the file's own `## Index`; **five** existing
    entries are revised — *review anchor*, *changeset context*, *code-review waiver*,
    *off-record evidence marker*, *halt discharge*; and the *mark* entry disambiguates against the
    `-marker` family (or the concept was renamed per the design's fallback).

- **TC-4**: The hash refresh is per-file and in the same commit.
  - **Given**: Step 2 complete.
  - **When**: `git show --stat HEAD` for the commit carrying the glossary edit, and a diff of
    `.cwf/security/script-hashes.json`.
  - **Then**: the commit contains **both** files; the manifest diff touches **only** the
    `alignment-glossary` entry's `sha256`. A diff touching other entries is a blanket recompute
    and fails this case.

- **TC-5**: The glossary's recorded permissions are restored.
  - **Given**: Step 2 complete.
  - **When**: `cwf-manage validate`.
  - **Then**: clean — in particular no permission violation on `.cwf/docs/glossary.md`, whose
    recorded mode is `0400`. This is the case the `d-` security lens showed would otherwise fail.

- **TC-6**: AC2 — every (M) requirement has a stated answer.
  - **Given**: `c-design-plan.md` § "Validation".
  - **When**: each (M) requirement in `b-` is traced to its row.
  - **Then**: each has an answer or an explicit "out of scope, because…"; none is silently
    unanswered. FR5(a) is expected to read `[~]` until TC-7 resolves it.

### Non-Functional Test Cases

- **Performance**: not applicable — no executable change. NFR1 constrains the *designed*
  mechanism and is the follow-on's to test.
- **Security**: TC-4 and TC-5 are the security tests for this task. Both guard integrity
  signals — a blanket recompute turning a tampering signal into a no-op, and permission drift on
  a recorded file. Nothing else in this task has a security surface.
- **Usability**: not applicable.
- **Reliability**: `prove -r t/` green (regression), and `backlog-manager validate --all` clean.

### Measurement (not pass/fail)

- **TC-7**: FR5(a) — Task 275 under the adoption condition.
  - **Given**: the recorded shas from
    [Task 275 measured](c-design-plan.md#task-275-measured-fr5a): parent `0dc151fc`, 275.1
    `ead017ff`, 275.3 `01aa9e21`.
  - **When**: D5's adoption condition is evaluated — does each subtask's `**Baseline Commit**`
    equal the parent's mark at the time?
  - **Then**: **the design predicts no adoption, and the reason matters more than the result.**
    The parent's mark never advanced past its baseline, because its own `a-`–`e-` phases run no
    changeset review, so 275.1's baseline (six days and several parent phases later) does not equal
    it. The parent's `f-` round was therefore its **first** disposition, `[baseline, now)` = 5522
    lines — the correct window. **The mechanism was right; it simply had nothing yet to credit.**
  - **The expectation was corrected during `c-`'s revision.** An earlier `e-` predicted a decline
    "because the chain has two gaps", which followed from a model that treated the parent-to-subtask
    span as a coverage gap to chain across. Under the adoption condition there is no chain and no
    gap — only a join that does or does not hold. Recording both so the measurement tests the
    *current* design rather than confirming a superseded one.
  - **A contrary result is a finding, not a failure** — it would mean the worked case was misread
    and `c-` needs correcting again.
  - **Bound**: no end trees exist yet, so this is evaluated against the *recorded* commit shas, not
    by building trees. Building them is the follow-on's work.

## Test Environment
### Setup Requirements
- The repository at this task's branch tip. No test database, no fixtures, no mock services.
- `cwf-markdown-reader`, `backlog-manager`, `cwf-manage` — all already present and hash-recorded.
- **No isolation concern**: nothing here writes outside the working tree, and no test touches the
  live scratch directory.

### Automation
- TC-1 to TC-6 are single commands or single reads; they run in `g-` and are re-runnable by
  anyone from the recorded citations.
- No CI integration: this project has no CI, and `prove -r t/` plus `cwf-manage validate` are the
  gates.
- **`prove -r t/` runs bare** — `PERL5OPT=-CDSLA` is already in the settings env.

## Validation Criteria
- [ ] TC-1 to TC-6 pass.
- [ ] TC-7 measured and recorded, with the design confirmed or a finding raised.
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` clean.
- [ ] `backlog-manager validate --all` clean.
- [ ] `g-testing-exec.md` cites, per (D) requirement, where its artefact is — AC1's second
      conjunct, which is what makes AC1 checkable by someone who was not in this session.

## Decomposition Check
- [ ] **Time**: >1 week? — No; seven cases, six of them a single command or read.
- [ ] **People**: >2 people? — No.
- [ ] **Complexity**: 3+ distinct concerns? — No; artefact presence, integrity, one measurement.
- [ ] **Risk**: high-risk components needing isolation? — No.
- [ ] **Independence**: can parts be worked separately? — No.

**Verdict**: 0 of 5. Do not decompose.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed in `g-`. TC-1 through TC-6 passed; TC-7 was a measurement, not a pass/fail, and had
to be **re-derived in Pass 2** because Pass 1's derivation rested on two claims about the
review mechanism that turned out to be false. The corrected derivation produced the task's
structural D5 finding. Non-functional criteria met; `prove -r t/` green (113 files, 2239
tests) on every run.

## Lessons Learned
- **A measurement test case is only as good as the premises behind its derivation.** TC-7
  was specified correctly and executed correctly, and still produced a wrong answer twice
  over, because the frame it was derived within was wrong. A test plan cannot check its own
  premises; that check came from the owner's questions.
- Making TC-7 explicitly *not* pass/fail was right. Had it carried a verdict, Pass 1's wrong
  derivation would have been recorded as a PASS and would have been much harder to withdraw.
- This file uses the retired `§ "Heading"` citation form in places. Left as written; the
  regression is recorded in `j-`.
