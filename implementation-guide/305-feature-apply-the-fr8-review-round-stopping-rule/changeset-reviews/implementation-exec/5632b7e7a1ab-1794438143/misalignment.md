<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 305
     Window start: 5632b7e7a1abbc858b124cab46b83a4c62824716   Run key: 5632b7e7a1ab-1794438143
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- misalignment-1: applied — an invalid max_review_rounds at the limit is condition limit-config, the agent's fix as before a round opens; only uncountable rounds go to the owner, and the glossary says so.

Misalignment review of the task 305 implementation-exec changeset (round 4, window `5632b7e7a1ab..worktree`). I judged it against `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-305/alignment-set-implementation-exec.out`.

**Gaps in the alignment set.** The header shows `defects: 1`: the `applies-when` for `central-template-pool` is truncated. The part that survives does not apply, because the diff touches no template, symlink set or phase-set reader. `wf-phase` was filtered out, and this round does not edit it.

**Prior round (`85a6b65fc769-1794418339`, misalignment-1 to 4).** All four are fixed in the diff:
- TaskState now imports `@GIT_LOCATION_VARS` through Common's `@EXPORT_OK`.
- The glossary limits `uncountable` to the at-limit decision.
- Every repair site prints the shared `$UNCOUNTABLE_REPAIR`, which names `max_review_rounds`.
- The Common comment now names CWF::IO's scrub, applied by `capture_cmd` and so by `capture_git`.

**What I checked.**
- `hash-updates.md`: every edited hashed file has a refreshed sha256 (glossary, Common, TaskState, Validate::Workflow, security-review-changeset). Compliant.
- `git-path-output.md`: the new `diff --cached -z` call in `integrity_changed` is split on NUL. Compliant.
- `perl.md`: git calls go through `capture_git` or `$live`, no shell is spawned and no module is added. Compliant.
- Reuse and idioms:
  - The tagged death (`$OWNER_RECORD_FAILURE`, matched with `index(...) == 0`) follows the existing `$MANIFEST_FAILURE` / `is_manifest_failure` idiom in `Validate/Security.pm:374–378`.
  - `$UNCOUNTABLE_REPAIR` sits beside `%LIMIT_OWNER_TEXT`.
  - Validate::Workflow reads it by its fully qualified name, the way it already calls TaskState functions (lines 311–325).
  - `_limit_decision` now uses `check_named_args`, as `limit_decision` does.
- Stale wording: nothing outside the task directory still says "repair needed" or "round-limit config".
- Not applicable: tmp-paths, worktree-process, shell-hygiene, subagent-tool-selection, session-hygiene, standing-requirements, commit-messages, design-alignment, cross-doc-references (no reference added), numbering, context inheritance, task nesting.

## Findings

1. **An invalid `max_review_rounds` is now the agent's to fix before a round opens but the owner's at the limit, and the new glossary sentence says otherwise**
   - In the at-limit path, when the latest round records no limit, `_at_limit` (`.cwf/lib/CWF/TaskState.pm:3815–3818`) dies "the round limit cannot be read". That makes the case `uncountable`. Control, the gate and validate then all print `$UNCOUNTABLE_REPAIR`, which this diff rewrote: "put this to the owner … the `max_review_rounds` config, need repair … nothing rewrites them automatically".
   - The pre-round path handles the same invalid setting the opposite way:
     - `third_round_refusal` returns `round-limit-invalid` (TaskState.pm:3743).
     - Control answers "fix the round limit: …" (TaskState.pm:3617).
     - The explanation says "No review round opens until it is fixed" (TaskState.pm:4331–4333).
     - `.cwf/docs/workflow/versioning-standard.md:48–50` says an invalid value "stops every review round until it is fixed".
     - None of these is an owner route.
   - The diff's new glossary parenthetical (`.cwf/docs/glossary.md`, `round limit`) says that before a round opens "the same failure stops it with the changeset producer's exit 4, under that stop's owner routes". That is true for a failed count (`count-failed`: "Put this to the owner", `security-review-changeset:468–470`). For an unreadable limit the stop is `round-limit-invalid`, and its route is a fix, not an owner route.
   - The comment on `$UNCOUNTABLE_REPAIR` (TaskState.pm:206–209) only justifies the owner route for "a damaged round record". It does not cover the config half, which the string also names.
   - Either split the at-limit repair so the config half matches `round-limit-invalid` (fix the setting), or make the pre-round invalid-limit route the owner's as well. Either way, scope the glossary parenthetical to the case it describes.

Notes, not findings:
- `integrity_changed` (security-review-changeset:1791–1794) now repeats `probe_measure`'s staged-and-differs-from-tip pair of diffs (lines 1743–1746) with a different pathspec. The comment ties the two together. Two copies are under the Rule of Three, but a later change to one must be made in the other.
- `owner_question`'s POD (TaskState.pm:3559–3583) still leaves out the `$ld` argument and the at-limit outputs, now including the `put this to the owner:` line. This predates the round.

```cwf-review
state: findings
findings: 1
summary: an invalid max_review_rounds is an agent fix before a round opens but an owner-only repair at the limit after this change, and the new glossary sentence wrongly says the pre-round stop sends that case to the owner
```