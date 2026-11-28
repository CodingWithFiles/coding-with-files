<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: implementation   Task: 313.3
     Window start: 2b0b806c060baa381948f269d6949e4c4b719ba8   Run key: 2b0b806c060b-1795735254
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — as misalignment; reversal: none
- security-1: applied — as misalignment-1 (Correct)

Security review of `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/d-implementation-plan.md` (implementation, round 2).

**Predecessors.** Both markers name the security lens.
- Design round (f783a42f4026): both findings (the D3b trusted check, and `--literal-pathspecs`) are carried into d-.
- Implementation round 1 (627a3b3fddbd):
  - Finding 2 is applied. D3b now calls `release_hits` right after the clone's checkout and before the clone's `cwf-apply-artefacts --dry-run` (`cwf-manage` lines 640–657). It keeps the resume wording, and an e- case checks that the dry-run never runs on a refusal. Sound.
  - Finding 1 is only partly applied. See finding 1 below.

**Changeset.** 98% of it is plan-review files, which are excluded. The rest is the d- diff. There is no code for the FR4 rubric.

**Categories.**
- (a) and (b): no new shell construction. The restore lines keep `core.hooksPath=/dev/null`.
- `_run_validator`'s `require` takes a name that has been checked against `%VALIDATOR_CATEGORY`.
- (c): the umask stays inside subshells, and no new environment variables are read.
- (d): nothing new.
- (e): finding 1.
- The single `release_hits` (with `lstat` on each leading component, and a symlink test) removes the duplicate implementation. Sound.

## Findings

1. **Pre-loading `CWF::Validate::Workflow` does not stop the remaining-steps step from loading code from the laid-down tree**
   - **What is wrong:** d- says that loading `CWF::Validate::Workflow` before the installer means `print_remaining_steps` "runs no code from the laid-down tree". That covers only the modules loaded at compile time.
     - At run time, the validator's dependencies load further modules with `require`:
       - `CWF::TaskState` loads `CWF::DirWalk` (lines 1307 and 1756, reached through `_review_run_names` / `_round_file_octets`, which `phase_round_records` and `limit_decision` use; Workflow.pm calls those at lines 356–366). It also loads `CWF::Backlog`, `CWF::Versioning` and `CWF::Validate::Security`.
       - `CWF::WorkflowFiles` loads `CWF::Validate::Templates` (line 529).
     - `cwf-manage` loads none of these eagerly (its `use` list is at lines 28–35).
     - So when `validate()` runs after the laydown, those `require`s resolve through `$FindBin::Bin/../lib`, which is now the new release's tree. They run there, inside the trusted process.
     - Today this happens only after the sha check, so it is manifest-verified code: the pattern-based (e) risk round 1 described. But the plan now states the opposite as a guarantee, and a later edit that relies on that claim (for example, printing the steps on a refusal path) would run unverified code. It would also mix module versions, which is the robustness hazard.
   - **Where:** Files to Modify, `cwf-manage`, the bullet "Before the installer runs, `cmd_update` loads `CWF::Validate::Workflow` …", and `print_remaining_steps`.
   - **What to do:** while `print_remaining_steps` runs, make a lazy `CWF::*` load fail rather than resolve to the new tree. One way is to put a hook at the front of a localised `@INC` that dies for `CWF/` paths. The `_run_validator` trap then turns that into "run failed", and step 7 is printed. Also add an e- case asserting that no `%INC` entry points into the laid-down tree after a successful update. If that is not wanted, drop the "runs no code" claim and state that the step runs manifest-verified release code, only after the sha check.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: pre-loading the workflow validator before the installer still lets its dependencies' lazy run-time requires load modules from the laid-down release into the trusted update process, so the plan's no-laid-down-code claim does not hold
```