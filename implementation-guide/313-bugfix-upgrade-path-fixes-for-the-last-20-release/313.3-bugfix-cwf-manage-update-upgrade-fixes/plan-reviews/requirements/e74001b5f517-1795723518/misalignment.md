<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 313.3
     Window start: e74001b5f517507154025b320434a9e7fe64d1dc   Run key: e74001b5f517-1795723518
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — as improvements; reversal: none
- misalignment-1: applied — moot: NFR5 removed (improvements-1), so no second stack derivation is required (Simple)

I reviewed the misalignment lens for `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/b-requirements-plan.md` (requirements). The plan is aligned with existing code except for one gap, in NFR5.

**Inputs**
- **Alignment set:** degraded. It has one defect: the `applies-when` of `central-template-pool` is truncated. That entry does not apply to this plan.
- **Entries that apply:** `hash-updates.md`, `standing-requirements.md`, `shell-hygiene.md`, `perl.md`, `git-path-output.md` and `glossary.md`.
- **Changeset:** the window holds only the plan file, because plan-reviews are excluded. There was no code to review.
- **Source history:** 2 of the 8 in-scope paths had history supplied. None of the missing ones was needed for what follows.

**Prior round's findings, checked against the current file**
- **misalignment-1:** applied. FR1 and NFR3 take the runtime set from the manifest's `gitignore-entries` artefact, and a test fails if they drift. `.cwf/install-manifest.json` lines 7–17 match the paths FR1 lists.
- **misalignment-2:** applied. FR3's migration condition is now the one `validate` uses. That check is `CWF::Validate::Workflow::unmigrated_tasks`, at cwf-manage line 1215.
- **misalignment-3:** applied. The Constraints now cite `docs/conventions/perl.md`. The new FR2 design keeps runtime files in place, so the plan no longer has a write-back path.
- **misalignment-4:** applied. FR7 now covers § "Method 1: Git read-tree" and § "Method 2: File Copy".

**Also checked**
- All four `INSTALL.md` sections the plan cites exist (lines 109, 210, 394 and 514).
- The refusal message's current restore text is at cwf-manage lines 719–722. NFR3's test would tie it to `INSTALL.md`.
- Hash refresh is in the Constraints, and NFR2 follows `shell-hygiene.md`'s rule of one-line commands.

## Findings

1. **NFR5's "rebuilds it from the branch" is work an existing helper already does, but the plan doesn't name it.**
   - The helper is `CWF::TaskStack::sync_head` (`.cwf/lib/CWF/TaskStack.pm` line 340), which backs `task-stack sync`.
   - It sets the stack to `expected_for_head`: the stack derived from the checked-out branch. It does this under the stack lock, and it already warns about the unresolved and corrupt cases.
   - NFR5 and AC7 describe the same result without referring to it. That leaves room for c- to write a second derivation that could disagree with the one `task-stack sync` and the hooks use.
   - Fix: NFR5 should say the rebuild is the one `task-stack sync` performs, i.e. `sync_head`. Its "says so" line can then come from that helper, or be added beside it.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: rebuilding a removed task stack from the branch is left unattached to the existing task-stack sync helper, inviting a second derivation that can disagree with it
```