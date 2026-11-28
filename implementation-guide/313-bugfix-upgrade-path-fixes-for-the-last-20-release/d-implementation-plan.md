# upgrade path fixes for the last 2.0 release - Implementation Plan
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Review Anchor**: 837f04701bd491d4ae1fe5be90a8421ff8dca3f3
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Do the f- half of b-/c-: the FR1 evidence table, the FR3 checks, and the rehearsal's
inputs (scratch source, built task, dry run, owner command lines), so g- can run
the two legs. Fix in f- whatever FR3 or the dry run finds wrong.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Efficient (scratch setup and a dry run) to buy Useful
  and Correct (a rehearsal whose stops are the runbook's, not the fixture's).
- **Expected size**: 0 lines of CwF code planned; fixes unknown until FR3 and the
  dry run run.
- **Existing code (from a-)**: see c-.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `f-implementation-exec.md` — the FR1 table, the FR3 results, the dry-run result.
- Only if FR3 or the dry run finds a defect: the file that owns the text
  (`INSTALL.md`, `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, `cwf-manage`), with
  a test for the fix and its `script-hashes.json` entry refreshed in the same commit.

### Supporting Changes
- Nothing else in the repository. Scratch only (c- D7):
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313/rehearsal/`.

## Implementation Steps
### Step 1: FR1 evidence table
- [ ] For each of a-'s five success criteria, name the subtask (313.1–313.3) and the
  test that shows it (file and subtest name, e.g.
  `t/cwf-manage-update-end-to-end.t` "Task 313.3 TC-5"), found from that subtask's
  g-. Its result is left `pending g-` and filled from g-'s full-suite run on the
  final tree, the only run FR1 accepts.
- [ ] Give each criterion that FR2 also shows a column for its AC2 step, left
  `pending g-`; criterion 1's row names the starts covered (two legs) and not
  covered (v1.1.x, file copy).
- [ ] A criterion with no test is written as "no evidence", not met.

### Step 2: FR3 checks
- [ ] List every remedy text that reaches the owner, by where it reaches them:
  - stdout and stderr of `migrate-v2.1-to-v2.2`: every `print`, `print STDERR`,
    `warn`, `die`, `tree_line` and `display` string, including `unsupported_text()`
    and `record_disposition`'s messages;
  - the migration record: each item's `options` text and the `not_counted` text;
  - `CWF::TaskState`'s closure-refusal route text that those options point to.

  Each entry names its source line. The dry run's actual output (Step 4) is checked
  against the list, so a printed remedy missing from it is added.
- [ ] Check each against the runbook (`INSTALL.md` § "Upgrading an existing install"
  steps 1–7 and § "Format v2.2: migrating phase files"): the step it names exists,
  and no remedy contradicts a step (for example, re-running `update` where step 3's
  failure says not to).
- [ ] Record each as agrees / disagrees; a disagreement is fixed in the file that
  owns the wrong text (b- NFR3), then the checks are re-run.

### Step 3: Scratch source
- [ ] Create `rehearsal/` under the task leaf with the shell form of the tmp-paths
  guard (`mkdir -m 0700 -p`, all literal); Perl code gets the leaf from
  `CWF::Common::scratch_dir(313)` and `mkdir 0700`s below it.
- [ ] `git clone` this repository to `rehearsal/src`.
- [ ] Record, from this repository, the commit shas of `v2.0.308^{commit}` and
  `687cfb17…` (full), and check `src/` gives the same with
  `rev-parse --verify '<ref>^{commit}'`.
- [ ] `rehearse-tip` is not set in f-: at the start of g-, and before each restart,
  `src/` is fetched and `rehearse-tip` set to the target. The target is the last
  commit on this branch that changes anything outside 313's own phase files
  (owner decision); commits after it may touch only
  `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/`.
- [ ] Record a control `git init`'s `git config --local --list` (c- D6).

### Step 4: Built task 900 and the dry run
- [ ] Write `rehearsal/build-900.pl` (scratch, not committed). It loads the tip's
  `t/lib` and `.cwf/lib`, writes files and makes its git repo with
  `CWFTest::Fixtures` (`write_file`, `create_git_repo`, `isolate_git`,
  `commit_all`), and models the phase files on `t/migrate-v21-to-v22.t`'s `wf` and
  `fixture` subs. It writes `implementation-guide/900-feature-rehearsal/` in v2.1
  form, every phase file carrying `Template Version: 2.1`: a Finished f- whose lens
  reads `error`; a Finished d- whose one plan round has every lens clean, its record
  from `CWF::TaskState::compose_round` with per-lens detail (as that test's "record
  converters" does), plus the report file it names; an open j-; the other phases
  Backlog.
- [ ] Each dry run uses a fresh throwaway repo, `rehearsal/dry-<n>/repo` (the
  `dry-<n>/` level made by `mkdir 0700` under `scratch_dir(313)`, the repo by
  `create_git_repo`), so no run reads an earlier run's migration record. In it,
  with the built task committed:
  - the tip's migration in report mode with `--base-dir` must show exactly one
    closure item (on f-) and the d- round listed for resealing;
  - `v2.0.308`'s `task-stack` and `cwf-manage validate`, taken from
    `git archive v2.0.308` into the repo's `.cwf/`, must accept `task-stack push 900`
    and report no violation the task causes. If they cannot run without a full
    install, the f- record says so and g-'s first `validate` is the check.
- [ ] The compare is tried once before g-: the agent installs the starting commit
  into a throwaway leg under `rehearsal/`, `update`s it to the tip and runs the
  compare at both points. If the sandbox refuses the install or `update`, the f-
  record says so and g-'s first compare is the check.
- [ ] Each unexpected item is classed before anything changes: the builder broke a
  shape `t/migrate-v21-to-v22.t` pins → fix the builder; the migration mishandled a
  pinned shape → a migration fix with a test (b- NFR3). The class goes in the f-
  record.

### Step 5: Owner command lines
- [ ] Write out, for g-, each owner step of c- D6 as short lines shown in chat (no
  script), each naming its absolute leg path:
  - the ref check (`git -C <abs>/src rev-parse --verify '<ref>^{commit}'`);
  - the git config and hooks check;
  - fetching `install.bash` by `git archive` of the verified commit from this
    repository, then the install with `CWF_SOURCE` and `CWF_REF` set;
  - the installed-code compare: extract the archive to a `mktemp -d`, run
    `diff -rq` per `CWF_PAIRS` pair with no `-x` (which matches basenames anywhere,
    so would skip shipped scripts such as `task-stack`), then drop only leg-side
    `Only in` lines for `.cwf/version` and the compared commit's own
    `install-manifest.json` `gitignore-entries` (read from the archive, never the
    leg; the same set `CWF::KeptPaths::runtime_matchers` uses, which includes
    `.cwf/.update.lock` and the logs). The agent expands that set into exact paths
    in the line it gives the owner, the one glob
    (`.cwf/tool-check/*/settings.local.json`) against the archive's own
    `.cwf/tool-check/*/` directories, and matches them in `diff -rq`'s
    `Only in <leg>/<dir>: <name>` form. Any other line stops the leg; a stop the list
    itself causes is fixed in the list and the leg restarts. It runs against
    the starting commit before `update`, and against `rehearse-tip^{commit}` (the
    tip's `CWF_PAIRS`) before every owner line after `update`, `--write` included;
  - `update rehearse-tip` with `CWF_SOURCE` set;
  - Leg A's closure reason commit and `--write`.
- [ ] Every owner git command (the install's commit, the closure reason's commit)
  carries `-c core.hooksPath=/dev/null`.
- [ ] Every owner git command that reads objects (the sha lookup and both
  `git archive` uses in this repository, the `rev-parse --verify` in `src/`) runs
  with `GIT_NO_REPLACE_OBJECTS=1`, and the owner's first line checks that
  `git for-each-ref refs/replace` prints nothing in this repository and in `src/`.
  The git config and hooks check covers `src/` as well as the legs.
- [ ] The ref check and the command that uses the ref (the install with `CWF_REF`,
  `update rehearse-tip`) are one `&&`-chained owner line, so the command runs only
  if the sha matches at that moment.
- [ ] A line that cannot be kept short enough to paste safely is split into several,
  not put in a script (owner instruction); the ref check and its use are never
  split apart.

## Test Coverage
**See e-testing-plan.md for complete test plan**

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

## Review: implementation

Run key: `a62a8f9887a1-1795822564`

### Improvements Review

**State**: no findings

Summary: last round's evidence-table fix is applied, and this round's changes replace hand-rolled scratch guards and a hand-kept runtime-file list with the existing library helper and the install manifest's own list, so nothing simpler remains to propose

### Misalignment Review

**State**: no findings

Summary: the rehearsal now takes Perl scratch directories from the library's scratch_dir helper and sets aside runtime files using the release manifest's own runtime-file list, so it reuses existing helpers and follows the scratch-path convention throughout

### Robustness Review

**State**: findings

Summary: the rehearsal's runtime-file drop list is first exercised on the owner's installs, so a wrong expansion of the tool-check glob costs a full two-leg restart; state the expansion source and run the compare in the dry run where the sandbox allows

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/implementation/a62a8f9887a1-1795822564/robustness.md`

### Security Review

**State**: findings

Summary: the replace-ref fix is applied, but the owner checks the scratch clone's tag on one line and the install or update re-resolves that agent-writable tag on a later line and runs its code unsandboxed, so a moved tag runs unchecked code; chain the check to its use

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/implementation/a62a8f9887a1-1795822564/security.md`

### Best-Practice Review

**State**: no findings

Summary: the rehearsal plan reuses the library's scratch-directory helper, takes the installed-code compare's set-aside list from the install manifest rather than a hand-kept copy, and checks the repos the session clones for git config and hooks, so it is consistent with the applicable sources

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps 1–5 done in f-. The dry runs found a builder defect, the step-2 gap and the lock
pop failure. Step 5's tool-check drop rule changed after dry-3.

## Lessons Learned
A dry run that repeats the real precondition (a refused update first) catches what a
clean-start dry run misses (dry-4 vs dry-5).
