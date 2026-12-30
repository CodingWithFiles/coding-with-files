<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 354
     Window start: 0536ed3d3b58ba6fd186d9dca3185441e350a6f5   Run key: 0536ed3d3b58-1798626842
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; as security-1
- misalignment-2: applied — important; as robustness-1
- misalignment-3: applied — minor; FR2 states the outcome for each route. The refusal text of `cwf-manage` stays: it is printed before anything is staged by step 3
- misalignment-4: applied — important; FR2 covers the remove steps; init's commit takes in the links of a Method 1 install, and the plan says so
- misalignment-5: applied — minor; as improvements-3

I checked the plan against the alignment set, `INSTALL.md`, `README.md`, `/cwf-init`'s SKILL.md, `cwf-manage` (`update`, the refusal text, `fix-security`) and the five backlog entries it names.

The alignment set reports `dropped: 0, defects: 1`. The defect is a truncated `applies-when` for `central-template-pool`. That entry concerns templates and phase sets, which this plan does not touch, so it does not weaken this review.

These parts are aligned:
- FR3 and FR4 rest on helpers that already exist (`cwf-version-seed --fresh`, and the line `security-review-changeset` prints).
- FR6 brings the real run into line with the dry run, which already avoids `validate: OK` and has a test for it (`t/cwf-manage-fix-security.t:381`).
- The claim that the fifth issue needs no change is right: upgrade step 5 precedes step 6, and `INSTALL.md:252-253` says what the plan quotes.

All five findings below come from reading; I ran no trial.

## Findings

1. **FR1 commits `.githooks/` without the review step the project already requires**
   Location: FR1, Definitions ("CwF's files") and AC1.
   - The definition lists `.githooks/` whole, so init's commit takes it whole. But init moves the user's private `.git/hooks/` hooks to `.githooks/<hook>.d/50-repo-default`.
   - `INSTALL.md:200-202` and `:728-733` say to read each such part before committing, because it may hold things the user does not want committed.
   - FR1 protects the user's own files only "under `.claude/`". The a- plan's mitigation is to keep the guide's warning, but `/cwf-init` step 8 has no such warning to keep.
   - Fix: FR1 should say that a `50-repo-default` part is shown to the user before it is staged, as the guide already requires. Add a project with an existing private hook to AC1.
   Grade: Correct, important

2. **Making the links tracked breaks the committed-upgrade undo for existing installs, and FR2 only asks for a wording change**
   Location: FR2, second sentence; no AC covers undo.
   - Existing installs mostly do not have the skill and agent links in git: the old init and update steps never staged them. The first upgrade under the new step 3 therefore adds all of them in the upgrade commit.
   - Reverting that commit, as `INSTALL.md:317-325` directs, then deletes every link that commit added, not only those the release changed. Removing the "links are untracked" sentence without a replacement leaves the user with no skills or agents.
   - Fix: FR2 should require that both undo sections leave the previous release's links in place, whether or not they were in git before the upgrade. Add an AC that reverts such an upgrade.
   Grade: Correct, important

3. **FR2 misdescribes the uncommitted undo and misses its second copy**
   Location: FR2, "The two undo sections ... stop saying that the links are not in git".
   - Only the committed section says that (`INSTALL.md:322-323`). The uncommitted one (`:292-293`) says to remove added links and restore deleted ones. Its `reset` line does not name the links, so any that step 3 has staged stay staged.
   - `cwf-manage` prints parallel restore advice after a sha256 refusal (`cwf-manage:981-983`), and the guide says the refusal prints "these same lines". If the undo block changes, that output must change with it. The plan counts only "one message" of code.
   - Fix: state what each section must do, and say whether the refusal text changes too.
   Grade: Correct, minor

4. **Two other `INSTALL.md` passages depend on whether the links are tracked, and the plan covers neither**
   Location: FR2 and the Backlog section.
   - Method 1's Remove (`INSTALL.md:562-566`) deletes the links with plain `rm -f`, then commits. Once the links are tracked, that commit leaves them in `HEAD` as dangling links. This follows directly from FR1 and FR2.
   - Method 1's install commit (`:496`) leaves out all three kinds of link. The backlog entry "The upgrade steps end in a failing validate and leave new agent links uncommitted" names that commit and says "Fix all of these together". The plan closes the entry without mentioning it.
   - Fix: add the Remove block to FR2. For the install commit, either fix it or record that init's commit now picks the links up, so the entry closes with a reason.
   Grade: Correct, important

5. **FR4 would write a second copy of upgrade step 8**
   Location: FR4 and its "a short paragraph".
   - `INSTALL.md:241-250` already explains the refusal, the printed `!` line, that it accepts the range without review, and what to check first. It links to "Where a task's chain starts" in `.cwf/docs/skills/security-review.md`.
   - Fix: have the fresh-install text say only what is new (it happens on the first task, and confirm while only `a-` is committed) and link to that passage for the rest. This also fits the plan's own rule that each fact goes in one place, and `docs/conventions/cross-doc-references.md`.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 5
security: 1
summary: init would commit users' private git hooks without the review the guide requires, and tracking the .claude links breaks the guide's upgrade-revert and removal steps, which the plan does not cover
```