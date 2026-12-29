<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 352
     Window start: fb5d2bfd42ed4dcd728a2d220b8668aad04e19ae   Run key: fb5d2bfd42ed-1798566818
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the step names the shared fixture functions
- improvements-2: applied — minor; the step names the shared pattern

I read these in full: the plan, the a-, b- and c- phase files, the changeset, and the current merge script. I read the test file in part (its first 100 lines, plus a grep of its subtests). I did not read the two source-history artefacts; nothing here turned on them. First round, so there is no prior-round report.

**Problem.** The settings merge deletes `Read(...)` denies and the `sandbox` block by shape. It must delete only what CwF wrote, in existing installs too, with no record file, and must say what it removed.

**Moving parts.** One function that reads the record from git, one that lists a path's two rules, a rewritten `reconcile_sandbox`, a reduced `reconcile_trust_denies`, a split-out decode step, a small display function, and two documents.

**Is the solution larger than the problem?** No. I weighed these alternatives:
- **Delete the clearing code only.** Smaller, but it fails FR2: a feature that is turned off would stay on.
- **A sidecar record file.** It closes the uncommitted-entries gap, but it adds a file to keep and explain, and does nothing for existing installs. The design rejects it for sound reasons.
- **Judge from the present file only (both keys plus whole sets).** No git reads, but AC1 needs exactly that shape to survive when the feature was never on.

Each part serves a stated constraint:
- The object-id check is needed. With no commit found, `<commit>:./<path>` would become `:./<path>`, which reads the index.
- `set_of` has three users.
- Deleting `is_cwf_owned_deny` and `%TRUST_FILE_DENY` is right once nothing clears by shape.
- The git route reuses `CWF::Common::pinned_git` and `@GIT_LOCATION_VARS`, both confirmed present.
- No step needs to be dropped, and the file list is minimal.

Two small reuse points remain.

## Findings

1. **The new test helper would repeat shared fixture code**

   Step 1, first item, adds "a fixture helper that makes the fixture a repository and commits named files, with the user's git configuration shut out". `t/lib/CWFTest/Fixtures.pm` already has the parts:
   - `isolate_git($home)` shuts out the user's git configuration
   - `git_must($repo, @args)` runs git or dies
   - `commit_all($repo, $msg)` stages everything and commits

   The test file already imports from that module, but none of these three. `create_git_repo` does not fit, because it makes its own `$base/repo` directory.

   Fix: name these in the step. Use `isolate_git` for isolation, `git_must` for `init`, the identity and a commit of named files, and `commit_all` where both files are committed together. What is left is a wrapper of a few lines. Trade-off: a few more imports, against a second copy of the isolation rules, which would miss later fixes to the first.

   Grade: Efficient, minor

2. **The full-object-id check already has a shared pattern**

   Step 2 says to "check that the commit is a full object id before using it", and points to `head_commit` as the model for the environment. `head_commit` spells the pattern out inline. `CWF::Common` exports `$REV_RE` for this purpose, and `security-review-changeset` and `plan-mechanical-check` import it rather than respell it.

   Fix: say in the step to use `$CWF::Common::REV_RE`, after the `chomp`. It costs nothing and avoids one more copy of the literal.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the plan is no larger than its problem; two minor reuse points: build the test's git fixture from the existing shared fixture helpers, and check the commit id with the shared object-id pattern
```