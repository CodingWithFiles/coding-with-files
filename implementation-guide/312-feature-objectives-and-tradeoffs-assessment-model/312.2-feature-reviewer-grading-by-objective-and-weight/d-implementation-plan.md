# Reviewer grading by objective and weight - Implementation Plan
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 3841b16b9a0d0a34d4ec12cf05fecf8eec149ff3
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Land c- DD1–DD5 as text edits, after the baseline replay arm has run against the
unedited tree (c- DD6).

## Workflow
Baseline arm first, then test pins, edits, hashes and gates. No new code.

## Files to Modify
### Primary Changes
- `.cwf/docs/skills/cwf-agent-shared-rules.md`: § "Standing requirements" gains the
  grading rule (c- DD1, DD2 items 1–4).
- `.cwf/docs/glossary.md`: new `grade` entry and its index line. `important finding`
  is redefined as a size, and `raised` gains the security exception (c- DD3).
- `.cwf/docs/skills/plan-review.md`:
  - line 848, the `raised` clause (c- DD3);
  - § "Weighing a finding" step 5, the reversal clause, with the `reversal:` reason
    form shown in the step-back example block (c- DD4).
- `.claude/agents/cwf-plan-reviewer-robustness.md`: lines 3, 100–101 and 103 (c- DD5).
- `.claude/agents/cwf-robustness-reviewer-changeset.md`: lines 3, 40 and 59–60 (c- DD5).
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` (documentation only, c-
  DD3):
  - POD line 330, in POD markup (`C<.cwf/docs/glossary.md#flag>`);
  - header comment line 13, as a plain `#` comment naming `.cwf/docs/glossary.md#flag`
    in plain text, like the comment lines around it.
- Five `raised` clauses (c- DD3):
  - `.claude/skills/cwf-requirements-plan/SKILL.md:56`;
  - `.claude/skills/cwf-design-plan/SKILL.md:56`;
  - `.claude/skills/cwf-implementation-plan/SKILL.md:56`;
  - `.claude/skills/cwf-implementation-exec/SKILL.md:223`;
  - `.claude/skills/cwf-testing-exec/SKILL.md:197`.

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh the sha256 of the six hash-tracked files
  above (the shared rules, the glossary, plan-review.md, both robustness agents and
  the helper), by `sha256sum` and a hand edit of each entry. All six are listed in
  the manifest, checked at d- by grep. The skills are not listed.
- `t/limit-decision-units.t:236`: TC-16 pins the glossary's raise criterion text
  "**only an important finding that is truly ambivalent**". It is re-pinned to the new
  wording and keeps its property: the glossary states the criterion once.
- Test pins for TC-16's own property, "one statement of when to raise", in the
  existing `t/limit-decision-units.t`, which already reads the glossary and the five
  skills:
  - one regex on the glossary `raised` entry. It re-pins line 236's criterion and
    names the security exception;
  - no live site outside the glossary says "only an important".
  The grade line's form and FR5's ranking are one-time acceptance checks, settled by
  Step 5's greps rather than pinned. No new test file.

## Implementation Steps
### Step 0: Integrity baseline and baseline replay arm (c- DD6), before any edit
- [ ] `git status` is clean apart from the known dotfiles and 312's h/i/j stubs.
- [ ] Run `cwf-manage validate` and record its output in f-. Expect only the 2 known
      sibling-Branch items and no sha256 item naming any of the six paths. Anything
      else: stop and report, never refresh over it.
- [ ] Pre-refresh verification (`hash-updates.md`): for each of the six hashed paths,
      record in f- `git log --oneline <last-hash-set-commit>..HEAD -- <path>`, where
      the commit is the last to touch that path's manifest entry.
- [ ] Marker precondition. A one-off scratch script,
      `<scratch>/task-312.2/marker-state`, calls `CWF::Common::read_run_marker('plan')`
      and prints `ok` or the refusal token. Only `absent` or `expired` lets the arm
      run.
      - Any other result: wait for the TTL, with a background `Monitor` loop on the
        script, and never poll in the foreground. Or stop and report.
      - d-'s own last plan-review round will be live for up to 7200 s, so expect to
        wait after d-.
- [ ] Run the baseline arm per the e- rubric: typed plan reviewers on the fixtures.
      Write each report to `<scratch>/task-312.2/replay/baseline/`. Record the blob
      hashes (`git hash-object`) of the shared rules, the glossary, plan-review.md and
      both robustness bodies.
- [ ] After the arm, check that no `*-review-output-*.out` is newer than the arm's
      start in the task scratch root, and that `git status` is unchanged. If either
      fails, stop and remove the artefact before any round reads it.

### Step 1: Test pins (red)
- [ ] Extend TC-16 with the two pins above, line 236's re-pin being one of them.
- [ ] Run `prove -Q t/limit-decision-units.t` and see it fail on the new pins.

### Step 2: Docs (c- DD1–DD4)
- [ ] Shared rules § "Standing requirements": the grade line, the size weight, the
      voices with one example per lens kind, "remove this" with the two
      dead-code-audit links, and the security citation. Links are written in link form
      (`cross-doc-references.md`).
- [ ] Glossary: the `grade` entry (one sentence, linking the shared rules); the
      `important finding` redefinition; and the `raised` exception. The exception
      includes "the author never applies one alone".
- [ ] plan-review.md: line 848's clause; the step-5 reversal clause; and the step-back
      example lines, which show `reversal: none` and `reversal: <lens>-<n> of round
      <k>`.

### Step 3: Agents and helper documentation (c- DD3, DD5)
- [ ] Both robustness bodies: the ordering is replaced by the repo-relative citation,
      the trigger becomes "trades a higher objective for a lower one", and the
      descriptions drop "correctness ordering".
- [ ] `cwf-record-finding-resolution`: line 330 in POD markup and line 13 as a plain
      comment. Then run
      `podchecker .cwf/scripts/command-helpers/cwf-record-finding-resolution`, which
      should report no errors, and run the helper with `--help` to check it still
      works.
- [ ] Before refreshing, run `git diff --stat` on each of the six paths against the
      Step 0 tree. The changes must be this task's own edits; anything else: stop.
- [ ] Refresh the six hashes as `hash-updates.md` says. Run `sha256sum <path>` for
      each, then edit that path's `sha256` in `.cwf/security/script-hashes.json`
      with the Edit tool, one entry at a time. No scripted rewrite of the manifest.
- [ ] Then run `cwf-manage fix-security` to restore working permissions to their
      recorded modes. It must report 0 unfixable: before the refresh, a stale hash is
      unfixable and its permission clamp is skipped. A sha256 item left after the
      refresh is surfaced, not smoothed.

### Step 4: Skill lines (c- DD3)
- [ ] Take `git status --porcelain` of the whole tree.
- [ ] **Primary route**: five Edit-tool replacements of the one clause each. Each one
      goes to its own permission prompt, which shows the owner the exact diff. Nothing
      runs outside the sandbox.
- [ ] **Fallback**: only if the harness refuses those Edits outright, use the bounded
      unsandboxed script below. An owner declining a prompt is an answer, not a
      refusal: stop and ask. Before any fallback, reverse every Edit already applied
      with a reverse Edit, so the script always starts from five unedited files.
- [ ] Fallback script: `<scratch>/task-312.2/skill-raised-edit` takes the five
      `SKILL.md` paths as fixed literals, not arguments. In each file it replaces only
      the clause `` `raised` — only an important, truly ambivalent finding
      ([flag](../../../.cwf/docs/glossary.md#flag)) ``, and `cwf-testing-exec`'s
      `**raised** — only …` form. It reads all five files and checks for exactly one
      match in each before writing any. If any check fails, it writes nothing.
- [ ] Fallback approval: ask with the script's path, its `sha256sum` and its contents
      in one message. The run command, which is shown at its own
      `dangerouslyDisableSandbox` prompt, is the `sha256sum -c` check of that hash
      chained with `&&` to the script. The hash is written literally in the command
      and fed to `sha256sum -c` on stdin, never read from a file, so the owner can
      match it against the approval message. So only the approved bytes can run. If the
      check fails: stop and report; never re-hash and retry.
- [ ] After either route, the whole tree's `git status --porcelain` may differ from the
      earlier one only in the five `SKILL.md` files. `git diff --numstat --
      .claude/skills` must show a one-line change, 1 added and 1 removed, in each.
- [ ] **Recovery**: on the Edit route, reverse each applied replacement with a
      reverse Edit. On the script route, restore the five paths with
      `git checkout -- <the five paths>` through the same approved route. Then report.

### Step 5: Gates
- [ ] `prove -rQ t/` in the background, started only once every edit is done
      (312.3's lesson).
- [ ] `cwf-manage validate`: expect only the 2 known sibling-Branch items.
- [ ] The FR2 live-use list. `git grep -n 'important finding\|#important-finding'`
      over `.cwf .claude` must name only the amended sites, and each must agree with
      the new entry (b- FR2 AC).
- [ ] FR3 inspection. `git grep -n 'Grade:'` over `.cwf/lib .cwf/scripts` must show
      that no parser reads the grade.
- [ ] FR5 inspection. `git grep -n -i 'correct > maintainable\|correctness ordering\|maintainab.*perform'`
      over `.claude/agents` must print nothing. The third alternative covers the
      prose form at plan-reviewer lines 100–101.

## Code Changes
None. Every change is prose, POD or a test pin.

## Risks
- **The marker wait**: up to 2 h of wall-clock time between d- and f- Step 0. It is
  accepted, and nothing else is blocked.
- **The skill-edit script's matching**: it refuses anything other than exactly one
  match per file, and the diff-stat check bounds what it can change.
- **Test pins on live text**: TC-16's re-pin keeps its property and is reviewed in f-'s
  changeset round.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
All of c- DD1–DD6 land in f-; nothing is deferred. The changed replay arm runs in g-.

## Decomposition Check
1 of 5 signals (Risk, isolated by the replay) — no decomposition.

## Review: implementation

Run key: `f7caf87f0dea-1795548670`

### Improvements Review

**State**: no findings

Summary: last round's fix is in (skill lines are edited with the Edit tool first, the script is only a fallback); keeping the fallback fully specified costs less than re-planning if the edit is refused, and the plan has no part left to remove

### Misalignment Review

**State**: no findings

Summary: the new Edit-tool route for the skill lines, the hash-checked fallback run and the widened gate grep all follow the shell and scratch-path conventions; the hash refresh still follows the hash-update convention

### Robustness Review

**State**: findings

Summary: if the five skill-line Edits stop partway the tree is left mixed, since the planned git-checkout recovery cannot run through the Edit route and the fallback script refuses files already edited

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/implementation/f7caf87f0dea-1795548670/robustness.md`

### Security Review

**State**: findings

Summary: the unsandboxed fallback's hash check does not say the approved hash is written into the command itself; a checksum file in writable scratch could be rewritten together with the script, so the check would pass on swapped bytes

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/implementation/f7caf87f0dea-1795548670/security.md`

### Best-Practice Review

**State**: no findings

Summary: the plan follows the applicable Perl and Claude Code practices; this round's Edit-tool route for the skill lines replaces an unsandboxed script run with prompted edits, which narrows privilege, and the POD-check fix from the design phase is still in place

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
