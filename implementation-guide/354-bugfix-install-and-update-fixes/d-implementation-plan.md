# Install and update fixes - Implementation Plan
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Template Version**: 2.2

## Goal
Make the documented install, update, undo and remove steps commit what CwF needs, leave out what is private, and end in a passing `validate`, as c- D1–D12 decide.

## Trade-offs
- **Spends / buys**: spends reading time (longer guide steps, one dense shell line); buys correctness of the committed tree and secrecy of a moved hook.
- **Expected size**: about 250 lines added, 40 removed: guide 100, `/cwf-init` 25, `cwf-manage` 10, tests 110
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `INSTALL.md` - upgrade steps 2, 3, 5 and 6; both undo sections; prerequisites; the phase-file migration; Method 1's removal; Post-Install Setup
- `.claude/skills/cwf-init/SKILL.md` - step 7b's sentence on the seeded file, step 8, the success criterion for the init commit
- `.cwf/scripts/cwf-manage` - `restore_block`, the text around it in the sha256 refusal, and the closing line of `fix-security`
- `README.md` - the git version

### Supporting Changes
- `.cwf/security/script-hashes.json` - the new sha256 of `cwf-manage`, in the same commit
- `t/cwf-manage-fix-security.t` - the new ending
- `t/cwf-manage-update-end-to-end.t` - the save advice, on both refusals
- `t/install-guide-commands.t` (new) - runs the guide's and the skill's own lines in scratch repositories

## Implementation Steps
### Step 1: Tests first
- [x] `t/install-guide-commands.t`: a helper finds the fenced `bash` blocks of a named section with `CWF::MarkdownParser`, takes the one that holds a given text, fails when there is not exactly one, and strips the list's indentation. Each case has a scratch repository of its own. Single git lines are run one by one with `run_printed_line`, so that a line that may fail is seen to fail alone. A block that needs a shell (the link block, Method 1's removal) is written to a script file as it stands and run with `run_cmd`; `run_printed_line` is not widened. Cases:
  - `/cwf-init` step 8 with every path present: the index holds every CwF path, and no file of the user's own beside a CwF link under `.claude/`
  - the same with no tool-check settings, no `.claude/agents` and no `.gitattributes`: only the two lines that name those paths fail, and the rest is staged, the skill and rule links by name
  - `.githooks` with a `50-repo-default`: it is not staged, and the listing line names it
  - upgrade step 3: links added and deleted by the update are staged
  - the link lines after an undo: links in git, links not in git, an old release with no agents directory, and a repository with no `.claude/` left. Each gives exactly the restored release's links, with nothing staged beyond `HEAD`
  - Method 1's removal, with the links in git and with them untracked: no CwF path the block names is left in git or on disk, and the user's own rule stays
- [x] `t/cwf-manage-fix-security.t`: the live run ends `recorded files: OK`; the dry run does not
- [x] `t/cwf-manage-update-end-to-end.t`: the refusal of a kept path on a resumed update prints the save advice too; the sha256 refusal prints it once
- [x] Run them and see them fail for the reason each names, except the three that hold already (Step 5)

### Step 2: `cwf-manage`
- [x] `restore_block`: first the save advice, with `-uall`, "of your own", read before putting back, compare with `<hook>.cwf-moved`; then the restore lines, unchanged; then what follows them: the check line must print nothing, and the links are made again with the lines of the named guide section
- [x] Keep the phrase "save any hook parts of your own" and exactly four indented `git` lines: `t/cwf-manage-update-end-to-end.t` reads both, and runs the four
- [x] The sha256 refusal loses its own copies of those two sentences and keeps the rest. The kept-path refusal prints `restore_block` as before
- [x] `fix-security` ends `repaired <n> file(s); recorded files: OK`
- [x] Refresh the sha256; run `cwf-manage validate`

### Step 3: `INSTALL.md`
- [x] Prerequisites: Git 2.31+
- [x] Step 2: update between tasks, or on the open task's branch (D10); a left-out moved hook is no reason to stash (D11)
- [x] Step 3: the link lines, `.githooks` with the exclusion, the listing line, each group on a line of its own (D1–D3)
- [x] Step 5: on an open task's branch, run steps 5 and 6 before the task closes; another checkout with untracked links (D10, D12)
- [x] Step 6: the missing `versioning.major_minor`, with its command, its by-hand form, and what to commit (D6)
- [x] The migration section: it sees only the tasks of the branch it runs on. Step 7 already points there
- [x] Uncommitted undo: save and put back (D11); the link lines (D4) in a block after the restore block, which stays first
- [x] Committed undo: point to the link lines; stop when the commit also holds other work; drop the claim that links are untracked
- [x] Method 1's removal (D5). Method 2's removal is unchanged: it has no git step
- [x] Post-Install Setup: the first confirmation (D7) as step 6, after the existing ones, with a pointer from step 1. Other files name "4. Git hooks" by its number, so none moves

### Step 4: `/cwf-init` and `README.md`
- [x] Step 8 in groups, as D1–D3; the agent names a left-out moved hook and what the user can do, and never prints its contents
- [x] Step 7b's sentence and the success criterion agree with step 8
- [x] Git 2.31+ in `README.md`

### Step 5: Validation
- [x] The full suite, `cwf-manage validate`, and the trials that c- leaves to f-: a second clone that holds untracked links (D12); the open-task trial (D10) again, on the finished text
- [x] Three assertions that hold before the change are checked against code broken on purpose, then restored: the live ending printed on a dry run, the old advice left in the sha256 refusal, and the `.githooks` exclusion dropped
- [x] The link block in zsh, if it is installed; if not, g- says that it was only read
- [x] Every other place that quotes the old text: search for `validate: OK`, `Git 1.7`, `links are untracked` and the old `git add` lines

## Code Changes
The link block (D4), the one difficult part. It takes names from git, quotes each, and builds no command from one:

```bash
mkdir -p .claude/skills .claude/rules .claude/agents
find .claude/skills .claude/rules .claude/agents -maxdepth 1 -type l -name 'cwf-*' -exec rm -f {} +
git ls-tree --name-only HEAD -- .cwf-skills/ .cwf-rules/ .cwf-agents/ | grep '/cwf-' | while IFS= read -r p; do ln -s "../../$p" ".claude/${p#.cwf-}"; done
git -c core.hooksPath=/dev/null reset -q HEAD -- ':(glob).claude/skills/cwf-*' ':(glob).claude/rules/cwf-*' ':(glob).claude/agents/cwf-*'
```

The staging lines for the links and the hooks, the same in the guide and the skill. A `git add` stages nothing when one of its patterns matches nothing, so each pattern has its own line:

```bash
git add -- ':(glob).claude/skills/cwf-*'
git add -- ':(glob).claude/rules/cwf-*'
git add -- ':(glob).claude/agents/cwf-*'
git add -- .githooks ':(exclude,glob).githooks/*.d/50-repo-default'
git status --short -uall -- ':(glob).githooks/*.d/50-repo-default'
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished. Deferring any of it needs the owner's approval.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 354
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done; the deviation is in `f-`.

## Lessons Learned
Trying the draft in a scratch clone during the plan rounds settled what the reviewers asked.
