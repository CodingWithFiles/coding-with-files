<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.6
     Review anchor: 7c35afe3908dd44c1cb152a3c2cf4f556fff44f0   Run key: 7c35afe3908d-1791906946
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Improvements review: Task 302.6, implementation-exec (round-5 fix changeset)

The caller did not supply `{prior_round_lens_review}`, so I could not check whether earlier improvements findings were dealt with. I reviewed the changeset as it stands.

**What I checked.** I compared the diff against the existing git-status and git-failure helpers in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm`: `status_records`, `status_record_class`, `git_failed`, `pinned_git` and `printable`. I also looked at their other callers (`checkpoints-branch-manager`, `task-workflow.d/delete`), the violation builders in `PhaseSetHistory.pm` (`_violation`, `_repo_wide`, `%REPO_VIOLATION`), and the staged-blob check in `security-review-changeset`.

**What is fine.**
- `status_record_fields` and `index_flagged_paths` sit next to `status_records` and follow its calling convention (capture options, git prefix, directory). `PhaseSetHistory._records_changed` and the migration's `changed_paths` share them through one `@read` argument list, so the two places no longer copy each other.
- Nothing else in `.cwf/` runs `ls-files -v`. `security-review-changeset`'s `staged_as_on_disk` compares content hashes rather than reading flags, so `index_flagged_paths` duplicates nothing.
- Dropping the `header_of` alias and merging `roll_back`'s second pass over the files into `changed_paths` cut code.
- The new git-failure entry in the migrated-records check builds its hash inline. That is justified: `_violation` hard-codes the `**Phase Set**` field, and the neighbouring migrated-record entry already builds its hash the same way.

**Findings**

1. `_records_changed` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/PhaseSetHistory.pm` formats its own `"git log exited $lc"` message. `CWF::Common::git_failed('log', $code, $detail)` already exists, and the two helpers called a few lines further down in the same function use it. `_git` (which is `pinned_git`, which is `capture_git`) returns the detail as a third value. Taking that value and calling `git_failed` reuses the helper and fixes a defect: today a git that cannot be started reads "git log exited -1" and a signal reads "exited -2", where `git_failed` says "could not run git (…)" and "did not exit normally (signal N)". (R1, R3)

2. `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/checkpoints-branch-manager:119` still pulls the path out of a status record inline with `/\A.. ([^\0]*)/s`. The round-5 note says there is now "one record-shape parser", `status_record_fields`, but this caller was not switched to it. It is a one-line change, after which the note is true. On a merged git warning the inline version currently extracts a garbage path and runs `lstat` on it, although the classifier still refuses that record. The narrower `?? <rel>/<name>` match in `task-workflow.d/delete:375` is deliberate and should stay. This code is outside the diff, so it is advisory. (R2, R3)

3. The comment above `changed_paths` in `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/migrate-v2.1-to-v2.2` says it returns `(\@dirty, \%forms)` with `%forms` holding HEAD's bytes, but the code returns `\%head`. `%forms` was the name of the map `roll_back` used to build; that map is now gone. `roll_back` also relies on the keys of `%$head_of` being every write path, which the comment does not say. Name it `%head` and state that it has one key per write path. (R2)

4. Outside this lens: the bp3 re-wrap of the `round_gate` POD in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm` (around diff line 226) left one line of about 150 columns, starting `C<('count-failed', …)> when the rounds cannot be counted. A round is…`. So the re-wrap made that line longer, not shorter.

```cwf-review
state: findings
summary: the validate migrated-record check hand-formats git log failures instead of using the existing git_failed helper (mislabelling could-not-run and signal cases), checkpoints-branch-manager still parses status records inline beside the new shared parser, and changed_paths' comment names a return value that no longer exists
```