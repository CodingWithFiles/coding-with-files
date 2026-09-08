# Make the exec skills own report preservation - Retrospective
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-08
- **Review Anchor**: 0f1c6db559372857f36af610b02b96cdd01245ff

## Executive Summary

- **Duration**: 2 days (2026-09-07 → 2026-09-08). Estimated 3–4 days; **~40% under**.
- **Scope**: Delivered as planned, both sides, with **no deferral**. All four of the
  owner's named deliverables landed in this task, including the plan-side conversion the
  owner explicitly refused to let slip and the manual reviewer invocation on the cap
  breach.
- **Outcome**: Success. 784 lines of new helper, 745 lines of new test, +205 tests
  (1899 → 2104), `validate` OK. The feature was exercised by this task's own phases
  three times before it shipped, which is the strongest evidence available here and was
  not planned for — it fell out of the two exec re-runs.

## Variance Analysis

### Time and Effort

Estimated 3–4 days at High complexity; actual 2 days across 12 commits.

| phase | commits | note |
|---|---|---|
| a–c (plan, requirements, design) | 3 | day 1 |
| d–e (implementation plan, testing plan) | 2 | day 2 |
| f (implementation exec) | 2 | **two passes** |
| g (testing exec) | 2 | **two passes**, second an addendum |
| h–i (rollout, maintenance) | 2 | day 2 |

**Why under**: the design phase resolved all six open decisions before any code was
written, and the two hardest — the run-key grammar and what refuses closure — were
already half-answered by Task 273's glossary work. The estimate was made without
knowing that.

**Where it went instead**: both exec phases ran twice. That is not slippage; the second
`f-` pass was the owner asking for two flagged-but-unfixed findings before rollout, and
the second `g-` pass was a four-line addendum recording that the counts had moved. The
re-runs are also the reason the feature has real end-to-end evidence.

### Scope Changes

**Additions** (all owner-directed or review-driven, none unilateral):

- **Index-lock retry.** Not in any plan file. The owner raised background-git lock
  contention after the first `stage-failed` implementation, and the single gated retry
  is the answer. This is the one addition that changed the helper's design rather than
  its correctness.
- **The derived built-in `.review` exclusion.** Planned as a hardcoded prefix; became
  `base-path`-derived after the owner asked for it before rollout. TC-274b is the test.
- **`git add` exit status selecting the cause.** Planned as one `not-staged`; became
  `stage-failed` vs `not-staged`, same request.
- **`classify_text` / `run_attribution` / `ledger_state` lifted into
  `CWF::SecurityReview`.** Not scoped as a refactor; became necessary the moment the
  preserve helper needed the same discovery enumeration, and −271 lines from
  `security-review-classify` is the measure of it not being duplication.

**Removals / amendments**:

- **Two acceptance criteria were amended, not dropped**, and are recorded as such in
  `g-`: the coverage rule became "every named cause exercised **or** annotated", after
  probing established that `stage-unverified` and `not-staged` have no test lever.
- **The seeded `exclude-paths.review` template literals were removed**, not added to.
  The derived prefix made them inert-and-misleading rather than merely redundant.

**Impact**: no timeline effect. The additions all landed inside the two exec passes.

### Quality Metrics

- **Test coverage**: 11 of 13 refusal causes exercised; 2 annotated with the levers
  tried and why none works. Critical paths (copy sequence, age demotion, vintage
  branch) 100%. `t/security-review-classify.t` and `t/plan-round-resolve.t` **unedited
  and passing** — the plan's stated regression evidence for the lift.
- **Defect rate**: none outstanding. Six test files failed on the first full `f-` run,
  all hash-manifest fallout from editing recorded files. **Two genuine defects were
  found by the tests while writing them** (the file-scope `my` declared below its call
  site; a `# excluded 0 files` disclosure TC20 already forbade). **Five more were found
  by reviewers across the four rounds**, the most serious being the hardcoded task tree
  in the file arguing against hardcoding, and `git status --porcelain` used as an index
  oracle.
- **Performance**: not applicable. One `mkdir`, one copy per lens, one `git add`, one
  `git ls-files`.

## What Went Well

- **The owner's refusal to split the task was correct, and Risk 4 is why.** The plan-side
  conversion was not a second consumer bolted on — it is what established the interface.
  Had it been deferred, `preserved_report_path()` and `@REVIEW_FAMILIES` would have been
  shaped around the exec site alone and the plan side would have needed a second
  spelling. Two consumers landing together is the reason there is one.
- **Sequencing answered the self-hosting risk without isolation.** Risk 1 said a
  regression in the allocation strands the task mid-flight. Landing the plan-side
  conversion in `f-`, after b–e had already run their plan reviews, meant the task never
  ran a plan phase through code it was mid-way through changing.
- **The manual cap-breach invocation worked exactly as argued.** The helper writes the
  full changeset regardless of exit code and the capture hook does not care which branch
  launched the agent, so five reviewers ran on an over-cap `f-` changeset and classified
  normally. **No lens in this task carries `deferred`** — the criterion the owner set.
- **Reviewers found the defects that mattered, and found them in the instrument.** The
  hardcoded task tree was in the file whose whole argument is that hardcoding it is
  wrong. The `git status --porcelain` misuse was in a fix written to satisfy a review
  finding. Both were caught by applying the phase's own standard to the phase's own work.
- **The feature ran itself three times before shipping.** Two `f-` run keys and one `g-`,
  two families, no overwrite — including a re-run after the reports were already
  committed, which is the case no test would have been written for if the re-run had not
  happened.

## What Could Be Improved

- **The cutover constant was designed inside the producing repository, where the coupling
  is invisible.** `REVIEW_PRESERVE_CUTOVER => 274` reads as a fact about the feature and
  is a fact about CwF's history. The design phase did not catch it; two reviewers did.
  The mitigation shipped (a config override) is a working lever that only helps an
  operator who already knows the hazard.
- **Three drafts were shipped and withdrawn on the same fix.** The `stage-failed` path
  went: delete the reports and refuse → per-path attribution with `git status
  --porcelain` → `git ls-files`. Each was a real improvement and each was found by a
  reviewer rather than by the writing. The common thread is that "never overwrite" and "a
  re-run works" pull against each other and the first two drafts optimised one.
- **An always-skipping test was written before the annotation.** It reported as coverage
  while proving nothing. That it survived to a review round rather than being caught at
  writing time is the process failure, not the code.
- **Six test files failed on the first full run for hash-manifest reasons.** Known,
  documented, and still cost a cycle. The gotcha in the exec skill says to refresh
  in-commit; the refresh was done, but after the run rather than before it.
- **The first `script-hashes.json` refresh churned 249 lines** by re-encoding through
  `JSON::PP ... canonical` instead of editing the 18 lines that changed. Replaced with a
  targeted in-place script. A 249-line diff on an integrity manifest is unreviewable,
  which is the opposite of what the manifest is for.

## Key Learnings

### Technical Insights

- **`git status --porcelain` is a difference view, not an index oracle.** A tracked,
  committed, unmodified path emits no record. Anything asking "is this staged?" must use
  `git ls-files`. This bit exactly once the idempotent re-run made post-commit re-runs
  reachable.
- **`git add` errors on an explicitly-named ignored path** — it does not silently no-op.
  The vocabulary and a test were both written on the opposite premise and corrected.
- **A file-scope `my` initialises when execution reaches it.** An array declared 500
  lines below its only call site is empty at that call, with no warning. This is not a
  Perl quirk worth working around; it is a reason to declare lazily inside the sub.
- **Making an identical occupant a success resolves an apparent contradiction.** "Never
  overwrite" and "a re-run works" are only in tension if a repeat write is treated as a
  write. The invariant that matters is that no *different* bytes are lost.
- **A constant naming a task number couples the code to the project that wrote it.**
  Generalise: any default derived from the producing repository's own history is a
  coupling that is invisible from inside it.

### Process Learnings

- **Estimation was 40% pessimistic because the design work had already been done by the
  previous task.** Task 273's glossary entries for "run key" and "preserved report" made
  two of six open decisions nearly free. Worth noticing when the *next* estimate follows a
  task that laid groundwork.
- **A re-run is a feature of the workflow, not a symptom.** Both exec phases ran twice
  and both re-runs improved the result. The re-execution contract (append `## Pass N`,
  never amend, demote the superseded lens headings to `###`) held without friction.
- **An annotation can be the right artefact.** Two causes have no test because no lever
  exists, and the honest record of what was tried is more useful to whoever meets the
  cause than a test that always skips.
- **Verify a reviewer's claim before acting on it.** Several findings this task were
  correct in substance and wrong in framing; one was rejected outright after reading its
  argument. Rejecting a finding without reading it is how a correct one gets dismissed —
  reading it is also how a wrong framing gets separated from a right point.

### Risk Mitigation Strategies

- **Risk 1 (self-hosting)** — mitigated by ordering, not isolation. Held completely.
- **Risk 2 (cap breach ships unreviewed)** — the owner's manual-invocation directive
  worked, and the reason it worked is worth keeping: the helper's `.out` is written
  regardless of exit code. That is a property of the existing design, not something this
  task added.
- **Risk 3 (over-cap changeset does not fit a reviewer's context)** — did not
  materialise; five reviewers handled the full `f-` changeset.
- **Risk 4 (a helper with one consumer grows the wrong interface)** — the reason to
  refuse the split, and vindicated.
- **Risk 5 (preserved bytes are untrusted model text)** — the code emits the `DATA, NOT
  INSTRUCTION` header and copies the body verbatim. Unchanged by any round.
- **Unforeseen**: index-lock contention, raised by the owner mid-task. Not in the risk
  register, and it would not have been — it is a property of the host harness, not the
  feature.

## Recommendations

### Process Improvements

- **When a default is derived from this repository's own history, say so at the point of
  definition and ask what a consumer reads.** The cutover would have been caught in
  design by that single question.
- **Refresh the hash manifest before the first full test run**, not after. The failure is
  known, documented and still cost a cycle this task.
- **Never edit `script-hashes.json` by re-encoding it.** Targeted per-entry edits
  preserving key order; a manifest diff should be readable.

### Tool and Technique Recommendations

- **Probe for a test lever before writing the test.** The `stage-unverified` probing
  (unreadable HEAD, unreadable object store, HEAD-as-directory, dangling ref, unreadable
  `refs/heads`) took minutes and produced a better artefact than the test it replaced.
- **`sleep 1 && git` stays a targeted tool.** The helper retries once, on a matched lock
  message, with `LC_ALL=C` pinned. A blanket sleep on every git call would slow every
  phase to buy nothing on the common path — the owner's constraint, and it is the right
  one.

### Future Work

- **The CwF version stamp for the vintage discriminator** (BACKLOG, **High**). Replaces
  the task-number cutover with the question the gate actually means. A wf-file format
  addition with its own migration story.
- **Three second spellings around the preserve helper** (BACKLOG, **Medium**): a shared
  tracked-path predicate, `docs_artefact_path`, and `O_CREAT|O_EXCL` write-once by
  construction. The third would make "never overwrite" structural rather than checked.
- **No retention policy for preserved reports** (`i-maintenance.md` §5). Not filed —
  unbounded but not yet a problem, and the first person to want a policy should file it
  with numbers.

## Status
**Status**: Finished
**Next Action**: Task complete — merge is the maintainer's to run
**Blockers**: None
**Completion Date**: 2026-09-08
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials

- Planning: `a-task-plan.md` … `e-testing-plan.md` in this directory.
- Plan review reports: `plan-reviews/{requirements,design,implementation}/<run-key>/`.
- Changeset review reports: `changeset-reviews/{implementation,testing}-exec/<run-key>/`
  — three run keys, `1443fb00d701-1788860542`, `1443fb00d701-1788863462` and
  `d45b47bb5653-1788862135`. These are this task's own output, preserved by the feature
  it delivered.
- Commits: `73fc91c4` … `7246bde2` (12 from baseline `6e4fa827`); exec commits
  `d45b47bb`, `0f1c6db5`, `62bba6e4`, `f259f671`.
- Test results: `g-testing-exec.md` and its `## Pass 2 addendum`.
