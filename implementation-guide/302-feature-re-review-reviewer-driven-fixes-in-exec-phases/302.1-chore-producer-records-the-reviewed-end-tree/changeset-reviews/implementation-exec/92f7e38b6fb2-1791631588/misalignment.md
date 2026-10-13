<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.1
     Review anchor: 92f7e38b6fb2b5d5a1fbc59d0dfc9346ca42671c   Run key: 92f7e38b6fb2-1791631588
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Degradation.** The alignment set reports `defects: 1`: `central-template-pool` has `applies-when-truncated`. The visible part of its condition covers templates, task-type file sets and the `phase_set` contract. This change touches none of these. `phase_letter_of(basename($wf_step_file))` only moved out of the `if ($over_cap)` block. No entries were dropped, and `wf-phase` was filtered by the glob.

**Entries checked where their condition is met:**
- **`.cwf/docs/conventions/hash-updates.md`**: aligned. All six edited hash-recorded files had their sha256 refreshed in the same changeset, and no permissions changed.
- **`docs/conventions/git-path-output.md`**: aligned. Every new path-emitting call uses `-z` and is split on NUL: `diff --name-only -z`, `config -z`, `check-attr -z` and numstat `-z`.
- **`docs/conventions/perl.md`**: aligned. Core modules only, and `capture_git` is used throughout.
- **`.cwf/docs/abstractions/decimal-hierarchical-numbering.md`**: aligned. `cwf_ref` reuses `TaskPath::validate` and `CWF::Common::$RUN_KEY_RE`.
- **Every `run_marker_text` caller now uses named arguments.** I grepped `.cwf/` and `t/` to confirm.
- **Round-1 misalignment findings 1 and 2 are applied.** The keepalive key now comes from the parsed marker through `run_key`, the same way `CWF::ReportPreserve` builds it. The `%GIT_Z_CALL_EXEMPT` header no longer gives wrong counts.
- **Not counted again:**
  - The fourth `real_git` copy: the owner deferred it.
  - The inline diff-hardening flags: dispositioned in round 1.
  - "end tree" against the glossary's **review end**: glossary terminology is assigned to 302.5 (FR12).
- **Observation, not counted:** the `# window <sha>..worktree` record still says `worktree`, though the body is now anchor..E. Changing that record's grammar is outside this subtask.

**Findings (advisory):**

1. **The `end` field is missing from the two contract docs that describe the marker.**
   - The `parse_run_marker` POD in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm` (~line 1666) still says `%fields` carries task, phase, run, epoch "and `rev` when the marker records one". It does not mention `end`.
   - Task 274 updated this same POD when it added `rev`, so that is the established practice.
   - `begin_review_run`'s `%args` block in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/ArtefactHelpers.pm` (lines 332–339) lists `rev` but not the new `end` argument. Only an inline comment further down mentions `end`.

2. **A header comment in the helper is now wrong.** `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`, line 91, `# Output:` still says "the full changeset (git diff, anchor → working tree)". The `Changeset scope` section just above it was reworded to anchor → E. This is the same kind of stale comment as round-1 finding 2.

3. **The documented ref-removal recipe goes against `.cwf/docs/conventions/shell-hygiene.md`.**
   - The new "What this exposes" paragraph in `/home/matt/repo/coding-with-files/.cwf/docs/skills/security-review.md` (~line 338) documents `git for-each-ref … | xargs -r -n1 git update-ref -d`.
   - It is the only `xargs` in shipped `.cwf/` text.
   - `.cwf/docs/conventions/subagent-tool-selection.md` says no permit can admit `xargs`, so an agent following the doc hits a blocking prompt.
   - `-r` is a GNU-flavoured flag, and the convention puts weight on POSIX portability.
   - Git can do this itself: a `delete %(refname)` format piped into `git update-ref --stdin` runs as one atomic transaction with no `xargs`. I wrote that alternative, so it is reviewer-composed data; the reader decides whether to adopt it.

4. **Low priority: test-helper duplication.** In `/home/matt/repo/coding-with-files/t/security-review-changeset.t`, `marker_of` works out the scratch parent with its own regex, `s{/[^/]+/[^/]+\z}{}`. The same file's `scratch_of` (line 2347) already returns that parent.

**What the change reuses properly:** `scrub_token` was lifted out of the renderer's closure rather than copied. `git_failed`, `run_key`, `phase_letter_of` and `begin_review_run` are reused. `@NO_HOOKS` follows the existing command-line `-c` hardening idiom, and `:(top,literal,exclude)` follows the existing pathspec idiom.

```cwf-review
state: findings
summary: the parse_run_marker POD and begin_review_run's argument list do not mention the new end field; the helper's Output header still says anchor to working tree; the shipped ref-removal recipe uses an xargs pipeline the shell-hygiene convention avoids; a test helper repeats scratch_of
```