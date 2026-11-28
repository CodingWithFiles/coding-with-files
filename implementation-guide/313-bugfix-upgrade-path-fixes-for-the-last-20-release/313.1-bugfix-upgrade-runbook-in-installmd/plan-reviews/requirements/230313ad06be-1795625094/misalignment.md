<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 313.1
     Window start: 230313ad06be7a9ae28c39ef19878aa74d9f7820   Run key: 230313ad06be-1795625094
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — `fix-security` moved after `update` and restart, before `validate`, for every install; DF3 records why (Correct)
- misalignment-2: applied — FR1 links the v2.2 migration section and "Reviewing an update"; FR7 names Quick Install's management and restart paragraphs (Simple)
- misalignment-3: applied — FR3 rules out Method 2's manual re-copy too; within the owner's accepted "update is the only route" (Correct)
- misalignment-4: applied — FR5 gives the source through `CWF_SOURCE` and links § "Installing from a local clone" (Simple)

Misalignment review: 313.1 b-requirements-plan.md (requirements)

**What I checked.** I read the plan against the current `INSTALL.md` (Quick Install lines 72–146, the method table at 153–156, Method 1 § Update and the v2.2 migration section at 247–292, Method 2 § Update at 350–356). I also read the code behind the steps: `cmd_update`, `resolve_source` and `check_clean_tree` in `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage`.

**Alignment set.** These entries' conditions are met, and the plan breaks none of them:
- standing-requirements: the block is verbatim and the trade-offs are stated.
- shell-hygiene: NFR2's one-line commands are consistent with it.
- cross-doc-references: FR6 adds links, but nothing about them is decided yet at requirements level.
- hash-updates: does not apply, because `INSTALL.md` is not recorded in `script-hashes.json`.

The set is degraded: `defects: 1` (central-template-pool, applies-when-truncated). That entry would not apply here anyway, since no template changes.

## Findings

1. **The permission-repair step is placed before `update`, but the Goal places it before the first validate, and `update` already repairs permissions.** FR1 orders the steps as "repair permissions on an old install; run `cwf-manage update <tag>`". The Goal and the a- criterion say to run `fix-security` before an old install's *first validate*. These are different points in the sequence. Current `cmd_update` already applies exact recorded permissions over the finished laydown (`apply_exact_perms_or_die`, cwf-manage:742, since Task 268). For an updater that has this step, the repair duplicates work `update` does. For an older updater that lacks it, the permission drift comes from the laydown, so a repair *before* `update` does not fix it. The requirement should do three things:
   - place the repair at the point the code needs it (after `update`, before `validate`);
   - say it applies only to an updater older than the exact-perms step;
   - have AC1 check that placement against `cmd_update`.

   Grade: Correct, important

2. **The requirement does not name the existing passages that already hold runbook steps, so NFR3 cannot be checked.** FR6 names only the two method Update sections and the method table. Several other passages already state parts of the order:
   - Quick Install's owner-terminal paragraph (`INSTALL.md` 72–75): FR2's reason, already written;
   - the management block and restart line (79–90): the update and restart steps;
   - the recovery subsection (109–146);
   - `#### Format v2.2: migrating phase files` (255–284): FR1's final step and FR2's terminal reason.

   The a- plan lists Quick Install's management and recovery paragraphs as touched; b- dropped them. FR1 and FR6 should say which of these the runbook links to (the migration section in particular should stay the single home of its steps) and which are cut down to a link. Without that, "no step restated in two places" has nothing to check against.

   Grade: Simple, important

3. **Method 2's manual re-copy is left as an update route that drops the same artefacts.** FR3 rules out only the quick installer. Method 2 § Update (350–356) and the table's "Re-copy from newer release" describe a hand-run remove and copy. That route also skips the `post-checkout` hook, the `CLAUDE.md` preamble and the `.gitignore` lines, which `update` applies through `cwf-apply-artefacts` (cwf-manage:733). `cmd_update` already supports a `copy` install (line 676), and FR5's `file://` source covers the air-gapped case the copy method exists for. FR3 should cover the manual re-copy too, or the requirement should record why it stays. "Point at the runbook" (FR6) does not settle whether the re-copy steps remain as an alternative. If removing them narrows what the owner accepted, put that to the owner as a decision.

   Grade: Correct, important

4. **FR5 should reuse the existing source mechanism rather than describe a new one.** `update` takes its source from the `CWF_SOURCE` environment variable, falling back to `cwf_source` in `.cwf/version` (`resolve_source`, cwf-manage:169–176). `INSTALL.md` already documents `CWF_SOURCE=file://…` for the installer (table at line 41, § "Installing from a local clone"). The requirement should state that the runbook gives the `file://` source through that same variable and links the existing section, so the doc does not grow a second description of it.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: permission repair is ordered before update though update already clamps perms; existing passages and the copy-method re-copy route are left unreconciled with the single runbook
```