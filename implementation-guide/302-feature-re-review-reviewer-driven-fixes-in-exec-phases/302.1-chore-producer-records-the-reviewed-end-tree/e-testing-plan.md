# Producer records the reviewed end tree - Testing Plan
**Task**: 302.1 (chore)

## Task Reference
- **Tracker ID**: internal-302.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.1-producer-records-the-reviewed-end-tree
- **Template Version**: 2.2
- **Review Anchor**: 92f7e38b6fb2b5d5a1fbc59d0dfc9346ca42671c

## Goal
Prove the producer builds and records the reviewed end tree E, keeps it reachable, and never
touches the live index or worktree. Parent `e-` § 302.1 is the authoritative case list; this
file maps those cases to tests and adds the cases `d-` review rounds 1–9 surfaced.

## Test Strategy
### Test Levels
- **Unit** (`t/run-marker-contract.t`, no git): `run_marker_text` named arguments, `end`
  round trip and refusal, `bad_arg`; `cwf_ref` accept/refuse (TC-1.13).
- **Integration** (`t/security-review-changeset.t`, synthetic repo per case via
  `make_synthetic_repo` / `run_helper`): E construction, masking, clean-filter refusal,
  keepalive, hooks, interruption.
- **System** (live, this subtask's `f-` Step 8): `# window-record` emitted and
  `refs/cwf/302.1/<run-key>` exists (parent `d-` Step 1 exit).

### Test Coverage Targets
- Every parent § 302.1 case (TC-1.1, 1.4–1.13; 1.2 → TC-3.9, 1.3 → TC-3.12) has a test.
- Every masking outcome has a positive (masked, disclosed) and a negative (genuine change,
  not masked) case.
- Regression: `prove -rQ t/` green at every step checkpoint; `cwf-manage validate` OK.

## Test Cases
### Functional Test Cases
Parent cases, as `d-` Steps 1–5 refine them:
- **TC-1.1** — Given S, a changed tracked A and excluded X; When E is built; Then E:A is the
  worktree blob and E:X equals S:X.
- **TC-1.4** — Given each of: modify, `git rm`, worktree delete, rename (delete + add),
  mode change, untracked file, staged-only change, a deletion and a rename committed since the
  anchor, `rm --cached` then ignored, file → directory, change staged then reverted; When E is
  built; Then exit 0 and A..E shows exactly the worktree's changes (reverted change absent).
- **TC-1.7** — Given `diff.external` and a `textconv` driver; Then the body is the raw diff.
- **TC-1.8** — Given an anchored attribute pattern (`/file`, `dir/**`) naming a configured
  `clean` driver; Then exit 1 `clean-filter-configured`, path and driver named, before any add.
- **TC-1.9** — Given a global `filter.lfs.clean` used by no path; Then no refusal.
- **TC-1.10** — Given a round; When `gc --prune=now`; Then `git show E:<path>` succeeds.
- **TC-1.11** — Given `refs/cwf/<task>` exists as a ref (so `<task>/<key>` conflicts); Then
  exit 0 and `# note keepalive-failed`.
- **TC-1.12** — Given an under-cap and a breach run; Then `# window-record` on both, `# breach`
  has no `end`, its window fields equal `# window-record`'s, marker `end=` equals its `end`.
- **TC-1.13** — `cwf_ref` accepts `302.1` + valid key; refuses `0302`, `302.`, `302/1`, `../x`
  and a key outside `$RUN_KEY_RE`, before any git call.

Added by this subtask (`d-` review rounds):
- **TC-1.14** (literal pathspecs) — Given excluded `a[1].md` beside changed `a1.md`, and an
  untracked `:!x`; Then the `a1.md` change and `:!x` are in E and the body.
- **TC-1.15** (masked file) — Given a tracked file replaced by a FIFO, including one changed by a
  commit since the anchor and one added since the anchor; Then exit 0, E holds the committable
  entry, one `# unrepresentable` line names it, live index unchanged.
- **TC-1.16** (masked directory vs genuine change) — Given a tracked directory replaced by a
  FIFO beside a tracked directory replaced by a regular file; Then the first keeps its entries
  in E with one `# unrepresentable <dir> <n> paths` line; the second is a deletion plus a new
  file, not masked.
- **TC-1.17** (symlinked parent) — Given a tracked directory replaced by a symlink to a
  directory holding a FIFO of the tracked file's name; Then exit 0, no `# unrepresentable`, E
  has the deletion plus the new link.
- **TC-1.18** (cwd) — Given a run from a subdirectory; Then the `.out` equals a run from the top.
- **TC-1.19** (marker unit) — `end` round trip; invalid `end` refused; `ned => …` refused
  `bad_arg`; absent `end` still parses.

### Non-Functional Test Cases
- **Security**: TC-1.7, 1.8, 1.13, 1.14; hooks — executable untracked
  `.githooks/reference-transaction` and `.githooks/post-index-change` in the fixture, a tracked
  file made stat-dirty first, sentinel never written.
- **Reliability**: TC-1.5 — PATH `git` stub that sentinels and sleeps on `write-tree`; SIGINT
  then SIGTERM after the sentinel; Then death by that signal (`$? & 127`), no
  `refs/cwf/<task>/*`, no new `end=`, live index sha and `status --porcelain=v1 -z` (taken
  with `GIT_OPTIONAL_LOCKS=0`) unchanged. TC-1.6 — private index under `scratch_dir(<n>)`,
  `GIT_INDEX_FILE` unset after. TC-295-A3 gains the same `status` assertion. TC-1.11.
- **Performance**: producer runtime on this repo before and after, recorded in `g-` (a
  regression over 2× is a finding).

## Test Environment
### Setup Requirements
- Synthetic repos only (`File::Temp`); the interruption stub never runs against the live repo.
- `mkfifo` and symlinks available (POSIX); git ≥ 2.20 behaviours only.

### Automation
- `prove -rQ t/` at each `d-` step checkpoint and in `g-`.

## Validation Criteria
- [ ] TC-1.1, 1.4–1.19 passing
- [ ] Hook sentinels never written
- [ ] `prove -rQ t/` green; `cwf-manage validate` OK
- [ ] Live exit observed: `# window-record` and `refs/cwf/302.1/<run-key>`
- [ ] Producer runtime before/after recorded

## Decomposition Check
No signals: one helper's test file plus a unit file.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass; TC-1.4b added in f- round 2 (see `g-`).

## Lessons Learned
See `j-retrospective.md`.
