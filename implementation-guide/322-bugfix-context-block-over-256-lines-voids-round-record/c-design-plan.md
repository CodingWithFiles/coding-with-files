# context block over 256 lines voids round record - Design
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Review Anchor**: b57dcd18d3c5c187af90633c245c01506a46fb9f
- **Reviewers launched**: security,robustness,improvements,misalignment,privacy,best-practice

## Goal
Make the changeset helper's context block independent of the number of derived-upstream
files (D1–D2). Let the owner's existing waiver settle a phase whose round lost its record
(D3–D4), and remove the first pass's rest route (D5).

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Pass 2 (2026-12-10)
Pass 1's D3–D6 built a separate owner route, `cwf-review-round-rest`, because the waiver
had been narrowed below its glossary meaning. That route could not close the stuck
sibling: its latest round has no record, and the redo halts over the cap. b- pass 2
replaced it with FR4 (the waiver) and FR5 (remove the route). D1 and D2 are unchanged.

### Requirement corrections found in design
- **FR4's first relaxation is in the recorder, not in `owner_round_record`.** The
  recorder (`cwf-record-code-review-disposition` l.313–320) and the record grammar
  (`_owner_round_set` l.5506, the parser l.6121) are what refuse a waiver of a round with
  no record. `owner_round_record` stays as it is. A waived answer it accepts suppresses
  post-round content (`_post_round_refusal` l.3663–3665). A record-less waiver must not
  do that: content after its end tree is refused (FR4, owner decision 2026-12-10). So
  `owner_round_record` keeps answering `undef` for it, and the probe refuses the change.
- **"No record" is `record-absent` alone.** A block past the bound was never written as
  a round record, so NFR5's `oversize` case reaches closure as `record-absent`
  (`phase_round_records` l.1357). Every other decline (`record-unreadable`,
  `digest-unverified`, `record-field-invalid`) is a present record that fails, and stays
  an integrity refusal.
- **Where the end tree comes from.** The helper reads it from a producer run; the agent
  does not type it (D3 states the residual). The over-cap halt already writes the `# window-record`, with the start
  and end the producer resolved (l.2643). The existing window waiver copies both from
  there and checks the end is a tree (`cwf-record-code-review-disposition` l.279–304).
  The record-less waiver reuses that read.
- **A record-less latest round under the cap is redone, not waived.** With D1, the redo
  is recorded. At the round limit the owner's Re-review opens that redo. Only a redo
  that halts over the cap needs the waiver, and that halt writes the artefact the waiver
  reads. A plan phase has no over-cap halt, so a plan round is always redone.

### Existing code (from a-)
- **`security-review-changeset`** (block writer, `upstream_rules`, `excluded` records):
  **changes** for D1 and D2, as in pass 1, already in the tree.
  - `round_waiver_record` (l.1743) changes for D3.
  - The narrowed built-in review exclusion stays. It keeps `migrated`, `discarded` and
    `blank` in review.
- **`CWF::IO::read_context_block` and its bound:** **changes**. `our $CONTEXT_MAX_LINES`
  becomes a constant (D2).
- **`.cwf/docs/skills/security-review.md`:** **changes**. The rest text goes, and the
  record-less waiver is described beside the over-cap waiver.
- **`.cwf/security/script-hashes.json`:** **changes** for every hashed file touched or
  removed.
- **Tests:** `t/security-review-changeset.t`, `t/io.t`, the closure-gate tests and the
  recorder's tests **change**. `t/review-round-rest.t` **goes**.

### Existing code found in design (not named by a-)
- **`cwf-record-code-review-disposition`:** **changes** (D3).
- **`TaskState.pm`:** **changes**.
  - The waiver grammar (D3).
  - `latest_end`'s latest-chain rule (D4).
  - `closure_refusal_explain` (NFR2).
  - The rest reads go (D5).
- **`cwf-checkpoint-commit` `privacy_fix`:** **changes** (D4). The rest scan and the
  rest closure output go (D5).
- **`CWF::Privacy`, `CWF::ToolCheck::Plugin::TrustFiles`, `cwf-history-scrub`,
  `review-report-preserve`, `cwf-claude-settings-merge`:** **change**, only to drop
  their `rest-*`/`rested` entries (D5).

### D1: derived-upstream disclosure — one record in the block, the list after it
Unchanged from pass 1 (in the tree since f-).
- Inside the block, all derived-upstream rules are one record:
  `# excluded <n> files (<pct>%) derived-upstream derived-upstream`.
- Right after `# changeset-context: end` comes `# set-aside-list: v1 derived-upstream
  <n> paths`, one `# set-aside <path>` line per path, then `# set-aside-list: end`.
- `changeset_is_block_only` accepts exactly that frame after the terminator.
- **FR2's marker and count.** The listed paths have already passed `$SAFE_RULE`
  (`upstream_rules` l.1222). A path outside it is never set aside: it stays in the diff.
  So the scrub changes no listed path, and the count of changed paths is 0 by
  construction. A header field that is always 0 would earn nothing, so instead
  `security-review.md` states that every listed path is verbatim (b- FR2 correction). A
  test feeds a path outside the character set and shows it reviewed in the diff, not
  listed.
- **Trade-off:** Correct over Simple, by a small margin. A count alone would hide which
  files were set aside (Task 309).

### D2: one bound, checked by the writer
Unchanged from pass 1, except that the bound becomes a constant.
- `render_context_block` counts the block's lines against `CWF::IO::CONTEXT_MAX_LINES`.
  Past it, the helper exits 1 and opens no round. The message names the size, the
  breakdown, and the cause: `reduce security.review.exclude-paths in cwf-project.json`
  when declared rules are most of the count, else `this is a CwF defect, please report
  it`.
- **The bound (FR3, NFR3).** `use constant CONTEXT_MAX_LINES => 256` in `CWF::IO`,
  replacing `our $CONTEXT_MAX_LINES`. Its four readers change to the constant. Nothing
  can raise it at run time, by construction, so no test has to scan the source for an
  assignment. The tests push the block past the real bound with declared rules.

### D3: the record-less waiver is the window waiver, naming the round
- **Shape.** The owner's waiver of a round with no record is the existing over-cap
  waiver, plus the round's key:
  `--waive --round=<key> --window=<breach record> --from-changeset=<.out>`, put as today
  through `--question`, then AskUserQuestion, then `--dialog`.
  - The recorder takes `start` and `end` from the `.out`'s `# window-record` and checks
    the end is a tree, exactly as for the window waiver.
  - It records `round <key>` with no `digest-of-round`, beside `window … end <E> kind
    waived`.
- **When the recorder accepts it.** Only when `waiver_cover` (D4) accepts the phase with
  this key, so the recorder and the gate apply one rule. Its refusals are the recorder's,
  word for word.
- **The question.** `--question` names the earlier rounds with no record that the waiver
  will cover, so the owner sees the whole span before answering.
- **The grammar.** `_owner_round_set` and the parser accept a waived `round` without a
  digest only when the same record carries a window end. Any other record-less waiver is
  still malformed.
- **Residual, stated (security finding 2).** The end tree is read from the halted run's
  `.out`, in scratch, which an agent can write. The existing over-cap window waiver has
  the same exposure. Every input to the owner's act is produced by agent-run helpers; the
  owner's answer is the only part an agent cannot make. Under D4 that end becomes the
  gate's tip, so a forged later end would let edits made between the halt and the owner's
  act through. This is accepted with the waiver: the owner accepts the phase as it
  stands. The earlier claim that the end "never comes from the agent" is withdrawn.
- **Trade-off:** Simple over Useful. No new route or record; the price is that a
  record-less round can be waived only from an over-cap halt. Every other case is
  redone, and since D1 the redo is recorded.

### D4: one rule, `waiver_cover`, read by every consumer
Pass 2's first draft changed five places separately, and the review found three
consumers it missed. So one function in `TaskState.pm` owns the rule, and every
consumer reads its answer.
- **`waiver_cover($file_path, $runs)`** returns one of:
  - `undef`: no current verified waiver names the latest run key;
  - `{ key, start, end, covered => [keys] }`: the waiver names the latest key, and every
    record-less run up to it (`covered`, the latest included when it has no record) is
    `record-absent` and was never known to git;
  - a refusal, `integrity`, naming the run, when a covered run's `round` file is known
    to git: in the index, in HEAD, or in history since the Baseline Commit. The check
    reuses `known_to_git` and the `pinned_git log` check from pass 1's `RoundRest`,
    moved here.

  `start` and `end` are the waiver's own when the latest run has no record, and the
  latest record's when it has one (the existing digest check).
- **The integrity refusal shows the record.** It names the commit that last holds the
  `round` file and prints the commands to read it, `git show <commit>:<path>`, and to
  restore it, `git checkout <commit> -- <path>`. The owner then re-runs the checkpoint,
  and the restored record is judged as any other (owner, 2026-12-10).
- **Consumers.**
  - **The recorder** (D3) records only what `waiver_cover` accepts.
  - **`round_records`, gate mode** (`security-review-changeset` l.1616–1618). Today it
    returns a phase-wide `run-key-absent` decline whenever the wf file does not name the
    latest run. A record-less latest round is never named, because the review block is
    written only after the record (`review-report-preserve` l.528–563). With a cover, the
    phase file's key check is satisfied by the waiver's key.
  - **`latest_end`, step 3.** A latest round declined `record-absent` is replaced by the
    `waived` record flagged `latest`, when `waiver_cover` accepted it. The chain is walked
    from the waiver's start. That is the halted run's own start, which could not narrow
    from a record-less round, so it is the steps 1–3 mark (`previous_round` declines). The
    walk reaches it in one step, and a test asserts that.
  - **`_at_limit` / `_limit_decision`.** A cover counts as the owner's answer at the
    limit. Without it, closure would ask the owner again after the owner has acted.
    `owner_round_record` still returns `undef` for a record-less waiver, so the waiver
    does not suppress post-round content: the probe refuses an edit after the end tree.
  - **`privacy_fix`.** Each covered run, the latest included, is skipped for rewrite (no
    record approves one). Its preserved reports are still scanned whole, check-only, with
    `CWF::Privacy::private_findings`. A hit refuses, with the existing repair: fix the
    text by hand, or discard the round (`cwf-review-round-discard`).
  - **The closure output** prints each covered round:
    `round <key>: no record; covered by the owner's waiver of round <latest key>`.
- **Waivers recorded before this change.** A digest waiver of a recorded latest round,
  already in a v2.2 task, now also covers that phase's earlier record-less rounds. Every
  such phase cannot close today. Closure prints each covered round, so the owner sees
  the span at the checkpoint rather than at the waiver. This follows the owner's
  decision that a waiver covers every round up to its key (2026-12-10).
- **The refusal text (NFR2).** For `record-absent`, `closure_refusal_explain` says to
  re-run the review step. If the redo halts over the cap, the owner may waive the round,
  and it names the `--question` command with `--round` and `--from-changeset`. For a
  record-less round that is not the latest, it says the owner may waive the latest round.
- **A later round is not covered.** The waiver names the key that was latest at the
  owner's act. Once a new round exists, `waiver_cover` answers `undef`.
- **Trade-off:** Useful over Correct, by the owner's act (b- Trade-offs). The waiver
  accepts reports no record corroborates. It is bound to its key and end tree, the
  transcript check confirms the owner answered it, and a record git ever held is never
  covered.

### D5: removing the rest route
- **Removed:** `CWF::RoundRest`, `cwf-review-round-rest`, `t/review-round-rest.t`, and
  their hash entries.
- **From `TaskState.pm`:** `phase_rests`, `rest_lenses`, `run_report_octets`,
  `compose_rest_detail`, `rest_detail_parse`, `rest_detail_read`, the `rested` kind in
  `%RUN_RECORD_KIND`, the `rest-*` entry in `run_record_globs`, the failed-rest loop and
  `rests-unreadable` in `phase_round_records`, the rest keys in `_round_count`, the
  `rested-*` and `rests-unreadable` entries in `%DECLINE_OF`, and their explain
  branches. `known_to_git` and the history check move into `waiver_cover` (D4).
- **`CWF::Privacy`:** the `rest-<key>` unlink in `discard_apply`, `rested`/`rest-*` in
  the run-record deny array, and the `region =>` branch of `private_findings`. D4's
  scan reads whole reports, so the branch has no caller. `private_findings` stays
  exported for `privacy_fix`.
- **Elsewhere:**
  - `cwf-checkpoint-commit`: the rested-report scan and the rest closure lines.
  - `review-report-preserve`: the `round-rested` refusal.
  - `TrustFiles`: `rest-*` in `@RUN_RECORD_NAMES`.
  - `cwf-history-scrub`: the rest bindings.
  - `cwf-claude-settings-merge`: the rest helper in `%NO_AGENT_GRANT`.
  - Docs: the "rested round" glossary entry; `checkpoint-commit.md`, `security-review.md`
    and both exec SKILL.md files; the `cwf-project.json.template` note.
  - Tests that change: `t/history-scrub.t` (TC-17), `t/review-report-preserve.t`,
    `t/cwf-claude-settings-merge.t`, `t/trust-files.t`.
- **Kept, for `migrated`, `discarded`, `blank`:** the Edit/Write deny array, the
  TrustFiles Bash rule, and the narrowed review exclusion.
- **`.claude/settings.json`** is sandbox-denied. The owner runs a scratch script that
  removes any `rest-*` deny left after the four `rested` denies already removed.
- **Check (FR5 AC):** `git grep -E` under `.cwf/`, `.claude/` and `t/` for
  `RoundRest|round-rest|round-rested|rested round|rested-|rest-\*|rest-<|rest_detail|rest_lenses|run_report_octets|phase_rests`
  returns nothing. Plain "rested" in prose (`t/phase-set-consumers.t` l.413,
  `t/workflowfiles-v21.t` l.434) is not matched.

## System Design
### Component Overview
- **Changeset writer:** the aggregate record, the list, the size check (in the tree).
- **`waiver_cover`:** the one rule for a waiver over rounds with no record (D4).
- **Its consumers:** the recorder, `round_records`, `latest_end`, the limit decision,
  `privacy_fix`, the closure output.

### Data Flow (the sibling's shape)
1. Step 8 runs the producer. The window is over the cap, so it halts (exit 2) and writes
   the `.out` with its `# window-record`; the halt is recorded.
2. The owner is asked, and the question names the covered rounds. The owner chooses
   Waive. The recorder checks `waiver_cover`, then records `round <latest key>` with the
   window and end from that `.out`.
3. At closure, the limit decision reads the cover as the owner's answer. `round_records`
   takes the waiver's key. `latest_end` replaces the record-less latest round with the
   waiver. The probe compares the tree with the waiver's end: no change. `privacy_fix`
   skips the covered rounds for rewrite and scans their reports. The phase closes,
   printing each covered round.
4. An edit after the waiver differs from the end tree, so the probe refuses it
   `post-round-change`.

**Tests drive closure end to end** (`closure_refusal` and the probe), not `latest_end`
alone. They cover:
- the sibling's shape;
- a phase whose only round has no record;
- a record-less earlier round under a recorded latest round;
- closure at the round limit;
- a committed record deleted after it was written, refused with the show and restore
  commands;
- an edit after the waiver, refused;
- a later round, not covered.

## Interface Design
### Command-line
- `cwf-record-code-review-disposition --waive --round=<key> --window=<record>
  --from-changeset=<.out>`: a new combination of existing options. Refused unless
  `waiver_cover` accepts it.
- `security-review-changeset`: the exit-1 message (D2).

### Data Models
The owner record gains no new field. A record-less waiver is a waived record carrying
both `round <key>` (no `digest-of-round`) and `window … end <E> kind waived`.

## Constraints
- Perl core modules only, `use utf8;`, and I/O through `CWF::IO`.
- Every hashed file's entry is refreshed, or removed, in the same commit.
- No new run-record kind, owner route or option.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No, about a day, mostly removal.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. There are two: the
  size contract (in the tree) and the waiver, which the removal serves.
- [ ] **Risk**: Are there high-risk components that need isolation? D4 touches the
  closure gate, in two narrow places, each tested.
- [ ] **Independence**: Can parts be worked on separately? The removal and the waiver
  ship together, so no phase has neither route.

## Validation
- [ ] Design review completed
- [ ] Integration points verified

## Review: design

Run key: `b57dcd18d3c5-1796893053`

### Security Review

**State**: findings

Summary: a committed round record deleted later reads as absent, so the owner waiver and the earlier-round skip accept a deleted record as never written, with no git-presence check; the waiver's end tree, which becomes the closure gate's tip, is read from an agent-writable scratch artefact with only a tree-exists check

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/design/b57dcd18d3c5-1796893053/security.md`

### Robustness Review

**State**: findings

Summary: the closure path cannot finish for a waived round with no record - the gate refuses the phase over the phase file's run key, the round-limit decision ignores the waiver, and the privacy step refuses the latest such round; a committed round record deleted later is silently covered; the skipped rounds' reports lose their privacy check

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/design/b57dcd18d3c5-1796893053/robustness.md`

### Improvements Review

**State**: findings

Summary: the rest-route removal misses report-reading and detail helpers and the split-out privacy check's region option that only the rest route used, and its grep check cannot catch them; the block bound could be a constant, removing the never-assigned source-scan test

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/design/b57dcd18d3c5-1796893053/improvements.md`

### Misalignment Review

**State**: findings

Summary: closure still refuses the waived latest round because the checkpoint privacy step's new skip covers only earlier rounds; that skip also drops the existing Author Response privacy scan of reports with no record; the removal grep misses the rest glob and three rest-detail subs and matches unrelated prose

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/design/b57dcd18d3c5-1796893053/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the design plan and its changeset name no people, hosts, accounts, private services, internal URLs or local tool output; the affected project stays unnamed and every path, id and fixture is CwF's own or synthetic

### Best-Practice Review

**State**: findings

Summary: whether a waiver covers a record-less round is decided separately in the recorder, parser, candidate, latest-round walk and privacy check with no single owner of that rule; existing digest waivers silently start covering earlier record-less rounds the owner was never shown

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/design/b57dcd18d3c5-1796893053/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
D2 (one constant bound) held. The rest design was built and then removed in f- pass 2 in favour of waiver cover (D3, D4). The latest-round `--window` route was dropped; g- added the `window_waived` producer exception instead.

## Lessons Learned
Judge the simpler design (waiver cover) against the built one at c-, not after f-.

## Review: Owner Choice (Re-review)

**State**: re-review

The owner chose this in the question dialog.

```text
round 043724961f64-1796833164 digest-of-round 7c392547e187
path dialog session f33ff01f-2078-44e9-be08-b00a525688f7 call toolu_01EbRCYQ82B6NQCCvne15Xdg
digest 1217ce120484
```
