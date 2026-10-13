# Producer records the reviewed end tree - Implementation Plan
**Task**: 302.1 (chore)

## Task Reference
- **Tracker ID**: internal-302.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.1-producer-records-the-reviewed-end-tree
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement parent `b-` FR1–FR4 per parent `c-` D-A and D-G, in the files the parent `d-` §
Files to Modify assigns to 302.1. Design is the parent's; this file plans code only.

**Three departures from the parent, all decided by the owner after round 2** (parent `c-`/`d-`/
`e-` amended to match):
1. **`# breach` never carries `end`.** `breach_window_of` matches the record anchored at
   `files <n>\z` (line 314) and `--window` is whole-string, so appending `end` would break the
   halt route's cross-check. `end` lives only in `# window-record` (every run, breach runs
   included) and the marker; 302.2's `--waive` reads it from `# window-record` (option (b)).
2. **TC-1.3 (276 shape 4) moved to parent `e-` § 302.3 as TC-3.12.** With the start still the
   anchor, start and end trees both hold the amended content, so no tree diff shows it until
   302.3 makes the start the last recorded end.
3. **The ref-name builder lives in `CWF::TaskPath`.** It holds the task-number rule
   (`$TASK_NUM_RE`, which refuses leading zeros), and both consumers (this producer and 302.5's
   `cwf-checkpoint-commit`) already import it.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/security-review-changeset`
  - **Working directory.** The helper `chdir`s to the worktree top (`git rev-parse
    --show-toplevel`, not `find_git_root`, which names the main tree from a linked worktree)
    before any path work. `ls-files --others` and `check-attr` resolve paths against the cwd, so
    a run from a subdirectory would otherwise misname untracked files and look up the wrong
    attributes (the latter fails open).
  - **Order.** Today: private index → changed/untracked → dirty probe → `add -N` → run boundary
    → rules → diff. New: private index → changed/untracked → **dirty probe**
    (`git diff --quiet HEAD`, still before any add: a full add flips it just as `add -N` did; its
    comment is kept and reworded) → **clean-filter check** → **masked paths** (owner
    decisions, rounds 5–7: disclose, never refuse). The rule: git cannot store a device, FIFO
    or socket in a tree, so such a node is never the author's content, **and neither is
    anything git can only see through it** — that is how a sandbox mount differs from a real
    change. One predicate, `masked_by($p)`, over each `@changed` path, using `lstat` only (never
    opens a node, so a FIFO cannot block it, and no errno is read): **walk `$p`'s prefixes from
    the top, `lstat`ing each; the first that is missing means not masked; the first that is not
    a directory is the node, and it masks `$p` when it is neither `-f` nor `-l`** (`$p` itself,
    reached as the last prefix, is tested the same way). Top-down, not upward: `lstat` of a
    full path follows a symlinked parent, so an upward walk would see a FIFO behind a directory
    replaced by a symlink — and git rejects an exclude "beyond a symbolic link" with exit 128
    (verified, round 8). That one rule covers a device over a tracked file (the node is `$p`),
    a device over a tracked directory (the node is the device), a genuine deletion (a prefix is
    missing: not masked), a directory genuinely replaced by a regular file or a symlink (the
    node is that file or link: not masked). Each
    **masking node** — not each path under it, so argv stays bounded by the node count — is
    kept out of staging by one exclude pathspec (the file's existing `:(top,literal,exclude)`
    idiom, line 1204; a literal pathspec naming a directory matches everything below it,
    verified), and disclosed once as `# unrepresentable <node> <n> paths` (scrubbed). **Not
    caught, and stated in the code comment and the doc:** a mount of an *empty directory or
    tmpfs* over a tracked directory makes its files `ENOENT`, indistinguishable from genuine
    deletions, so they are staged as deletions — the same as today's worktree diff, not a
    regression, never an exit 1. Only nodes git cannot store are recognised as masks. Its private-index entry is left as copied from the
    live index — the committable entry, so committed and staged changes to it since the anchor
    stay in E and are reviewed; only its unreadable worktree content is not. No reset, no
    `update-index`. Without this, `git add -u` exits 128 ("can only add regular files,
    symbolic links or git-directories") on every run. Verified at review (git 2.43, FIFOs):
    exit 0; a change committed since the anchor stays in E; a path added since the anchor stays
    in E; an exclude matching nothing is harmless; the live index is untouched; a tracked
    directory masked by a FIFO keeps every file under it in E (no false deletions) while a
    tracked directory genuinely replaced by a regular file still reads as a deletion plus a new
    file → **stage, as parent `c-` D-A words it**: `git add -u -- ':(top)'
    <:(top,literal,exclude)node…>` (every tracked modification and deletion, whole tree,
    minus everything at or under a masking node) then `git add -- <:(top,literal)untracked…>` over `list_untracked_files`'s
    already-filtered (`-f || -l`, non-ignored) list. Neither call is handed a path that can
    match nothing or be ignored, so no pre-filter is needed. Verified at review in a throwaway
    repo (git 2.43): `git rm`'d file, rename, worktree-only delete, `git rm --cached` + ignored
    file (an explicit-path add refuses this one), a tracked file replaced by a directory, and
    a change staged then reverted — all exit 0, and E equals the worktree for every tracked
    path. A staged-then-reverted change is therefore **not** in E; the index side is 302.4's
    gate (D-E probes both worktree and index). `add -u` also restages stat-dirty paths outside
    `@included`, but only where the anchor diff already showed content equal to the anchor, so
    E cannot diverge there and the filter check's `@included` coverage holds → rules
    (`rule_matches` unchanged: it diffs the anchor against the worktree, which sees the added
    untracked files as it saw the intent-to-add ones) → **excluded paths reset**:
    `git reset -q <anchor> -- <:(top,literal)path…>` over every active rule's match set (a path
    absent from the anchor leaves the index) → `git write-tree` = **E** → run boundary with
    `end => E` → keepalive ref → count → block → body.
  - **Every path handed to `add` or `reset` carries `:(top,literal)`**, as `derived_stub_rules`
    already does (line 1204). A bare path is a pathspec: `a[1].md` also matches `a1.md`, and an
    untracked file named `:!x` reads as an exclude. Either would drop content from E unseen. The
    global `--literal-pathspecs` is not used, because `rule_matches` needs `:(top,glob)`.
    **`check-attr` is the exception**: it takes pathnames, not pathspecs, so a prefixed name is
    read literally and anchored attribute patterns (`/file`, `dir/**`) stop matching (verified at
    review on git 2.43). It gets bare top-relative paths after `--`.
  - **Hooks are off for every git call this helper makes.** `update-ref` fires
    `reference-transaction`, and any index write fires `post-index-change` — including the stat
    refresh a plain worktree `git diff` writes (the dirty probe, `list_changed_files`,
    `rule_matches`; the helper's own comment at line 404 records it). CwF sets
    `core.hooksPath=.githooks`, inside the worktree under review, so an untracked hook added by
    the change itself would run before any reviewer saw it. The prefix
    `-c core.hooksPath=/dev/null` is applied in the file's three git wrappers (`capture_git`,
    `capture_git_soft`, `git_check`) and in **both** direct `CWF::Common::capture_git` calls —
    the new `git config` probe and the existing `merge-base` in `resolve_anchor_from_fallback`
    (line ~1616, direct so the untrusted trunk name is not echoed). That is every git call in
    the file (a command-line `-c` survives the env scrub); a code comment at the wrappers names
    the two direct calls, so a third one is added knowingly.
  - **Exits before the run boundary leave the previous run's marker in place.** The clean-filter
    refusal and any add/reset/write-tree failure now exit 1 before the boundary. That is safe:
    on exit 1 both exec skills record `error` and launch no reviewer, so nothing is captured
    under the stale marker. Stated in the code comment where the boundary moves.
  - **Clean-filter refusal (D-G)**: first one
    `git config -z --get-regexp '^filter\..*\.(clean|process)$'` through
    `CWF::Common::capture_git` directly, branching on its returned code (0 = drivers listed;
    1 = none configured; anything else = exit 1). None of the file's wrappers fits: `git_check`
    discards stdout, the local `capture_git` exits on 1, `capture_git_soft` folds every failure
    to `('', 0)`. Empty set — nearly every repository — and the check ends there. Otherwise
    `git check-attr -z filter -- <bare top-relative path…>` over `@included`, parsed as
    NUL-separated path/attr/value triples; a value in the configured set → exit 1 (no special
    tokens are exempted: `check-attr` prints `set` for `filter=set` too, so membership in the
    configured set is the only test), stderr `clean-filter-configured <path> <driver>`, both
    through one file-scope `scrub_token` sub lifted from `render_context_block`'s `$scrub`
    closure (beside `$SAFE_PATH`; the renderer calls it too, so the class is not copied a
    third time), before any `git add`. This makes E match what a commit records. It is **not** an
    execution control: the dirty probe and `list_changed_files` already compare against the
    worktree and can run a configured filter before this check. The code comment, the doc and
    TC-1.8 say so.
  - **Diffs**: body `git diff --no-color --no-renames --no-ext-diff --no-textconv <anchor> E`;
    count `git diff --numstat -z --no-color --no-renames --no-textconv <anchor> E -- ':(top)'
    @cap_specs [@doc]` (`:(top)`, not `.`, so a run from a subdirectory still counts the whole
    tree), with `count_production_lines` parsing NUL-terminated rows. `--no-color
    --no-ext-diff --no-textconv` is the hardening set `plan-round-resolve`'s
    `@LOG_DIFF_HARDENING` and `CWF::PhaseSetHistory` already use. `@body_specs` drops from the
    body diff: the excluded paths are already absent from E.
  - **Keepalive** through `capture_git_soft` (the file's `capture_git` exits 1 on any failure):
    `git update-ref <cwf_ref($task, $key)> E`, list-form argv, `$key` from
    `run_key($anchor, <epoch of the minted run id>)`. No marker (a `--wf-step` outside the
    family) means no run and no ref, and is not a failure. A marker with an underivable ref
    (`run_key` or `cwf_ref` undef) or a failed `update-ref` warns and adds
    `# note keepalive-failed`; the exit is unchanged.
  - **Block**: `# window-record window <anchor> phase <x> production <n> cap <n> files <n> end
    <E>` on every run whose phase letter resolves (the same "no letter, no record" rule
    `# breach` follows); `# unrepresentable <node> <n> paths` per masking node above; legend lines for
    `window-record`, `note` and `unrepresentable`.
  - **Removed**: the `add -N` call; nothing else (the Task 194 restore machinery is already
    gone, Task 295). The comments describing intent-to-add are reworded in the same step: the
    header (~line 38), the private-index block (~407), the `@included` note (~449–451), the
    block before the add (~464–474) and `list_untracked_files`'s type-filter rationale
    (~1651–1658).
- `.cwf/lib/CWF/TaskPath.pm` — new exported `cwf_ref($task, $key)` → `refs/cwf/<task>/<key>`.
  `$task` checked by the module's existing `validate`, `$key` by `CWF::Common::$RUN_KEY_RE`.
  Returns `wantarray ? ($ref, undef) : $ref` or `wantarray ? (undef, $reason) : undef`,
  `$reason` ∈ {`bad_task`, `bad_key`} — the shape of `run_key` and `run_marker_text`. The
  key-less prefix form the `j-` sweep needs is added in 302.5, beside its only caller.
- `.cwf/lib/CWF/Common.pm` — `run_marker_text` takes named arguments (`task`, `phase`, `run`
  required; `rev`, `end` optional, each validated by `$REV_RE` when supplied; `end` written as
  `end=<40hex>`); any other key → `(undef, 'bad_arg')`, so a mistyped `end` cannot yield a
  valid marker that silently lacks it (the parser stays lenient on unknown keys). `parse_run_marker` reads an optional `end` exactly as it reads `rev`
  (malformed when present and invalid).
- `.cwf/lib/CWF/ArtefactHelpers.pm` — `begin_review_run` accepts `end` and calls
  `run_marker_text` with named arguments.

### Supporting Changes
- `.cwf/docs/skills/security-review.md`:
  - record legend: `window-record`, `note keepalive-failed` and `unrepresentable <node> <n>
    paths` (the paths keep their committable entries; only worktree content behind the node is
    unreviewed; only nodes git cannot store are recognised — an empty-directory mount over a
    tracked directory still reads as deletions);
  - the exit-1 construction-failure list (line ~414): `clean-filter-configured`, with the
    "not an execution control" sentence;
  - **exposure**: a short paragraph stating that every non-ignored untracked file is now written
    into `.git/objects` on each run and kept by `refs/cwf/<task>/*` until the task's `j-` sweep
    (302.5), so an explicit `refs/cwf/*` push or `push --mirror` would publish it. The remedy
    for a secret in an untracked file is `.gitignore`.
- `.cwf/security/script-hashes.json` — the five files above, in the commit that changes each.
- `t/security-review-changeset.t` — TC-1.1, 1.4–1.12 (parent `e-` § 302.1), plus the literal
  pathspec cases below.
- Every `run_marker_text` caller moves to named arguments in the same commit (rule: whatever
  `grep -rn run_marker_text .cwf t` finds). Today: `ArtefactHelpers.pm`,
  `t/run-marker-contract.t`, and the fixture writers `t/report-preserve.t`,
  `t/review-report-preserve.t`, `t/subagentstart-changeset-review-ledger.t`.
- `t/run-marker-contract.t` — also: `end` round
  trip, invalid `end` refused, unknown key (`ned => …`) refused `bad_arg`, absent `end` still
  parses; TC-1.13 as unit cases of `cwf_ref`
  (accepts `302.1` with a valid key; refuses `0302`, `302.`, `302/1`, `../x`, and a key outside
  `$RUN_KEY_RE`).

## Implementation Steps
### Step 1: Marker and ref builder (green on its own)
- [ ] Tests: marker named arguments, `end` round trip / refusal; `cwf_ref` cases (TC-1.13).
- [ ] `Common.pm`, `ArtefactHelpers.pm`, `TaskPath.pm`; refresh hashes; `prove -rQ t/`.

### Step 2: End tree and tree diff
- [ ] Tests first: TC-1.1, TC-1.4, TC-1.7, TC-1.12 (window-record and marker agree); an
      excluded `a[1].md` beside a changed, non-excluded `a1.md` (the `a1.md` change stays in E
      and the body); an untracked file named `:!x` appears in E and the body; TC-1.4 also
      covers a `git rm` deletion, a deletion and a rename committed since the anchor, a
      `git rm --cached` file then ignored, and a tracked file replaced by a directory (no exit;
      E matches the worktree), a change staged then reverted (absent from E), and a tracked
      file replaced by a FIFO (`mkfifo`: exit 0, E holds its committable entry,
      `# unrepresentable` names it, live index unchanged), including a FIFO over a path changed
      by a commit since the anchor (E holds the committed content) and over a path added since
      the anchor (E holds it); a tracked directory replaced by a FIFO (its files keep their
      entries in E, one `# unrepresentable <dir> <n> paths` line) beside a tracked directory
      replaced by a regular file (deletion plus new file, not masked); a tracked directory
      replaced by a symlink to a directory holding a FIFO of the tracked file's name (exit 0, no
      `# unrepresentable`, E has the deletion plus the new link); a run from a subdirectory yields the same `.out` as from
      the top.
- [ ] Reorder; build E; tree-to-tree body and numstat; window-record; legend.
- [ ] Existing suite green (expected churn: tests that asserted intent-to-add behaviour).

### Step 3: Clean-filter refusal
- [ ] Tests first: TC-1.8 (with an anchored attribute pattern, `/file` or `dir/**`, not only
      `*.ext`, which would pass even with the prefix defect), TC-1.9.
- [ ] Implement before the first `git add`.

### Step 4: Keepalive
- [ ] Tests first: TC-1.10 (`gc --prune=now`, then `git show E:<path>`); TC-1.11: make
      `update-ref` fail through git itself (`git update-ref refs/cwf/<task> <sha>`, so
      `refs/cwf/<task>/<key>` conflicts under files and reftable storage alike) → exit 0 and the
      note. Hooks: an executable untracked `.githooks/reference-transaction` and
      `.githooks/post-index-change`, each writing a sentinel, never run — with a tracked file
      made stat-dirty (touched, content unchanged) before the run, so the read-side stat
      refresh is exercised and the assertion cannot pass by accident.
- [ ] Implement.

### Step 5: Interruption (TC-1.5, TC-1.6)
- [ ] Deterministic mid-build delivery with a PATH `git` stub written like `_stub_git`
      (`t/common.t`), run **only** inside `t/security-review-changeset.t`'s synthetic-repo
      harness (`make_synthetic_repo` / `run_helper`, whose scratch derives from the fixture
      repo). Never against the live repo: `t/security-review-changeset-adapters.t`'s header
      records a stub run that destroyed a live phase's reviewer reports. The stub runs the real
      git (resolved before PATH is prepended); when `write-tree` appears anywhere in argv (it
      now follows `-c core.hooksPath=/dev/null`), it creates a sentinel, sleeps, and exits
      without running the real `write-tree`, so no orphaned git is writing objects while the
      test's temp directory is removed. The test waits for the sentinel, so the adds have run, then sends SIGINT (and,
      in a second run, SIGTERM). It requires death by that signal (`$? & 127`) and that no
      `refs/cwf/<task>/*` ref and no new `end=` marker exist. No delay loop. Take the live index
      sha before any `git status`, and run `status` with `GIT_OPTIONAL_LOCKS=0`, so a stat
      refresh cannot change the sha. Assert the index sha and
      `git status --porcelain=v1 -z` are unchanged. Also add the `status` assertion to TC-295-A3
      (read-only `.git`), which proves the no-write property deterministically.

### Step 6: Docs and exit
- [ ] `security-review.md` (legend, exit-1 list, exposure); hashes; `prove -rQ t/` green;
      `cwf-manage validate` OK.
- [ ] Exit (parent `d-` Step 1): this subtask's own `f-` Step 8 emits `# window-record` and
      `refs/cwf/302.1/<run-key>` exists.

## Test Coverage
Parent `e-` § 302.1 is the case list; this subtask's `e-` references it and adds the literal
pathspec cases (Step 2) and the TC-1.5 conditions (Step 5).

## Validation Criteria
`prove -rQ t/` green; `cwf-manage validate` OK; the Step 6 exit observed live.

## Owner Decisions (after round 2)
- Departure 1: option (b) — `end` never on `# breach`; read from `# window-record`.
- Departure 2: TC-1.3 moved to parent `e-` § 302.3 (TC-3.12).
- Departure 3: `cwf_ref` in `CWF::TaskPath`.
- Round 2's fixes: **re-review** (round 3).
- Round 3's fixes: **re-review** (round 4).
- Round 4's fixes: **re-review** (round 5).
- Unrepresentable (device) paths: **disclosed, not refused** (round 5). Mechanism refined in
  round 6 to keep the committable index entry rather than reset to the anchor (reviewers'
  findings, verified); **accepted** by the owner.
- Round 5's fixes: **re-review** (round 6).
- Masked directories: the owner asked for the cleanest rule that copes with git reporting
  sandbox mounts as changes. Adopted: one `masked_by` predicate — a node git cannot store, or
  anything reachable only through one, is not the author's content (verified with FIFOs over a
  file and a directory, beside a genuine directory→file change).
- Round 6's fixes: **re-review** (round 7).
- Round 7's fixes: **re-review** (round 8).
- Round 8: `masked_by` walks prefixes top-down (an upward `lstat` follows a symlinked parent;
  verified the resulting exclude makes `add -u` exit 128).
- Round 8's fixes: **re-review** (round 9).

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
No signals: one helper plus its marker; already a subtask.

## Plan Review — implementation

Plan revision reviewed: `5d011754ad5702e7ad443b679e90ba35667cba48`
Run key: `5d011754ad57-1791628067`

### Improvements Review

**State**: no findings

Summary: the top-down lstat prefix walk is no larger than the upward rule it replaces and is the smallest form that avoids following a symlinked parent; the rest of the plan already reuses the helper's existing idioms

### Misalignment Review

**State**: no findings

Summary: the top-down masked-path walk is a plain lstat loop rather than a reuse of CWF::DirWalk, which is right because DirWalk changes directory at each level and cannot report what kind of node stopped it; the plan otherwise reuses the existing literal-exclude pathspec, shared scrub, task-number and run-key rules and the hash and NUL-path conventions

### Robustness Review

**State**: no findings

Summary: the masked-path check now walks each path from the top down with lstat, so a symlinked parent directory is treated as an ordinary change instead of a mask, and there is a test case for it; no remaining robustness gaps found

### Security Review

**State**: no findings

Summary: the top-down lstat walk stops at a symlinked parent instead of following it, excludes only nodes git cannot store via literal pathspecs, keeps committed entries reviewed, and hooks are disabled on every git call

### Best-Practice Review

**State**: no findings

Summary: the top-down lstat walk for masked paths, the named marker arguments that refuse unknown keys, the context-aware ref builder and the explicit exit-code branching all fit the Perl best-practice sources

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 delivered; two deviations in Step 2 found by the new tests (see `f-`).

## Lessons Learned
See `j-retrospective.md`.
