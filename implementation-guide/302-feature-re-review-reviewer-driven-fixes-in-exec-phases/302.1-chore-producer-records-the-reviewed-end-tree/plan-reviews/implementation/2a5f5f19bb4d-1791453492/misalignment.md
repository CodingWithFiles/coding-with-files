<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.1
     Plan revision: 2a5f5f19bb4dc6f63f022ab082d5f75d79a4b884   Run key: 2a5f5f19bb4d-1791453492
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Owner chose re-review (round 4) for this round's fixes.

- 1 Stub-run precedent records a destroyed-reports incident: applied — stub runs only in `t/security-review-changeset.t`'s synthetic-repo harness; the adapters.t header is cited as the reason.
- 2 `git_check` cannot return the driver set: applied — `CWF::Common::capture_git` directly, branching on its code; why each local wrapper does not fit is stated.
- 3 `cwf_ref` restates `validate`: applied — calls `CWF::TaskPath::validate`.

The plan mostly reuses what already exists. I found one misaligned precedent and two small reuse gaps.

**What I checked**
- **Alignment set**: 18 entries, one defect. The `central-template-pool` entry has a truncated applies-when, which does not touch this plan.
- **Dead-code plan-time heuristics.**
- **The code the plan touches**: `security-review-changeset`, `Common.pm`, `TaskPath.pm` and the `t/` git-stub precedents.
- **Last round's misalignment report**: its marker names this lens. Its one finding has been applied. `grep -rn run_marker_text .cwf t` finds exactly the five callers the plan now lists (`ArtefactHelpers.pm`, `t/run-marker-contract.t` and the three fixture writers). The other hit, `SecurityReview.pm:194`, is only a comment.

**What lines up with existing code**
- **Path output**: the new `config --get-regexp` and `check-attr` calls both use `-z`, which follows `docs/conventions/git-path-output.md`.
- **Hooks off**: no helper under `.cwf/` already turns hooks off, so `-c core.hooksPath=/dev/null` is not reinventing anything. `pinned_git` (`Common.pm:478`) pins other config, not hooks.
- **Return shape**: `cwf_ref`'s shape matches `run_key` (`Common.pm:844`). `run_key($anchor, $epoch)` matches the plan's call.
- **Hashes**: each file's hash is refreshed in the commit that changes it, per `.cwf/docs/conventions/hash-updates.md`.

**Findings**

1. **Step 5 cites a test file that records an incident against the very thing the step does.** Step 5 points to `t/security-review-changeset-adapters.t` as precedent for running the helper with a stub `git` on PATH. The header of that file (lines 18–26) says it deliberately does *not* run `security-review-changeset` with a stub. An earlier stub run destroyed the live phase's reviewer reports, because the helper clears that phase's `.out` files in the per-task scratch as its first act. Only the first half of the citation (`_stub_git`, `t/common.t:511`) is a precedent for writing the stub. What makes running the helper safe is the synthetic-repo harness in `t/security-review-changeset.t`: `make_synthetic_repo` / `run_helper` (around line 141), whose scratch path comes from the fixture repo's path. Fix: name that harness as where the stub run happens, and cite the adapters.t header as the reason it must never run against the live repo.

2. **The clean-filter check names a wrapper that cannot do the job.** The plan says the `git config -z --get-regexp` call goes through "`git_check`-style exit handling". None of the file's three wrappers fits:
   - `git_check` (line 1532) discards stdout, so it cannot return the driver set.
   - The file's `capture_git` (line 863) exits 1 on code 1, which here means "none configured".
   - `capture_git_soft` (line 887) collapses every failure to `('', 0)`.

   The call needs `CWF::Common::capture_git` directly, branching on the returned code. Fix: name it, so the implementer does not reach for `git_check`.

3. **`cwf_ref` restates an existing validator.** The plan writes the task check as "`$task` must match `\A$TASK_NUM_RE\z`". That is exactly `CWF::TaskPath::validate` (`TaskPath.pm:119-122`), in the same module, which the module comment calls the strict check for raw, externally supplied numbers. Fix: call `validate($task)` instead of writing the regex out again.

```cwf-review
state: findings
summary: interruption test cites as precedent a test file whose header records that running the changeset helper under a stub git destroyed live reviewer reports; clean-filter check names git_check, which discards the output it needs; ref builder restates TaskPath's existing task-number validator
```