# upgrade path fixes for the last 2.0 release - Implementation Execution
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Review Anchor**: 9936180cd2cfe6d1166a84ac35b7a2f538f99d06
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 1–5 below. Scratch: `R` = `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313/rehearsal`.

## Step Results

### Step 1: FR1 evidence table
Results are `pending g-`, filled from g-'s full suite on the final tree.

| a- criterion | Subtask | Test (file: subtest) | Suite result | AC2 step |
|---|---|---|---|---|
| 1. `INSTALL.md` alone upgrades, one order, no artefact-losing route, no untold permission failure | 313.1 | 313.1 g- TC-1–TC-11 (document checks and scratch walk-through; no `t/` file) | no `t/` evidence; 313.1 g- record | pending g- (legs A, B). Covered: v2.0.308 and 687cfb17 git installs. Not covered: v1.1.x start, file-copy method |
| 2. No refusal over CwF's runtime files; stack kept | 313.3 | `t/cwf-manage-check-clean-tree.t`: "AC1: every untracked runtime file present, no .gitignore lines -> clean"; `t/install-bash-read-tree.t`: "Task 313.3 (AC2): kept files survive a reinstall" (both methods); `t/cwf-manage-update-end-to-end.t`: "Task 313.3 TC-3" (two) | pending g- | pending g- (Leg B; Leg A uses the step-2 stash remedy) |
| 3. A successful upgrade names the steps left | 313.3 | `t/cwf-manage-update-end-to-end.t`: "Task 313.3 TC-5: a completed update prints the steps left, restart last"; `t/cwf-manage-update-steps.t` | pending g- | pending g- (Leg B) |
| 4. Every migration stop names a working remedy, owner reasons kept | 313.2 | `t/migrate-v21-to-v22.t`: "closure items: the owner's committed reason settles them", "a stopped run is undone by steps that apply to it", "a dirty tree is refused, a stopped write is undone and redone byte-identically", "a waived tree whose name is not a plain task name is refused before the prompt"; `t/io.t`: "_read_line decodes one line; read_tty_line refuses scalar context and no terminal" | pending g- | pending g- (Leg A step 7) |
| 5. Report mode keeps committed records; reseal keeps lens data | 313.2 | `t/migrate-v21-to-v22.t`: "report mode keeps a committed record that still describes the plan", "record converters" (AC4 lens-line cases) | pending g- | pending g- (Leg A: d- round resealed) |

### Step 2: FR3 checks
Every remedy text the migration gives the owner, against `INSTALL.md` § "Upgrading an
existing install" and § "Format v2.2: migrating phase files". Lines are
`migrate-v2.1-to-v2.2` unless named.

| Source | Text (short) | Runbook | Verdict |
|---|---|---|---|
| 74–115 STDERR | usage and repository refusals (`--exclude` form, no task root, not in git, no HEAD) | none needed: input errors | agrees |
| 136–138 | HEAD holds a stopped `--write`: revert that commit, commit the revert, re-run | v2.2 § step 3 ("before anything is committed") | agrees |
| 145 | record cannot be read: fix or remove it | v2.2 § step 1 (the record) | agrees |
| 157, 247 | stopped part way: re-run with `--write` (do not commit its output) | v2.2 § step 3 "resumes when re-run with `--write`" | agrees |
| 161, 257–258 | part of the tree cannot be read (listed) | none; names the paths | agrees |
| 172 | not resumed: `<why>` (roll-back failure) | v2.2 § step 3 | agrees |
| 180, 380 / `unsupported_text` 436 | v2.0 names, unsupported, left untouched | v2.2 § last para, links "Format v2.0 is no longer read" | agrees |
| 188 | tree differs from HEAD: commit or restore first | v2.2 § step 3 "refuses … uncommitted changes" | agrees |
| 206, 226 | record not written / not written: `<why>` (incl. no terminal, wrong confirmation) | v2.2 § step 3 "run it yourself in a terminal of your own" | agrees |
| 209–212 | report counts; record written / unchanged | v2.2 § step 1 | agrees |
| 213 / `not_counted` 409–418 | reason dropped (other refusal) / not counted (not committed, unreadable) | v2.2 § step 2 "settled only by your own committed reason" | agrees |
| 215 / `record_disposition` 631– | committed record unreadable: commit a valid record | v2.2 § step 2 | agrees |
| 218 | record differs from HEAD: commit it, then run `--write` | v2.2 § step 2 (the judgement commit) | agrees |
| 278–296 `stopped_elsewhere` | restore files and record to HEAD, remove created files, re-run | v2.2 § step 3 | agrees |
| 603 warn | record at HEAD / in tree not valid UTF-8 | with 215 | agrees |
| `options` 392, 475 | fix under v2.1, or `--exclude` | v2.2 § step 2 "or you exclude the task" | agrees |
| `options` 481 | header-less: give a reason or add the header and commit | v2.2 § step 2 "gives a reason" | agrees |
| `options` 493 | finish the phase under v2.1 through its skill | v2.2 § step 2 "finishes a phase that is still open" | agrees |
| `options` 501–503 | closure: the owner's reason, commit, re-run; or resolve under v2.1 "(the refusal names the route)"; or `--exclude` | v2.2 § step 2–3, glossary closure waiver | agrees; the route text is `CWF::TaskState::closure_refusal_explain` (4288–), printed by the v2.1 closure gate (`cwf-checkpoint-commit`), not by the migration, whose record carries only the class (`found: evidence-free` in dry run 2) |
| `options` 512, 519 | edit only that text; report an owner record, never edit it | v2.2 § step 2 "edits only the text the converter cannot classify" | agrees |
| TaskState `closure_refusal_explain` 4295–4315 | evidence-free: re-run the round, or the owner's off-record marker; undecidable: fix the file, re-run | not in the runbook (a v2.1-phase route) | agrees: no runbook step contradicts |

Runbook check from the dry runs (Step 4): **disagreement found and fixed.** v2.0.308's
`update` refuses over CwF's untracked runtime files (`.cwf/task-stack`, its lock,
`.cwf/sandbox-violations.log`, `.cwf/tool-check/bash/settings.local.json`), and prints
`git stash` … `git stash pop`. `git stash` leaves untracked files alone ("No local changes
to save"), so a re-run refuses the same way. Step 2's "commit or stash your own changes"
does not cover files that are not the owner's. Fixed in `INSTALL.md` step 2 (b- NFR3):
`git stash push -u -- .cwf ':(exclude).cwf/.update.lock'`, the update, `git stash pop`
(the lock exclusion from the fix round, dry-5/dry-6). Naming the files one by one
was tried and dropped: a pathspec naming an absent file (`.cwf/task-stack.lock` before
first use) makes `git stash push` save, then exit `fatal: pathspec … did not match`,
leaving the file both stashed and in place. `INSTALL.md` is not in `script-hashes.json`;
the tests that read it pass (`t/cwf-manage-update-steps.t`,
`t/cwf-apply-artefacts-hooks.t`, `t/sessionstart-hooks-check.t`,
`t/validate-security.t`).

### Step 3: Scratch source
- `R/` made `mkdir -m 0700 -p`; `R/src` cloned from this repository.
- This repository and `src/`, both with `GIT_NO_REPLACE_OBJECTS=1 rev-parse --verify`:
  `v2.0.308^{commit}` = `84418c40852960561d02b5a691c8774352a13810`;
  `687cfb17` = `687cfb1755ff15a217c4169069e91fbd32d548b6`. `refs/replace` empty in both.
- `src/` config: the control's four `core.*` keys plus `remote.origin.*` and the branch's
  tracking keys (from the clone); `.git/hooks` holds only `.sample` files.
- Control `R/control` (`git init`): `core.repositoryformatversion=0`,
  `core.filemode=true`, `core.bare=false`, `core.logallrefupdates=true`.
- `rehearse-tip` not set (g-).

### Step 4: Built task 900 and the dry runs
- `R/build-900.pl <dir>` makes `<dir>/repo` (`create_git_repo`'s layout) with
  `implementation-guide/900-feature-rehearsal/` at v2.1: a- Finished; d- Finished, one
  plan round, lens clean, record from `compose_round` with per-lens detail and its
  report; f- Finished with an `error` lens; j- In Progress; b, c, e, g, h, i Backlog.
- **dry-1**: two closure items, d- `post-round-change` and f- `evidence-free`. Class:
  **builder defect**; the builder gave the round a made-up `masked` digest, where
  `t/migrate-v21-to-v22.t`'s clean d- carries no round at all. Fixed: `masked` is
  `CWF::TaskState::review_record_masked_hash` of the d- text as written.
- **dry-2**: `report; 15 change(s), 1 open item(s)`; the one item is
  `closure:…/f-implementation-exec.md`, `found: evidence-free`; the d- round is listed
  `resealed`. As planned.
- v2.0.308's `task-stack` and `validate`, from `git archive v2.0.308 .cwf` into dry-2:
  `task-stack push 900` accepted. `validate` after v2.0.308's `fix-security` (tar
  wrote modes from the umask): 11 violations, all `.claude/agents` and `.claude/rules`
  files missing because only `.cwf/` was extracted; none from the task. Notes (not
  violations): 1 task with no recorded phase set; 1 task in v2.1 format.
- **dry-3**, the compare trial, in the Bash sandbox (it did not refuse): v2.0.308
  installed into a built repo from `src/` by the archived `scripts/install.bash`,
  `CWF_REF` the full sha. Compare per `CWF_PAIRS` against `git archive` of that commit:
  only `Only in <leg>/.cwf: version`. Seeded (stack 900, `tool-check-seed on`, a log
  line); v2.0.308's `update` to `62d7f688` refused as above; after the stash remedy it
  completed, the stack still 900. Compare against `git archive 62d7f688`: the kept
  runtime files and `.cwf/version` only, but `.cwf/tool-check` shows as
  `Only in <leg>/.cwf: tool-check`, a whole directory, because the archive has no
  `.cwf/tool-check/` to expand the glob against. Class: **drop-list defect** (Step 5's
  rule), fixed in Step 5. Step 3's staging, `fix-security` (exit 0) and `validate`
  (OK, the two notes) then passed.
- **dry-4**: the step-2 remedy as now written (`git stash push -u -- .cwf`, update,
  `git stash pop`) on a fresh v2.0.308 install (`CWF_REF=v2.0.308`, `.cwf/version`
  `cwf_version=v2.0.308`): update completed, stack kept. That run had no earlier
  refused update, so no `.cwf/.update.lock` was stashed.
- **dry-5** (fix round, from the robustness review): the same remedy after a refused
  `update`, the lock on disk: `git stash pop` exits 1, `.cwf/.update.lock already
  exists, no checkout`, `could not restore untracked files from stash`, stash kept.
  Confirmed defect in the `INSTALL.md` text.
- **dry-6**: with the lock excluded (`git stash push -u -- .cwf
  ':(exclude).cwf/.update.lock'`), after a refused update: stash holds the rest,
  only the lock left; update completed; pop clean, stash list empty, the runtime files
  back (now ignored), stack 900. `INSTALL.md` step 2 now gives this form, and says to
  skip the pop when the push saved nothing.

### Step 5: Owner command lines (for g-)
The exact lines are given in chat in g-, once the target sha is known; each names its
leg by absolute path, and none is put in a script. Their shape, with `T` the full sha:
- Before every owner line, the owner checks `/tasks` shows no agent background task:
  the legs and `R/src` are agent-writable, so a background process could change them
  between a check and the line it guards. The agent's own word does not count; g-
  records the owner's result per line. `/tasks` cannot see a process an unsandboxed
  command left running, and quitting Claude Code does not end a detached one. So the
  owner also lists, before each owner line, every process whose working directory is
  under `R` (`ls -l /proc/[0-9]*/cwd 2>/dev/null | grep task-313/rehearsal`, run from
  outside `R`): it must print nothing. This is a heuristic, not a gate. A detached
  process usually changes to `/`, and any process can write into `R` by absolute path or
  through a file it holds open, so empty output does not show no writer exists. The
  guarantee is the rebuild below, when an unsandboxed command ran. The owner settles whether any unsandboxed
  command ran from their own record: the permission prompts they answered, and for an
  auto-mode approval the transcript's permission-decision source. If one ran, the legs
  and `R/src` are rebuilt before the owner lines. g- records each result as the
  owner's.
- First: `git for-each-ref refs/replace` in this repository and in `R/src`: no output.
- Config and hooks: `git -C <leg> config --local --list` against the control's four keys
  (after update also `core.hooksPath=.githooks`, `cwf.previousHooksPath`); `ls
  <leg>/.git/hooks` only `.sample`. Same for `R/src`.
- Install: `git archive` of `T` from this repository with `GIT_NO_REPLACE_OBJECTS=1`
  gives `scripts/install.bash`; one line `test "$(GIT_NO_REPLACE_OBJECTS=1 git -C R/src
  rev-parse --verify '<ref>^{commit}')" = T && CWF_SOURCE=file://R/src CWF_REF=<ref>
  bash <installer>` run in the leg. Leg A `<ref>` = `v2.0.308`, Leg B = the full 687cfb17 sha.
- The control for config keys that run commands (`core.fsmonitor`,
  `filter.<driver>.*`, `gpg.program`, `include.path` and the rest) is the exact
  `config --local --list` check above. As defence in depth, every owner git command in
  a leg (`add`, `commit`, `stash`) runs as `git -c core.hooksPath=/dev/null -c
  core.fsmonitor=false`; the pair covers two keys, not all of them.
- Compare: archive `T`'s `.cwf .claude/skills .claude/rules .claude/agents` into a
  `mktemp -d`; `diff -rq` per pair, no `-x`. Drop only leg-side `Only in` lines for
  `.cwf/version` and `T`'s `gitignore-entries` (`.cwf/task-stack`,
  `.cwf/task-stack.lock`, `.cwf/.update.lock`, `.cwf/sandbox-violations.log`,
  `.cwf/changeset-review-capture.log`, `.cwf/tool-check/*/settings.local.json`).
  **Changed from d- (dry-3):** where the archive has no `.cwf/tool-check/`, the leg's
  line is `Only in <leg>/.cwf: tool-check`; it is dropped only if
  `find <leg>/.cwf/tool-check -mindepth 1 ! -type d` prints nothing but
  `<leg>/.cwf/tool-check/<plugin>/settings.local.json` lines and
  `find <leg>/.cwf/tool-check -type l` prints nothing (an `ls` of `*/` misses top-level,
  dot-named and symlinked entries).
- Update: one line, `test "$(…rev-parse --verify 'rehearse-tip^{commit}')" = T &&
  CWF_SOURCE=file://R/src .cwf/scripts/cwf-manage update rehearse-tip`. Leg A: preceded
  by the step-2 stash line when the old `update` refuses, and the pop after.
- Leg A: the closure reason commit (both `-c` settings above) and `--write`.

## Blockers Encountered
None. Deviations: legs live at `R/leg-a/repo` and `R/leg-b/repo` (`create_git_repo`'s
layout); the compare drop rule for an absent `.cwf/tool-check/` (above); `INSTALL.md`
step 2 fixed (Step 2).

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met — shown in g- (legs, suite)
- [x] All requirements from b-requirements-plan.md addressed (f- half; FR2 in g-)
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked — none deferred

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `1d8349a33364-1795860233`

### Best-Practice Review

**State**: findings

Summary: the new rule that the owner quits Claude Code if an unsandboxed command ran does not say who decides one ran, so the agent may again vouch for itself, and quitting is not shown to stop a detached leftover process

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/changeset-reviews/implementation-exec/1d8349a33364-1795860233/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the fix round adds only a when-to-pop sentence that points back to the existing failure list, moves the background-writer guard to the owner's own task-list check, and names the existing exact config-list check as the control instead of adding more git -c flags, so nothing can be reused or dropped

### Misalignment Review

**State**: findings

Summary: the new INSTALL.md line about popping after a failed update calls a failure-case list item a "branch", a word the glossary and the rest of INSTALL.md use only for git branches, inside a git stash sequence

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/changeset-reviews/implementation-exec/1d8349a33364-1795860233/misalignment.md`

### Robustness Review

**State**: findings

Summary: the stash pop-order fix is sound across every failure branch, but the runbook's answer to a process left by an unsandboxed command is to quit Claude Code, which is not shown to end a detached process, and the per-line task-list check has no stated replacement once quit

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/changeset-reviews/implementation-exec/1d8349a33364-1795860233/robustness.md`

### Security Review

**State**: findings

Summary: whether an unsandboxed command ran before the owner's unsandboxed lines is still recorded on the agent's word, and quitting Claude Code does not kill a detached process such a command left writing to the scratch installs

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/changeset-reviews/implementation-exec/1d8349a33364-1795860233/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The rehearsal's inputs are ready: the FR1 table, the scratch clone, `build-900.pl`, and
the owner-line shapes. The dry runs found one runbook gap and fixed it. An adopter
whose `update` predates 313.3 cannot get past the clean-tree check while CwF's runtime
files exist, and the printed `git stash` does not move them; `INSTALL.md` step 2 now
gives the remedy, tested on a v2.0.308 install. The FR3 checks found no other
disagreement.

## Lessons Learned
Reproduce a reviewer's claimed failure before fixing it (dry-5, dry-6).
