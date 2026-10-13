<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.6
     Review anchor: ce45e8a33d6401d0a7193babe801ddbb3a6760c5   Run key: ce45e8a33d64-1791911054
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review (implementation-exec, task 302.6, round after `e575cd6babeb-1791910493`)

No `{prior_round_lens_review}` input was supplied, so this round was reviewed without the previous misalignment report.

**Degradation.** The alignment set header shows `defects: 1` (`central-template-pool`, applies-when-truncated) and `filtered: 4`. The truncated condition covers templates and phase sets, and this diff touches neither, so I judged the entry not applicable. The set is still known to be incomplete.

**Scope.** The production change is 28 lines:
- `CWF::Common` batch constant moved and resized.
- In `migrate-v2.1-to-v2.2`'s `changed_paths`, a rename's source now counts as shown by `git status`, and the "unchanged" note is a named string given only for regular files.
- Hash refreshes.
- One new test.

**Entries checked where their applies-when holds:**
- `.cwf/docs/conventions/hash-updates.md`: both edited hashed files are refreshed in the same change. The 0500 mode is unchanged. Followed.
- `docs/conventions/perl.md`: no backticks, git goes through `capture_git` and the shared status helpers, and only core modules are used. Followed, apart from point 3 below.
- `docs/conventions/git-path-output.md`: status records still come from `status_records` (`-z`). Followed.
- The test reuses the existing `fixture`, `run_m` and `run_cmd` helpers. Aligned.
- The other entries (shell-hygiene, tmp-paths, worktree, subagent-tool-selection, design-alignment, cross-doc-references, commit-messages, session-hygiene, standing-requirements) do not apply to this diff.

**Findings (advisory):**

1. **The rename source is parsed outside the shared status parser.** At `migrate-v2.1-to-v2.2` line 467, `my ($source) = $r =~ /\0([^\0\n]+)\z/;` re-parses the raw record, one line after calling `CWF::Common::status_record_fields`. In `.cwf/lib/CWF/Common.pm`, `status_records` and `status_record_fields` are the one home for the porcelain record layout. `status_record_fields` already matches the source field and deliberately discards it ("A rename's source is dropped"). The migration now holds a second copy of that layout, and it is the only such regex in `.cwf/`. The aligned fix is for `status_record_fields` to return the source as a third element. Its existing callers (`PhaseSetHistory.pm:513` and the migration) take the first two, so they are unaffected. The migration would then read `my ($xy, $path, $source) = ...`. That edits `Common.pm`, which this diff already re-hashes, so it adds no hashed file. Reference: `docs/conventions/perl.md` (shared helpers over local parsing) and the Common.pm contract comment at lines 502–504.

2. **The two batch sizes now rest on contradictory reasons.** `Common.pm:510-512` sets 200 because macOS's 1 MiB ARG_MAX is "the smallest we run on". `security-review-changeset:1157-1162` (`argv_batches`) keeps 256 and justifies it by "Linux's ARG_MAX". By the new comment's own premise, 256 × 4 KiB already uses the whole macOS limit before the environment and other arguments, so the stated reasons do not just differ, they conflict. The diff also removes the old comment's cross-reference to `argv_batches`, which makes the duplication harder to see. imp1 (one home for the size) was declined last round, and I am not reopening that. The narrower alignment point is that both sites state one platform bound. Either align `argv_batches` to the same bound, or restore the cross-reference so the divergence stays visible. Reference: `.cwf/docs/conventions/hash-updates.md` notes `security-review-changeset` is hashed, so touching it costs a refresh.

3. **Minor: the new file test doesn't use the file's own lstat idiom.** The test at line 477 is `-f "$real_top/$path" && !-l "$real_top/$path"`, which stats the path twice. The same loop (line 472) and `paths_differing_from_head` (Common.pm line 536, "One lstat per path") both use `lstat ... && -f _`. Using `lstat "$real_top/$path" && -f _` would match the local idiom and test one snapshot of the path.

```cwf-review
state: findings
summary: migration re-parses git status rename records with its own regex instead of having the shared status_record_fields return the source; the macOS-based batch size of 200 contradicts the other helper's Linux-based 256
```