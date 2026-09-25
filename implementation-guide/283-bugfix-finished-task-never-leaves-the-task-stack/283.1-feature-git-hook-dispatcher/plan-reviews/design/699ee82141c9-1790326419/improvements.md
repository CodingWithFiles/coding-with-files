<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 283.1
     Plan revision: 699ee82141c90e9e88a7ad76f22b99296e5bff0d   Run key: 699ee82141c9-1790326419
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 `hooks` manifest key ships a stub with no parts: applied — key dropped; stubs derived from template `.d` dirs, moved hooks and existing `.d` dirs; E5 now uses the probe plus a re-run.
- 2 run-time stub check is self-attestation: applied — removed; the stub is checked by `validate` instead (security finding 1), and the shared template is kept for simplicity.

**Improvements review: 283.1 c-design-plan.md (design)**

**Inputs.** I read the whole plan and the whole of both prior plans, 283.1 `a-task-plan.md` and `b-requirements-plan.md`. From the parent I read only `c-design-plan.md` L161-221 (D10, D11). I did not open the parent's `b-requirements-plan.md` range, because the subtask's b restates it. The previous-phase improvements report was for the requirements plan, and its marker names the improvements lens. All four of its findings show as applied in the current b. This is the first round on this file, so there is no prior round and no change record. I did not read the three plan-source histories because this lens did not need them. The seven sources not supplied are new files or were refused for their path shape, and none of my findings depends on them.

**Codebase checks.**
- `cwf-apply-artefacts` currently has 5 `@INVENTORY` rows, 5 `%STRATEGY` entries and the prefix lists at L60-71. `Security.pm` mirrors those lists at L57-68.
- `verified_paths` is at Security.pm:205 and currently returns path → 1. Its only caller is `cwf-manage:844`, which tests truthiness only, so the plan's claim holds.
- This repository has no `.githooks/` directory, and its `core.hooksPath` is an absolute path to `.git/hooks`, as E5 says.
- The premise stands: the owner asked for the dispatcher by name. Reusing the pipeline and `verified_paths` is already the smallest route. I found no existing mechanism the design misses.

**Findings**

1. **The `hooks: ["post-checkout"]` manifest key and E5's stub with no part add a part the design doesn't need, and they contradict b.** See E4 (the manifest entry and phase 4's first source of stubs) and E5's first bullet.
   - b FR2 says "A hook gets its entry point in `.githooks/` when it has a `.d` directory at install". NFR1 says hooks with no `.d` "get no entry point, so they cost nothing".
   - E5 ships a `post-checkout` stub with no `.d` behind it. So in 283.1 every CwF project gets a fork and exec of Perl on each checkout, and none of it does anything.
   - **Fix:** drop the `hooks` key. Derive the set of stubs from three sources:
     - the template tree's `<hook>.d/` directories;
     - the hooks being moved;
     - the existing `.githooks/<hook>.d/` directories.

     283.2's first part then brings in its own stub with no manifest change. At testing-exec, create the untracked `90-probe`, re-run the install and then check out. This also exercises the re-run path that FR2 documents.
   - Trade-off: this chooses the a-plan's other option ("none until 283.2") and removes one manifest field and its schema handling. The cost is one extra install run during self-hosting.

2. **Checking the stub at run time (E3's first bullet, exit 2) gives almost no protection for what it costs.**
   - The stub is what has just run the dispatcher. A tampered stub has already run its own code before `exec`. A stub that doesn't `exec` the dispatcher is never checked at all. The only thing the check catches is a stub that was edited but still hands over correctly, which is harmless drift.
   - What it costs:
     - a second verification target, and the path from hook name to stub file;
     - a third exit code, and a "refuse the whole hook" path;
     - its tests.

     It is also the only stated reason for E1's **Changes parent** ("so that E3 can verify it").
   - NFR4 asks for entry points to be *hash-recorded*, not checked at run time. Recording `hook-stub` meets that. E4 phase 3 already compares every `.githooks/<hook>` with the stub on each install or update, and skips on a difference.
   - **Fix:** remove the stub check from E3 and exit code 2's stub case, and let E3 cover CwF parts only. Keep the single shared template, which is simpler on its own terms, and restate E1's reason as that.
   - Trade-off: drift in a stub between updates is no longer reported at hook time. That is acceptable, because the install comparison catches it at the next update, and a hostile stub is never stopped by either check (R3).

Everything else is already the smaller option:
- the E4 phases map one-to-one onto FR2's acceptance cases;
- E3's switch to template hashes is well argued, since it keeps `validate` passing in projects with no hooks;
- the `verified_paths` change is the least possible change to it.

```cwf-review
state: findings
summary: a manifest hooks list ships a git-hook stub with no parts behind it, against the requirement that only hooks with a parts directory get an entry point; run-time stub hash check detects only benign drift after the stub already ran, duplicating the install-time comparison
```