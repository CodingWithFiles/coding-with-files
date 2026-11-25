# Objectives and tradeoffs assessment model - Implementation Plan
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Review Anchor**: af6ddcf60cebeb0ae2ea03225e2eddd0cb44ba01
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Land c- DD1–DD7 as prose and test edits: the new standing block and `## Applying the
model` section, the rename surface (c- DD6), the retired design-priority list (c- DD5,
which supersedes b- FR4's AC), and the backlog notes (c- DD7). Subtask creation is g-'s
last step (c- DD7), not this plan's.

## Workflow
Edit the test pins first (they fail against the old convention), then the convention
(they pass), then the citing surfaces, then hashes, then `prove` and `validate`.

## Files to Modify
### Primary Changes
What each file's edit contains is its row in c- DD6 (and DD3/DD4 for the convention);
this list carries paths and hash status only.
- `.cwf/docs/conventions/standing-requirements.md` (hashed)
- `.cwf/docs/glossary.md` (hashed)
- `.cwf/docs/skills/cwf-agent-shared-rules.md` (hashed)
- `.cwf/docs/workflow/phases/design.md` (hashed)
- `.cwf/docs/workflow/phases/requirements.md` (hashed)
- `.cwf/docs/workflow/phases.md` (hashed)
- `.cwf/docs/skills/task-type-inference.md` (not hashed)
- `.claude/skills/cwf-design-plan/SKILL.md` line 42 (not hashed; see Risks). The
  "(see `phases/design.md`)" parenthetical in DD6's wording is dropped: the skill's Step 5
  already cites `.cwf/docs/workflow/phases/design.md` in full.
- `.cwf/templates/pool/c-design-plan.md.template` (not hashed)

### Supporting Changes
- `.cwf/scripts/command-helpers/template-copier-v2.1` line 832 — comment only (hashed)
- `t/template-copier-standing-requirements.t` — lines 158, 162, 173, 174 (test name →
  "Useful carries a real U+2014…"), 321, 322 (die message → "fixture: Efficient line not
  found")
- `.cwf/security/script-hashes.json` — refreshed `sha256` for the seven hashed files
  above, in the same commit (`hash-updates.md` § Plan-time disclosure)
- `BACKLOG.md` — five one-line notes (Step 6)

**New parts (b- NFR3, AC7):** none. No helper, file, flag or field is added; the only new
structure is one heading, `## Applying the model`, inside an existing file.

## Implementation Steps
### Step 0: Integrity baseline
- [ ] `cwf-manage validate` is clean before any edit, so every hashed file matches its
      recorded `sha256`. A sha256 mismatch here → stop and surface to the owner; do not
      edit or refresh that file.

### Step 1: Test pins first
- [ ] In `t/template-copier-standing-requirements.t`: lines 158 and 173 match
      `\*\*Useful\*\* \x{2014}`; line 174's name and line 322's die message name `Useful`
      and `Efficient`; line 321's anchor becomes `^(\*\*Efficient\*\*)`; the comment at
      line 162 names "`**Useful** —`, U+2014". The `unlike` double-encoding check (line
      175) is unchanged.
- [ ] `prove t/template-copier-standing-requirements.t` fails (old convention).

### Step 2: The convention (c- DD3, DD4)
- [ ] Replace the `## Standing Requirements` section with c- DD3's block text with the
      two-space list indent removed, otherwise byte for byte. It stays the last section.
      Every line of it, `**Useful**` … `**Efficient**` included, starts at column 1 (TC-H
      anchors on `^\*\*Efficient\*\*`).
- [ ] Add `## Applying the model` immediately above it with c- DD4's four rules.
- [ ] Rewrite the Index Entry summary ("The four standing requirements — Useful, Correct,
      Simple, Efficient — …") and applies-when ("…argues that a more useful, correct or
      simpler alternative was available").
- [ ] Replace "There is no per-task and no per-project override." with the FR1.7
      sentence; rewrite `## Why`'s "Four sentences" opening to fit.
- [ ] `prove t/template-copier-standing-requirements.t` passes. Count the spliced
      section: ≤ 22 lines (AC6).

### Step 3: Citing surfaces (c- DD2, DD5, DD6)
- [ ] Each file in Primary Changes after the convention, as c- DD6's row for it says.
- [ ] `.cwf/docs/workflow/phases/design.md`, the skill and the template meet c- DD5's
      amended FR4 AC (e- carries the check).
- [ ] `template-copier-v2.1` comment: "the spliced block's text is non-ASCII (an
      em-dash)". No code line changes; `git diff` shows one comment line.

### Step 4: Hash refresh (`hash-updates.md`)
- [ ] For each of the seven hashed files, `git log --oneline <last-hash-commit>..HEAD --
      <path>` is empty: this task's edits are uncommitted, and Step 0 showed the
      committed bytes match. Any commit listed, or a Step 0 mismatch → stop and surface
      to the owner; do not refresh.
- [ ] `sha256sum` each and edit its `sha256` in `script-hashes.json`; permissions keys
      unchanged.
- [ ] `cwf-manage validate` is clean.

### Step 5: Rename sweep
- [ ] `git grep -nE "R1.{0,3}R4|\`R[1-4]\`|\bR[1-4] (—|Correct|Clear)|\bR[1-4] (carries|line not)|Correct, Clear|Correct → Clear|design priorit"`
      over b- FR3's scope (tracked files, minus `implementation-guide/`, `CHANGELOG.md`,
      `BACKLOG.md`) returns only `t/plan-mechanical-check.t` lines 267–270 and 378
      (`$SR_BLOCK` and its subverted line, kept, b- NFR5). Any other hit is a leftover.

### Step 6: Backlog notes (c- DD7, b- FR5)
Through `backlog-manager modify --uid=<UID> --append-body-file=<scratch>/task-312/<n>.md`:
- [ ] "Give the exec-phase improvements reviewer the trade-off and ongoing-cost prior"
      (`ZH2QAfdJyfAXrUxs0NrWhA`) — weighting half goes to 312.2; A/B replay kept.
- [ ] "Weigh inverting the improvements reviewer's input" (`rx2T1PFwaekTB6s7qo2LOA`) —
      not absorbed by 312.
- [ ] "Decide the Task 304 review-round recommendations" (`sYXJYSKF1V4Ygsnl6ReStg`) —
      evidence for 312.3; decisions stay here.
- [ ] "Add a .cwf.local/ override root for shipped artefacts" (`Yt_5sLTFUpMgi1aBPoSrGA`)
      — project-level weighting factors (312 FR1.7) wait on this.
- [ ] 312's own entry (`-Lx6bjfn-ttHY_LVc2Z-Cw`) — its design.md bullet is superseded by
      312 c- DD5.

### Step 7: Gates
- [ ] `prove -rQ t/` passes (run in the background).
- [ ] `cwf-manage validate` clean; `backlog-manager validate` clean.

## Code Changes
### Before (convention, spliced section — 22 lines, ends the file)
```
## Standing Requirements
<!-- These four come first, in every task, always. ...
**R1 — Correct**: It has to actually work ...
**R4 — Efficient**: Only after the above ...
```

### After
c- DD3's block text, verbatim (18 lines), preceded by `## Applying the model`.

## Risks
- **`.claude/skills/` is write-denied in the Bash sandbox.** The SKILL.md edit uses the
  Edit tool, which may prompt the owner. If it is refused, stop and ask; do not route
  around it.
- **Skills and agent docs are session-cached.** The changed SKILL.md and shared rules
  take effect in a fresh session; g- notes it.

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

## Decomposition Check
0 of 5 signals: one docs-and-tests change, landed together (c- Decomposition Check).

## Review: implementation

Run key: `053fd1306487-1795526349`

### Improvements Review

**State**: no findings

Summary: both earlier duplication findings are applied; the implementation plan now cites the design for each edit and the amended acceptance criterion, adds nothing new, and its integrity checks are ones the hash convention requires

### Misalignment Review

**State**: no findings

Summary: both earlier alignment fixes are in place, the rename sweep now leaves only the intentionally kept test fixture, and the plan reuses existing helpers and the hash-refresh procedure without adding any new part

### Robustness Review

**State**: no findings

Summary: earlier gaps are closed: the hash refresh now stops on a pre-existing mismatch, the design block is copied without its list indent, and the rename sweep's leftovers are named by path and line (confirmed by running it)

### Security Review

**State**: no findings

Summary: prose, test-pin and comment-only edits; a validate baseline before editing and an empty-history check before refreshing now stop on any existing hash mismatch instead of absorbing it, and owner settlement of security cuts is kept

### Best-Practice Review

**State**: no findings

Summary: the implementation plan's test-first order, test label renames and rename-sweep pattern now cover every old R1 to R4 label in the splice test, consistent with the Perl testing and documentation practices

## Status
**Status**: Finished
**Next Action**: plan review (implementation)
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps done as planned.

## Lessons Learned
None.
