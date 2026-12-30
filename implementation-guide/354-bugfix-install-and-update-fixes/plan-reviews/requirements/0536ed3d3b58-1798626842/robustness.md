<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 354
     Window start: 0536ed3d3b58ba6fd186d9dca3185441e350a6f5   Run key: 0536ed3d3b58-1798626842
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; FR2 now states the outcome of both undo routes, with its own criterion
- robustness-2: applied — important; as security-1
- robustness-3: applied — important; FR2 covers the remove steps
- robustness-4: applied — important; FR3 covers both cases and says to commit the file
- robustness-5: applied — important; the user's own files in AC1 and AC3 are a skill, an agent and a rule
- robustness-6: applied — minor; FR5 has the observable test, AC6 a recorded list; the a- criterion follows FR5

I checked the plan against `INSTALL.md` (upgrade, undo, install and remove sections), `.claude/skills/cwf-init/SKILL.md`, `cwf-version-seed`, `cmd_fix_security` in `cwf-manage`, the install manifest's ignore entries and the four backlog entries. I read the code and ran no scenario. I did not open the two source-history artefacts, because no finding turns on them.

FR1, FR2 and FR6 match real faults. The ignore entries cover the runtime files that a wider `git add .cwf` would meet. The gaps are in what follows from tracking the links, and in acceptance criteria that would pass on a broken result.

## Findings

1. **Once the links are tracked, reverting the first such upgrade can delete every CwF link**

   Location: FR2 ("they stop saying that the links are not in git"), AC3.
   - Existing installs mostly have untracked links: `INSTALL.md` step 3 never named them, and init stages only `.claude/rules/`. The first upgrade commit under the new step therefore adds all the skill and agent links, not only the new ones.
   - `git revert` of that commit, as "Undoing a committed upgrade" step 2 directs, then removes them all, including links for skills the restored release still has.
   - If the text about restoring links is simply dropped, the user is left with no CwF skills or agents and no warning. `fix-security` in step 3 would then report the missing agent links, and the guide says to stop there.
   - The uncommitted undo has a related gap. Its `reset` line names no `.claude/` path, so links already staged in step 3 stay staged.

   Fix: have FR2 require that both undo sections leave exactly the links the restored release has, whether or not the links were tracked before the upgrade. Add an AC that runs both undo paths from an install whose links were untracked, then checks the links and `fix-security`.

   Grade: Correct, important

2. **Init would commit the user's private git hooks without a look**

   Location: FR1 and the "CwF's files" definition, which includes `.githooks/` whole.
   - `/cwf-init` step 6b-apply moves existing hooks to slot 50, so `.githooks/*.d/50-repo-default` can hold content from the private `.git/hooks/`.
   - The upgrade steps warn the user to read those parts before staging. Init has no such warning, and there the agent stages and commits by itself.
   - FR1 protects the user's own files only under `.claude/`. The a- plan names this risk, but its mitigation is the guide's warning, which init does not show.

   Fix: have FR1 say what init does with a moved `50-repo-default` part: leave it unstaged and name it, or ask the user first. Add an AC with an existing private hook.

   Grade: Correct, important

3. **The remove steps break once the links are tracked**

   Location: missing from FR1 and FR2.
   - `INSTALL.md` "Method 1 > Remove" runs `git rm -r` on the four directories, a plain `rm -f` on the links, then `git commit -m`.
   - With tracked links, those deletions are never staged. The removal commit keeps every link, and each clone gets dangling ones.

   Fix: include the remove section in FR2's list of corrected passages. The change is one line that stages the link removals.

   Grade: Correct, important

4. **The `major_minor` fix does nothing when a `versioning` block already exists**

   Location: FR3, AC4.
   - The backlog entry proposes `cwf-version-seed --fresh`. That helper never writes over an existing block: with `versioning` present but no `major_minor`, it prints "not seeding" and exits 0, and `validate` still fails.
   - AC4's "a project whose configuration lacks `versioning.major_minor`" covers both cases, but the command fixes only one.
   - The fix also edits `cwf-project.json` at step 6, after the upgrade commit in step 3. Nothing says to commit it, which misses the task's goal of a committed install.

   Fix: state in FR3 and AC4 that the command is for a config with no `versioning` block, and that otherwise the user sets the key by hand as the message says. Have the sentence also say to check the seeded value and commit the file.

   Grade: Correct, important

5. **The "user's own files stay unstaged" checks omit rules, the one kind staged wrongly today**

   Location: AC1, AC3.
   - Init's current step stages `.claude/rules/` as a whole directory, so a user's own rule is committed.
   - AC1 tests only a user's agent and skill, and AC3 only an agent. An implementation that keeps `.claude/rules/` passes both while breaking FR1.

   Fix: add a user-owned rule to AC1, and a skill and a rule to AC3.

   Grade: Correct, important

6. **The git version criterion does not require looking at every option**

   Location: FR5, AC6.
   - "What every CwF command needs" can be read as what all commands have in common, not as the highest version any ordinary command needs.
   - AC6 checks that no needed option is newer, but asks for no list of the options examined. A missed option would pass unnoticed, which is how the current figure went wrong.
   - There are version-dependent options on optional paths, such as `--no-lazy-fetch` for partial clones in `.cwf/lib/CWF/Upstream.pm`, so the classification needs recording.
   - The a- success criterion says "every git option CwF's shipped scripts need", with no exception for optional paths. The two disagree.

   Fix: word FR5 as "the highest version that any non-optional path needs". Have AC6 record the options examined, each with its release and whether it is optional. Align the a- criterion.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
security: 2
summary: tracking the .claude links makes reverting the first upgrade delete them all and breaks the remove steps; init would commit private git hooks unseen; the version-seed fix does nothing when a versioning block exists; checks omit user-owned rules
```