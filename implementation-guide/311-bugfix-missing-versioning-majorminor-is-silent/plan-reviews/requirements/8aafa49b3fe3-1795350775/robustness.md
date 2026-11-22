<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 311
     Window start: 8aafa49b3fe3c1149a2b00875e59723461a416f4   Run key: 8aafa49b3fe3-1795350775
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — FR2 names the review-capture hook; FR3 routes its line to the capture log, keeping ReportPreserve's never-prints contract; AC2/AC3 drive the hook's run directory.
- robustness-2: applied — FR5 caps components at 9 digits, checks the seed against the NFR3 set before writing, and prints its source; AC5 covers both cases.
- robustness-3: applied — NFR5 states the NFR3 exception.

I read the plan, the prior robustness report for run `21bb149d7ba0-1795349743`, and the changeset. The changeset holds only the plan file, so there was no code to apply a rubric to. I checked the plan against `CWF::Versioning` (`read_config`, `base_path_checked`, `next_version`, `phase_setting`), `CWF::ReportPreserve` (`_task_tree_name`, `preserved_run_dir`), `CWF::ReviewCapture`, and the `eval`-wrapped readers across `.cwf/`.

All five prior robustness findings are applied in the current file:
- the next-minor seed;
- the deterministic, exact-`vX.Y.Z`, numerically ordered derivation with a named fallback;
- the anchored ASCII accepted set;
- `versioning` not being an object;
- the directory-at-path case in AC3 and the absent-key re-init case in FR5a.

The findings still open are below.

## Findings

1. **The review-capture hook reads `base-path` too, and no FR2/FR3 criterion covers it.** `CWF::ReviewCapture` (`.cwf/lib/CWF/ReviewCapture.pm:493`) calls `preserved_run_dir`, which calls `_task_tree_name` (`.cwf/lib/CWF/ReportPreserve.pm:206`, `:577-585`). That is the `eval { base_path_checked }` path this task changes.
   - So the unsandboxed hook, the writer NFR4 is concerned about, is a consumer that FR2 does not list.
   - AC2 and AC3 test only the `review-report-preserve` helper.
   - The hook runs as a separate process for each reviewer stop. FR3's "one line, once per run" therefore gives one line per reviewer per round, written to hook stderr. `ReviewCapture` treats that stream as a session-visible channel (`:118-127`).
   - `ReportPreserve`'s stated contract is "NEVER PRINTS", with `base_path_checked`'s warning as the only exception (`:24-28`). The FR3 line would be a second exception, and the plan does not acknowledge it.
   - Fix: name the capture hook in FR2's `base-path` consumers. Say whether its FR3 line goes to stderr, to the capture log only, or both. Add an AC2/AC3 case that drives the hook (or `preserved_run_dir` with the hook's arguments) and asserts it writes under the same tree as the helper, including on the FR3 fallback.

2. **FR5's seed derivation has two edge cases that quietly undo the next-minor goal.**
   - (a) A shallow or single-branch clone with no tags fetched lists zero candidates. That is a successful listing, so FR5 seeds `v0.1` with no warning. This is the below-existing-releases outcome the owner's OD4 decision was meant to prevent, and it looks the same as a genuinely untagged repo.
   - (b) X and Y are unbounded digit strings. A tag like `v1.99999999999999999999.0` makes Perl's numeric `Y+1` produce `1e+20`. The seed then fails the NFR3 accepted set, so a fresh install fails `validate`, which contradicts FR5's last bullet.
   - Fix: require the seed to pass the NFR3 accepted set before it is written, else fall back to `v0.1` with the warning line. Require ordering and increment on digit strings, or reject over-long components as non-candidates. Require `/cwf-init`'s printed line to state the seed's source (from tag `vX.Y.Z`, or no tags found), so a shallow-clone `v0.1` is visible. Add both cases to AC5.

3. **NFR5's "no caller dies where it does not today" contradicts NFR3/AC4.** NFR3 tightens the accepted set. A config holding `"v1.0\n"` or non-ASCII digits, accepted today, now makes `cwf-version-bump`, `-tag` and `-next` refuse where they do not today. AC4 requires exactly that. As written, the reliability requirement and the AC disagree, and a test of the first cannot pass alongside the second.
   - Fix: give NFR5 the stated exception: values newly rejected by NFR3 now refuse in the versioning helpers.

```cwf-review
state: findings
findings: 3
summary: the unsandboxed review-capture hook derives the task tree through the changed base-path reader but no fallback or warning criterion covers it; tag-derived seed is silently v0.1 on a tagless shallow clone and can overflow into a value validate rejects; reliability rule of no new failures contradicts the tightened major_minor value set
```