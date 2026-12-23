<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 335
     Window start: b3ba2965f50a5e5b64f30aa51bcfb16c511cad95   Run key: b3ba2965f50a-1798014601
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; confirmed by a probe: `./x`, an absolute path and `.` were missed with `top`. The magic is now `:(literal)`, and TC-10 runs the `./` and absolute forms (Correct)

## What I checked

I read the changeset whole. I then read the surrounding code:
- `cwf-seal`
- the round-opening and staging parts of `security-review-changeset`
- `CWF::Seal` (`_git`, `chain_specs`, `changed_since`, `_closure`)
- `CWF::Common::capture_git`, `status_records` and `pinned_git`
- `CWF::IO::capture_cmd`
- `CWF::ArtefactHelpers::stage`

**The rule in `capture_git`**
- The step-over loop is bounded: a trailing `-c` with no value leaves the index past the end, and nothing is spliced.
- The option goes before any `--`, so it cannot be read as a path.
- A caller's own later value wins.
- The caller's array is not changed.
- I found no remaining diff that feeds a gate and bypasses `capture_git`. The direct `git diff --no-index` in `cwf-apply-artefacts` and the direct `git log` calls in `checkpoints-branch-manager` do not feed one.

**The staged check in `cwf-seal`**
- This is more robust than before. The old `system(...) != 0` treated a git failure as "there is something to commit".
- The new code separates 0, 1 and everything else, including spawn failure (-1) and a killed child (-2). It says nothing was committed.

**`unstaged_submodules`**
- It fails closed. `_git` dies on a non-zero exit, and an unparseable record dies.
- Both callers test the `eval`'s own success, so an empty list cannot stand in for a failed check.
- Keeping `GIT_INDEX_FILE` is right for the v2.1 round, which runs on a private index.
- Requiring mode 160000 on both sides avoids false stops on removed or masked submodules.

**The v2.1 stop**
- It sits after the rules are known and before anything is reset or a marker is written, so a stop leaves no half-open round.
- The `eval` keeps a bare `die` from exiting with a status that means something else.

**The advice text**
- It never fills in a repository path.
- It returns an empty string when no path is a submodule on disk.

**Guards that can never fire**
- I found none in the new code. The `unless ($seal_ctx)` condition correctly skips a check that `changed_since` already makes.

I found one edge case, below. It rests on how git treats `:(top)` pathspecs, which I know from git's source. I did not run it, because I have no way to execute commands here. The code locations I read directly.

## Findings

1. **An `--add` path written as `./x`, as an absolute path, or as `.` is staged but not covered by the new submodule check**

   Location: `.cwf/scripts/command-helpers/cwf-seal`, the added line `map { ":(top,literal)$_" } @add`.

   - **How the two sides differ:** `stage(@add)` passes each path to `git --literal-pathspecs add -- <path>`, and git normalises it there. The comment on `stage` says paths may be "repo-relative or absolute within it". With `top` magic, git takes the text after the parenthesis as it stands. It does not resolve `./`, `..`, `.` or an absolute path, so `:(top,literal)./vendor/sub` matches no entry and gives no error.
   - **Effect:** in a planning phase, `@specs` covers only the task's a–e files, so the `--add` spec is the only thing that covers the submodule. On a newer git that skips it when staging, `cwf-seal work <n> d --add=./vendor/sub` finds nothing left over. It then prints "nothing to commit" or commits the rest. This is the silent pass that FR5 rules out.
   - **Limits:** exec phases are not affected, because `@specs` starts with `:(top)`. A later exec round would still refuse the move as uncommitted, so this is a misleading success message and not a way past review.
   - **Fix:** drop `top` and use `":(literal)$_"`. The check already runs from the repository root, so git would normalise the path as it does for the `add`. TC-10 could add a `./` form and an absolute form of the name, which would also confirm the behaviour I could not run.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: cwf-seal work's new unstaged-submodule check silently misses an --add path given as ./x, absolute or "." in a planning phase, because the top-magic pathspec is not normalised the way git add normalises it (git behaviour not run)
```