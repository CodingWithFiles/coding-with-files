# Align template-version headers in tasks 27-29 - Testing Plan
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.1
- **Review Anchor**: d5864a7ffa38100c3e259ebc551857b377873f53

## Goal
Define test strategy and validation approach for Align template-version headers in tasks 27-29.

## Test Strategy

The task has two subjects and they need different treatment, which is the whole shape of
this plan:

- **The eighteen rewritten files** are frozen historical records. They get **verification**
  — measured before and after, by a reader other than the one that wrote them — and no
  permanent test. A regression guard over them would protect against an edit nobody will
  make.
- **`detect_format`'s mismatch warning** is live code that this change strips of its last
  three live triggers. It gets **the one permanent test in this task**, and that test must
  be seen to fail before it is trusted.

### Test Levels

- **Unit (permanent)**: S7 in `t/task-reference-template-version.t` — `detect_format`'s
  warning behaviour over seven existing fixtures. The only test added.
- **Integration (one-off, evidenced)**: shipped helpers that reach the warning through
  `detect_format` — `context-manager hierarchy`, `task-context-inference` — run against
  the real tree and compared against pre-edit captures.
- **Changeset verification (one-off, evidenced)**: git-level assertions on the shape of
  what changed.
- **Regression**: `prove -r t/` in full, three times — before the edits, after the
  inverted-expectation demonstration, and at close.

### Coverage Targets

No percentage target, and that is deliberate rather than an omission: the change is
eighteen one-line data edits plus one test amendment, so a coverage ratio would measure
nothing. The targets are categorical:

- **100% of the eighteen files** verified changed, one line each, by count and by shape —
  within a **tree-wide** check of 19 entries, so that an accidental edit to any other
  tracked file is caught rather than merely unlooked-for.
- **Both directions of the warning** covered — three fixtures that must warn, four that
  must not. A test that only proves the warning fires would pass against a detector that
  warns unconditionally.
- **Every acceptance criterion** in `b-requirements-plan.md` mapped to at least one test
  case below, and every test case mapped back to one.

## Test Cases

### Functional

- **TC-1 — the eighteen headers read 2.1, and nothing else does** (AC1, FR1)
  - **Given**: tasks 27, 28 and 29 at baseline `3baff304`, carrying 18 anchored `2.0`
    headers and 6 anchored `2.1` headers
  - **When**: the eighteen `Edit` calls have been applied
  - **Then**: Grep over the three directories returns **24** matches for
    `^- \*\*Template Version\*\*: 2\.1$` and **0** for `^- \*\*Template Version\*\*: 2\.0$`.
    24, not 18 — six already read `2.1`. The anchors exclude the prose line at
    `implementation-guide/27-bugfix-standardise-script-naming/j-retrospective.md:156`,
    which is why the check is anchored rather than a bare string search.

- **TC-2 — the mismatch warning stops firing for these three** (AC2, FR2)
  - **Given**: the captured baseline, in which `context-manager hierarchy` emits three
    mismatch blocks on stderr (736 bytes, byte-identical across all three invocations
    because one call enumerates the whole tree)
  - **When**: `context-manager hierarchy 27|28|29` and `task-context-inference` are
    re-run with stdout and stderr captured separately
  - **Then**: each `hierarchy` stdout **diffed against its baseline differs in the
    `Format:` line only** (`v2.0` → `v2.1`) — not merely "contains `Format: v2.1`", which
    a truncated capture satisfies; every captured stderr is empty of `Version mismatch`;
    all six `status-*.stderr` are **empty** (474/520/478 bytes at baseline, the per-task
    evidence AC2 turns on, distinct from `hierarchy`'s shared 736); and
    `task-context-inference` still exits **1**, matching the manifest.
  - **Negative half**: a mismatch block naming a directory *other than* 27, 28 or 29 is a
    **report to the owner**, not a failure of this task — the assertion is tree-wide by
    construction.

- **TC-3 — the changeset is nineteen single-line edits tree-wide and nothing more**
  (AC3, FR3)
  - **Given**: the branch at baseline `3baff304`
  - **When**: one tree-wide `git diff --numstat -z 3baff304` excluding this task's own
    directory and `BACKLOG.md` (worktree form pre-commit; `3baff304..HEAD` post-commit)
  - **Then**: exactly **19 entries** — the 18 header files at `1 1` each **plus**
    `t/task-reference-template-version.t`, which Step 1 lands before the eighteen edits.
    **19, not 18**: the scoped count is 18, and comparing a scoped count against this
    tree-wide criterion would halt a correct change under the standing stop condition.
    Every `+`/`-` content line under the three directories matches
    `^[-+]- \*\*Template Version\*\*:`; and `git status --porcelain=v1 -z -uall` over
    those three directories shows no added file.

- **TC-4 — the detector is unmodified** (AC4, FR4)
  - **Given**: `.cwf/lib/CWF/TaskPath.pm` as at baseline
  - **When**: TC-3's tree-wide diff is read
  - **Then**: `.cwf/lib/CWF/TaskPath.pm` is **absent** from the entry list. This is not a
    separate command: `b-` FR4 deleted the dedicated per-path diff as a subset of the
    tree-wide check, which additionally catches an accidental edit to *any* other tracked
    file — a class the per-path form cannot see. The bare `git diff` form is doubly wrong
    here, going empty once anything is staged or committed.

- **TC-5 — the warning still fires for a genuine mismatch** (AC4, AC7, FR6) — *the
  permanent one*
  - **Given**: S7's fixture directories, each holding only `a-plan.md` (a 2.0 layout), one
    per case
  - **When**: `detect_format` is called on each, with warnings collected via the existing
    `warnings_from` helper (`t/workflowfiles-v21.t:23`)
  - **Then**: cases 1, 2 and 5 — where a `2.1` header is *read* from inside the
    `## Task Reference` section — each collect **5** warnings with `$warnings[0]` matching
    `/^WARNING: Version mismatch in \Q$dir\E$/`; cases 3, 4, 6 and 7 collect **0**.
  - **Why 5 and not 1**: `detect_format` emits five `warn` calls per mismatch
    (`.cwf/lib/CWF/TaskPath.pm:647-651`) and only the first matches `/Version mismatch/`.
    A filtered count would pass with four fifths of the diagnostic deleted.
  - **Why not exact text over all five**: three are advisory prose, and pinning their
    wording turns a later reword into a test failure — which is how a test becomes
    something people edit rather than read.
  - **Fixture dependency that must not be optimised away**: emission is gated by a
    once-per-path memo (`!$warned_mismatch{$full_path}++`,
    `.cwf/lib/CWF/TaskPath.pm:645-646`). The counts of 5 hold only because each case gets
    its own directory, and `detect_format` is called **once** per fixture — a second call
    on the same directory collects zero and fails in a way that reads as a detector bug.
    Consolidating the fixtures silently drops every expectation to 0.
  - **The subtest closes with `done_testing;`**, and its `plan tests =>` is deleted. The
    assertion set is asymmetric — three per firing case (return value, list length,
    first-line match) and two per silent one — so the true count is `3 * 3 + 2 * 4 = 17`
    and no multiplier of `@CASES` expresses it. A hard-coded plan would fail on a
    plan/actual mismatch at exactly TC-6, where a spurious failure is indistinguishable
    from the induced one.

- **TC-6 — TC-5 can fail** (AC7)
  - **Given**: the amended S7
  - **When**: one case's expected count is inverted and `prove -r t/` is run, with output
    captured to `…/task-278/baseline/prove-inverted.out` (the `baseline/` directory, which
    already exists — `after/` is not created until later, and shell redirection does not
    create intermediate directories)
  - **Then**: that case **fails**, with the failure text recorded in `g-testing-exec.md`;
    restoring the value returns the suite to green. **A pass under inversion blocks the
    change** — the assertion would be vacuous — and takes the stop condition: revert,
    preserve, escalate. It is not a result to explain.
  - **Why this is a test case and not a step**: S7's fixtures are temp directories
    independent of tasks 27–29, so the amended subtest passes identically before and after
    the eighteen edits. Without an observed failure, TC-5 is an assertion that has never
    been shown to discriminate anything.

- **TC-7 — behaviour either side of the change is compared, not assumed** (AC5, FR5)
  - **Given**: `…/task-278/baseline/` (both `status` forms per task, `hierarchy` ×3,
    `task-context-inference`, `validate` — stdout, stderr and exit status separated)
  - **When**: the identical set is re-run into `…/task-278/after/`
  - **Then**: every difference is **explained** in `g-testing-exec.md`. A difference in
    the status output is **expected**, not a regression: `status-aggregator-v2.0` applies
    v2.0 names to directories that have none, so the post-change numbers are the corrected
    ones.
  - **Stop condition** (blocks the change, per the standing rule in
    `d-implementation-plan.md`): output empty or malformed, an exit status differing from
    the manifest, or a phase reported absent that exists on disk → revert the three
    directories, preserve the baselines and the failing output, escalate.

- **TC-8 — integrity output is unchanged** (AC6)
  - **Given**: `baseline/validate.stdout`, 914 bytes, carrying five `WORKFLOW` reports
  - **When**: `cwf-manage validate` is re-run after the edits
  - **Then**: stdout **byte-identical**. Five reports is the expected count, not a problem
    to adjudicate — `cwf-manage` does not call `detect_format`, so none of those lines can
    move. Not "reports OK": that phrasing and the real output cannot both hold, and
    leaving the executor to decide at run time which counts is how integrity output gets
    waved through.

### Non-Functional

- **Performance**: no test. The change removes work; no budget was set in `b-`.
- **Security**: the FR4(a–e) categories are discharged by the changeset's shape rather
  than by a test — no command construction, no git-output parsing, no new executable, no
  environment-variable read. The one live category is FR4(e), pattern risk, and TC-1 and
  TC-3 are its checks. Scratch artefacts are written under the effective-UID-derived
  leaf created `0700`; S7's fixtures keep `File::Temp::tempdir(CLEANUP => 1)`, which is
  correct in a test and recorded in `b-`'s amended NFR4(d).
- **Reliability**: TC-7's stop condition is the test. The failure mode that matters is
  silent corruption of a merged historical record, and TC-3 is what would catch it.
- **Usability**: TC-2's empty stderr *is* the usability outcome — helper output that
  starts with its own output.

## Test Environment

### Setup

- Working tree on `bugfix/278-align-template-version-headers-in-tasks-27-29` at or after
  baseline `3baff304`; no other uncommitted work in the three task directories (the
  rollback path discards them wholesale).
- `…/task-278/baseline/` **already populated** — this is a prerequisite, not a step, and
  it cannot be recreated once the edits land. Confirm `manifest.txt` is present before
  touching anything.
- `…/task-278/after/` created `mkdir -m 0700 -p` before the first capture.
- Perl with core modules only. `Test::More`, as the existing suite uses.

### Automation

- `prove -r t/` is the runner; TC-5 and TC-6 live there and run on every future change.
- TC-1 through TC-4, TC-7 and TC-8 are one-off, agent-run, and evidenced by the captured
  files rather than by a transcript reading. Command output goes to a file under the
  scratch leaf and is asserted over with the Grep tool.
- No CI integration — the repo has none.

## Validation Criteria
- [ ] TC-1 – TC-8 all pass
- [ ] `prove -r t/` green at close, and TC-6's inversion observed failing beforehand
- [ ] Every AC in `b-requirements-plan.md` covered: AC1→TC-1, AC2→TC-2, AC3→TC-3,
      AC4→TC-4+TC-5, AC5→TC-7, AC6→TC-8, AC7→TC-5+TC-6
- [ ] Every difference between `baseline/` and `after/` explained in `g-testing-exec.md`,
      or the stop condition followed

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — no
- [ ] **People**: Does this need >2 people working on different parts? — no
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — two
- [ ] **Risk**: Are there high-risk components that need isolation? — no
- [ ] **Independence**: Can parts be worked on separately? — ordering binds (TC-5/TC-6
      before TC-1), so no

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 through TC-8 all PASS, plus TC-6b added during execution — the teeth check for the
`every case ran` guard, which was written in response to a review finding after this
plan closed and therefore had no planned case of its own. It fails as required
(`got: '3' expected: '7'`) when the loop is truncated.

Full suite: `Files=114, Tests=2281, Result: PASS`, captured to
`verify/prove-final.out`. TC-3's `56 13` is the test file's own diff; TC-6's `16`
predates the guard and is recorded as such.

## Lessons Learned
This plan's strongest requirement was TC-6: every assertion in S7 must be seen to fail
before it is trusted. It caught a defect — but only because a reviewer applied it to an
assertion the plan had never named. The rule was general; the plan's expression of it
was a per-case list, and a list does not cover what arrives later. A testing plan that
imposes a rule on a set of assertions should state the rule as well as the set.

`prove`'s `Tests=` counting only top-level results means a suite total is not evidence
about anything inside a subtest. Any future plan that wants to pin an assertion count
must pin it per file, or per subtest, and not at the suite total.
