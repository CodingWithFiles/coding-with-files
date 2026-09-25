# task stack rule - Testing Plan
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.1
- **Review Anchor**: 687e5cf6d8617c7e6058bc2321744d79e60bc2b9

## Goal
Define test strategy and validation approach for task stack rule.

283's testing plan
(`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/e-testing-plan.md`
§ Test Cases) holds the stack rule's cases, TC-A to TC-H; 283.2 runs them. TC-D and
TC-I were 283.1's and passed there; TC-I is re-run unchanged as the check that D16's
refactor changes no install behaviour. This file adds TC-J to TC-M and the live
checks, TC-N for FR12 (owner decision at plan review) and the stranded cases.

## Test Strategy
### Test Levels
- **Unit**: `CWF::TaskStack` verdicts and writes; `task_is_terminal`; `hooks_state`.
- **Integration**: each helper as a subprocess against temp repos built with
  `CWFTest::Fixtures`.
- **System**: real git operations (git 2.43) firing the installed post-checkout part in
  a temp repo, with the dispatcher installed through `CWFTest::GitHooks`.
- **Acceptance**: the one-off and the merge gate on this repository, in a real session.

### Test Coverage Targets
- Every 283.2 acceptance case in b (283's FR1–FR7 cases, FR3a, FR11) and every NFR4
  and NFR5 case has a test.
- **Fail-first**: each ✱ case (283's and the ones below) is run against the unfixed
  code and shown red before its fix; g records each red run as its case is written
  (283.1's lesson: re-establishing fail-first afterwards cost a second pass).
- **Regression**: `prove -r t/` has no new failures (the known
  `t/backlog-roundtrip-live.t` failure is pre-existing).

## Test Cases
### Functional Test Cases
**From 283, cited** (283's `e-testing-plan.md` § Functional Test Cases; gist each):
- **TC-A** — the rule (`t/taskstack.t`): A1 ✱ every corruption class; A2 the empty
  forms; A3 valid chains; A4 out of step; A5 clean return; A6 ✱ inference on the
  snapshot gives `confidence: error` naming line 1.
- **TC-B** — create: B1 ✱, B2 ✱ refusals write nothing; B3 ✱ `sync` with no hook.
- **TC-C** — end: C1 ✱ pop; C2 ✱ not-top refused, status unchanged; C3 ✱ rerun pops;
  C4 ended-and-absent; C5 non-ending write; C6 Cancelled ends.
- **TC-E** — delete: E1 ✱, E2 ✱, E3 ✱ rerun.
- **TC-F** — manual commands: F1 ✱; F2 corrupt-stack subcommands; F3 repair path.
- **TC-G** — the checkout part: G1 ✱ branch cases; G2 detach; G3 worktree add; G4
  rebase, conflict, abort; G5 bisect; G6 file checkout; G7 dirty-tree warning; G8
  unresolved branch not echoed; G9 corrupt stack replaced with a warning; G10
  `CWF_STACK_OP`.
- **TC-H** — `task_is_terminal` agrees with `nonterminal_children`.

**Added**
- **A7 symlinked lock** (`t/taskstack.t`): *Given* `.cwf/task-stack.lock` is a symlink
  to a path that does not exist. *When* any mutating operation runs. *Then* it refuses
  with a named error, and the link's target is never created.

**TC-J — hooks state (`t/githooks-state.t`, D16)**
- **J1 order**: *Given* each configuration in turn. *When* `hooks_state` runs. *Then*:
  git exit 3 → `unknown`; an override moving the path → `off`/`env_override`;
  `.githooks` → `on`; a path whose parent is missing → `off`/`elsewhere`; outside the
  repo, `.husky`, a pre-commit-framework hook → `managed` with its label; unset →
  `off`/`unset`; another in-repo path → `off`/`elsewhere`.
- **J2 override beats manager**: an override pointing into `.husky` → `off`/
  `env_override`, not `managed`.
- **J3 harness overrides**: `GIT_CONFIG_*` setting only `safe.directory` and a proxy →
  the same verdict as without them.
- **J4 worktree**: in a linked worktree with a relative `.githooks`, the verdict is the
  worktree's own.
- **J5 install unchanged**: `t/cwf-apply-artefacts-hooks.t`'s existing cases pass
  with no edits (first install unchanged; the dry-run report moved but its text did
  not).
- **J6 stranded**: path `.githooks`; in `<common>/hooks`: an executable `pre-commit`
  → `stranded`; a `.sample`, a non-executable hook, a directory, a FIFO, a dangling
  link named `pre-commit`, and a non-hook name → not stranded (`on`);
  `reference-transaction` → `blocked: excluded`; `pre-commit` beside
  `pre-commit.cwf-moved` → `blocked: moved`; no `<common>/hooks` → `on`; an unreadable
  one → `unknown`/`unlistable`; a git exit of 3 → `unknown`/`git`.

**TC-N — stranded hooks moved on re-install (`t/cwf-apply-artefacts-hooks.t`, FR12,
D18)** — ✱ except the two green guards N3 and N5, which hold before and after (today
the move is skipped once the path is `.githooks`)
- **N1 moved and told**: *Given* `core.hooksPath=.githooks` set by hand and an
  executable `pre-commit` in `.git/hooks`. *When* the install runs. *Then* it is at
  `.githooks/pre-commit.d/50-repo-default`, runs once per commit, the original is
  `pre-commit.cwf-moved`, and a warning names it and says to review and commit it.
- **N2 per hook**: a differing `50-repo-default`, a non-CwF `.githooks/pre-commit`,
  and an excluded hook → each a warning naming the hook and the reason, the hook left
  in place, and a changed CwF part template still installed in the same run.
- **N3 stubs never candidates** (guard): `.githooks/`'s own stubs are not moved or
  reported.
- **N4 dry run**: `--dry-run` reports each move and refusal; `.git/hooks` and
  `.githooks/` byte-for-byte unchanged.
- **N5 idempotent** (guard): a second run → no change, no warning.
- **N6 unlistable**: an unreadable `<common>/hooks` → a warning; CwF parts still
  installed.
- **N7 not committed**: `.githooks/` tracked, the new `50-repo-default` not → the
  per-move warning carries "other worktrees and clones will not run it until it is
  committed"; the same from a linked worktree.
- **N8 rename failure**: two stranded hooks, the rename of one refused → the other
  moved and warned, the refused one warned (both copies exist, git runs the
  `.githooks/` one), exit OK; once the refusal clears, a rerun finishes with no second
  copy.
- **N9 fresh-clone advice**: `INSTALL.md` § "4. Git hooks" names `cwf-manage update`
  for a fresh clone and not a bare `git config core.hooksPath .githooks` (FR10 doc
  check).

**TC-O — CwF hook copies (`t/githooks-copies.t`, `t/validate-security.t`, FR13, D19)**
— ✱ except the guards in O7
- **O1 statuses**: *Given* a temp repo with the path `.githooks` and a manifest naming
  the stub and one part. *Then*: all installed and matching → every copy `ok`; no
  `.githooks/` → every copy `missing`; the part absent → it `missing`;
  `post-checkout.d` absent → the part `missing`; `post-checkout.d` a regular file →
  the part `modified`; a one-byte edit to the part, and to the stub outside its marker
  line → `modified`.
- **O2 links and odd files**: a symlinked `.githooks` and a symlinked
  `post-checkout.d`, each holding byte-identical files → every copy beneath `modified`,
  nothing opened through the link (a FIFO planted behind it does not hang the test);
  a FIFO, a symlink and a 65 KiB file at the part path → `modified`; an unsearchable
  `.githooks` → `modified` (permissions), never `missing`.
- **O3 conflict**: `.githooks` a regular file → every copy `conflict`; a project's own
  unmarked `.githooks/post-checkout` → `conflict`; the same carrying
  `dispatch_line('post-checkout')` → `ok`.
- **O4 manifest keys**: keys with `..`, an unknown hook, or a non-CwF part name →
  ignored, never opened, never in the result; a manifest with no hook template → an
  empty list.
- **O5 manifest read**: `load_template_hashes` on a manifest that is a symlink to a
  FIFO, and on one over 1 MiB → an error returned promptly, nothing read; the
  dispatcher and the install refuse as they do today for an unusable manifest.
- **O6 validate**: path `.githooks`, no `.githooks/` → a `missing` violation per copy
  naming `cwf-manage update`; a modified part → `sha256`, advice "review the difference
  first; restore with cwf-manage update only once you know why it differs"; a
  project's unmarked stub-path file → one `conflict` violation naming `INSTALL.md`, not
  `sha256`.
- **O7 validate guards** (unchanged behaviour): a symlinked `.d` → the `githooks`
  violation as today; the path not `.githooks` → no check; a marked stub for a hook
  with no part, and a part with no recorded template → the existing violations.

**TC-K — the part's failure paths (`t/taskstack-hook.t`, D15, FR3a)**
- **K1 membership**: after the install, `.githooks/post-checkout.d/10-cwf-task-stack`
  exists, matches its template hash, and runs on checkout.
- **K2 `CWF_STACK_OP`**: with the module made unloadable, `CWF_STACK_OP=1` → the part
  exits 0 and prints nothing.
- **K3 failure**: a module-load failure, and a lock held elsewhere past the retry bound,
  each → exactly one `[CWF] ERROR:` naming `task-stack sync`, exit 1, and the checkout
  kept (HEAD on the new branch).
- **K4 creation recovers**: `git checkout -b` exiting 1 through the part → the skill's
  check (`symbolic-ref`) sees the branch, `task-stack sync` puts the task on top.
- **K5 delete stops**: a tampered part refused by the dispatcher during delete's detach
  → delete stops as a partial delete and names it.

**TC-L — the session warning (`t/sessionstart-hooks-check.t`, FR11, D17)**
- ✱ **L1 told**: *Given* a CwF temp repo with no `core.hooksPath`. *When* the hook runs
  with a `SessionStart` payload. *Then* stdout is the fixed message with the `unset`
  sentence, naming `cwf-manage update`; exit 0.
- **L2 causes**: an environment override → the `env_override` sentence; another path
  → the `elsewhere` sentence. No run prints a path or config value.
- **L3 silent**: `on`; each `managed` case; git exit 3 (`unknown`); an unlistable
  `<common>/hooks`; a non-hook executable in `.git/hooks`; a payload `cwd` outside any
  repo; malformed stdin → no output, exit 0.
- ✱ **L7 stranded**: path `.githooks` set by hand with an executable `pre-commit` in
  `.git/hooks` → told "1 … not being run", naming `cwf-manage update` and "or says why
  it cannot"; with a differing `50-repo-default` as well → the same text (it never
  promises the move outright); an excluded hook, and a `pre-commit` beside
  `pre-commit.cwf-moved` → counted as not movable, pointing to `INSTALL.md`; no hook
  name printed.
- ✱ **L8 copies**: path `.githooks` and each of: no `.githooks/` (the missing-stub
  sentence, "nothing of CwF's runs here", `cwf-manage update` or switch branch); the
  part missing only (the missing-part sentence); the stub modified ("still run by
  git", `cwf-manage validate`, never `cwf-manage update`); the part modified
  ("refused by the dispatcher"); a `conflict` (pointing to `INSTALL.md`); a missing
  copy together with a stranded hook → both in one message. Silent for the copies: an
  unreadable manifest, a manifest symlinked to a FIFO or over the bound (exit 0,
  promptly), an empty expected set.
- **L4 sources**: payloads with each `source` (`startup`, `resume`, `clear`,
  `compact`, `fork`) → told once each; a resumed session with hooks off is told.
- **L5 addressed to the user**: the message contains no imperative addressed to the
  agent other than "do not change this yourself".
- **L6 worktree**: payload `cwd` in a linked worktree → judged by that worktree.

**TC-M — registration (`t/cwf-claude-settings-merge.t`)**
- ✱ **M1**: a hook declaring `# cwf-hook-event: SessionStart` → registered under
  `SessionStart`, with no fallback warning.
- **M2**: an unknown event still falls back to `Stop` with a warning.

### Non-Functional Test Cases
- **Security (NFR4)**: 283's NFR4 cases (A1's message, G7, G8, D5, D6, a symlinked
  stack, a canonical push); A7; L2 (no config value printed); L5; O2, O4, O5 (links,
  planted files and crafted keys never hang, redirect or print). The session hook's
  git calls are list-form, read-only (asserted by reading the hook's calls through a
  wrapper `git` on `PATH` in L1).
- **Reliability (NFR5)**: 283's NFR5 cases (failed write, lock timeout, `end_guard`
  rollback, C3, E3); K2–K5; L3 (fail-open, silent); N2, N6, N8 (one hook never blocks
  the step).
- **Usability (NFR2)**: each refusal names the line or task and the repair (A1, B1, C2,
  E2, F1, K3); L1's message is one short paragraph.
- **Performance (NFR1)**: not measured.
- **Consumer**: the planning write guard denies a crown write on a corrupt stack and
  allows it once repaired (`t/planning-guard.t`).

## Test Environment
### Setup Requirements
- Temp repos and task trees from `t/lib/CWFTest/Fixtures.pm` (`create_git_repo`,
  `create_task_dir`); nested chains built by calling `create_task_dir` per level.
- Hook tests install the dispatcher and the part with `CWFTest::GitHooks`.
- Tests use `isolate_git`, which removes every `GIT_*` variable, so J3 and L2 set the
  `GIT_CONFIG_*` variables they need explicitly.
- A6 copies `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-283/task-stack.at-planning`
  into its fixture.
- Tests never touch this repository's own `.cwf/task-stack` or git config.

### Automation
- `prove -r t/` (no inline `PERL5OPT`). Core Perl only. Git 2.43.

### Live checks, in this repository
- **One-off** (b § Acceptance Criteria): the part is installed at d Step 8, and no
  branch checkout happens between then and this check, so this `git checkout` is the
  part's first run. Before it, the live stack (259, 275.1, 275.2) is reported corrupt
  by `task-stack peek`; the checkout of this branch then makes it exactly `283`,
  `283.2`, with the part's warning naming what it replaced (the confirmation that the
  part ran); inference on the branch is conclusive; the part ran under this session's
  `GIT_CONFIG_*` environment. If f repaired the stack early or a checkout happened
  after the install, recorded as consumed (d Steps 1 and 8).
- **Validate window** (FR13 working): between d Step 5a and Step 8, this repo's
  checkpoint `validate` runs report its missing copies (non-fatal); f records them.
  After Step 8, `cwf-manage validate` is OK here.
- **Worktree exit status**: after a failed part, `git worktree add`'s exit status is
  measured in a scratch repo (D15); `worktree-process.md` is updated if it differs.
- **Merge gate** (FR11; `.cwf/docs/conventions/session-hygiene.md` § "Hooks, agents and
  skills load at session start"): a fresh session in a clone with no `core.hooksPath`
  is told exactly once, and the hook saw the same `GIT_CONFIG_*` values as the
  session's Bash tool. It cannot run in the session that registers the hook, so g
  records it as a merge gate with the evidence still needed.

## Validation Criteria
- [ ] All test cases passing
- [ ] Every ✱ case recorded failing before its fix; guards recorded passing before and
      after
- [ ] Security and reliability cases passing
- [ ] `prove -r t/` has no new failures
- [ ] `cwf-manage validate` OK
- [ ] The one-off recorded (or recorded as consumed); the merge gate recorded

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 283.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every case has a passing test, and the one-off passed. Fail-first is incomplete (see
g-testing-exec.md); the owner accepted this pending the release end-to-end test.

## Lessons Learned
Add a linked-worktree case by default for per-worktree state.
