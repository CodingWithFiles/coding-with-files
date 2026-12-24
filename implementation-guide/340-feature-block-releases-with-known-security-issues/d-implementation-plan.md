# Block releases with known security issues - Implementation Plan
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Build the impact field, the stricter closing gates and the release check, in an order where each part can be tested alone.

## Trade-offs
- **Spends / buys**: spends Simple (one script, one hook part, one field, one route) and a little Efficient (each push starts
  one more program); buys Useful and Correct (no release with a known medium or high security issue).
- **Expected size**: 900
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Backlog.pm` - the field, the retired block's line, their readers, rules `BACKLOG-012` and `CHANGELOG-011`
- `.cwf/scripts/command-helpers/backlog-manager` - `--security-impact`, `--fixed`, `--not-fixed`
- `.cwf/lib/CWF/TaskState.pm` - impacts in `backlog_uids`; per-finding route for `backlog` flags; route `rate`
- `.cwf/lib/CWF/Seal.pm` - the finish check (D4); the `past` option; the text for `rate`
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` - two early refusals
- `.cwf/scripts/command-helpers/checkpoints-branch-manager` - `past` for another task's squash
- `.cwf/scripts/command-helpers/cwf-release-check` - new: D5 to D7
- `.cwf/templates/install/githooks/pre-push.d/17-cwf-release` - new: starts the check
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` - the `git push --no-verify` rule

### Supporting Changes
- `.cwf/lib/CWF/IO.pm`, `.cwf/lib/CWF/Common.pm` - `$INVISIBLE_OR_UNASSIGNED` moves; `display` uses it; strict `parse_semver`
- `.cwf/lib/CWF/ReviewCapture.pm` - `_announce_warning` uses `display`
- `.cwf/lib/CWF/Validate/Config.pm` - strict `last_released`
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` - the new helper joins `%NO_AGENT_GRANT`
- `.cwf/security/script-hashes.json` - two new records, and every changed file's hash
- `.githooks/pre-push`, `.githooks/pre-push.d/17-cwf-release` - this repository's installed copies, written by the installer
- `BACKLOG.md`, `CHANGELOG.md` - through `backlog-manager` only
- `security-ratings.md` in this task's directory - the rating pass
- Docs: `glossary.md`, `plan-review.md`, `security-review.md`, `retrospective-extras.md` (all under `.cwf/docs/`),
  `.cwf/docs/workflow/versioning-standard.md`, `.cwf/docs/skills/reference/cwf-backlog-manager.md`, the backlog manager,
  implementation-exec and testing-exec skills, `INSTALL.md`, `COMMANDS.md`
- `.cwf/scripts/command-helpers/workflow-manager.d/control` - `past` for a closed phase
- Tests: see e-. `t/limit-decision-agreement.t` calls the renamed routine
- **Deletes**: _declined_round_route, $DISPLAY_ESCAPE

## Implementation Steps
Every step ends by updating `script-hashes.json` for the files it changed, as `.cwf/docs/conventions/hash-updates.md` says. The
commit hooks, the new script and the installer all check those hashes, so none of them works between an edit and its update.

### Step 1: Shared text and version rules
- [ ] Move `$INVISIBLE_OR_UNASSIGNED` to `CWF::IO`; `CWF::Common` passes it on. `display` escapes `$LINE_BREAKING` and that set,
      and its hand-written list goes. `_announce_warning` calls `display`, and both comments that explain the gap go
- [ ] `parse_semver`: `\A`, `\z`, ASCII digits. The `last_released` test asks it instead of holding a second pattern, and the
      violation's text quotes the new one

### Step 2: The record (D1, D2)
- [ ] `CWF::Backlog`: one pattern for an impact line. `security_issues($octets)` returns `{uid => {impact, title}}`, or
      `(undef, $why)` for a backlog that records an impact and cannot be read; it does not parse a file with no impact line.
      `entry_impact($entry)` is the one reading of an entry's value, `High` for anything but the three. `BACKLOG-012`
      reports each fault by line, and shares its test with `security_issues`
- [ ] `retired_blocks` also gives each block's impact, outcome and note. `retired_issues($octets)` returns them by UID, with
      the same two answers. `append_retired_block_tree` writes the line. `CHANGELOG-011` reports a malformed or misplaced one
- [ ] `backlog-manager add` and `modify`: the option goes through `build_entry`, as `--priority` does. `modify` with an impact,
      given or already there, refuses an entry with no UID
- [ ] `backlog-manager retire`, all judged before either file is written:
      - an entry with an impact and no UID is refused, naming `normalise`
      - no block yet: an entry with an impact needs one option, and `--not-fixed` a note. One without an impact refuses both
      - a block already there, the entry still in the backlog or not: its outcome stands, and a differing option is refused,
        naming the recorded one
      - a block with no impact line for an entry that has an impact (rated after the retire stopped): refused, giving the line to add
- [ ] A second or malformed impact on an entry must be repairable: `modify --security-impact=` replaces a malformed value; two
      fields on one entry are corrected by hand, as two UIDs are, and the rule says so

### Step 3: Closing a phase (D3)
- [ ] `backlog_uids` maps each UID to `{impact => …}`, so callers that only ask whether it is there do not change
- [ ] `finding_resolution_refusal`: a `backlog` flag selects `_declined_round_route`, which is renamed `_per_finding_route`.
      It answers `rate`, with the UIDs, after `owner` and `flag`. With `past => 1` it takes the old selection and never answers `rate`
- [ ] `rate_text(@uids)` in `CWF::TaskState` is the one wording. `owner_question` and `CWF::Seal::_closure` use it
- [ ] The recorder refuses `backlog` for an uncounted report, and for a security finding whose entry has no impact, printing `rate_text`

### Step 4: Finishing a task (D4)
- [ ] `CWF::Seal::deferred_refusal($ctx, $at)`. It lists every `resolutions` path any commit of the task's range added or changed,
      below the task's directory: `git log -z --name-only --format= --full-history --diff-merges=separate --no-renames
      --diff-filter=AM`, through `_git`. This is `CWF::TaskState::record_in_git`'s search, over a directory. A path below a reviews
      directory that ends in `resolutions` and cannot be read as a round's refuses
- [ ] It reads each record, and the round file beside it, at the commit being judged or from disk, with `resolutions_parse` and
      `round_record_parse`, as `_sealed_round` does. The task number, phase letter and format version come from the path as
      `CWF::Privacy::_recorded_bound` takes them: `parse_dirname`, `round_phase_letter`, `detect_format` and `$RUN_KEY_ATOM`
- [ ] `_closure` calls it for `j` and for the squash, before it looks at changed files, so a waiver cannot skip it
- [ ] `past => 1` goes down from `phase_close_state` (by `commit_closed_refusal`) and from `start_of` (by `verify_squash` and
      `_verify_tip`) to `closure`, which then skips this check and passes it to Step 3's. The commit hook's two calls, in
      `_squash_refusal` and `_checkpoint_refusal`, do not pass it
- [ ] `workflow-manager control` calls `finding_resolution_refusal` itself, and passes `past` when the phase is already closed
- [ ] `checkpoints-branch-manager verify <num>` for *another* task passes it too. c- names two readings of the past. This is a
      third: it checks an old task's squash "as the next task's start would". The current task's own `verify` stays strict

### Step 5: The release check (D5 to D7)
- [ ] The script, on `cwf-commit-closure-check`'s pattern: strict options, `verify_running` first, one `main`. Any `die` is
      caught and becomes exit 1 with its cause
- [ ] Reading backlog versions: one `git log --full-history --diff-merges=separate --raw -z --no-renames --no-abbrev --format=%H`
      over last..release, for `BACKLOG.md` only, plus the last release's own version. The records are read as `cwf-privgrep`'s
      `raw_entries` reads them, but each blob keeps the commit it came from, which D6 names. Each
      distinct blob is then read with its own `cat-file blob`. No batch call: `capture_cmd` writes all its input before it
      reads, so a long one hangs
- [ ] No backlog means that the tree does not name the path. A blob the tree names and git cannot give, or a path that is no
      plain file, is unreadable: it refuses the release's own version and lists an older one. `CWF::Seal::blob_at` is the model.
      The same goes for the changelog
- Cost: about 0.2 s to parse one version of this backlog, and 10 versions since the last release tag, so about 2 s a release
- [ ] `ls-remote`: stderr is dropped and the refusal gives git's exit code only, because git's own message can hold the URL.
      The `<remote>` argument is never printed either: git passes the URL there when a push names one
- [ ] The part is a one-line `exec`, like `16-cwf-closure`
- [ ] The helper gets no unprompted permission for the agent: it reaches the network with the owner's credentials
- [ ] Record the script and the part in `script-hashes.json`, then run the installer to lay down `.githooks/pre-push` and the part, then check that `cwf-manage validate` passes

### Step 6: The deny rule (D8)
- [ ] The pattern: `git`, then options with their values, then `push`, then the flag before `;`, `&`, `|` or a line end that is
      not continued. Git accepts a shortened long option, so `--no-veri` and `--no-verif` match too
- [ ] No nested repetition that can match one text in two ways, as this runs on every Bash call
- [ ] `git commit --no-verify` is not this rule's

### Step 7: Docs
- [ ] The glossary first: "security impact" with D10's levels, "release check", and the changed entries "flag", "settled finding"
      and "security finding". The other files point to it
- [ ] `INSTALL.md`: what the hook checks, what it cannot, and the ways past it. `COMMANDS.md`: how to run it by hand
- [ ] No installed file mentions this repository's own rule on who tags and releases

### Step 8: Finish the code
- [ ] Full suite and `cwf-manage validate`

### Step 9: The rating pass (D9), after the code is in place
- [ ] A throwaway script writes one line for each entry's UID and title; read all of them and write outcome, impact and reason
- [ ] The script checks that the UIDs in the file and in `BACKLOG.md` are the same set
- [ ] Ask the owner to confirm the security issues and their levels. If they do not answer, stop
- [ ] Write the confirmed impacts with `backlog-manager modify`
- [ ] Retire "Agent backlog flag settles a security finding below the round limit" and "versioning.last_released and
      CWF::Common::parse_semver accept a trailing newline and non-ASCII digits" under this task, as fixed if they were rated.
      Cut "CWF::IO: display() misses U+061C and zero-width…" down to its other half

## Code Changes
None shown: the one difficult part, Step 4's reading of past rounds, uses routines that exist.

## Decomposition Check
As in c-: one signal, no subtasks. The gates and the check share only Step 2.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

- Existing tests that change verdict must do so because of D3 or D4, and each is named in f- with the reason
- This task's own phases close under the new gates once Step 4 is in place

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All nine steps were done, in order.

## Lessons Learned
The deny rule was planned as a pattern and built as a walk over the command's words, which is simpler to bound.
