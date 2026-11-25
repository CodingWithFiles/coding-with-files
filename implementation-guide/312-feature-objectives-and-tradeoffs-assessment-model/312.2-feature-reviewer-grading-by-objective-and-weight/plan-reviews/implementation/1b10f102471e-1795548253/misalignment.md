<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 312.2
     Window start: 1b10f102471e85999ac2528446221607302250a7   Run key: 1b10f102471e-1795548253
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — Step 0 records validate and the per-file git log; the hashes are refreshed by sha256sum and a hand edit of each entry, with no scratch tool (Correct)

I checked the plan against the alignment set. The set reports one defect: the central-template-pool entry's `applies-when` is truncated. That doesn't matter here because the plan touches no template. I also checked it against the existing helpers and the prior practice of the sibling task 312.3.

What lines up:
- **Cited sites are correct.** Every line the plan cites exists at that line: the five SKILL.md `raised` clauses, plan-review.md:848, glossary:1372, POD line 330, t/limit-decision-units.t:236, and the robustness agents' lines 3, 40, 60 and 103.
- **Hash disclosure is complete.** All six files the plan says are hash-tracked are in `.cwf/security/script-hashes.json`, and the skills are not. The plan-time disclosure rule in `.cwf/docs/conventions/hash-updates.md` is met.
- **The marker check reuses the library.** No command-helper reports run-marker state, so a scratch script calling `CWF::Common::read_run_marker` is reuse rather than reinvention.
- **Tests stay in the existing file.** The new pins go in TC-16 rather than a new test file, which fits.
- **Dead-code heuristics don't apply.** The plan deletes nothing, so the dead-code-audit plan-time heuristics have nothing to bite on.
- **The FR2 and FR3 grep gates match b-'s acceptance criteria.**

## Findings

1. **The hash refresh skips the convention's per-file check and relies on an undocumented scratch tool.**
   - **What is wrong:** `.cwf/docs/conventions/hash-updates.md` § "Pre-refresh verification" requires a per-file `git log --oneline <last-hash-set-commit>..HEAD -- <path>` before refreshing each hash. This confirms that the commits in between are only the intended edits. The plan has no such step for its six files.
   - **Prior practice:** 312.3's d- Step 0 did record this baseline, and so did its validate baseline.
   - **The tool:** Step 3 refreshes the hashes with "the scratch `hash-set` from 312.3". That script is not named or described anywhere in the 312 task files I could find. Neither 312.3's d- plan nor its f- plan mentions it. The convention's method is `sha256sum <path>` plus a hand edit of the manifest entry. Its § "What NOT to build" also forbids anything that works like a recompute-hashes tool.
   - **Where:** Step 3, last checkbox (`cwf-manage fix-security` then `hash-set`). Step 0 is where the baseline should be taken.
   - **What to do:**
     - In Step 0, before any edit, run the per-file `git log <last-hash-set-commit>..HEAD -- <path>` for each of the six hashed paths and note the result, as 312.3 did.
     - In Step 3, either use the convention's `sha256sum` plus manifest edit, or say what `hash-set` does. In particular, say that it writes digests only for the six named paths and never recomputes the whole manifest.
     - Note the `cwf-manage validate` baseline in Step 0 as well, so that Step 5's "only the 2 known sibling-Branch items" is checked against a number actually recorded at the start.

```cwf-review
state: findings
findings: 1
summary: the hash refresh omits the convention's per-file git-log check before refreshing and uses an undocumented scratch hash-set tool instead of sha256sum plus a manifest edit
```