<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 292
     Plan revision: 5ed864ad706ed815069fa55192af61403b73853a   Run key: 5ed864ad706e-1791029304
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Harness injection detector fired on this report in the parent channel (pattern: settings-json), on its references to `.claude/settings.json`; bytes here are pre-neutralisation. No directive acted on.
- 1 NFR5 methods clause duplicates FRs: applied — deleted.
- 2 per-fix output line: applied — dropped; FR3 keeps its own reporting.
- 3 NFR1 unmeasurable: applied — reduced to "no new network or full-tree pass beyond one permission sweep".
- 4 AC3 regression case note: n/a — kept, marked regression.

**Prior context:** I read `a-task-plan.md` in full. No previous round. I took the worktree change record as read: this is the first round, and the file under review is the subject. I did not read the two source histories (`.claude/settings.json`, `workflow-steps.md`) because no requirements-level question here turns on them. None was missing that I needed.

**Checked:** each FR/NFR/AC against the six items and five open decisions (OD1–OD5) in the a-plan. I also checked the codebase for the alternatives that already exist. `cwf-manage` carries the `fix-security` clamp. In `.cwf/scripts`, the only quoted `2.0` literal is `context-manager.d/version`. Tests exist as `t/install-bash-read-tree.t`, `t/install-bash-reinstall.t`, `t/cwf-apply-artefacts.t`, `t/cwf-claude-settings-merge.t` and `t/template-copier-*.t`.

**Overall:** the FRs are as small as the six items allow. Each maps to one item, and each leaves the smaller option open to design: detect-and-explain for FR4, document-instead for FR2, retire for FR7. I have no premise finding. The excess is in the NFRs.

**Findings**

1. **NFR5, second bullet repeats FR1/FR2.** "Both install methods behave identically for FR1–FR2" restates the "by either method" wording already in FR1 and FR2, and AC1/AC2 already test each method. Delete it (R3). The trade-off is nil: the FRs already carry the guarantee.

2. **NFR2, second bullet adds permanent output nothing asks for.** "Install/upgrade output reports what was done for FR1–FR3 in one line each" goes past the a-plan.
   - FR3 already requires its own outcome to be reported, and that is the only place the a-plan's risk (a block the user deliberately removed) needs visibility.
   - For FR1 (`.cwf/version` index state) and FR2 (clamp), a line on every install reports a now-correct state. That is ongoing output noise, plus a test assertion per line, for no stated problem.
   - Remedy: drop the bullet and keep FR3's reporting. Exception: if design picks the document-instead option for OD2, FR2 already requires the remedy to be printed.
   - Alternative weighed: keep it for auditability. It loses, because the a-plan's success criteria are about state (`git status`, `validate`), not narration.

3. **NFR1 can't be checked and pre-decides design.** "No measurable change… (one extra clamp pass at most)" has no measure, and it assumes OD2 is resolved as a clamp. R4 already covers the intent. Delete it, or reduce it to "no new network or full-tree pass beyond one permission sweep" if the owner wants a cap. Minor.

4. **Note, not a defect.** AC3's case "no block + no installed entry" is existing behaviour (`cwf-apply-artefacts:741`, per the a-plan) and is kept as regression cover. That is reasonable and cheap. It's listed only so design doesn't count it as new work.

Nothing else to cut. FR5 is a separate deliverable that item 1 names, and FR8 is the BACKLOG close-out the owner asked for. Both stay, per goal integrity.

```cwf-review
state: findings
summary: requirements are minimal except the NFRs: an install-methods clause repeats the FRs, a per-run output line for each fix adds noise nobody asked for, and the performance NFR is unmeasurable and assumes the clamp decision
```