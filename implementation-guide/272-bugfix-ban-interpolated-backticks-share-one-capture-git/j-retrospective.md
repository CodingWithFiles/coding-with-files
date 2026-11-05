# Ban interpolated backticks, share one capture_git - Retrospective
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-07
- **Review Anchor**: 5dd3a08c9501811a87e5fb223589075a7049aefa

## Executive Summary
- **Duration**: 1 day (2026-09-06 12:38 → 2026-09-07); no calendar estimate was
  recorded at planning time, so the variance below is measured in rework rather
  than days.
- **Scope**: All four planned milestones delivered — one `capture_git` in
  `CWF::Common` with signal-aware status decoding, the interpolating call sites
  converted, the forked copies retired, and a `PerlConventions` detector (ROW 7)
  that refuses a new interpolating capture. Two in-flight amendments widened it:
  the name `git_capture` was retired outright rather than aliased, and TC-31 was
  added to hold that retirement.
- **Outcome**: Success on the deliverable. `prove -r t/` green (106 files, 1971
  tests, up from 1936 at Task 271's close); `cwf-manage validate` OK. The process
  around it was **not** a success, and this retrospective is written primarily to
  record that — see [Process failure — what NOT to do](#process-failure--what-not-to-do).

## Process failure — what NOT to do

This is the part of the task worth carrying forward. Three separate failures, the
first two of which are the same mistake wearing different clothes: **inventing a
shape instead of using the helper that owns it.**

### 1. Hand-rolled the `f`-phase checkpoint commit

`f-implementation-exec` was closed with a hand-written `git commit` through the
`cwf-git` wrapper instead of `cwf-checkpoint-commit <task-path> f "<why>"`.

The commit itself looked fine. What was missing was invisible: `cwf-checkpoint-commit`
is what writes the **next** phase's `**Review Anchor**`. Without it, anchor resolution
in `security-review-changeset` fell through to step 2 — the `a-task-plan.md` baseline —
and the `g` changeset was computed against the start of the task rather than against
`f`'s tip. Consequences, in order:

1. The changeset widened from "this phase's new test files" to the whole task.
2. It breached the production-line review cap, so the helper exited 2.
3. Under the over-cap contract the **code** portion was deferred and only the docs
   were reviewed — meaning `g`'s own new test code, the actual subject of the phase,
   was the one thing not reviewed.
4. The whole `g` review round had to be re-run after the anchor was repaired.

Every one of those steps is a correct, documented behaviour of the system. None of
them was a bug. The system did exactly what the missing anchor told it to.

### 2. Invented the wf-file heading structure

Both `f-` and `g-` were written with the lens sections as `### Security Review`,
`### Improvements Review`, … nested under a self-invented `## Changeset Review —
<phase>` umbrella. The skill text gives them as `##`, at the top level, explicitly.

`CWF::TaskState` matches `^## (.+?) Review$` for exec phases (`TaskState.pm:1839`).
At `###` the headings match nothing, so **every `**State**:` line in both files was
invisible** and both phases read as having produced no review evidence at all —
after five reviewers and then two had actually run and reported.

Nothing surfaced this. It was caught only because the Task 267 closure gate refused
to close `g` (a round in which no lens recorded a terminal state), which is a gate
added for an entirely different reason and caught this by luck of overlap.

**The common shape of 1 and 2**: both failures are *silent*, both make the record
read as **less** reviewed than reality, and both were introduced by improvising a
structure the skill already specified. A wf step file is not prose with decorative
headings; it is a parsed artefact, and the CwF helpers exist because the contracts
they encode are not visible in the file they produce.

### 3. Destroyed five reviewer reports from a test

Separate error, different root cause, recorded here so it is not folded into the
lesson above. The first draft of TC-26 invoked the real
`.cwf/scripts/command-helpers/security-review-changeset` against a stub git in order
to observe its adapter behaviour. That helper owns the changeset-family **run
boundary**: it sweeps the current phase's `<reviewer>-review-output-<phase>.out`
files and rewrites `<scratch-parent>/changeset-review-run`. There is no scratch-dir
override. All five `*-review-output-implementation-exec.out` reports were deleted,
unrecoverably.

The lesson is not about wf helpers, it is about test isolation: **a test must not
invoke a helper that owns global run state**, and "it is read-only from where I am
standing" is not a determination to make by inspection. TC-26/27 were rewritten to
assert on the helper's *source* — extracting the adapter sub bodies and checking
their shape — without executing it. A BACKLOG entry now records the hazard so the
next person to reach for that helper in a test finds a warning first.

### What was fixed in-flight

- `cwf-git` was rewritten as a genuinely read-only wrapper: a three-tier allowlist
  (`%ALWAYS_READ` / `%LIST_ONLY` / `%TRAP`), refusal of any leading global option
  (`-c` alias injection, a second `-C` retarget), exit 2, and a refusal message that
  names `cwf-checkpoint-commit` as the right path. The wrapper exists to *skip* a
  permission prompt, so every subcommand reachable through it is one the harness
  never gets to ask about — fine for reads, wrong for writes. It is a guard, not a
  boundary: `git commit` from the repo root still works for a caller who means it.
- The `###`→`##` correction rides in `g`'s commit rather than `f`'s, because `g`'s
  anchor names `f`'s sha. `f`'s own checkpoint therefore still holds the broken
  headings. Accepted deliberately rather than rewritten.
- The lesson is recorded outside this task as a durable memory
  (`feedback-wf-helpers-not-hand-rolled`).

## Variance Analysis
### Time and Effort
- **Estimated**: No per-phase day estimates were recorded in `a-task-plan.md`; the
  plan estimated in milestones, not duration. Recording the absence rather than
  back-filling numbers that were never committed to.
- **Actual** (from checkpoint commit timestamps):
  - Planning (a): 12:38
  - Requirements (b): 13:02 (+24m)
  - Design (c): 14:51 (+1h49m)
  - Implementation plan (d): 15:07 (+16m)
  - Testing plan (e): 15:09 (+2m)
  - Plan amendments (wedges): 20:33–20:34
  - Implementation exec (f): 21:24
  - Testing exec (g): 21:47
  - Retrospective (j): next day
- **Variance**: The gap between `e` (15:09) and the amendment wedges (20:33) is the
  implementation work itself plus one wasted reviewer round. The re-run of the `g`
  review is the single largest identifiable waste in the task, and it is entirely
  attributable to the missing Review Anchor.

### Scope Changes
- **Additions**:
  - *Retire the name `git_capture` outright* (wedge commit `29eee6ea`) — the plan
    proposed keeping it as a delegating alias. Two names for one function is the
    condition the task existed to remove; a compatibility shim for an internal
    project-private helper with a countable set of callers is cost without a payer.
  - *TC-31* (wedge commit `fc5d221e`) — a sweep asserting the retired names appear
    nowhere under `.cwf/` or `t/`, so the retirement above is held by a test rather
    than by the diff that performed it.
  - *`GIT_CONFIG_PARAMETERS` added to `@GIT_ENV_SCRUB`* — raised by the security
    reviewer, verified independently before accepting: it sets `diff.external`,
    whose stdout becomes the diff, and that path is reachable through
    `security-review-changeset`. Fixed with a control test. The gap was inherited
    verbatim from `plan-round-resolve`'s existing scrub list, which is exactly how
    a copied idiom propagates a hole.
  - *`cwf-git` hardening* — out-of-repo, user-initiated mid-task, driven by failure 1.
- **Removals**: none. Nothing planned was descoped.
- **Impact**: The two amendments were small and both reduced the surface. Neither
  contributed to the process failure; they were handled correctly, as plan
  amendments with their own commits.

### Quality Metrics
- **Test Coverage**: `prove -r t/` — 106 files, 1971 tests, all passing (1936 at
  Task 271's close, so +35). Two new files: `t/capture-git-migration.t` (TC-15/16/17/
  8/30/31) and `t/security-review-changeset-adapters.t` (TC-26/27).
- **Defect Rate**: Zero defects escaping to the gate. Six defects found and fixed
  *within* the task, four of them in the test code rather than the production code —
  see Technical Insights.
- **Performance**: Not a performance task; no targets set, none measured.

## What Went Well
- The detector (ROW 7) landed with **no grandfathered sites**: the probe went 3→0
  with no file-keyed exemption for a pre-existing call. The two `-z` exemptions that
  do exist are call-site-granular — keyed on file *and* call text — so they cannot
  quietly cover a new call added to the same file later.
- The security reviewer's `GIT_CONFIG_PARAMETERS` finding was correct, non-obvious,
  and reached a real exploitation path. Verifying it independently before accepting
  it was the right handling, and cost little.
- The closure gate (Task 267) earned its keep. It is the only thing that caught the
  `###` heading failure, and it caught it by refusing to close rather than by
  reporting a warning nobody would have read.
- Amendments were handled as amendments — plan file updated, own commit, own
  rationale — rather than silently absorbed into the exec diff.
- The `cwf-git` rewrite closed a real hole the moment it was noticed, rather than
  being recorded as a backlog item for later.

## What Could Be Improved
- **Do not improvise a wf file's structure.** Covered in full above. The single
  highest-value change to how this task was run.
- **Do not hand-roll a checkpoint commit.** Same.
- **Test fixtures reproduced the very defect under test.** The first fixtures used
  `run_quiet(...) == 0`, which decodes status as `$? >> 8` — the exact bug the task
  exists to fix. Worst at TC-30, where the fixture's decoding *was* the assertion,
  so the test could have passed for the wrong reason. Replaced with
  `CWFTest::Fixtures::create_git_repo` and an explicit `POSIX::WIFEXITED` check.
- **Two fail-open tests shipped in draft.** TC-15's sentinel path was cwd-relative
  (so its only AC1 assertion could pass vacuously) and TC-26 used `plan skip_all`
  with no assertion that the helper exits 1. Both were caught in self-review, but
  both are the same class: a test that cannot fail is worse than no test, because it
  reports coverage that does not exist.
- **Over-retired a BACKLOG item.** Retiring "security-review-changeset captures git
  with none of the hardening…" claimed the `.gitattributes` route was closed when
  only the environment half was. Reversed: the CHANGELOG block was removed and a
  narrowed entry re-added. A backlog entry covering two routes is not retired by
  closing one.

## Key Learnings
### Technical Insights
- `$? >> 8` is 0 for a signal-killed child, which makes "died on SIGPIPE" and
  "exited clean" the same value. `POSIX::WIFEXITED` / `WEXITSTATUS` is the only
  correct decoding, and the distinction has to survive the *return contract* too —
  hence `-2` for a signalled or unlaunchable child, which no exit status can collide
  with.
- A duplicated idiom duplicates its holes. Three copies of the capture idiom meant
  the `GIT_CONFIG_PARAMETERS` gap existed in all of them, and consolidating was what
  made a single fix possible. This is the concrete case for "reuse over duplication"
  being a correctness argument, not just a maintenance one.
- Scrubbing `GIT_CONFIG_*` needs both the fixed names **and** the indexed pair
  (`GIT_CONFIG_KEY_<n>` / `GIT_CONFIG_VALUE_<n>`), which is a `grep` over `%ENV`
  rather than a list — a list cannot express an unbounded family.
- Regex detectors need their own blind-spot review. The sigil class initially missed
  `${name}` because `\{` was not in the character class; the `-z` arm needed nested-
  brace tolerance to survive an options hash. Both found by probing the detector
  against constructed inputs, not by reading it.

### Process Learnings
- **The helpers encode contracts that are invisible in their output.** A hand-written
  commit and a `cwf-checkpoint-commit` commit look identical in `git log`. The
  difference is a `**Review Anchor**` line in the next phase's file, and its absence
  has no symptom until a changeset silently widens two phases later. This is the
  general form of the lesson, and it applies to every CwF helper, not just this one.
- **Silent failures that read as "less reviewed" are still failures.** Both the
  anchor loss and the heading error erred in the safe direction — nothing was
  wrongly marked clean. But a phase's review summaries never reach the next phase's
  reviewers, and the anchor never advances, so the safe-direction error compounds
  into a real loss of coverage.
- **A gate added for one reason caught a failure from another.** Worth noting as an
  argument for gates that refuse rather than warn: the warning form of the closure
  gate would have been ignored.
- **"Read-only from where I am standing" is not a determination.** The
  `security-review-changeset` destruction came from reasoning about what a helper
  does to *my* inputs rather than what it owns globally.

### Risk Mitigation Strategies
- Verifying a reviewer finding independently before accepting it worked well, and is
  cheap when the finding names a concrete mechanism (`diff.external`) that can be
  tested with a control.
- The most valuable early warning available in this workflow is a phase that reports
  as *less* complete than you believe it to be. That signal was present and was
  initially read as a display problem rather than a parse failure.

## Recommendations
### Process Improvements
- Close every phase with `cwf-checkpoint-commit`. No exceptions, and no hand-rolled
  equivalent — the commit is the smaller half of what it does.
- Copy lens heading and `**State**:` / `Report:` shapes from the skill text verbatim.
  If a wf file appears to need a structure the skill does not describe, that is a
  signal to re-read the skill, not to invent one.
- After writing an exec wf file, confirm the phase reads as reviewed before
  committing. `workflow-manager status <num> --workflow` is the check; a phase that
  reads unreviewed after a review round has run is a parse failure, not a display
  quirk.
- Never invoke a run-boundary-owning helper from a test.

### Tool and Technique Recommendations
- `cwf-git` is now read-only and should stay that way; it is the wrapper that skips
  the permission prompt, so it must not also be the quiet path to a write.
- Probe a new detector against constructed positive and negative inputs before
  trusting a clean sweep. Both detector blind spots in this task were found that way
  and neither would have been found by reading.
- Prefer `CWFTest::Fixtures::create_git_repo` over a local git helper in new tests;
  the local helpers are where status-decoding bugs keep reappearing.

### Future Work
Recorded in BACKLOG (see Step 8 entries) and summarised here:
- `task-workflow.d/delete`'s four `branch_exists` caller dispositions are untested.
- `capture_git`'s `$code == -1` (fork failure) path is untested — core Perl cannot
  set `RLIMIT_NPROC`, so there is no portable way to force it.
- `d-implementation-plan.md` still shows `split /\n/` in its code block and
  `c-design-plan.md` D7 still enumerates the scrub set without
  `GIT_CONFIG_PARAMETERS`. Both are plan documents describing what was *planned*;
  correcting them is a judgement call about whether plan files record intent or
  outcome, and is deliberately left open.
- `security-review-changeset`'s local adapter is an exact homonym of the shared
  `capture_git` — same name, different contract, in a file that does not use the
  shared one. A rename would remove a standing trap.
- Per-invocation git hardening (`--no-ext-diff`, `--no-textconv`, a pinned
  `core.attributesFile`) remains open: this task closed the environment route to
  `diff.external`, not the in-repo-config route.

## Status
**Status**: Finished
**Next Action**: Task complete — merge to main (human action)
**Blockers**: None identified
**Completion Date**: 2026-09-07
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` in this directory
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Phase checkpoints: `bf69a97f` (a), `d9761287` (b), `6cb964c0` (c), `77e7885a` (d),
  `ef96f394` (e), `1ad31066` (f), `5dd3a08c` (g); plan-amendment wedges `29eee6ea`,
  `fc5d221e`
- Reviewer reports: `changeset-reviews/` in this directory. The five
  `implementation-exec` reports were destroyed mid-task (see
  [Process failure](#process-failure--what-not-to-do), item 3) and are not recoverable.
- Test results: `prove -r t/` — 106 files, 1971 tests, all passing
