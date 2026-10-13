# Exec phases refuse closure over unreviewed fixes - Implementation Plan
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement the parent `b-` FR8, FR9, FR14 and FR15 to the parent `c-` D-E, D-F, D-I and D-J,
amended by the four owner decisions below. Test cases: parent `e-` § 302.4 (TC-4.1–4.25), with
this subtask's `e-` adding the cases the decisions and this plan's review create.

**Restated from the parent** (a dropped exclusion reads as permission):
- Every gate **fails closed**: if it cannot tell whether post-round content exists, closure is
  refused (NFR5).
- The owner's answers (`--waive`, `--re-review`) are **never seeded**. The seed stays
  `cwf-record-code-review-disposition --halt:*`, plus the new judgement helper, which cannot
  record an owner answer (NFR4).
- **No route writes a waiver automatically** (FR7a). The `# breach` grammar and its
  cross-check are unchanged.
- A `d-` with **no** plan round record is governed by the existing gates only (FR14, as
  written).
- No ref sweep, audit, glossary terms or backlog retirements (302.5).

## Decisions (owner, 2026-10-11)
1. **The probe resolves the gate's end itself** (amends parent `c-` D-E: no `--from-end`).
   `security-review-changeset --probe` builds the phase's records with step 0's own code and
   calls `latest_end(accept => 'gate')`, then measures. One owner decides which round can be
   trusted, for the window start and the gate alike, and `closure_refusal` stays pure apart
   from one spawn. This also settles `a-` Open Decision 4: the staging and
   `reports-uncorroborated` rules apply to the gate because they are the same code.
2. **Masked free text has a strict shape, or it counts.** `review_record_masked` masks each
   free-text line only in a strict form:
   - `**Status**:` — a valid status;
   - `Summary:` and the `<state>: <reason>` qualifier — at most 500 octets, with neither
     ```` ``` ```` nor `<!--`;
   - `Report:` (from this plan's review) — a backticked repo-relative path of path-safe
     characters, at most 300 octets, ending in `$REPORT_TAIL_RE`.

   Any other form stays in the hash, so a post-round edit that does not fit refuses. The plan
   family's `masked=` uses the same function, so producer and gate stay in step.
3. **An in-phase waiver narrows exactly as far as the waived round reviewed.**
   `--waive --round=<key>` records `round <key> digest-of-round <12hex>`, binding it to that
   round's record. For `f`/`g`, `waiver_record` takes the waiver's `start` and `end` from the
   named round record at read time. The ends are never copied and never come from an argument
   (mechanism revised at plan review round 2, owner-approved). On read, the key is matched
   against `$RUN_KEY_RE` and resolved only through `phase_round_records` for the wf file's own
   family and letter, never by joining it into a path (round 3). A malformed key, another
   letter's round, a missing record, or one that no longer verifies against the bound digest
   makes the waiver unusable, which is the safe direction. Waived post-round content in `f-` re-enters `g-`'s window, and in `g-`
   it ships waived. `--reason` is required, as for any waiver. There is no decline token, because
   there is no artefact (settles `a-` Open Decision 2).
4. **Owner records chain.** A `--round` record (Waived or Re-review) naming the latest round
   may replace a verified `waived`, `re-review` or `reviewed` record. The replaced kind is
   kept as a `superseded` line, as today. When the replaced record is an over-cap waiver with
   a window, its line also keeps that waiver's start and end, and step 0 still reads them as a
   candidate. Otherwise a later round that started from that end would lose its chain link
   (`start-not-the-mark`). A replaced round waiver keeps its round key **and** its
   `digest-of-round`, and its ends are looked up and checked exactly as in Decision 3 (round
   3). Otherwise a round record rewritten after the waiver was replaced would feed new ends
   into the chain unnoticed. `halted` and `deferred` keep today's transitions.

**Decided here:**
- **The probe's index side** (`a-` Open Decision 3) counts a path only when its index entry
  differs from HEAD **and** from the reviewed end. That is what the checkpoint would commit
  that no reviewer saw, so reviewed but unstaged work never refuses. The `--wf-step` file and
  the task's `plan-reviews/` and `changeset-reviews/` trees are left to the worktree side:
  `cwf-checkpoint-commit` stages them from the worktree itself.
- **The gate mark** (plan review): in `accept => 'gate'` mode, `latest_end` still walks the
  earlier letters, to find the previous letter's tip as the current letter's mark, but takes a
  tip only from the current letter. Without this, a `g-` round that step 0 narrowed from `f-`'s
  end fails its chain check and can never close. 302.3's TC-3.3 changes from "another letter is
  not looked at" to "another letter is looked at only as a mark".
- **One trust check.** In gate mode the shared record builder also declines unless the wf
  file names the latest run. So `closure_refusal`'s D-E keeps only the `_judge_round` skip and
  maps the probe's answer to a class; it does not re-check the run key. D-I, which has no
  probe, checks it in `TaskState`.
- **The owner's route out of a probe failure.** A verified Waived record naming the latest
  round clears `post-round-probe-failed` as well as `post-round-change` (parent `c-` D-E's
  remedy).
- **"Latest round" for the owner's Re-review** (plan review round 2): the newest run
  directory by epoch, usable or not. `--re-review --round=<key>` may name an unusable one; the
  record then carries no `digest-of-round`. Otherwise a usable round followed by an unusable
  directory refuses closure (`round-end-unusable`, remedy "re-run") while the re-run is
  stopped (`third-round-needs-owner`), and the owner has no record to write. A Waived record
  still needs a verifying round.
- **`BACKLOG.md` in the probe** (round 2): an entry is removed from the comparison, on the
  worktree **and** index sides, only when a `backlog` flag names its UID **and** that UID is
  absent at the reviewed end. That is the entry the finding created. An edit to an entry that
  already existed counts. The removal is applied only to a lossless parse (round 3). If
  either side's parse reports errors, sets `_structure_invalid`, or does not reproduce its
  source bytes (`canonical_diff`), `BACKLOG.md` counts as changed, because a parse that drops
  regions could otherwise hide post-round text.
- **Review trees and `# Author Response`** (round 2): the task's `plan-reviews/` and
  `changeset-reviews/` trees are on neither side of the probe. The changeset already excludes
  them (Task 274), because the author writes `# Author Response` blocks and `resolutions`
  files there after the round by design. Their integrity is the owed set's job:
  - the `round` file and `resolutions` must be staged with exactly the bytes on disk;
  - each kept report must be staged, and its disk bytes may differ from the staged blob only
    by text inserted right after the `# Author Response` line. The disk bytes must begin with
    the staged bytes up to and including that line, and end with the rest of the staged bytes
    (round 3). Both sides are compared as raw octets: the disk file is read with
    `CWF::Common::read_regular` (`O_NOFOLLOW`, `O_NONBLOCK`, `fstat` length), and any reason
    it returns makes the report unusable; the staged blob is raw too (rounds 4–5). The disk copy must be at least as long as the staged one, so a
    deletion where prefix and suffix overlap cannot pass. The anchor is the header's own
    stub, the first `# Author Response` line immediately after `compose_header`'s comment, so
    a body containing that text cannot move it. A staged blob without that header is
    unusable.

  The report format has deliberately no end to the block (`compose_header`: "NO
  TERMINATOR"), so this needs no parser and no format change. Its one owner is a function in
  `CWF::ReportPreserve`, beside `compose_header` and `preserved_state`.
  `security-review-changeset`'s `staged_as_on_disk` calls it for reports, reading each staged
  blob with `cat-file`. Without this, filling the block after the round, as the skills
  require, would make every such round unusable until it was re-staged.
- **A backlogged finding's entry is committed** (round 3): `cwf-record-finding-resolution`
  stages `BACKLOG.md` (with the lifted `stage`) when it records a `backlog` flag. So the entry
  D-J finds is the one the checkpoint commits. Any other unstaged `BACKLOG.md` edit staged
  with it shows on the probe's index side, and counts.

**Accepted residuals** (stated for review):
- An edit made after an in-phase waiver is not refused in that phase. In `f-` it re-enters
  `g-`'s window (Decision 3); in `g-` it ships under the waiver. This is the over-cap waiver's
  posture.
- An owner record's binding is **detection, not authentication** (parent `b-` NFR4). Its
  digest is unkeyed, so an agent with Edit and a sha256 tool can write a verifying Waived or
  Re-review record with no permission prompt. The routes are unseeded so that a prompt marks
  the owner's act. The compensating controls are the 302.5 audit (D-H), which lists every
  owner record, and `git log -p`.
- Deleting a task's whole `plan-reviews/implementation/` tree returns `d-` to "no round
  record", which FR14 leaves to the existing gates. The deletion is a tracked change, visible
  in the checkpoint diff.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm`:
  - extract `capture_git`'s non-git core into `capture_cmd`:
    - list-form `open '-|'`, child redirects checked, `POSIX::_exit`, drain before close;
    - status decoded with `WIFEXITED`/`WIFSIGNALED`, returning `-1` (fork) and `-2`
      (signal);
    - `capture_git`'s existing child-side options (`chdir`, `env`, `stderr`) are kept with
      their current meaning; no new `stderr` mode (round 5);
    - **the git env scrub stays unconditional and module-private inside `capture_cmd`**: the
      enumerated `@GIT_ENV_SCRUB` names and the numbered
      `GIT_CONFIG_KEY_<n>`/`GIT_CONFIG_VALUE_<n>` pattern. Inherited values are always
      scrubbed; only an explicit `env` entry can set a name back, as today (round 5 wording).
      One new child-side option, `unset => [names]`, removes extra names **on top of** the
      scrub. Only the probe uses it, for `GIT_DIR`, `GIT_INDEX_FILE` and `GIT_WORK_TREE`.

    `capture_git` wraps it and still execs `git` through `$PATH`, so its behaviour is
    unchanged. The **absolute-path rule is the probe's**: `_probe_post_round` refuses a helper
    path that is not absolute before calling `capture_cmd`, and `capture_cmd` itself imposes
    none (round 5). The probe passes `unset` and its `chdir`, and is called in list context,
    because the scalar form drops the status. This is
    the fourth fork site in `lib`, so the probe reuses it rather than copying
    `classify_message`, the fail-open one;
  - `$MASKED_FREE_TEXT_MAX` (500 octets), the forbidden set and the strict `Report:` form,
    beside `$SUMMARY_LINE_RE`. A comment relates them to the producer's 200-character
    carry-forward cap (`$SUMMARY_MAX`). That cap bounds what a later changeset carries; this
    one bounds what the mask may hide.
- `.cwf/lib/CWF/ArtefactHelpers.pm` — `stage` and its lock retry, lifted from
  `review-report-preserve` (`stage` / `_git_add_with_lock_retry` /
  `_git_add_capturing_stderr`) and exported. The lifted `stage` calls
  `capture_git({ env => { LC_ALL => 'C' }, stderr => 'merge' }, 'add', '--', …)`: `git add`
  writes nothing to stdout, so the existing `merge` mode returns exactly the diagnostic the
  lock regex matches. The temp file, the STDERR dup and the run scratch directory all go,
  and the new helper has no scratch directory (rounds 4–5). Its callers:
  `review-report-preserve`'s two sites and the new resolution helper. It keeps its checks:
  `capture_git`, one retry on `index.lock` under `LC_ALL=C`, a literal pathspec, and
  `ls-files -z` to confirm the path landed.
- `.cwf/lib/CWF/ReportPreserve.pm` — the one comparison of a kept report with its staged blob
  (prefix and suffix around the `# Author Response` line), beside `compose_header` and
  `preserved_state`.
- `.cwf/scripts/command-helpers/review-report-preserve` — calls the lifted `stage`; its local
  copies are removed.
- `.cwf/lib/CWF/TaskState.pm`:
  - `latest_end`: gate mode walks earlier letters for the mark (Decided here).
  - `review_record_masked`: Decision 2, built as `$strict` patterns on the existing
    `$mask_one` calls, plus a strict qualifier match. No new masking branch. Lengths in octets:
    the function already works on octets.
  - `closure_refusal`: three clauses, after the evidence-free floor and before the configured
    layer, **in this order: D-E or D-I, then D-J** (parent `c-` D-J; round 6). The routing in
    `control` depends on it.
    - **D-E** (`f`, `g`): skipped when `_judge_round` says no lens ran. Otherwise it spawns
      the probe and maps the answer:
      - `end-unusable <reason>` → `round-end-unusable`;
      - a failed spawn, a signal, a non-zero exit or output outside the grammar →
        `post-round-probe-failed`;
      - a count > 0 → `post-round-change`.

      A verified Waived owner record naming the latest round clears the last two.
    - **D-I** (`d`):
      - no plan run directory → nothing added;
      - `enumeration-failed` → `round-end-unusable`;
      - otherwise `round_record_of_wf` must verify, and the key it returns must equal
        `phase_round_records`' latest key; every `findings` lens must pass
        `_lens_corroborated`; else `round-end-unusable`. The plan-review header is read only
        through `round_record_of_wf`, never by a second parser;
      - a masked hash that differs from the record's `masked` → `post-round-change`, unless a
        verified Waived owner record names that round.
    - **D-J** (`d`, `g`), on the latest round. It is one exported function,
      `finding_resolution_refusal($wf, $letter)`, which both this clause and `control` call
      (round 7). With **no round** (`phase_round_records` returns the empty list) it returns
      no refusal, so `control` keeps today's output before Step 8. A **missing `resolutions`
      file** means no flags (round 8). A file that is **present but does not verify** (its
      digest fails, it has duplicate keys, or it is a symlink) is **unreadable**. The function
      dies naming the cause, so closure refuses, `control` gives `ask-user` with the error,
      and the helper refuses to rewrite it (round 9). A verified Waived owner record naming the
      latest round clears both bullets below (round 9: waiving a partial `g-` round must be
      able to close it):
      - `g` only: a non-terminal launched lens → `round-not-terminal`, judged from the lens
        states `_judge_round` already returns, against `%REVIEW_TERMINAL`, with no second
        classification (round 8);
      - every `findings` lens needs at least one flag in a verifying `resolutions` file, and
        every flag must be `backlog` with its UID present in `BACKLOG.md`. Otherwise →
        `finding-unresolved`, with **one** detail, `{route => …}`, decided once here (round 9;
        it replaces round 8's two flags):
        - `flag`: some `findings` lens has no flag yet, so the route is to record the flags;
        - `owner`: a `raised` flag, or an open finding not all `applied`, so the route is
          backlog, waive or re-review;
        - `fix`: every unresolved finding has flags, all `applied`, so the route is a fix
          round.
  - New classes: `REFUSAL_POST_ROUND_CHANGE`, `REFUSAL_ROUND_END_UNUSABLE`,
    `REFUSAL_POST_ROUND_PROBE_FAILED`, `REFUSAL_ROUND_NOT_TERMINAL` and
    `REFUSAL_FINDING_UNRESOLVED`. Each gets a `closure_refusal_explain` body naming the phase,
    the reason and the route (NFR2), in plain words: no "narrowing" or "anchor". The
    `finding-unresolved` body follows its `route`: `flag` → record a flag for each finding
    with `cwf-record-finding-resolution`; `owner` → backlog it, or put waive or re-review to
    the owner; `fix` → a fix round (re-run Step 8) (round 9). The
    `post-round-probe-failed` body is addressed to a human through the agent, as the
    `code-review-halted` body is. It names the cause to fix where the author can fix it (e.g.
    a clean filter). Otherwise it says to put the owner's waiver to the owner and wait, and
    never to retry closure, which would refuse again (round 7).
  - `_probe_post_round($wf, $letter, $task)`:
    - runs through `capture_cmd`;
    - the helper path is a package variable, by default an absolute path resolved relative
      to the module (as `$CWF::SecurityReview::CLASSIFIER` is), overridable by tests with
      `local` and never by an environment variable;
    - `capture_cmd`'s child-side options: `chdir` to the wf file's directory, and `unset` of
      `GIT_DIR`, `GIT_INDEX_FILE` and `GIT_WORK_TREE` on top of the unconditional scrub, so
      the probe measures the wf file's own repository and the parent's environment is
      untouched;
    - `--task-num` comes from the wf path (`_task_num_of_path`), never from the task stack.
  - The `closure_refusal` POD: drop "spawns no git" and state the one spawn.
  - The `review_round_state` POD, `ROUND_PARTIAL` item: a partial round still clears the
    evidence-free floor, but in `g-` it is now refused by D-J's `round-not-terminal`. The
    "closes" sentence and its "do not fix" note are revised to say so (round 8).
  - Resolutions record: `compose_resolutions` / `resolutions_read`, paired as
    `compose_round` / `round_record_read` are, and sealed with `record_digest`. The reader
    refuses duplicate keys and symlinks.
  - `third_round_refusal($task_dir, family, letter, $wf)`: counts terminal rounds plus every
    unusable run directory. At two or more → `third-round-needs-owner`, unless a verified
    Re-review owner record names the latest round. The run-boundary helpers call it; the probe
    never does. **A failed count stops** (rounds 5 and 7): `enumeration-failed`, or an owner
    record that cannot be read, makes the run-boundary helper exit **4**, naming the cause.
    Exit 4 is its own code, never exit 1, whose documented meaning in `plan-review.md` step 0a
    is "proceed with the MAP". It never proceeds to the MAP, and the scan's fail-open exit 0
    does not apply to it.
  - Disposition:
    - kind `re-review`;
    - set argument `round`: the key, recorded inside the sealed block and bound to the round
      record's digest when that record verifies (Decision 3; a Re-review may name an unusable
      directory, so it has no digest);
    - Decision 4's transitions, including a replaced over-cap waiver's carried ends;
    - `_disposition_locate` takes the plan heading `## Plan Review — Owner Choice
      (Waived|Re-review)` as well as the changeset one, in one pattern, so the mask and the
      reader follow without change.
  - `BACKLOG.md` UIDs via `CWF::Backlog` (`require`d; `Backlog` does not import `TaskState`,
    so there is no cycle).
- `.cwf/scripts/command-helpers/security-review-changeset`:
  - One record-building sub, parameterised by `accept`, shared by step 0 and the probe:
    `resolve_anchor_mark`'s record and ladder loop, not a copy.
    - `waiver_record` reads the round form, looking the ends up in the named round's record
      (Decision 3), and a replaced over-cap waiver's carried ends (Decision 4).
    - A round's `resolutions` file joins its owed (staged-as-on-disk) set **only when it
      exists**, in both modes.
    - In gate mode a round is declined unless the wf file names the latest run.
  - `--probe`: no `.out`, marker, ref, halt, cap stop or third-round stop, and its own
    private-index name, so it cannot clobber a real run. It measures from
    `latest_end(accept => 'gate')`:
    - worktree side: the end-tree build, under the changeset's membership and exclusions;
    - index side: per Decided here, with `git write-tree`, which writes objects only and never
      the index (FR4).

    The `--wf-step` file is compared masked on both sides. `BACKLOG.md` is compared at the
    parsed-tree level on both sides: each is parsed and re-serialised by `CWF::Backlog`,
    with only the entries Decided here allows removed. Output is
    `post-round files <n> worktree <n> index <n>` or `end-unusable <reason>` (a
    `@DECLINE_REASONS` token), exit 0; any error exits 1.
  - The `g-` third-round stop on review-opening runs: exit 3 `third-round-needs-owner`, or
    exit 4 on a failed count, after argument checks and before any write. Exits 3 and 4 are
    unused today; the header gains both.
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`:
  - `--round=<key>` with `--waive` or the new `--re-review` (the fifth member of the
    exactly-one route set). `--round` is refused with `--halt`, `--defer` and `--clear`, and
    with `--from-changeset`/`--window`.
  - The key is matched against `$CWF::Common::RUN_KEY_RE` before any path is built. It must
    be the phase's latest round, with a verifying record (Re-review: the newest run
    directory, verifying or not; see Decided here). Phases `d`, `f` and `g` only.
  - Plain exit-0 success messages, as 302.3 set for the other routes.
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` — **new**, mode 0500:
  - `--task-num --phase=<d|g> --run-key --lens --finding
    --resolution=<applied|backlog|raised> [--backlog-uid]`, checked per parent `c-` D-J;
  - `--run-key` must match `$RUN_KEY_RE`;
  - `--backlog-uid` is shape-checked (`$CWF::Backlog::UID_RE`) before the lookup;
  - the run directory is resolved through `phase_round_records` (symlinked levels refused);
    the file is written with `atomic_write_text` (a symlinked target is refused) and staged
    with the lifted `stage`;
  - re-recording a finding replaces its line, **except a `raised` line**, which the helper
    refuses to replace: only a verified owner record (Waived or Re-review) clears an owner
    question the author raised (round 9);
  - it refuses to rewrite a present `resolutions` file that does not verify, naming the cause
    (round 9);
  - `raised` prints `ask-user` / `owner-choice: …`.
- `.cwf/scripts/command-helpers/plan-mechanical-check` — the `d-` third-round stop
  (`--plan-type=implementation` only), before `begin_review_run`: exit 3, or exit 4 on a
  failed count. Its `# Exit:` header gains both.
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — for `d`/`g`, before the status
  branch. It asks only the owner question that parent `c-` D-J gives it, and re-derives
  nothing (round 7, which narrows round 6):
  - it calls `finding_resolution_refusal` **directly**, not through `closure_refusal`, so a
    pending fix that D-E/D-I refuse first cannot hide a `raised` or open finding;
  - `finding-unresolved` with `route => 'flag'` → `continue` /
    `record a flag for each finding (cwf-record-finding-resolution)`;
  - `round-not-terminal`, or `finding-unresolved` with `route => 'owner'` →
    `ask-user` / `owner-choice: waive or re-review (<class>)`. Either answer can close the
    phase, because a Waived record clears both;
  - `finding-unresolved` with `route => 'fix'` → `third_round_refusal`. A clean pass gives
    `continue` / `fix round: re-run Step 8`. **Any other result** (`third-round-needs-owner`,
    or a failed count) gives `ask-user` / owner-choice;
  - no D-J refusal → today's status branch, unchanged. Other closure classes are left to
    `cwf-set-status` / `cwf-checkpoint-commit`, which refuse with exit 4 and print the full
    `closure_refusal_explain` body. So `control`'s output for the classes this task does not
    own is unchanged, and no multi-line body reaches line 2. A clean second round asks
    nothing;
  - any `die` or unreadable record → `ask-user` with the error, never `continue`;
  - the two-line contract is unchanged: line 2 is always one line.

### Supporting Changes
- Skills, edited with the Edit tool:
  - `cwf-implementation-exec` and `cwf-testing-exec`:
    - finish wf prose before Step 8;
    - the fix round, which is re-running Step 8 (D-F);
    - a remedy for each of the six classes. `finding-unresolved` names its three routes, as
      its explain body does: record the flags (`flag`), backlog or waive or re-review
      (`owner`), and a fix round (re-run Step 8) (`fix`) (rounds 3 and 9);
    - helper #1's exit list gains exits 3 and 4: stop, launch no reviewer, then
      `ask-user` / owner-choice (exit 4 also names the failed count);
  - `cwf-testing-exec` also: record one flag per finding with the new helper, then follow
    `control`'s line;
  - `cwf-implementation-plan`: the same flag-and-`control` step after a plan-review round;
    the owner answers only through the owner route.
- `.cwf/docs/skills/plan-review.md`:
  - step 0a gains exits 3 and 4: stop, launch no reviewer, then `ask-user` / owner-choice
    (exit 4 names the failed count). Neither is ever read as exit 1's "proceed with the MAP";
  - drop the "retain a superseded block as evidence" allowance, and forbid round-history
    prose inside a block.
- `.cwf/docs/skills/security-review.md`:
  - the gate and the strict free-text forms;
  - revise § "What a refusal actually costs" (in `f-`/`g-` an uncorroborated lens now refuses
    closure);
  - revise § "What the record's binding detects" to cover the owner-choice heading and the
    `round` line, with the forgery residual and its compensation.
- `.cwf/docs/skills/checkpoint-commit.md` § "The closure gate" — the new classes, since this
  file owns the normative statement.
- `.cwf/security/script-hashes.json` — every hash-recorded file, in the commit that changes
  it. The new helper's entry generates its grant; `.claude/settings.json` is never
  hand-edited.
- Tests:
  - `t/closure-gate.t` (D-E, D-I, D-J, stub probe);
  - `t/security-review-changeset.t` (`--probe`, the `g-` stop, shared builder);
  - `t/latest-end.t` (gate mark, TC-3.3 revised);
  - `t/task-state.t` (mask strictness, resolutions record, transitions,
    `third_round_refusal`);
  - `t/common.t` or the existing `capture_git` test (`capture_cmd`);
  - `t/cwf-record-code-review-disposition.t` (`--round`, `--re-review`);
  - `t/plan-mechanical-check.t` (the `d-` stop);
  - `t/workflow-manager-control.t`;
  - `t/cwf-claude-settings-merge.t` (TC-4.24);
  - `t/cwf-record-finding-resolution.t` (new).

## Implementation Steps
Each step: tests first (the TC-4.x cases named), then code, `prove -rQ t/` green, hashes
refreshed, then commit.

### Step 1: `capture_cmd` and mask strictness (Decision 2)
- [ ] `capture_cmd` extracted; the `capture_git` tests stay green as they are. New cases:
      `unset` and `chdir` act in the child only (the parent's `%ENV` and cwd are unchanged);
      a `GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0` pair is still scrubbed through both
      `capture_git` and the probe's call; an explicit `env` entry still sets a name back;
      the lifted `stage` sees a `git add` lock message through `merge`. (The probe's refusal
      of a relative helper path is a Step 4 case.)
- [ ] `stage` lifted into `CWF::ArtefactHelpers`; the `review-report-preserve` tests stay
      green as they are. Its own cases, in `t/artefact-helpers.t` (or the existing
      `ArtefactHelpers` test): one `index.lock` retry, a literal pathspec, the `ls-files -z`
      confirmation.
- [ ] Mask cases:
  - each line in strict form is masked;
  - over the cap, a fence, `<!--`, an invalid status, or a free-text `Report:` prefix is not
    masked;
  - multi-byte text at the 500-octet boundary is judged in octets.

  302.2's TC-2.12 goldens are re-derived only where a fixture line breaks the new form.

### Step 2: Resolutions record and owner-record grammar (TaskState)
- [ ] `compose_resolutions` / `resolutions_read` (TC-4.22, reader cases).
- [ ] Disposition kind `re-review`; the `round` argument and its digest binding.
- [ ] Decision 4's transitions with a replaced over-cap waiver's carried ends; the
      generalised `_disposition_locate`
      (the library half of TC-4.21).

### Step 3: `latest_end` gate mark, shared builder, probe (Decision 1)
- [ ] `latest_end` gate mode walks earlier letters for the mark. Test: a `g-` round narrowed
      from `f-`'s end is the gate's tip. Revise TC-3.3.
- [ ] Extract the shared record builder, with step 0 calling it. The 302.3 tests stay green,
      plus new cases:
  - a `--round` waiver of a partial `f-` round feeds `g-`'s mark;
  - over-cap waive, then a round, then a `--round` waive keeps the chain.
- [ ] `--probe`:
  - TC-4.1, 4.7, 4.8 (index side), 4.9, 4.10, 4.11 and 4.25, at the helper level;
  - a reviewed but unstaged edit counts 0 on the index side;
  - the `BACKLOG.md` round trip compares equal; a finding's new entry, staged, closes; an
    edit to a pre-existing entry that a flag names counts;
  - filling a report's `# Author Response` block after the round leaves the round usable.
    An edit to a report's body after it was staged makes it unusable, both before the body's
    first heading and after one. So does a deletion at the prefix/suffix boundary. A body
    that contains its own `# Author Response` line cannot move the anchor. A report with a
    multi-byte character and a filled block stays usable;
  - a post-round stray heading or unclosed fence in `BACKLOG.md` counts;
  - a backlog flag whose entry is only in the worktree: the helper stages it, so closure
    finds the committed entry;
  - a sealed waiver naming a malformed key, or another letter's round, is unusable; a
    superseded round waiver whose round record changed is unusable;
  - FR4 (index and worktree unchanged);
  - no `.out`, marker or ref written;
  - its private index is separate from a run's.

### Step 4: Gate clauses
- [ ] D-E with a stub probe:
  - TC-4.1–4.12 and 4.14, at both entry points (exit 4);
  - a stub killed by a signal; a relative helper path is refused;
  - a Waived record clears `post-round-probe-failed`;
  - `cwf-set-status` run from a cwd outside the repo;
  - an inherited `GIT_WORK_TREE` does not change the answer.
- [ ] D-I: TC-4.16 and 4.17, plus `enumeration-failed` → `round-end-unusable`.
- [ ] D-J: TC-4.18 and 4.19, plus: a verified Waived record clears `round-not-terminal`; a
      present, non-verifying `resolutions` file refuses with its cause.
- [ ] Explain bodies: TC-4.15 (all six classes; `third-round-needs-owner` belongs to the run
      boundary), with `finding-unresolved` checked for each `route` (`flag`, `owner`,
      `fix`).

### Step 5: Owner routes and judgement helper
- [ ] `cwf-record-code-review-disposition --round` / `--re-review`: TC-4.3 and 4.21. Also: a
      waiver whose round record is missing or no longer matches its bound digest is unusable
      on read; a Re-review may name an unusable newest directory.
- [ ] `cwf-record-finding-resolution`: TC-4.22, plus a symlinked run directory, a bad UID
      shape and staging. Also: a `raised` line is not replaced; a present, non-verifying
      `resolutions` file is not rewritten. Register its hash entry; TC-4.24.
- [ ] **Owner step**: the owner runs `cwf-claude-settings-merge`, because the sandbox denies
      the agent writes to `.claude/settings.json`. I'll give one copy-paste `!` line.

### Step 6: Third-round stop and `control`
- [ ] `third_round_refusal`, called from `plan-mechanical-check` and the producer: TC-4.20,
      plus a usable round, then an unusable directory, then Re-review naming it, after which
      the stop clears; a failed count exits 4 and opens no round, in both helpers.
- [ ] `control`: TC-4.23, plus:
  - two terminal rounds, the latest clean, closure passing → no owner question;
  - `finding-unresolved` with `route => 'fix'` and fewer than two rounds → `continue`
    (fix round);
  - the same at two rounds → owner-choice (`third-round-needs-owner`); the same with a failed
    count → owner-choice;
  - one `applied` and one `raised` flag, one round, the fix already edited (so D-E refuses
    first) → owner-choice;
  - a multi-line class (e.g. `evidence-free`) leaves the output at exactly two lines, as
    today's status branch;
  - a `findings` lens with no flag, and a missing `resolutions` file → `continue` / record
    the flags; a mix of unflagged and `applied` findings → the same;
  - a present, non-verifying `resolutions` file → `ask-user` with its cause, never "record
    the flags";
  - `round-not-terminal` after the owner waived the round → no owner question;
  - no round yet (`g-` In Progress with no `changeset-reviews/`, `d-` with no
    `plan-reviews/implementation/`) → today's `continue` output, exactly.
- [ ] **`control` routing, exhaustively** (owner decision after plan review round 9): a
      table-driven test over every combination of the inputs `control` reads:
      - the D-J result: none, `round-not-terminal`, or `finding-unresolved` with each
        `route` (`flag`, `owner`, `fix`);
      - the owner record for the latest round: none, Waived or Re-review;
      - the `third_round_refusal` result: pass, `third-round-needs-owner` or a failed count;
      - a `die` or unreadable record;
      - no round yet.

      The test asserts both output lines for every row. The cases above are named rows of
      this table, and a combination with no row fails the test. This, not more plan review,
      is where the state machine's remaining edges are found.
- [ ] TC-4.13: an over-cap fix round halts, and closure stays refused.

### Step 7: Skills and docs
- [ ] The skill and doc edits above, exits 3 and 4 included; hashes refreshed.

### Step 8: Live exit (parent `d-` Step 4, AC3)
- [ ] In this subtask's own `f-`: after the round, an edit → closure refused → fix round →
      closure succeeds, recorded in `f-`.
- [ ] Before `g-`: the owner has merged settings and started a fresh session, so the new skill
      text and grant are live. `g-` closes through finding resolution (FR15's `g-` side).
- [ ] FR14 is first live in 302.5's `d-`: this `d-` closes before the code exists (parent
      `d-` Step 4).

## Code Changes
Interfaces only. The parent `c-` § Interface Design gives the record grammars, amended:

```text
probe          security-review-changeset --probe --wf-step=<step> --task-num=<n>
               stdout: post-round files <n> worktree <n> index <n>   | end-unusable <token>
               exit 0 | 1
owner record   cwf-record-code-review-disposition --waive  --round=<key> --file=… --reason=…
               cwf-record-code-review-disposition --re-review --round=<key> --file=…
               block line: round <key> [digest-of-round <12hex>]
               (ends looked up in the named round's record; none copied)
third round    exit 3 `third-round-needs-owner` | exit 4 third-round count failed
               (both stop + ask-user; plan-mechanical-check, security-review-changeset)
```

## Test Coverage
**See e-testing-plan.md** (parent `e-` § 302.4, plus this subtask's additions).

## Validation Criteria
- `prove -rQ t/` green; `cwf-manage validate` OK.
- Every `a-` success criterion traced to a passing case or the live exit.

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
As `a-`: one signal, two related gates. The parent's review weighed splitting 302.4 and
rejected it, because the gates share the mask, the round enumerator and the owner route.

## Plan Review — implementation

Plan revision reviewed: `ad80353a2dfd29439fd5fb91f41969226a5e53cd`
Run key: `ad80353a2dfd-1791729582`

Round 9 of 9. Rounds 1–8, superseded: `ec2786af7e46-1791726234`, `74d4ab93dd9e-1791726604`,
`c0d5ea6e763d-1791727008`, `69997b9881ce-1791727427`, `3e841871449f-1791727598`,
`6e5fb2f7356e-1791727809`, `b700c1a1fd8f-1791728694`, `4b6f68a306d0-1791729038`. The owner
chose re-review after each of rounds 2–8 (parent `b-` FR15, applied by hand before the
mechanism exists). **After round 9 the owner chose to waive** (2026-10-11): its five
findings are applied but not re-reviewed. Reason: rounds 6–9 found only edges in the
`control`/D-J owner-question state machine, and each fails closed. Those edges are found
exhaustively by the table-driven `control` test added to Step 6, not by further plan
rounds. The only edit after round 9 is that Step 6 item.

### Improvements Review

**State**: findings

Summary: the finding-unresolved refusal encodes three routes as two booleans with a check order; one route value, as existing refusal details use, removes the invalid combination and the duplicated ordering in control

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.4-chore-exec-phases-refuse-closure-over-unreviewed-fixes/plan-reviews/implementation/ad80353a2dfd-1791729582/improvements.md`

### Misalignment Review

**State**: no findings

Summary: last round's partial-round documentation fix is applied correctly, and the plan otherwise reuses existing helpers, records and refusal patterns without reinventing them

### Robustness Review

**State**: findings

Summary: offering "waive" for a partial testing-phase round cannot close it, because the waiver does not clear the not-terminal refusal, so the owner is asked again in a loop; the closure refusal text never tells an agent with unflagged findings to record flags; a tampered or non-verifying resolutions file is unspecified, so it is either laundered by a re-seal or loops

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.4-chore-exec-phases-refuse-closure-over-unreviewed-fixes/plan-reviews/implementation/ad80353a2dfd-1791729582/robustness.md`

### Security Review

**State**: findings

Summary: the round-8 fix is in place (the interface block lists the fail-closed exit 4) and the new record-the-flags route cannot skip the owner; but the agent can still overwrite its own "raised" flag with "backlog" or "applied" and so drop the owner question it raised, with no prompt to mark it

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.4-chore-exec-phases-refuse-closure-over-unreviewed-fixes/plan-reviews/implementation/ad80353a2dfd-1791729582/security.md`

### Best-Practice Review

**State**: no findings

Summary: the third-round stop's exit 4 for a failed count is now named consistently in the interface summary, the skills step and the detailed sections; nothing else conflicts with the Perl error-handling, command-line or skill-smell guidance

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–8 were executed as planned. The deviations are recorded in `f-` § Deviations.

## Lessons Learned
Nine plan-review rounds settled the design, so `f-` had few design surprises.
