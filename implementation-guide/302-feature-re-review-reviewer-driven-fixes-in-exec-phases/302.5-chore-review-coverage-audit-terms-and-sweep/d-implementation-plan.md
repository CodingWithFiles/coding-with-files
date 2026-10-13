# Review coverage audit, terms and sweep - Implementation Plan
**Task**: 302.5 (chore)

## Task Reference
- **Tracker ID**: internal-302.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.5-review-coverage-audit-terms-and-sweep
- **Template Version**: 2.1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Deliver parent `b-` FR11–FR13 and FR1's sweep (parent `c-` D-H; parent `e-` TC-5.1–5.4). Per
phase, the status walk shows each review round, its resolution flags, each owner record and
each record that cannot be verified. Keepalive refs are deleted once the retrospective is
committed. The glossary describes the built vocabulary. The three subsumed backlog entries
retire.

**Not in this subtask** (restated from `a-`, because a dropped exclusion reads as permission):
- **The `manual` kind and the attestation route are not built** (276 D8). No text may describe
  them as built.
- No subtask-end adoption (276 D5). **No route writes a waiver automatically** (FR7a). The
  owner's answers stay unseeded (NFR4).
- **The sweep never runs before the retrospective's audit and commit**, and never deletes a
  ref outside `refs/cwf/<task>/` and `refs/cwf/<task>.*/`.
- **Fail wide**: a record that cannot be read is reported with its reason, never fatal to the
  status walk and never dropped (NFR5).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Decisions (`a-` Open Decisions)
1. **Which `j-` sweeps** — every task's own, for its prefix and its descendants'. Parent `d-`
   says "this task's and its subtasks'"; FR1 keeps content "until the task's retrospective
   report has been produced", and a subtask has its own. 302.1–302.4 shipped before the sweep
   existed: their refs are swept by the parent's, through the `refs/cwf/302.` prefix.
2. **Where the sweep runs — deviates from parent `c-` D-H's component table.** D-H names
   `cwf-checkpoint-commit`, but the `j-` checkpoint is not made by that helper:
   `retrospective-extras.md` § "Retrospective Checkpoint Commit" commits the task directory
   with `git commit -F`. The sweep goes in **`checkpoints-branch-manager create`** (Step 10.1).
   That is the first deterministic step after the `j-` commit. It already refuses while
   anything under the task is uncommitted, and the audit (Step 6) and report (Step 7) come
   before it. D-H's substance holds: after the commit, audit first. **The order is enforced in
   code, not by the step list.** `create` sweeps only when two things hold:
   - the task's own `j-` phase file reads exactly **`Finished`**;
   - nothing under the task is uncommitted, so its retrospective is committed.

   A `Skipped` or `Cancelled` `j-` produced no retrospective report, so it does not count
   (FR1), even though `status_is_terminal` admits both.

   The `j-` file comes from `CWF::TaskLayout::compare("$top/$rel")->{present}`:
   - `compare` classifies phase files by lstat, so a symlinked `j-` pointing at another
     `Finished` file cannot open the gate (`TaskLayout.pm` ~459–464; the phase-set contract,
     `.cwf/docs/abstractions/central-template-pool.md`);
   - `"$top/$rel"` is the task directory below **this** worktree's top, the one
     `refuse_task_record_gaps` checks. `resolve_num`'s `full_path` is under the main
     checkout, so it is not used. `refuse_task_record_gaps` is changed to return that path
     (today it returns nothing), so it is derived once. `create` passes it to the sweep,
     and `verify` ignores it.

   The status comes from `CWF::TaskState::status_get`. Every other state keeps the refs:
   an undetermined phase set, a phase set with no `j-` (`$cmp->{layout}{files}` lacks it,
   e.g. the `install` set), a `j-` absent or not a regular file, or any status other than
   `Finished`, `Unknown` included. All of them print one fixed line,
   `keepalive refs kept: task <num>: retrospective not Finished`. Which of them applies is
   what the status walk already prints (the phase set, `missing (absent|not-a-regular-file)`
   and the `j-` status, clamped), so the line does not restate it. No model-written text
   reaches it, and no clamp is needed.

   It sweeps nothing in any of these. The sweep runs **before** `git branch`, after every gate, so a `create` re-run
   whose checkpoints branch already exists has still swept.
3. **What the audit says about content: one line per task, not a marker per round** (owner
   decision, round 11; a scope change, below). FR1 and D-H ask only that swept content
   reads as swept, not as an error. The audit never resolves a tree (that is step 0's
   question, `tree-absent`), so it cannot raise one. Under `--workflow`, the walk lists
   `refs/cwf/` **once** and counts each task's refs with `CWF::TaskPath::ref_in_task`
   (which already keeps `3020` out of `302`). A task gets one line:
   - `keepalive refs: none` — no ref under the task or its descendants;
   - `keepalive refs: N kept` — N refs still stand;
   - when the one listing fails, no task gets a line: the walk prints a single
     `keepalive refs: not listed` after the tree, where it already prints walk-level
     failures (`unreadable_text`, ~556). Unlike `unreadable_text`, this line and the
     `unverified (enumeration-failed)` / `(audit-failed)` lines do **not** set the walk's
     exit status: they are not scope gaps, and the exit status stays the skipped-task
     signal it is today (~556–559). Nothing is known about any task's refs, so no
     per-task rule is needed. The retrospective's walk covers one task and its subtasks, so
     the line lands in the same short output.

   The line prints only for a task that has refs standing or at least one review-run
   directory found by `phase_review_audit`. For a task it does not audit (an undetermined
   phase set, or only `missing` phases) the line depends on refs standing alone; no second
   run-directory walk is written, so no directory the walk declined to trust is read.
   Either way, so the ~290 tasks that predate keepalive refs get no `none` line. It is
   printed **outside** the per-phase block, so a task whose phase set cannot be determined
   (no `workflow_files`, ~518) still reports refs left standing; that is the same task whose
   sweep refused with "phase set undetermined".

   This is a **fact**, not an inference: it reports what stands, not whether a sweep ran.
   A reader who wants "this round's content is gone" combines it with the `j-` status the
   walk already prints. No round line carries a content marker, the walk has no second copy
   of the sweep's `Finished` check, and no per-round ref name is built.

   **Scope change.** `a-`'s success criterion and parent `e-` TC-5.1 name "one swept round".
   That case is now met by the per-task line reading `none` for a task whose `j-` is
   `Finished`. The change is recorded as an amendment note with the D-H one (Step 5).
4. **What the audit shows, and where** — under `--workflow` only, which is already opt-in and
   is what the retrospective runs. **Deviates from D-H in two details**:
   - **No line count per round.** The `round` record carries no count. Computing one costs a
     `git diff` per round, and after the sweep it cannot be computed at all, so the column
     would change meaning at the sweep. A round shows its run key and `round_shape`'s value,
     printed as is:
     - `terminal`: every launched lens is terminal;
     - `partial` (`ROUND_PARTIAL`);
     - `evidence-free` (`ROUND_EVIDENCE_FREE`): the round ran with no terminal lens.

     It is not printed as `reviewed`. A verifying round is not evidence that the reviewers
     ran, and the walk already prints `DISCHARGED` rather than "reviewed" for the same
     reason. `ROUND_NONE` ("no round launched") never reaches the audit: a round record has
     at least one lens.
   - **Flags as counts.** D-H says every flag is listed. A flag's finding is the 12-hex key of
     the author's label, which tells a reader nothing. So each round prints its counts by
     resolution and names each `backlog` UID. On a round that carries a `flags` clause (the
     gated round, below), an `applied` or `raised` count above zero is the signal: the
     gate treats every flag but a live `backlog` UID as unresolved (~2776–2786), so an
     `applied` there is a fix no round has re-reviewed. The walk does not check `backlog`
     UIDs against `BACKLOG.md`, as the gate does; a UID may be retired legitimately by the
     retrospective, so this is a stated limit.
     A round with no `resolutions` record prints `flags: absent`, never zero counts. The
     audit spawns no git, so it cannot tell a never-written record from one deleted after
     staging. The gate can (`finding_resolution_refusal` refuses the latter), and the line
     must not contradict it with `raised 0`.
5. **The glossary** — the notice heading is deleted. Its four inbound links (all in
   `glossary.md`: lines ~466, ~714, ~1376, ~1405) are repointed to `#review-window`, or the
   sentence is rewritten. The "Designed, not yet built" lines go from the four entries. Where an
   entry names the attestation or `manual`, it says inline "not built (deferred)". No sentence
   outside the glossary says only the waiver advances the anchor (grep, 2026-10-12).
6. **FR13 — all three retire.** "Implement the review-window mechanism" (`hcd6RDBmjgh2ql0RxXbsZA`)
   was delivered by 302.1–302.5. Its extra constraints are already in parent `b-` FR1/NFR4, and
   its D5/D8 are the separate deferred entry. "A re-run within a phase re-reviews the whole
   phase" (`vM8tC-lyKvvNmc4QwChdfA`) was delivered by 302.3, and "…testing-exec misses
   tracked-file changes on re-execution" (`htiTpd3bIH2STNhqdyVssw`) by 302.1. **Retired with
   `--task=302`**, as parent `b-` FR13 and `e-` TC-5.4 say, each with a `--note` naming the
   subtask that delivered it. This creates the 302 CHANGELOG entry early, and the parent's `j-`
   completes it with `changelog --task=302`. It departs from the usual "retire under the
   current task", but 302 is not closed, so nothing is appended to a closed entry.

Decisions 2, 4 and 6 depart from parent `c-` or the house default. Each is recorded as an
amendment note on parent `c-` D-H in `f-` (Step 5), as 302.4 did for D-E and D-J.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm` — `ref_in_task($ref, $task)`: the one statement of "this task
  and its descendants" for refs, beside `cwf_ref` in the module that owns the task-number
  rule. It accepts exactly `refs/cwf/<task>`, then zero or more `.<n>` number parts,
  then `/`: an anchored match on `\Arefs/cwf/\Q$task\E(?:\.[1-9][0-9]*)*/`, the task
  quoted so its dots are literal (an unquoted `302.` would match `3020/…`), each added
  part a task-number part. So the stated boundary (`refs/cwf/<task>/` and
  `refs/cwf/<task>.<n>…/`) is the code's: a hand-made `refs/cwf/302.backup` or
  `refs/cwf/302.x/k` is outside task 302 and never swept. It has two callers, the
  sweep and the status walk, and both list the constant `refs/cwf/` once and keep the refs
  it accepts, so what the walk counts is exactly what the sweep can delete. The helper
  imports it; the helper's top-level dispatch cannot be loaded by a test, the module can.
  It **croaks** when `ref $task || !validate($task)`, exactly as `cwf_ref` does, so the
  one anchored statement of a valid number (`validate`, `\A…\z`, `/aa`) is reused and no
  future caller can widen a delete with an empty or malformed number (owner decision,
  round 17, from a security advisory).
  Both current callers pass a validated number, so the croak is a caller fault.
  There is no glob form (`cwf_ref_patterns` is not built): a second statement of the scope
  disagreed with this one on a nested ref under a descendant, which the walk would count
  and the sweep could never remove.
  - **Stated limit**: the prefix reaches every descendant depth, but the subtask gate
    (`nonterminal_children`) checks direct children only. An open grandchild under a
    terminal child loses its refs to the grandparent's sweep. A child reaches `Finished`
    only through its own `j-`, whose gate refuses an open grandchild, so this needs a
    `Cancelled` child, or one set terminal by hand, over an open grandchild. Content is
    lost and the grandchild's later review widens; nothing gets past a check. TC-5.2 pins
    it.
  - **Stated limit**: a ref `for-each-ref` skips with only a stderr warning, such as a
    dangling symref or a ref to a missing object, is neither listed nor swept. It can come
    only from a hand edit or repository damage. This is git's behaviour, not this code's,
    so it is stated here and not tested. It includes a hand-made symref **chain** under
    the prefix (`z → y → b`): symrefs go first, but in no order among themselves, so `z`
    can be left dangling after `y` goes, then fail its delete and drop out of later
    listings.
- `.cwf/lib/CWF/TaskState.pm`:
  - `round_shape(\%rec)`: returns `'terminal'`, `ROUND_PARTIAL` or `ROUND_EVIDENCE_FREE`
    from a round record's lens states, judged on `%REVIEW_TERMINAL`. It never returns the
    text `none`, which is `ROUND_NONE`'s ("no round launched"). `terminal` is not
    `ROUND_COMPLETE`, which also needs corroboration. It is the one copy of the "every
    launched lens terminal" rule **over round records**. `_judge_round` (~4334) keeps its own
    tally over the phase file's lens states: its denominator is the union of rosters and
    sections and it adds corroboration, so it is not routed through `round_shape`. Its
    empty-set direction already matches (no member is evidence-free). A comment at each
    names the other. **An empty lens set is `ROUND_EVIDENCE_FREE`**, never a
    vacuous `terminal`: the round parser refuses a record with no lens today (~1231), but
    `round_shape` sits in front of a gate that narrows the review window, so it does not
    rely on that. The empty case moves each site in its safe direction, stated per site
    below; on any record the parser admits, none of the three changes behaviour. Three
    sites call it:
    - `security-review-changeset` `round_records` (~1449; today it hard-codes the two
      tokens). It stores `round_shape`'s value directly. `latest_end` tests only `terminal`
      and `partial` (`TaskState.pm` `_end_accepted`, ~1759–1760), so `evidence-free` is refused exactly as `none` was.
      The `latest_end` POD (~1677), which lists `terminal`, `partial` or `none`, is updated
      to `evidence-free`, and the `round => 'none'` fixture in `t/latest-end.t` (~29) becomes
      `evidence-free`, a value the producer still emits;
    - `finding_resolution_refusal` (~2759): an empty set is now a refusal rather than a
      vacuous pass (stricter);
    - `third_round_refusal` (~2919): a round **counts** unless its shape is `partial` or a
      non-empty `evidence-free`. An empty set still counts, as today, so a damaged record
      still pushes towards asking the owner.
  - `phase_review_audit($wf_file)`: the per-phase roll-up, pure over records and spawning no
    git. It has the contract of `phase_round_records`, the function it wraps:
    - It returns `(\@rounds, undef, $owner)` in run order, or `(undef,
      'enumeration-failed', $owner)`. The owner record has its own third slot, so it
      survives an enumeration failure.
    - It croaks on a letter `round_family` gives no family. The walk calls it only for
      phases `round_family` names, never from a hard-coded letter list.

    The runs come from the existing `_phase_runs($wf_file, $letter)`, so no second pairing
    is written. Each round is `{ key, shape|undef, why|undef, resolutions => {applied,
    backlog => [uids], raised} | undef, resolutions_why|undef }`:
    - A round that does not verify has `shape` undef and `why` set to its closed-set reason.
    - `resolutions-absent` leaves `resolutions` undef, printed `flags: absent`. Any other
      `resolutions_read` reason is `resolutions_why`.
    - Each round carries `flags_owed`, true only for the round the gate requires a record
      for. That selection (`$runs->[-1]` of a `d-`/`g-` phase, with a `findings` lens, not
      cleared by a binding `Waived` record, and for `g-` with a `terminal` shape, since the
      gate's step 4 refuses a non-terminal `g-` round with `round-not-terminal`, asking for a
      re-run, not a record) moves out of `finding_resolution_refusal` into a
      private `_flags_owed_round($letter, $runs, $owner)`, which both the gate and
      `phase_review_audit` call. The walk holds no copy of the rule; it prints the `flags`
      clause only where `flags_owed` is true. The extraction keeps today's order in `finding_resolution_refusal`
      (~2753–2759), step for step: (1) the latest run's record, or return `()`; (2)
      `owner_round_record`, which dies on a disposition that does not verify; (3) return if
      it is `Waived`; (4) the `g-` non-terminal check, now through `round_shape`; (5) the
      findings test, through `_flags_owed_round`. Step 3 before step 4 is what lets a binding
      `Waived` clear `round-not-terminal` (the POD's "clears both classes";
      `t/closure-gate.t` ~1528), so that case must stay green. The gate passes the call's
      return (a kind, or undef); the audit passes the owner kind **only when its judgement
      is `binds => 1`**, and undef otherwise (does not bind, no runs, unverified, or a died
      call). A doubtful owner record therefore never hides a missing resolution record.
    - A run directory whose name is not a run key is not a round. `phase_round_records`
      skips it, and the walk does not list it. `checkpoints-branch-manager create` and
      `verify` already report it through `review_runs_unaccounted` (`malformed`, `symlink`)
      at the retrospective, so it is surfaced once, there. This is stated rather than
      duplicated.

    It also judges the phase's owner record against the runs by calling the gate's own
    `owner_round_record($wf_file, $runs)` under `eval`, as its three existing callers do
    (~2665, ~2723, ~2922). There is no second copy of the binding rule, so its
    no-verified-record branch (a `Re-review` with no `round_digest` binds; a `Waived` never
    does) cannot drift. The result, from the disposition already read for the
    `code review:` line, is one of:
    - a disposition that does not verify is decided **first**, from its own `verified`,
      and gets **no owner judgement**: `owner_round_record` is not called. It is not
      dropped: the `code review:` line already prints its reason
      (`WAIVED (<digest mismatch>)`, `<malformed>`, `<unreadable>`; ~545). The walk only
      appends ` round <key>` when the round parsed;
    - `undef`: a verified disposition with no owner record (kind not `waived`/`re-review`,
      or no `round`);
    - `{ kind, round, unverified => 'enumeration-failed' | 'no-runs' }`: there are no runs to
      judge it against. `owner_round_record` returns undef before it reads anything when it
      has no runs, and that undef must not be read as "does not bind";
    - `{ kind, round, binds => 1 }`: the call returned the kind;
    - `{ kind, round, binds => 0 }`: the call returned undef;
    - a call that dies is treated as the unverified case above (no judgement, round key
      only). It cannot happen once unverified dispositions are filtered first; the `eval`
      stays as a guard.

    **The catch** is `my $ok = eval { $res = owner_round_record($wf_file, $runs); 1 }`. The
    outcome is decided on `$ok`, never on `$@`, which can be cleared or falsy. A died call
    therefore cannot read as an undef return.

    It is not exported: the walk calls it fully qualified, as it calls
    `code_review_disposition_get`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — under `--workflow`, for each phase
  `round_family` names, one line per round. **The lines print whether or not the phase has a
  disposition record.** Today the render loop does `my $cr = $wf->{code_review} or next;`
  (~541). Most `f-`/`g-` phases have rounds but no disposition, so the rounds are rendered
  before that `next`, not under it.

  **A phase the walk marks `missing`** (`absent`, or `not-a-regular-file` such as a symlink)
  is never read today (~318–330, FR4). For one, the walk does not call `phase_review_audit`
  at all: `owner_round_record` reads the phase file through `-e` and `_read_lines`, which
  follow symlinks. Its rounds are not listed either, since they belong to a phase file the
  walk has declined to trust; the phase's existing `missing` line already reports it. The
  lines are below. The counts and `flags: absent` print only on a round whose
  `flags_owed` is true: the gate's own selection, shared through `_flags_owed_round` (the
  latest `d-`/`g-` round with findings and no binding waiver). Older rounds, and rounds
  from before the record existed (302.4's nine `d-` rounds have none), are never required
  to carry one, so `flags: absent` there would be noise at the one place the signal must
  stand out. `flags: unverified (<reason>)` is different: a record that exists and does
  not verify is reported on **any** round whose `resolutions_why` is set, never dropped
  (NFR5):
  ```
        review round <key>: terminal|partial|evidence-free[; flags: applied N, backlog N (<UID>, …), raised N | flags: absent | flags: unverified (<reason>)]
        review round <key>: unverified (<reason>)
        review rounds: unverified (enumeration-failed)
  ```
  Each phase's `phase_review_audit` call is wrapped in `eval { …; 1 }`. A croak in one
  phase prints `review rounds: unverified (audit-failed)`, a fixed token and never the error
  text, and the walk carries on (NFR5).

  The `code review:` detail gains ` round <key>` for an owner record, plus
  ` (does not bind)` **only for a `Waived` record** that does not bind. A `Re-review`
  exists to start a new round, so once that round exists the record names an older one;
  marking it would flag the normal flow. A waiver that no longer covers the latest round
  is the signal. And
  ` round <key> (unverified: <reason>)` for one with no runs, `<reason>` being the audit's
  own token (`enumeration-failed`, `no-runs`), in the form the round lines already use. An
  unverified disposition gets ` round <key>` alone; its reason is already on the line. A superseded entry that
  carries a round gains ` round <key>`. The per-task `keepalive refs:` line (Decision 3)
  comes from one `CWF::Common::capture_git({stderr => 'discard'}, 'for-each-ref',
  '--format=%(refname)', 'refs/cwf/')` per walk, bucketed per task by `ref_in_task`; a
  non-zero exit prints the one walk-level `keepalive refs: not listed` line (Decision 3).

  **No JSON additions.** The one reader of this helper's `--format=json` in `.cwf/` is
  `plan-review.md` step 0d (`workflow-manager status <num> --workflow --format=json`, ~87),
  which uses each entry's `name` and `status` only; none of the new fields serves it. The JSON document is agent-read, and its own
  comment (~564–567) admits a field only when someone decides it should be there. D-H and
  FR11 ask for the walk and the retrospective, both of which read the text. The fields are
  added when a consumer appears, field by field like `code_review_json`.
- `.cwf/scripts/command-helpers/checkpoints-branch-manager` — `create`, after the subtask gate
  and `refuse_task_record_gaps`, **before** `git branch`. `sweep_refs($num, $task_dir)`,
  `$task_dir` being the worktree path `create_gates` returns:
  1. Sweeps nothing unless the task's own `j-` reads exactly `Finished` (Decision 2).
     Otherwise it prints the `keepalive refs kept:` line of Decision 2, from its fixed
     tails.
  2. Lists with `capture_git({stderr => 'discard'}, 'for-each-ref',
     '--format=%(objectname) %(refname) %(symref)', 'refs/cwf/')` and keeps the refs
     `ref_in_task($ref, $num)` accepts, the walk's own scope. **Symbolic refs are deleted
     first**, ordered by the third field: a hand-made symref whose target is also under the
     prefix (`refs/cwf/302/z` → `refs/cwf/302/b`) would otherwise dangle once its target
     went, fail its old-value delete, and drop out of every later listing. On a non-zero exit it acts on nothing, since
     the output may be partial. It warns `cannot list keepalive refs (<detail>); none swept`
     and the sweep stops, never printing `swept 0`. Each line is split into its three
     fields (oid, ref name, symref) and kept only if `ref_in_task` accepts the name. There
     is **no shape check** (owner decision, round 20): git refuses a space or control
     character in a ref name (`git check-ref-format`), so a malformed line could come only
     from a `git` that is not git, and then nothing the helper spawns could be trusted
     anyway. A name outside the task's prefix is dropped by `ref_in_task`, and a bad old
     value is refused by `update-ref` itself. `create` carries on to `git branch`,
     its exit status unchanged; `sweep` exits non-zero (below).
  3. Deletes each listed ref with `capture_git(…, '-c', 'core.hooksPath=/dev/null',
     'update-ref', '--no-deref', '-d', $ref, $oid)`:
     - Only refs `ref_in_task` accepted reach this step (step 2); the same literal check is
       the scope, not a parser.
     - `--no-deref` deletes a symbolic ref itself, never its target. Without it, a hand-made
       `refs/cwf/302/x` pointing at a branch would delete the branch.
     - The hooks are off, as for the producer's own `update-ref` (`security-review-changeset`
       `@NO_HOOKS`), so a `reference-transaction` hook neither runs nor aborts the sweep.
     - The old value makes git refuse a ref that moved since the listing.

     This is one spawn per ref and not atomic, because there is no stdin route through the
     shared spawn.
  4. It collects the refs whose delete failed and warns, naming each through
     `CWF::Common::printable`, as every other on-disk name this helper prints is (~102–123),
     since a hand-made ref under the prefix may hold non-ASCII format characters, and saying
     to run
     `checkpoints-branch-manager sweep`. There is no re-list: each delete's own exit
     already says which refs were left. **Exit status unchanged.**
  5. On success it prints `swept N keepalive refs`.

  A new **`sweep`** subcommand, beside `create`, `show-history` and `verify`, is the
  repair. `create`'s gates today are the subtask gate (`nonterminal_children` /
  `format_blocked($num, 'j', …)`, ~40–44) and then `refuse_task_record_gaps`. Both move
  into one routine, `create_gates($num)`, which `create` and `sweep` both call, so the two
  cannot drift. It returns `refuse_task_record_gaps`'s `"$top/$rel"`, so `sweep` never
  re-derives the path from the main checkout. **Its subtask gate reads this worktree**:
  today `nonterminal_children($num)` resolves through `find_base_dir`, which is the main
  checkout, so in a linked worktree a child that exists only on the task branch is
  invisible. `create_gates` computes `$top` **first**, resolves the task once with
  `resolve_num($num, <base under $top>)`, and passes that one result to
  `nonterminal_children` (its `$base_dir`, SubtaskGate.pm ~141) and to
  `refuse_task_record_gaps`. So the subtask gate, the record-gap check and the `j-` check
  all find the task in the same tree, and `$rel` is never derived from the main
  checkout. Without the subtask gate, a repair run while a child is open would delete
  that child's refs (under `refs/cwf/<task>.`) before its own retrospective. `sweep` then runs
  `sweep_refs` (with its `j-` check). Its exit status is its own result, since deleting
  refs is its only job: 0 only when it swept; non-zero when it declined at the `j-` gate
  (at § 10.1 the `j-` is already stamped `Finished`, so a decline there means a damaged or
  hand-edited status, and a repair that removed nothing has not succeeded), when the
  listing failed, any delete failed, or the branch names no task. `create` keeps exit 0 on
  a `j-` decline. It takes no task argument: its task comes from
  the branch, as `create`'s does, so its gates cannot be pointed at another task. Run
  from `main` after the task branch is gone, it says so and fails. The gated route there is
  the surviving `<branch>-checkpoints`: `parse_branch` reads its name, and its tree, made
  after the `j-` commit, has `j-` `Finished` and the subtasks terminal, so
  `git switch <branch>-checkpoints` then `checkpoints-branch-manager sweep` runs every gate.
  § 10.1 and `security-review.md` name it. `create`'s exit status is
  unchanged by the sweep. It never creates a branch, so a repair
  after `create` succeeded does not end in `failed to create branch`. It adds no early
  route: it is gated exactly as `create` is. `create` still calls
  `sweep_refs` before `git branch`, so the order stays enforced in code.

  The usage strings (~134, ~141) gain `sweep`.

  `verify` does not sweep, but it resolves the task through the same `$top`-first
  routine (the resolution half of `create_gates`, without the subtask gate), so a task
  that passes `create` in a linked worktree also passes `verify`.
  `refuse_task_record_gaps` returns `"$top/$rel"` (Decision 2). On a branch that names no
  task, `create` keeps today's silent skip: there is no task whose refs are kept.
- `.cwf/scripts/command-helpers/security-review-changeset` — `round_records` calls
  `round_shape` (above). It is hash-recorded, so its hash is refreshed in the same commit.

### Supporting Changes
- `.cwf/docs/skills/retrospective-extras.md`:
  - Step 6 point 5 and § "Code review that did not happen": read the `review round` lines and
    report each `unverified` round or `flags: unverified`, each `applied` or `raised`
    count on a round that carries a `flags` clause, and each
    owner record (WAIVED, RE-REVIEW with its round, and any WAIVED `does not bind`). Owner
    records taken under a non-prompting permission mode are checked here (parent `b-`
    NFR4). The `keepalive refs:` line counts the refs that stand; with the `j-` status it
    tells a reader whether a round's content is gone.
  - § 10.1: `create` sweeps the task's keepalive refs only once its `j-` is finished. A
    warning names any refs left; the repair is `checkpoints-branch-manager sweep`, run from
    the task branch or, once it is gone, from `<branch>-checkpoints`. **A sweep warning, or
    `create`'s `keepalive refs kept: … retrospective not Finished` decline line, is acted on
    before 10.2** (the decline at 10.1 means a damaged or hand-edited status: fix it first): run `sweep` until it exits 0, or record the refs left in the
    retrospective's results. For a top-level task nothing later catches leftovers (the
    walk at Step 6 runs before the sweep), and `sweep` exits non-zero while refs stand
    after a failure, so this check is deterministic.
  - `flags: absent`, which prints only on a `d-`/`g-` phase's latest round with findings
    and no binding waiver, means its resolution record is missing; report it.
- `.cwf/docs/conventions/session-hygiene.md` (~162): "`create` and `verify` refuse while
  anything under the task directory is not committed" gains `sweep`. Hash refreshed if it
  is recorded.
- `.cwf/docs/skills/security-review.md` § "What this exposes" (line ~373): replace "Nothing
  removes those refs yet — a `j-` sweep is planned (Task 302.5)" with the sweep at
  `checkpoints-branch-manager create`. Rewrite the manual command at ~377 with the sweep's
  own protections: both patterns (`refs/cwf/<task>/` and `'refs/cwf/<task>.*/*'`,
  single-quoted; the nested-ref case is noted as beyond them), `--no-deref`, and `-c core.hooksPath=/dev/null`. Today it lists
  `refs/cwf/<task>/` only and pipes into `update-ref --stdin`, which follows a symref to its
  target. The command is kept for the case it was written for: removing a captured secret
  **before** the retrospective, when the sweep's `j-` gate would refuse. It is not the
  routine fallback for a failed sweep; `checkpoints-branch-manager sweep` is, run from the
  task branch or, once that is gone, from `<branch>-checkpoints`. The ungated command has
  no second job. The rewrite
  of "What this exposes" keeps four statements: the sweep removes refs, not objects;
  content is publishable from capture until the sweep; **the sweep is local** — a remote
  that already received these refs (an explicit `refs/cwf/*` push, or `push --mirror`)
  keeps them and their objects, removed only by `git push <remote> --delete <ref>` and a
  prune on the remote's side, and a bundle that holds them cannot be recalled; removing a
  captured secret locally still needs the manual delete plus reflog expiry and a prune.

  **Accepted duplication.** The command restates `sweep_refs`'s protections in shell, with
  no test behind it. A gate-off subcommand to replace it would be a new destructive route
  that deletes refs before the retrospective, built and maintained for a rare emergency.
  The doc copy is accepted instead, and says it mirrors `sweep_refs` so a reader changing
  one checks the other.
- `.cwf/docs/glossary.md` (FR12):
  - Delete the notice section and its "Designed, not yet built" lines. Present tense for
    review window, mark, review end and disposition coverage. In `mark` and `review end`, the
    manual attestation and the `manual` kind are marked "not built (deferred)".
  - `code-review waiver`: drop "today it is the only disposition that does … 'alone' remains
    true". A terminal review round also moves the mark.
  - `review anchor`: the anchor is the fallback start when step 0 finds no usable mark. Drop
    "No mark can be recorded yet".
  - `halt discharge`, `off-record evidence marker`: repoint their links; "designed to be" →
    "is".
  - New `cwfref`, with the content the BACKLOG entry requires: what a ref is, that one can
    name a tree, gc reachability, that the sweep removes refs and not objects (captured
    content stays in `.git/objects` until a prune, and stays publishable until the sweep;
    the sweep is local, so refs already pushed to a remote or written into a bundle
    survive it),
    why (an end hangs off no commit), what it is not (never the
    record or a lookup path), why no digest (content-addressed; tampering only denies, and
    denial widens), and the sweep at `checkpoints-branch-manager create`. It names
    "keepalive ref" as the phrase the helpers print. It names the walk's
    `keepalive refs:` line as a count of what stands, not a record of a sweep. It states the
    sweep limits: an open grandchild under a terminal child, and refs `for-each-ref`
    skips.
  - New `round record`: the `round` file. Digest-bound, but **unkeyed: detection, not
    authentication — a verifying round is not evidence that the reviewers ran** (parent `b-`
    NFR4). Stated as the waiver and capture-record entries state theirs.
  - `run key`: one sentence on the same limit for the `Run key:` line.
  - Index: add `cwfref`, `round record`, and the alias `keepalive ref → [cwfref](#cwfref)`
    for the phrase the helpers print. No anchor left dangling (TC-5.3).
- `BACKLOG.md`, `CHANGELOG.md`: the three retirements (Decision 6).
- Parent `c-design-plan.md` D-H: an amendment note for Decisions 2, 4 and 6.
- `.cwf/security/script-hashes.json` — every hash-recorded file above, in the commit that
  changes it. Restore recorded modes (`fix-security` clamps).
- Tests:
  - `t/taskpath.t`: `ref_in_task`.
  - `t/task-state.t`: `round_shape`, `phase_review_audit`.
  - `t/status-aggregator-walker.t`: new subtests on constructed tasks. The existing golden is
    unchanged, because its fixtures have no rounds, and must still pass.
  - `t/checkpoints-branch-manager.t`: the sweep.
  - **No new glossary test.** The three content checks are this task's acceptance (TC-5.3),
    not lasting rules: the Index entries, no notice, no "built" claim for the attestation. As
    a permanent test they would fail the next legitimate glossary edit. They are run as
    recorded greps in `g-`. `CWF::Validate::SectionRefs` already checks cross-file
    `path.md#anchor` citations. Its header records in-file `[text](#anchor)` as a known gap,
    so `g-` also checks the glossary's in-file anchors once against that module's `_slugs`.
    No second slugger is written. Closing the gap for every doc is not this task.

## Implementation Steps
**Applies to every step.** Tests first. Hash refresh in the same commit. Restore recorded
modes. `prove -rQ t/` green before Step 8.

### Step 1: Ref patterns
- [ ] `CWF::TaskPath::ref_in_task` + a direct test in `t/taskpath.t`:
      `refs/cwf/3020/<key>` with task 302 is refused;
      `refs/cwf/302/<key>`, `refs/cwf/302.5/<key>`, `refs/cwf/302.5.1/<key>` and the nested
      `refs/cwf/302.5/a/b` are accepted; `refs/cwf/302.backup` and `refs/cwf/302.x/k` are
      refused; an empty task, `3x`, `302/x` and a reference each croak.

### Step 2: Round shape and audit
- [ ] `round_shape` on `%REVIEW_TERMINAL`; switch its three sites. Their existing tests stay
      green: no behaviour change on any record the parser admits. The empty-set
      direction is pinned by a `round_shape` test (an empty lens set returns
      `ROUND_EVIDENCE_FREE`); a direct gate test would need a
      hand-built run list for a state the parser refuses (~1231), so none is written.
- [ ] `phase_review_audit` + tests:
      - shapes: terminal, partial, evidence-free;
      - unverified (digest);
      - flags with a backlog UID; absent `resolutions` (undef, not zero counts); an
        unreadable `resolutions` (`resolutions_why`);
      - a croak on a letter with no round family;
      - `enumeration-failed` returns the owner slot, with a present owner record
        `unverified => 'enumeration-failed'`; a phase with no runs gives `no-runs`;
      - owner records against the gate's own answer: one that binds; one whose round was
        rewritten after it (`binds` 0); a `Re-review` with no `round_digest` over an
        unverified latest round (binds); a `Waived` over one (`binds` 0);
      - a tampered round line and an unreadable phase file each get no judgement, and
        `owner_round_record` is not called;
      - `flags_owed`: true on the latest `g-` round with findings; false on an older one,
        on a latest round a binding `Waived` clears, on an `f-` round and on a clean round, and on a `partial` latest `g-` round with findings;
        still true under a `Waived` that does not bind and under an unverifiable
        disposition;
        `finding_resolution_refusal`'s existing tests stay green through
        `_flags_owed_round`; a latest round with no usable record under a disposition that
        does not verify still gives `()`, not a die (a new `t/closure-gate.t` case); the
        existing "a Waived record clears round-not-terminal" case (~1528) stays green.

### Step 3: Status walk
- [ ] Render the round lines whether or not a disposition exists, `round <key>`,
      `(does not bind)` and `(unverified: no-runs)` on owner records, and the per-task
      `keepalive refs:` line. No JSON change.
- [ ] TC-5.1 on a constructed task covers one round of each kind:
      - terminal, partial, waived (an owner record), tampered;
      - `flags: absent` on a `g-` phase's latest round with findings and no record; no
        `flags` clause on an older `g-` round with findings and no record, a latest round
        cleared by a binding `Waived` record, an `f-` round or a clean round;
      - swept: a `Finished` task with its refs gone prints `keepalive refs: none`; one
        with two refs standing prints `keepalive refs: 2 kept`; a `302` that also has
        `3020` refs counts none of 3020's; a task with no refs and no review runs prints no
        line; a task whose phase set is undetermined, with refs standing, still prints
        `N kept`, and with none prints nothing; the walk spawns one `for-each-ref`, not one per task;
      - a failed listing prints one walk-level `keepalive refs: not listed` and no per-task
        line, and the walk's exit status is unchanged by it;
      - an `f-` phase with rounds and no disposition record still prints its round lines;
      - a symlinked `f-` with a run directory beside it gets no round lines and no owner
        judgement, and its target is never read;
      - `review rounds: unverified (enumeration-failed)`;
      - `flags: unverified` on the owed round, and on an older `g-` round with a tampered
        `resolutions` record;
      - `d-`/`g-` flags and a re-review record;
      - a latest `g-` round with an `applied` flag prints `flags: applied 1, …`, which the
        retrospective text names as a signal;
      - a `Re-review` whose round has been superseded by its re-run prints ` round <key>`
        with no `(does not bind)`;
      - a waiver whose round was rewritten after it prints `(does not bind)`; an
        unverifiable one prints its existing `WAIVED (<digest mismatch>)` and ` round <key>`
        only; one with no runs prints `(unverified: no-runs)`;
      - a non-binding `Waived` over a latest `g-` round with findings and no record still
        prints `flags: absent`.

      One guard stays **untested**, because its state cannot be reached through the walk:
      a croak in `phase_review_audit` (it croaks only on a letter outside `round_family`,
      which the walk never passes, and the owner call is already under `eval`). It is a line
      or two; a fixture would have to bypass the walk's own resolution.

### Step 4: Sweep
- [ ] `checkpoints-branch-manager create` sweeps. TC-5.2 runs in a throwaway repo:
      - the refs of 302, 302.1, 302.5.1, one with a malformed key under `302/` and a
        nested `302.5/a/b` are deleted, and 3020's are kept; the walk's count before the
        sweep equals the number deleted;
      - with `j-` open, `Skipped`, unreadable, a symlink or absent, not in the phase set,
        or the phase set undetermined, nothing is deleted and the one fixed
        `retrospective not Finished` line is printed, matched exactly;
      - an open grandchild under a `Cancelled` child loses its refs (the stated limit);
      - in a linked worktree whose main checkout's `j-` differs, the worktree's own `j-`
        decides;
      - a symbolic ref under `refs/cwf/302/` pointing at `refs/heads/x` is removed, and
        `refs/heads/x` stays;
      - a symref `refs/cwf/302/z` → `refs/cwf/302/b` is deleted before `b`; both go, and
        `sweep` afterwards lists none;
      - a forced listing failure (a `git` wrapper first on `PATH` that fails
        `for-each-ref`) deletes nothing, warns `none swept`, and `create` still creates
        the branch with exit 0;
      - a forced `update-ref` failure (a held `<ref>.lock`) warns with the refs left, a
        non-ASCII hand-made ref among them printed through `printable`;
        `create` exits 0;
      - a re-run of `create` with the checkpoints branch present has still swept;
      - `sweep` after a successful `create` with refs left exits 0 and prints `swept N`;
        with `j-` open it deletes nothing and exits non-zero; with an open child it is refused by
        the subtask gate and deletes nothing; a forced listing failure and a forced delete
        failure each exit non-zero;
      - in a linked worktree, an open child present only on the task branch blocks
        `create`'s and `sweep`'s subtask gate;
      - `verify` passes in that worktree-only case;
      - a task directory that exists only in the linked worktree passes every gate and
        sweeps;
      - on a branch that names no task, `create` skips silently and exits 0; `sweep`
        prints `branch names no task`, deletes nothing and exits non-zero;
      - after the task branch is deleted, `sweep` from `<branch>-checkpoints` passes every
        gate and sweeps.

      The parent `e-` TC-5.2 negative (a `302.*`-only pattern misses `302.1/<key>`) tests
      git's glob, which this code no longer uses. It stays the parent's `j-` exit check on
      the live repo (`for-each-ref refs/cwf/302/ 'refs/cwf/302.*/*'` empty).

### Step 5: Docs, glossary, backlog
- [ ] `retrospective-extras.md`, `security-review.md`, glossary (FR12), hashes.
- [ ] Parent `c-` D-H amendment note (Decisions 2, 4, 6), and the round-11 scope change
      (Decision 3): `a-`'s success criterion and parent `e-` TC-5.1 read "one swept round"
      as the per-task `keepalive refs: none` line.
- [ ] Retire the three entries with `backlog-manager retire --uid=<UID> --task=302
      --note-file=…`.

### Step 6: Exit
- [ ] `cwf-manage validate` clean; no broken glossary anchor (the `g-` one-off check above).
- [ ] Live: this `d-` closed through FR14/FR15 (flags recorded, `control` followed); this
      `g-` closes through FR15.
- [ ] Not this subtask's to observe: after the parent's `j-`, `git for-each-ref refs/cwf/302/
      'refs/cwf/302.*/*'` is empty (parent `g-`/`j-`).

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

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
No signal: audit, sweep and docs are each small (see `a-`).

## Plan Review — implementation

Plan revision reviewed: `e968fa5425ffd425730094d4fc8b86d74ac9697b`
Run key: `e968fa5425ff-1791800966`

### Improvements Review

**State**: findings

Summary: the status walk would mark every owner re-review "does not bind" once its re-run round exists, flagging the normal flow as a defect; showing just the round key, with binding kept internal for the flags check, removes three output variants and their tests; one sweep test asserts a fixed constant line has no injected text

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/plan-reviews/implementation/e968fa5425ff-1791800966/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new task-ref scope check should validate the task number through the existing anchored validate() as its sibling cwf_ref does, not the bare unanchored task-number pattern; otherwise the plan reuses the existing round, owner, gate, git-spawn and printing helpers

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/plan-reviews/implementation/e968fa5425ff-1791800966/misalignment.md`

### Robustness Review

**State**: findings

Summary: verify keeps finding the task through the main checkout while create and sweep move to the worktree, so a task that exists only in the worktree passes create and then fails verify; create's exit-0 "retrospective not Finished" line leaves keepalive refs standing with no follow-up step; when the walk prints the per-task keepalive line has no stated input for tasks whose phases it does not audit

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/plan-reviews/implementation/e968fa5425ff-1791800966/robustness.md`

### Security Review

**State**: findings

Summary: the keepalive-ref sweep's literal "task number plus dot" prefix also deletes hand-made refs such as refs/cwf/302.backup or refs/cwf/302.x/…, which the plan's stated boundary (task prefix, then a dotted descendant, then a slash) promises never to touch

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/plan-reviews/implementation/e968fa5425ff-1791800966/security.md`

### Best-Practice Review

**State**: no findings

Summary: the keepalive-ref sweep and review-audit plan follows the applicable Perl practice (croak only on caller misuse, eval judged on its success flag rather than the error variable, shared ref-scope and round rules written once, failure cases tested first) and enforces the sweep's after-retrospective order in code rather than skill prose

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
21 review rounds (148 numbered findings); owner waived round 21. `f-` followed the plan with four recorded deviations.

## Lessons Learned
Fix rounds that cannot see their predecessor oscillate (18% of tagged findings); 302.6 fixes the cause.

## Plan Review — Owner Choice (Waived)

**State**: waived

Owner: 21 rounds, all round-21 findings applied; rest is code-level for f-'s review; non-convergence partly from plan-round-resolve (302.6)

```text
round e968fa5425ff-1791800966 digest-of-round e0bf507439ee
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
digest d672d6e43273
```
