# upgrade path fixes for the last 2.0 release - Design
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Review Anchor**: 64deb3ab65ab3a2eb832a07bdcffe0ea3e92dbd7
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design the parent-level checks b- requires: the evidence table (FR1), the two-leg
rehearsal (FR2) and the remedy cross-check (FR3). Nothing here adds code to CwF; the
design is where each check's inputs come from, where it runs and where its record
lives.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- a- names no existing code to change at the parent level; the subtasks changed
  `INSTALL.md`, `cwf-manage` and the migration. All of it stays as the subtasks left
  it, and changes only where FR2 or FR3 finds a defect (b- NFR3).

### D1: The rehearsal runs on throwaway installs built from git, not on fixtures in `t/`
- **Decision**: each leg is a fresh git project under the task scratch directory,
  installed by the real `install.bash` from a scratch clone of this repository, and
  upgraded by the installed `cwf-manage update`.
- **Rationale**: FR2's point is the runbook as written and a released updater as
  shipped; a `t/` fixture would re-test what `t/cwf-manage-update-end-to-end.t`
  already does.
- **Trade-offs**: Useful over Efficient: two owner-run installs and updates per pass,
  repeated on every fix (b- NFR5). Nothing is committed to CwF for it (Simple).

### D2: One scratch clone is the only source, with one local tag at the target
- **Decision**: `src/` is a `git clone` of this repository. It carries the released
  tag `v2.0.308` as fetched, plus one local tag, `rehearse-tip`, at the commit under
  test: b- FR2's named deviation. Leg B's starting install takes `CWF_REF=687cfb17…`
  (the full sha), which `install.bash` accepts; the starting install is not a runbook
  step, so it needs no tag. After a fix, the clone is fetched and `rehearse-tip`
  moved to the new tip before the restart.
- **Source pinned**: every install line sets `CWF_SOURCE=file://<abs>/src`, so the
  installer never falls back to the GitHub default and `update` reads that source
  back from `.cwf/version`. Before each `update`, the record shows the leg's
  `.cwf/version` `cwf_source`.
- **Rationale**: the runbook's update command then runs literally (`update <tag>`),
  and nothing is created in this repository (b- NFR4).
- **Trade-offs**: Correct over Efficient: a fetch and re-tag per fix, so AC2's
  recorded target sha can be checked against the branch tip.

### D3: Leg A's task files: one built v2.1 task
- **Found**: tasks in `v2.0.308` are already v2.2 (task 303 migrated them at
  `735b3f6c`). At `735b3f6c^` the one v2.1 task with rounds is 302, whose rounds
  carry no per-lens detail and which raised 17 owner-waived closure items when 303
  migrated it. Owner decision: 302 is not used.
- **Decision**: Leg A's project gets one built task, `900-feature-rehearsal`,
  committed. It is v2.1, open (j- Backlog), on the shapes `t/migrate-v21-to-v22.t`
  pins:
  - a Finished exec phase whose lens reads `error`, which the v2.1 closure gate
    refuses as evidence-free (the closure case);
  - one plan round whose record, written with `compose_round` as that test's AC4
    does, carries per-lens detail (count and body bound).

  The committed migration record arises from the runbook itself (the judgement
  commit).
- **Check before g-**: in f-, a report-mode run of the tip's migration script on a
  throwaway copy of the built task (no install needed: the script runs against
  `--base-dir`) must show exactly one closure item, and the plan round listed for
  resealing. Anything else is a fixture defect: the fixture changes, not the
  runbook.
- **Trade-offs**: Correct over Simple: a dry run before the real one, so a fixture
  artefact is not recorded as a runbook stop. Lost by dropping 302: one pass over a
  real v2.1 tree (owner decision).

### D4: Leg B's task file is an open task made by the install itself
- **Decision**: after Leg B's starting install, the agent creates one open task with
  that install's `task-workflow create` (v2.2), and commits it. The migration is
  then a no-op the runbook's step 7 does not call for.
- **Trade-offs**: none beyond D1.

### D5: Runtime files are seeded through the install's own tools
- **Decision**: after the starting install and before `update` (the tools exist only
  once installed), each leg's project gets:
  - the open top-level task pushed with the installed `task-stack push <task-id>`
    (Leg A: `900`; Leg B: D4's task), so the stack is non-empty; a finished task or
    an orphan subtask is refused by `push`, hence an open top-level one;
  - `.cwf/tool-check/bash/settings.local.json`, written by the installed
    `tool-check-seed on` (`v2.0.308` ships it);
  - `.cwf/sandbox-violations.log` holding one line.

  A refused seed is a fixture defect, found before any `update`. The task stack's
  contents before and after `update` go in the record.
- **Rationale**: these are the runbook step 2 list, so the exemption and the
  stack check have something to act on (b- FR2).

### D6: Who runs each step
| Step | Leg A | Leg B | Runs it |
|---|---|---|---|
| clone `src/`, tag | ✓ | ✓ | agent |
| `git init` project | ✓ | ✓ | agent |
| commit the built task (D3) | ✓ | — | agent |
| starting install (`install.bash`, `CWF_REF=v2.0.308` / `687cfb17…`), commit it | ✓ | ✓ | owner |
| create and commit the open task (D4) | — | ✓ | agent |
| seed runtime files (D5); first `validate` | ✓ | ✓ | agent |
| runbook 1 (`status`), 3 (review, stage, commit), 5, 6 | ✓ | ✓ | agent |
| runbook 2 (`update rehearse-tip`) | ✓ | ✓ | owner |
| runbook 4 (restart) | skipped | skipped | deviation |
| runbook 7: report, judgement (non-closure reasons), commits | ✓ | — | agent |
| runbook 7: the closure item's reason, committed | ✓ | — | owner |
| runbook 7: `--write` (types the confirmation) | ✓ | — | owner |

The owner rows follow the runbook, not the sandbox: step 2 and "Installing from a
local clone" say the installer and `update` run in the adopter's own terminal, and
a `closure:` item is settled only by the owner's own committed reason. Every owner
command is a short line naming the leg's absolute path, e.g. `cd <abs> && <command>`.

**Trust boundary.** `src/` and the legs are writable by the agent, and the owner
runs code from them unsandboxed. Nothing the leg holds can vouch for itself (a
`validate` run there uses the leg's own code and manifest), so each check is
anchored in this repository by commit sha:
- **Refs**: `git -C <abs>/src rev-parse --verify '<ref>^{commit}'` must print the
  commit sha taken from this repository for that ref; a bare full sha is not
  accepted as its own proof, and an annotated tag is peeled to its commit.
- **Installer**: `install.bash` comes from `git archive` of that commit in this
  repository, never from `src/`'s working tree.
- **Installed code**: before `update`, the owner's line compares the leg's laid-down
  trees with `git archive` of the starting commit from this repository, by that
  commit's own `install.bash` `CWF_PAIRS` mapping (archive `.cwf` against `.cwf`,
  `.claude/skills` against `.cwf-skills`, and so on). The compare is content only:
  modes are `fix-security`'s job. It sets aside only the runbook's kept runtime files
  and `.cwf/version`; any other difference stops the leg and goes to the owner.
  After `update`, the same compare runs against the `rehearse-tip` commit before each
  later owner line.
- **Source**: the owner's `update` line sets `CWF_SOURCE=file://<abs>/src` too,
  which overrides `.cwf/version`'s `cwf_source`, so the verified `src/` is what
  runs.
- **Git config and hooks**: each owner line first checks that the leg's
  `git config --local --list` holds only the keys a fresh `git init` writes
  (taken once from a control repository and recorded), plus, after `update`,
  `core.hooksPath=.githooks` and `cwf.previousHooksPath`, which `update` writes;
  and that `.git/hooks/` holds only `.sample` files. The owner's own git commands
  run with `-c core.hooksPath=/dev/null`, as the runbook's undo lines do, so
  agent-writable `.githooks/` parts never run in the owner's shell.

The record holds every sha and the result of each check.

**A failing `validate`** (non-zero exit, the first one after the starting install,
or step 6): a sha256, permission or manifest violation stops the leg and goes to the
owner; any other violation the built task file causes is a fixture defect: the
fixture changes and the leg restarts. Lines `validate` reports as "not a violation"
(in Leg A, the deprecated-v2.1 note the built task is there to cause) are recorded
outcomes, not defects.

**On a refusal** (b- FR2 Leg A expects 308's `update` may stop): record the message
and the state, follow only the remedy the docs or the message name, and go on if it
works. If none is named, or it fails, the leg stops there and the case goes to the
owner as a docs-defect decision (b- Constraints).

### D7: Where the records live
- **FR1 table and FR3 checks**: in `f-implementation-exec.md`, with any fix they
  find.
- **AC2 records**: in `g-testing-exec.md`, one table per leg, one row per step:
  step, source (runbook step or message, or "deviation"), who ran it, path, message
  seen. Each leg's heading names its target sha.
- **Scratch layout**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313/rehearsal/`
  holding `src/`, `leg-a/`, `leg-b/`, created with the tmp-paths guard. A fresh
  install on restart replaces `leg-a/` and `leg-b/`, never `src/`.

### Technology Stack
- No new code. Git, the shipped `install.bash` and `cwf-manage`, and the shipped
  migration.

## System Design
### Component Overview
- **Source clone** (`src/`): the only place either install is fetched from.
- **Leg projects** (`leg-a/`, `leg-b/`): adopter-shaped git projects, one per leg.
- **Records**: f- for FR1/FR3, g- for AC2.

### Data Flow
1. `src/` (tags) → owner's install → leg project at its starting version.
2. Agent adds Leg B's task, seeds runtime files (D5), runs the first `validate`.
3. Owner's `update rehearse-tip` → laid-down tree → agent's steps 3, 5, 6.
4. Leg A only: step 7, report → judgement → owner's `--write` → validate.
5. Each step's message → g- record.

## Interface Design
### Data Models
None: the records are tables in the phase files (D7).

## Constraints
- The runbook gives the installer and `update` to the adopter's own terminal (D6).
- The owner runs agent-writable code unsandboxed, hence D6's trust boundary.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ concerns? No: one rehearsal and two read-throughs.
- [ ] **Risk**: needs isolation? No: it all runs in scratch.
- [ ] **Independence**: separable? No.

## Validation
- [x] Integration points verified: `v2.0.308`'s tasks are v2.2; `687cfb17` is
  313.3's commit; INSTALL.md steps 1–7 read.

## Review: design

Run key: `3ffdd12a7888-1795820323`

### Improvements Review

**State**: findings

Summary: the owner's git-config check allows for keys the starting installer writes and has the install line list them, but neither the 2.0.308 nor the 313.3 installer writes any git config, so the allowed set is just what git init writes

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/design/3ffdd12a7888-1795820323/improvements.md`

### Misalignment Review

**State**: findings

Summary: the owner's pre-update check compares the laid-down install path-for-path with the source commit, but the installer maps .claude/skills, rules and agents to differently named directories and generates .githooks from a template, so every leg would stop on false differences

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/design/3ffdd12a7888-1795820323/misalignment.md`

### Robustness Review

**State**: findings

Summary: the pre-update installed-code comparison ignores the installer's .claude-to-.cwf-skills path mapping and the absent .githooks so it fails every pass; update writes core.hooksPath so every later owner git-config check fails and agent-writable hooks then run unchecked; validate's expected v2.1 note is misclassed as a fixture defect

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/design/3ffdd12a7888-1795820323/robustness.md`

### Security Review

**State**: findings

Summary: the owner's unsandboxed update reads its code source from an agent-writable version file that the tree compare skips and nothing verifies, so a redirected source bypasses the checked clone; pin the source in the update command's environment

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/design/3ffdd12a7888-1795820323/security.md`

### Best-Practice Review

**State**: findings

Summary: the pre-update installed-code comparison names leg paths that the release archive does not hold under those names, and a hooks directory the installer never lays down, so it stops every leg; two step-table rows tick a leg the step does not apply to

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/design/3ffdd12a7888-1795820323/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
D1–D5 and D7 held. D6's owner step table was cut in g- to the closure reason and
`--write` (owner decision), since f-'s dry runs showed installs and updates run in the
sandbox.

## Lessons Learned
Test whether a step needs to leave the sandbox before designing its trust boundary.
