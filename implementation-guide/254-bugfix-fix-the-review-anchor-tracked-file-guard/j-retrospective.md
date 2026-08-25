# Fix the Review Anchor tracked-file guard - Retrospective
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-25
- **Review Anchor**: 0277de32d8351e0bf0d7cfc4c2bcf727655ce315

## Executive Summary
- **Duration**: ~70 minutes wall clock, `399130f` 14:43 → `51eb666` 15:52 (estimated 0.5
  days ≈ 4 h; variance −70%).
- **Scope**: As planned, plus one guard rework carried out during the *testing* phase
  rather than implementation — a deviation, recorded as one.
- **Outcome**: All five success criteria met. The mechanism Task 252 shipped fired for the
  first time on any host, during this task's own checkpoints. Suite 1,471 tests green,
  `cwf-manage validate` OK. Seven backlog entries recorded, two of them `Very High` and
  both found *by* the diagnostic this task added.

The bug: `cwf-checkpoint-commit`'s `record_review_anchor` refused to write into an
already-tracked wf file. Because a task's a-phase checkpoint commits the whole template
set at once, every later file is tracked before it has an anchor, so the refusal fired on
every phase of every task. The guard was testing *trackedness* as a proxy for two
different facts, and was false for both.

## Variance Analysis
### Time and Effort
- **Estimated**: 0.5 days total, no per-phase split given (the plan treated it as one
  guard condition, one test file, one diagnostic).
- **Actual**, from checkpoint timestamps:
  - Planning (a): 14:43
  - Design (c): +8 min
  - Implementation plan (d): +9 min
  - Testing plan (e): +1 min
  - Implementation exec (f): +31 min (includes the five-lens review round)
  - Testing exec (g): +16 min (includes the two-reviewer round and the guard rework)
  - Backlog recording: +3 min
- **Variance**: −70% against estimate. The estimate was for the *diagnosis and fix*, which
  was accurate — the fix is a dozen lines. What the estimate did not price was that the
  review rounds would change the fix's shape twice, and that the second change would land
  in the testing phase. That work took roughly as long as everything before it.

### Scope Changes
- **Additions**:
  - **`%ANCHORABLE` rework, during `g-`.** The security changeset reviewer found that the
    `f-` form used `status_is_valid` (reads the project's configured `status-values`) for
    one term and `status_is_terminal` (hardcodes three names) for another — **two sources
    that can disagree**. A consumer renaming its terminal states to `Done`/`Closed` passes
    both tests and gets an anchor written into a phase that has ended, which is the
    narrowing the guard exists to prevent. Invisible in this repo because its config
    happens to list exactly the eight defaults. Collapsed to one allowlist against one
    source; the result is *smaller* than what preceded it.
  - **`opendir`/`readdir` at both phase-file call sites.** `File::Glob` word-splits on
    whitespace, so a checkout path containing a space makes `glob()` return a truncated
    non-path and the `== 1` guard pass on it. Verified by the reviewer rather than
    asserted; the same fix already existed in `CWF::Validate::Hooks`.
  - **A mutation check** (`g-`), added because five new outcome lines had shipped
    untested — the same defect *shape* as the bug under repair.
- **Removals**:
  - **The whitespace test could not be written.** Measured under identical fixtures: a
    task dir `1-feature-do a thing` fails with `invalid identifier`, and a repo at
    `<tmp>/my dir/repo` fails with `cannot enumerate tasks (not in a CWF repo?)` — CwF's
    task resolution refuses whitespace paths long before the glob is reached. The
    `opendir` change stays as hardening and is explicitly **not** claimed as tested. The
    resolution failure is filed `Very High`.
  - **Two failure paths deferred, named in `e-`**: `rev-parse` failing immediately after a
    good commit (needs a `git` shim on `PATH`), and `anchor_set` dying on a missing
    `## Task Reference`.
- **Impact**: The additions are why the task ran two review rounds' worth of rework on a
  fix that was correct in outline from `c-`. Each was a real defect; none was scope creep.

### Quality Metrics
- **Test Coverage** (cases, not percent — per `e-`, because a line-coverage figure was the
  misleading signal that let Task 252 ship): every row of the `c-` guard truth table now
  has a subtest; rows 3a, 2 and 3b had none before. Outcome lines: 9 asserted, 1 pinned as
  deliberately silent, 2 deferred, plus a thirteenth that cannot fire and is labelled a
  contract guard.
- **Defect Rate**: 6 defects found during the task — 1 by the reproduction test, 4 by
  changeset reviewers (config divergence, `File::Glob`, the `capture_git` duplicate, the
  coverage arithmetic), 1 by the new diagnostic firing on this task's own `f-` file. **The
  suite caught one of six.**
- **Mutation check**: 6 of 6 neutered outcome lines turned the pinning subtest red. No
  vacuous assertions.
- **Regression**: `prove -r t/` — 90 files, 1,471 tests, all successful (1,467 before;
  +4 subtests, net of a removed one). `cwf-manage validate`: `[CWF] validate: OK`.

## What Went Well
- **The live proof worked as designed, and then exceeded it.** `c-`→`d-` (`4cd02b1`) and
  `d-`→`e-` (`0277de3`) were the mechanism's first firings on any host. Then the `f-` run
  caught a defect *in `f-` itself*: the checkpoint said `(inherited from f-)` rather than
  `(this phase's checkpoint)`, because the five review sections had been written as `###`
  nested under a parent when `review_complete` reads top-level `##`. Under the old helper
  that run would have been silent. D2's argument — "a healthy run and a stalled one look
  identical" — was tested against a real case within minutes of shipping.
- **`e-`'s insistence on cases over percentages** kept the coverage report honest enough
  that the best-practice reviewer could find its arithmetic wrong. A percentage would have
  had nothing to check.
- **The reproduction mirrored the real shape** (all templates committed at the a-phase)
  rather than a convenient one. Risk 1 in `a-` named exactly the failure that produced this
  task, and the mitigation held.
- **Success criterion 2 held under two rewrites.** Term 1 (write-once) survived both
  reshapes untouched; the re-checkpoint ordering never regressed.
- **The final guard is simpler than the plan's.** Two predicates over two sources collapsed
  to one allowlist over one. Review made the code smaller.

## What Could Be Improved
- **Production code changed during the testing phase.** The `%ANCHORABLE` rework is
  implementation work done in `g-`. Correct to do — the finding was real and holding it
  would have shipped a narrowing hole — but it is a phase-boundary breach and is recorded
  as a deviation rather than smoothed over.
- **Five outcome lines shipped from `f-` untested.** This task exists because a mechanism
  shipped with no observable failure signal; adding five new *unasserted* signals in the
  fix is the same shape of mistake, one layer up. The mutation check was written after the
  fact to prove the retro-fitted assertions were not vacuous.
- **The `f-` review sections were mis-nested**, and only the new diagnostic caught it.
  Nothing in the exec skill or the template states that `review_complete` reads top-level
  `##`. A structural requirement is enforced by a function nobody reading the skill would
  know to consult.
- **Reviewer scaffolding was left in the project root again** — `t.pl`, `t2.pl`, `gt/`,
  `g test/`. Nothing committed them (both checkpoints staged explicit paths), but
  `cwf-checkpoint-commit` commits the index with **no pathspec**, so a single `git add -A`
  would have swept in two executable scripts. `rm` was refused by the sandbox classifier,
  so they remained on disk through both exec phases. This is the second occurrence; Task
  252's design review produced commit `018751c` the same way.
- **The estimate priced the fix, not the review rounds.** For a task whose whole subject is
  "a check that silently did nothing", the review rounds were where the value was, and they
  were unbudgeted.

## Key Learnings
### Technical Insights
- **A proxy that is false for every input is indistinguishable from a working check.**
  `git ls-files` returning non-empty was standing in for "this file has already been
  anchored" and for "this phase has already ended". It answered neither, always, and
  nothing went red for a whole task.
- **Two predicates drawn from two sources will diverge on somebody's host.**
  `status_is_valid` reads project config; `status_is_terminal` hardcodes. Both true is not
  the same as safe. An allowlist tested against one source is both smaller and stronger.
- **`File::Glob` word-splits.** `glob("$dir/$letter-*.md")` on a path containing a space
  returns truncated non-paths, and a `== 1` count guard passes on one of them. The fix
  (`opendir`/`readdir`) already existed in this codebase for the same reason — the finding
  was that a second call site had never been given it.
- **Fail-wide is a direction, not a property.** One case in this function does not fail
  wide: a successor whose *authored* content is already committed gets `HEAD` and starts
  its window after its own markdown. Bounded to that markdown, because the advance is
  separately gated on `review_complete`. Written into the code as an accepted residual, not
  concealed by a comment claiming the function never narrows.

### Process Learnings
- **A diagnostic's first job is to distinguish two silences.** Before this task, "anchor
  advanced" and "anchor stalled" both printed nothing. Naming the sha's source
  (`this phase's checkpoint` vs `inherited from <phase>`) cost one string and immediately
  found two defects — one in `f-`, one structural (the phase-blind lens denominator).
- **Adding an unasserted signal to fix an unasserted signal.** The lesson generalises: when
  the bug is "no evidence was produced", the fix's own evidence needs asserting in the same
  phase, not the next one.
- **Mutation checking is cheap when a fix has no natural red state.** Assertions added
  *after* a fix lands have never been observed to fail. Neutering each outcome line one at
  a time and confirming the pinning subtest goes red took minutes and converted six
  assertions from plausible to demonstrated.
- **Two review rounds changed the fix twice, and both times made it smaller.** The
  reviewers are not a tax on a correct plan; on this task they were where correctness was
  established.

### Risk Mitigation Strategies
- **Risk 1 (fix passes tests, still inert) — mitigation held.** The plan required the
  reproduction to mirror the real shape *and* required this task's own checkpoints to be
  observed carrying anchors. The second half is what caught the `f-` mis-nesting; a test
  suite alone would have stayed green.
- **Risk 2 (a re-run overwrites an anchor with a later sha) — pinned and never
  regressed.** Term 1 is write-once and survived both reshapes. The re-checkpoint after
  fixing `f-` hit it correctly in production.
- **Risk 3 (this task's own a-phase reproduces the bug on itself) — accepted knowingly and
  correctly.** `c-`/`d-`/`e-` reviewed against the wide window, exactly as predicted, and
  that was not misread as the fix failing.
- **Unexpected risk: an integrity gate that only the diagnostic can see.** The lens
  denominator defect fails *wide*, so no test goes red and no gate fires. It was invisible
  until this task added the line that names the sha's source. Mechanisms whose only failure
  direction is "wider than needed" need a reporting line, because they will never announce
  themselves.

## Recommendations
### Process Improvements
- **When a phase adds an outcome line, assert it in that same phase.** The `f-`→`g-` gap
  here is the whole task's subject repeated in miniature.
- **State the structural contract where the author will read it.** `review_complete` reads
  top-level `## <Lens> Review`; the exec skills and the templates say nothing about
  heading depth. Either the skill states it or the template carries the headings.
- **Budget review rounds separately from the fix.** On defect tasks whose subject is a
  silent failure, the reviews are the work.

### Tool and Technique Recommendations
- **Mutation checking for retro-fitted assertions** — worth standardising as a `g-` step
  whenever assertions are added after the code they cover already passes.
- **`opendir`/`readdir` over `glob`** for any path built from a directory the user chose.
  This is now the second site; a third makes it a convention.
- **Reviewer scratch discipline belongs in `cwf-agent-shared-rules.md`**, not in each
  reviewer's prompt. Two occurrences, two different agent types.

### Future Work
Seven entries recorded on `BACKLOG.md` during this task:

| Priority | Entry |
|---|---|
| Very High | Review-lens denominator is phase-blind, so `review_complete` is always false for testing-exec |
| Very High | CWF fails to resolve tasks under a repo path containing whitespace |
| High | Reviewer agents write experiment scaffolding into the project root |
| High | Move markdown-target references to markdown links |
| Medium | Review anchor can start a phase window after that phase's own committed content |
| Medium | Unrecognised task type falls back to the feature phase set silently |
| Medium | `plan-mechanical-check` flags every conforming `path:line` citation as a missing path |

Carried forward unresolved:
- **`resolve_head_sha` shells out via backticks.** Recorded during review, not changed —
  the shared resolver was adopted precisely because it is the one already unit-tested.
- **The improvements reviewer's objection to the markdown-links entry** — it re-derives
  scope two existing entries already measure, and the three disagree on whether
  `implementation-guide/**` is in scope. The wording is the owner's; folding it in is an
  owner decision. **Not acted on.**

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-08-25
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`,
  `e-testing-plan.md`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Plan reviews: `plan-reviews/design/9cdaf0e86f16/`, `plan-reviews/implementation/125fbfd3f563/`
- Checkpoints: preserved on `checkpoints/254-fix-the-review-anchor-tracked-file-guard`
- Baseline: `34d70272f3763091a0043db8b2bbb6de5cea3ee3` (Task 253, `v1.1.253`)
