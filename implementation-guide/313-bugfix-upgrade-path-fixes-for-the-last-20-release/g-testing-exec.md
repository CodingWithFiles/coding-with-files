# upgrade path fixes for the last 2.0 release - Testing Execution
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Review Anchor**: c4c4f792381616f0a800403c7cd841ccc7b2e5ae
- **Reviewers launched**: best-practice,security

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Owner decisions taken in g-
- **Who runs the legs** (question dialog): the agent runs every install, update,
  `fix-security` and `validate` inside its sandbox. The owner commits the closure
  reason and runs `--write` with the migration from their own repository
  (`--base-dir` at the leg), after one check of that leg's git config. This departs
  from b- NFR4 ("the owner runs the installs, the updates") and c- D6's owner step
  table. Why: most of the owner-line checks guarded the installs and updates, code the
  owner would have run unsandboxed from agent-writable directories, and f-'s dry runs
  3–6 had already run installs and updates in the sandbox with no refusal. (This first
  read "only guarded"; the g- review showed the owner's two remaining steps still run git
  on the leg's config. See the security note.) The sandbox refusal the runbook warns of
  concerns `.claude/` in the real repository, not scratch. What the change gives up:
  the legs do not show the commands behave the same outside the sandbox.
- **BACKLOG.md after the target** (question dialog): g- commits a `BACKLOG.md` entry
  after `c4c4f792`. The target stays `c4c4f792`: the later commit touches only
  `BACKLOG.md` and phase files, and no leg installs or reads `BACKLOG.md`.

## Test Results

`R` = `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313/rehearsal`.
Target: `c4c4f792381616f0a800403c7cd841ccc7b2e5ae`, the last commit outside 313's
phase files at the time the legs ran (`git log -1 -- . ':(exclude)implementation-guide/313-…'`),
tagged `rehearse-tip` in `R/src` after a fetch.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status |
|---|---|---|---|---|
| TC-1 | Final tree green | `prove -rQ t/` and `validate` pass | `All tests successful. Files=183, Tests=3832`, `Result: PASS`; `validate: OK` at the f- checkpoint (`c4c4f792`) and again after this phase's edits | PASS |
| TC-2 | Leg A (v2.0.308's updater) | validate passes after the migration; stack 900 throughout; every stop named, remedy works | see Leg A below | PASS |
| TC-3 | Leg B (313.3's updater, 687cfb17) | no refusal over runtime files; stack kept; steps printed in order; validate passes after fix-security | see Leg B below | PASS |
| TC-4 | Acceptance | AC1–AC3 | see Acceptance below | PASS |

#### Leg A (`R/leg-a/repo`, task 900 built by `R/build-900.pl`)

| Step | Source | Ran by | Result |
|---|---|---|---|
| install v2.0.308 | INSTALL.md Method 1, local clone; `CWF_SOURCE=file://R/src CWF_REF=v2.0.308`, installer from `git show 84418c40…:scripts/install.bash` of this repository | agent (sandbox) | `CWF v2.0.308 installed successfully (method: read-tree)`; committed |
| seed | c- D5 | agent | `task-stack push 900`, `tool-check-seed on`, one line in `.cwf/sandbox-violations.log` |
| first validate | runbook "Run fix-security … before validate on an install not yet upgraded" | agent | `validate: OK` with the two not-a-violation notes (no recorded phase set; 1 task v2.1); no `fix-security` needed |
| 1 | INSTALL.md step 1 | agent | `status`: `Version: v2.0.308` |
| 2 | step 2 | agent | `update rehearse-tip` refused: `Working tree has uncommitted changes …` listing `.cwf/sandbox-violations.log`, `.cwf/task-stack`, `.cwf/task-stack.lock`, `.cwf/tool-check/bash/settings.local.json` |
| 2, remedy | step 2 "dirty working tree" (f- fix) | agent | `git stash push -u -- .cwf ':(exclude).cwf/.update.lock'`; `update rehearse-tip` → `Updated to rehearse-tip (c4c4f792…)`; `git stash pop` clean, stash list empty; stack `900-feature-rehearsal` |
| 3 | step 3 | agent | compare against `git archive c4c4f792` per `CWF_PAIRS`: only the kept runtime files, `.cwf/tool-check` (its only non-dir `bash/settings.local.json`, no symlinks) and `.cwf/version`; the four staging lines staged the update, committed |
| 4 | step 4 (restart) | — | named deviation (b- FR2): skipped, no Claude Code session runs in a leg |
| 5 | step 5 | agent | `fix-security: repaired 0 file(s); validate: OK` |
| 6 | step 6 | agent | `validate: OK`, the two notes |
| 7, report | step 7 → § Format v2.2, step 1 | agent | `report; 15 change(s), 1 open item(s) …`; one item `closure:…/f-implementation-exec.md`, `found: evidence-free`; d- round `resealed (1855641c9cfc -> fb66b815a14f)`; judgement commit of the record |
| 7, reason | § Format v2.2, step 2 (owner's own reason) | owner | after checking `config --local --list` (the seven expected keys), wrote `reason: test reason for test exec`; committed with `-c core.hooksPath=/dev/null -c core.fsmonitor=false` |
| 7, write | § Format v2.2, step 3, own terminal | owner | `~/repo/coding-with-files/…/migrate-v2.1-to-v2.2 --base-dir=$R/leg-a/repo/implementation-guide --write`; prompt `Type '900-feature-rehearsal 1' to write it:`; `written; 15 change(s), 0 settled by reason, 1 closure refusal(s) waived` |
| 7, mechanical commit | § Format v2.2, step 3 | agent | committed; `validate: OK` (1 note: no recorded phase set); stack `900-feature-rehearsal` |

End condition met: `validate` passes after the migration. Not exercised here: lens
detail surviving the reseal. The built d- round's clean lens carried no detail before
migration (`lens security no findings` before and after), so that stays with
`t/migrate-v21-to-v22.t` "record converters".

#### Leg B (`R/leg-b/repo`)

| Step | Source | Ran by | Result |
|---|---|---|---|
| install 687cfb17 | INSTALL.md Method 1, local clone; `CWF_REF=687cfb1755ff15a217c4169069e91fbd32d548b6`, installer from this repository | agent | `installed successfully (method: read-tree)`; committed |
| task | c- D4 | agent | config from `.cwf/templates/cwf-project.json.template` (as `/cwf-init`), `task-workflow create --task-type=feature --task-num=1` → `1-feature-rehearsal-open-task`, Template Version 2.2 |
| seed, first validate | c- D5 | agent | stack push, tool-check seed, log line. First `validate`: 2 violations, both fixture defects (classed before any change): `versioning.major_minor` missing (`/cwf-init` sets it) and **Branch** `feature/1-rehearsal-open-task` ≠ `main` (`/cwf-new-task` checks the branch out). Set `"versioning": {"major_minor": "v1.0"}`, checked out the task branch; `validate: OK` |
| 1 | step 1 | agent | `Version: 687cfb17…` |
| 2 | step 2 | agent | `update rehearse-tip` ran with the runtime files present, no refusal; `Updated to rehearse-tip (c4c4f792…)`; then `Upgrade steps left (INSTALL.md, "Upgrading an existing install"):` 3, 4, 5, 6, 7 in the runbook's order, restart last line |
| 2, stack | a- criterion 2 | agent | stack file kept, `1-feature-rehearsal-open-task`. (A `task-stack list` run from `R` rather than inside the leg printed `0 line(s)`; the file was intact. See Test Failures.) |
| 3 | step 3 | agent | compare as Leg A: only the kept runtime files, `.cwf/tool-check` (`bash/settings.local.json` only, no symlinks) and `.cwf/version`; staged with the four lines, committed |
| 4 | step 4 | — | skipped (named deviation) |
| 5, 6 | steps 5, 6 | agent | `fix-security: repaired 0 file(s); validate: OK`; `validate: OK` |
| 7 | step 7 | — | no v2.1 task in Leg B; not run |

End condition met: `validate` passes after update and `fix-security`.

#### Acceptance (TC-4)
- **AC1:** f-'s FR1 table, its `pending g-` results now filled.

  | Criterion | Suite (TC-1) | AC2 step |
  |---|---|---|
  | 1 | no `t/` evidence (313.1 g- record) | Legs A and B; starts covered: v2.0.308 and 687cfb17 git installs; not covered: v1.1.x start, file-copy method |
  | 2 | pass (named tests in f-) | Leg B step 2 (no refusal, stack kept); Leg A step 2 remedy for an old updater |
  | 3 | pass | Leg B step 2 (steps 3–7 printed in order) |
  | 4 | pass | Leg A step 7 (closure refusal settled by the owner's reason, confirmation at the owner's terminal) |
  | 5 | pass | Leg A step 7 (report kept the committed record: `--write` ran from it unchanged; d- round resealed). Lens-detail half: no evidence from the legs, suite only |

- **AC2:** both legs reach their end conditions; each record names its target sha,
  `c4c4f792`, the last commit outside 313's phase files when the legs ran (the later
  `BACKLOG.md`-only commit is exempt by owner decision).
- **AC3:** f-'s FR3 checks; the one disagreement (step 2, untracked runtime files) is
  fixed, and Leg A ran the fix. No disagreement left.

### Non-Functional Tests
- **Security (b- NFR4):** no hash or permission weakened; no terminal emulated. The
  owner ran two steps unsandboxed against Leg A, which is agent-writable: the reason
  commit and `--write`. `--write` used this repository's migration code. Both still ran
  git with the leg's own `.git/config`, so a key that names a program could run under
  the owner's rights:
  - the commit's `-c core.hooksPath=/dev/null -c core.fsmonitor=false` covers two keys,
    not `gpg.program`, `filter.*` and the rest;
  - the migration's `git status` (`CWF::Common::status_records`) overrides none.

  The one control was the owner's `config --local --list` check, which showed the seven
  expected keys and none that runs a program. That check proves the config only as it
  stood when it ran. No `/tasks` or process check is recorded between it and the two
  lines it guarded, and the record does not show whether the session ran an
  unsandboxed command. So the residual is a writer changing the leg's config in that
  gap. After the g- review set this out, the owner accepted the gap for this rehearsal
  in a separate question dialog, so the leg results stand. The fix that removes the
  migration's part of it is in BACKLOG ("The v2.2 migration's git status runs programs
  from the target repo's config").
- **Usability (b- NFR2):** every step above names its source.
- **Reliability (b- NFR5):** no fix was needed during a leg, so no restart.

### Size against plan
- **Expected size**: -
- **Measured size**: -
- **Outcome**: no comparison: d- not an integer

## Test Failures
None in the legs or the suite. Found on the way, not an upgrade defect:
`task-stack list` run outside any git repository prints `task-stack: 0 line(s)` and
exits 0, which reads as an emptied stack. Reproduced with this repository's own
helper from `R`. Backlog: "task-stack list outside a repository reports an empty
stack".

## Coverage Report
Every runbook step 1–7 ran in a leg or is a named deviation (step 4). Every a- criterion
has evidence; criterion 5's lens-detail half has suite evidence only.

## Review: testing-exec

Run key: `10ecf996b9fc-1795866383`

### Best-Practice Review

**State**: no findings

Summary: the backlog entry now states the outcome (no program from the target repo's config or attributes runs) and its code claims match the source; the g- record now shows the owner accepting the residual gap after the review

### Security Review

**State**: no findings

Summary: the backlog entry now names the migration's real git status call, which bypasses pinned_git, and sets the outcome that no program named in the target repository's config or attributes runs, covering fsmonitor, filter drivers and submodules

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Both rehearsal legs reached their end conditions at `c4c4f792`, and the full suite
passed on the final tree. Leg A ran an adopter's real path from v2.0.308: the old
updater refused over CwF's runtime files, f-'s step-2 remedy got past it, and the
migration settled its closure item by the owner's reason at their own terminal. Leg B
showed 313.3's updater keeps the runtime files and stack and prints the steps left.

## Lessons Learned
Run a helper from inside the repository it reads. The "empty stack" was the wrong
working directory, not the upgrade.
