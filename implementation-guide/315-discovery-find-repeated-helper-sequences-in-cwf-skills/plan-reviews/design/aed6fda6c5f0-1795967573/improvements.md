<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 315
     Window start: aed6fda6c5f03b63e15209f27364eb9d76b48e4c   Run key: aed6fda6c5f0-1795967573
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — `path_contained` is dropped; outputs are fixed names in the checked leaf, with the condition for restoring it stated; this reverses misalignment-4 of round 1 (see the step-back line in best-practice.md) (Simple)

Improvements review: design plan, Task 315 (`./implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/c-design-plan.md`)

**Prior context:** I read `a-task-plan.md` and `b-requirements-plan.md` in full. I also read the prior-round improvements report (`.../plan-reviews/design/cc0e9a99c868-1795967406/improvements.md`) in full, and its marker names the improvements lens. Its one finding, to remove the extract pre-filter, has been applied: D1 now says "No pre-filter", and the substring set, the kept/dropped counts and the equivalence pre-run are gone.

**Changeset:** I read `<scratch>/task-315/security-review-changeset-design-plan.out`. Its only diff path is the c- plan itself, so there is no code to apply the changeset rubric to.

**Source history:** 4 of the 12 cited sources were supplied, because of the path cap. I did not read the four histories. I checked the reuse claims against the current code instead. `encode_project_dir`, `list_transcripts`, `plain_abs_path` and `cwd_confined` are in `.cwf/lib/CWF/ActiveHours.pm`. `each_line` and `decode_text` are in `.cwf/lib/CWF/IO.pm`. `scratch_dir`, `path_contained` and `owned_and_private` are in `.cwf/lib/CWF/Common.pm`. None of the unsupplied sources was needed for this lens.

**What I checked this round:** the changes this round are the ownership check, the pre-filter removal, the opaque-name rule, two-pass adherence, the session-start currency split, memory-store de-duplication and the deny-list counts. Each one answers a round-2 finding or a b- requirement. Two-pass adherence reuses the Damerau–Levenshtein measure D5 already defines. The memory-store design is still conditional on the owner's grant, and FR1/NFR5 require it for that case. I also asked whether a plain `git grep -F -f` could replace the deny-scan script. It could not: it prints the matched text, which D8 forbids. So the script stays. One guard can still go.

## Findings

1. **The output-directory containment check can never fail**
   - **What:** Interface Design § "Leaf and outputs" runs `path_contained` on the directory each output goes into. The same paragraph says "Outputs are plain file names written inside that directory", and the Data Flow names only flat files in the leaf: `extract.tsv`, `extract-counts.txt`, `runs.tsv`, `report.txt`, `reference.tsv` and the deny-list. So every check is `path_contained(leaf, leaf)`.
   - **Why it never fails:** `owned_and_private($p, 1)` (Common.pm:253) has already lstat'd the leaf, the per-repo parent and the base. Each must be a real directory owned by this user, not a symlink. `path_contained` then resolves the leaf against itself and returns 1 (Common.pm:211–220). It is the "guard that can never fire" case: an earlier check already rules out the only way it could fail. The check was added to fix the round-2 misalignment finding, which was about checking output files that do not exist yet. Checking the directory does avoid that problem, but only by checking something that is already known to be safe.
   - **Alternative:** drop `path_contained` from the scripts, and from the "Existing code" bullet's reuse list. State in the plan that outputs go only to fixed file names directly in the leaf, which `owned_and_private` has checked, and that no output path comes from input.
   - **Trade-off:** one fewer call and one fewer claim to keep true. What it loses: if a later change adds an output subdirectory or an output-path argument, containment has to be added back then. That is the point where it would first be able to fail.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the scripts check each output directory for containment, but every output is a fixed file name directly in a scratch directory already proven to be a private, owned, non-symlink directory, so the check can never fail and can be dropped
```