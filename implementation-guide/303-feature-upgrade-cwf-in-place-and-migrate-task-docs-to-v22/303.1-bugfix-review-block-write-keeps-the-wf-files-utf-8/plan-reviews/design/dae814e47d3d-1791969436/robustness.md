<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 303.1
     Window start: dae814e47d3d7d25ef099ad57a7bda6fc6a749f3   Run key: dae814e47d3d-1791969436
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I'm reporting findings. All three of my round-4 findings are fixed, but the D14 fix doesn't fully deliver what it claims, and the new no-shell rule has a small gap.

I read the plan, the changeset (only `c-design-plan.md` changed outside the excluded `plan-reviews/**`) and my round-4 report, whose marker names robustness. I checked the new text against `.cwf/scripts/hooks/pretooluse-planning-write-guard`, `CWF::PlanningGuard`, and `run_quiet`/`capture_cmd` and their callers in `Common.pm`.

**Round-4 findings, checked against the current file**
1. **Fixed.** D14's catch path now repeats the tool-name gate and the knob read: `off` and non-Edit/Write tools pass, `observe` logs and permits, and AC6 covers each case. Finding 1 below is about a gap in this fix.
2. **Fixed.** `run_quiet` keeps today's contract: scalar returns the exit code, list returns `($code, $status)`, and fork failure returns `-1`. There is a test for a signal-killed child. Sharing `capture_cmd`'s env scrub with `run_quiet` is safe: `@GIT_ENV_SCRUB` does not touch `GIT_INDEX_FILE`, which `security-review-changeset`'s `git_check` relies on.
3. **Fixed.** Both block forms are accepted. Step 6a converts the flagged sites before step 7, and `cwf-manage:450` gets its own fix there.

**New findings**

1. **D14's catch path has no core-only way to find the repo root or to classify the path. A broken `CWF::IO` would still block edits the plan says it never blocks.**
   - Today the root comes from `find_git_root()` (`CWF::Common`, hook :111, :158), and the crown-jewel test comes from `classify_path` (`CWF::PlanningGuard`). `PlanningGuard` loads `CWF::WorkflowFiles`. Under D2, `Common` depends on `CWF::IO`. So the failure D14 targets, a load error in `CWF::IO`, takes out both.
   - **Root:** `read_knob` returns `enforce` when it has no root (hook :67). Without its own root derivation, the catch path reads `enforce` even after the owner sets `off`. That contradicts the plan's claim of "nor the edit that fixes it once the owner sets `off`".
   - **Scope:** the hook's no-brick guarantee comes from scope: only `.cwf/` and `.claude/` writes are ever denied (header :15–18, `decide` :101–103). The catch path cannot classify, so under `enforce` it denies every Edit/Write anywhere, including the `cwf-project.json` edit that would set `off`. Today the same failure exits 255 and the tool runs.
   - **Payload:** if the `require`s fail before STDIN is read, there is no payload for the tool-name gate.
   - *Fix:*
     - Read STDIN raw before the eval.
     - In the catch path, derive the root without CwF modules. The hook already does this for its log: `$FindBin::Bin/../../..`; a list-form `git rev-parse` would also work.
     - Do a lexical crown-jewel prefix check against that root. Exit 0 for a resolved target outside `.cwf/` and `.claude/`. Deny only a crown-jewel or unresolved target, and only under `enforce`.
     - Add to AC6: a forced load-time die with a non-crown target under `enforce` passes, and under `off` passes.

2. **`no_shell_spawn` accepts any string literal as the first element, but a literal followed only by an array that turns out empty still reaches the shell.**
   - With `@args` empty, `system('cmd 2>&1', @args)` is a one-element list. Perl sends a one-element command containing shell metacharacters to `sh -c`. D11 calls this shape "shell-free by construction", which holds only when the literal has no metacharacters.
   - A double-quoted literal that interpolates (`"$git"`) is a variable in disguise, which the rule otherwise flags.
   - *Fix:* pass only a literal that is a single word with no shell metacharacters or interpolation (e.g. `'git'`, `'perl'`), and flag anything else. Add a seeded `system('a|b', @x)` case to the D11 test.

```cwf-review
state: findings
summary: the gating hook's fallback after a library load failure has no way to find the repo root or tell protected paths from others without the library, so with a broken I/O module it still denies every edit, even with the guard switched off; the no-shell rule passes any literal first argument, including one with shell metacharacters that reaches the shell when the following array is empty
```