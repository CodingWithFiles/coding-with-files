<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Plan type: implementation   Task: 289
     Plan revision: 2f0a109585d9dad19619ecb9a84499898a1fb44d   Run key: 2f0a109585d9-1790778856
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 hook test enumerates registered hooks only; "not 65" too weak: applied — set is every file under `.cwf/scripts/hooks/` plus git hook parts; PreToolUse must exit 0 or 2; write guard 2 with `tree:broken`; no hook 65 or 255.

I reviewed the security lens of `/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/d-implementation-plan.md` as it stands now. I checked it against `c-design-plan.md` D3 and D6, `task-workflow.d/delete`, the hook directory and `.claude/settings.json`.

**Prior rounds.** Both markers name the security lens.
- **Last implementation round:** both findings were applied.
  - 289.2's `delete` bullet keeps `check_realpath_contained` at step E and records dev/ino before step A.
  - The pre-A containment check at `delete:135` is untouched.
  - Every message goes through `_diag_path`, and AC6 assigns the ESC-name test for the gate, `delete` and the banner.
- **Design round:** both findings were applied.
  - Every hook sets the trap unconditionally, backed by a PerlConventions row and a runtime test.
  - `_verify_target` traps a broken tree and reports it through `die_partial`.

**Not engaged or sound:**
- FR4(a), (b) and (d) are not engaged. The plan adds no shell or exec, no git-output parsing and no env-var reads.
- 289.1 (the re-hierarchy) changes data only.
- The AC10 comparison runs in a throwaway clone and commits nothing.
- `cwf-manage validate` prints `@security` before the banner.

**Finding**

1. **The new test `t/hooks-broken-tree.t` skips the one hook whose failure matters.** Location: 289.2 Tests, and the design's D3 enforcement clause, which it implements.
   - The test runs "every registered hook plus the post-checkout part". `pretooluse-planning-write-guard` is registered only when `sandbox.planning-write-guard` is not `off` (`cwf-claude-settings-merge:125,925`).
   - That knob is `off` in this repo's `implementation-guide/cwf-project.json` and in the template, and the guard is absent from `.claude/settings.json`. The registered set therefore leaves out the only PreToolUse hook that reaches a tree walk and has a deny posture.
   - Other knob-gated hooks are also left out: `pretooluse-payload-capture` and `pretooluse-sandbox-logging` are in `.cwf/scripts/hooks/` but not in `settings.json`.
   - "Never exits 65" is also a weak assertion for a PreToolUse hook. An uncaught `BrokenTree` die exits 255, which Claude Code also treats as non-blocking, so the tool call still goes ahead.
   - **Fix:** take the test's set from the files under `.cwf/scripts/hooks/` plus the git hook parts, the same set the PerlConventions row covers, rather than from the registrations. For PreToolUse hooks, assert exit 0 or 2 (a write-guard deny carrying `tree:broken`), not just "not 65".
   - I proposed the "registered in `settings.json`" wording myself last round, so this corrects my own earlier suggestion.

**Inputs:**
- I read the plan, both prior security reports, the worktree diff, `c-` D3 and D6, and `delete:120-137` directly.
- I did not need the supplied history for `phase-baseline.json` or `delete`, or the committed-change artefact; the worktree diff and the current file covered what changed.
- None of the 38 source paths that were not supplied was needed.
- The Grep tool was unavailable in this session, so I searched with `grep`/`git grep` through Bash.

```cwf-review
state: findings
summary: the planned hooks-under-broken-tree test enumerates only hooks registered in settings.json, which omits the opt-in planning write guard (off in this repo) — the one PreToolUse hook with a deny posture — and asserting only "not exit 65" still passes a hook that dies with 255 and fails open
```