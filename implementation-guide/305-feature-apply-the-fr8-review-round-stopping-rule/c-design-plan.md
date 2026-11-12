# Apply the FR8 review-round stopping rule - Design
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: e34abb8c1d98a83a3680dcddde223da54ef731d9
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Decide how CwF applies the stopping rule in `b-requirements-plan.md`: at the round limit
the agent closes a phase on its own cost/benefit judgement, and the owner is asked only
about important findings that are security issues the agent cannot easily resolve, or
truly ambivalent (owner clarification, 2026-11-11, recorded in `a-` and `b-`).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — One decision function, five callers
- **Decision**: `CWF::TaskState::limit_decision` answers, for a phase, `not-at-limit`,
  `flags-pending`, `agent-close` or `owner` with the first condition that holds (D6). It
  also exposes `at_limit` (D5), the one test of "at the limit". The closure gate
  (`finding_resolution_refusal` and `_post_round_refusal`), `workflow-manager control`,
  the status walk (via `phase_review_audit`, D8) and `cwf-manage validate` call
  `limit_decision`; `cwf-record-finding-resolution` calls only `at_limit`.
- **Failure has one home**: `limit_decision` catches any failure inside `at_limit` or
  its own steps, a probe failure or an unusable round end included, and answers
  `('owner', {condition => 'unreadable', detail => <cause>})` (D6 step 1, NFR5). The
  `detail` is printed in `control`'s owner line and in the walk's and `validate`'s
  reports, so the owner sees which record or step failed. The helper refuses `dropped`,
  and `applied` on an at-limit round, when `at_limit` dies. `validate` and the status
  walk report that phase and carry on.
- **Gate order**: at the limit, `_post_round_refusal` gives way to `limit_decision`'s
  answer instead of refusing every post-round change; below the limit it is unchanged.
  The probe is spawned once per gate or `control` call and its one answer feeds both,
  so step 9 and the post-round check cannot disagree. `$PROBE_OUT_RE` changes in step
  with the probe's output (D6 step 9).
- **flags-pending** is the answer when the only shortfall is labels not yet flagged:
  `control` prints `continue` / flag each finding, and the gate refuses with the existing
  `flag` route, as `finding_resolution_refusal` does today. Extra, duplicated,
  out-of-range or forbidden flags are `owner`.
- `owner_question` stays pure: `control` calls `limit_decision` and passes its answer in,
  as it passes `finding_resolution_refusal`'s today, so `owner_question`'s
  every-combination test keeps working.
- `%opt` goes through `check_named_args` (as `latest_end` does); the only key is
  `records_only`, so a misspelt key dies instead of silently running step 9.
- **Rationale**: NFR3 holds by construction and is tested once (AC17).
- **Trade-offs**: the gate's two refusals gain a branch at the limit; below the limit they
  are untouched (FR1, AC1).

### D2 — No agent-close record: the close is derived
- **Decision**: an agent close is not written anywhere. It is the phase's closing
  checkpoint commit over a latest round that is at the limit, with no owner record, for
  which `limit_decision` answers `agent-close`. Every reader re-derives it (FR9).
- **Rationale**: a record the agent writes for itself proves nothing; re-deriving is the
  requirement anyway. No new record means no new digest, parser, supersession rule or
  review-end kind.
- **Consequences**:
  - FR8a: the close *is* the commit; the closure probe runs at commit time.
  - FR8b: the mark comes from accepted round and waiver ends (`TS::latest_end`,
    `resolve_anchor_end` step 0); fixes after the round lie past the round's end, so the
    next reviewed phase's changeset contains them. This is relied on, not built; e- tests
    it (AC8: f-→g-, b-→c-).
  - FR12: an owner waiver recorded before the commit stands in its place; a Re-review
    opens a round, so the earlier round is no longer the latest and the close stops
    applying.
  - The next reviewer is told, beyond what FR8b requires: `security-review-changeset`
    adds a `note agent-closed <phase> <report-path> <label>[,<label>...]` line to the
    changeset context for every agent close whose round end falls inside the window
    (so a d- close is named in f-, e- keeping no rounds), listing its security findings
    fixed unreviewed. If a close cannot be determined it writes `note agent-closed
    undetermined <phase>`. The `note` token is registered in the producer's header
    grammar and in `security-review.md`. e- tests it (AC8 adds d-→f-).

### D3 — The flags: `applied` means "fixed unreviewed" at the limit
- **Decision**: no `fixed-unreviewed` resolution. On a round that is at the limit
  (`at_limit`), an `applied` flag means the finding is fixed with no further round in this
  phase. One new resolution, `dropped`, and one new line, the author's security
  designation:
  - `finding <lens> <sha12> dropped` — refused below the limit, and for any security
    finding (security lens, reviewer designation or author designation).
  - `security <lens> <sha12>` — written by `cwf-record-finding-resolution --security`;
    the helper refuses to compose a record that loses one already present (raise-only).
  - `applied` on a security finding in `g-` at the limit is refused (FR4a): nothing later
    would review the fix.
- **The dropped reason** is the finding's existing Author Response line (`plan-review.md`
  § "The Author Response block"); the record carries no free text. The line is
  `- <lens>-<n>: dropped — <reason>`, with a non-empty reason and the verb matching the
  flag. `cwf-record-finding-resolution` checks it **at flag time** and refuses
  `dropped` without it, so every reader stays record-only. One reader of that line lives
  in `CWF::ReportPreserve` beside `report_matches_staged`, anchored on the same
  `$AUTHOR_STUB`; it is the block's only parser, and parses that one line form only.
  The kept-report check then protects the line once staged. `plan-review.md`'s
  vocabulary gains `dropped`.
- **Importance is a convention, not a control.** No record says whether a finding is
  important, so the rule "an important finding is never dropped" is the author's
  judgement (FR2), made visible afterwards: the status walk counts the drops (D8) and
  each reason is in the report the walk names. Only the security cases are enforced. The
  glossary entry says the same.
- **Rationale**: one existing digest-bound record, no new input channel, no character
  policy (`record_free_text_ok` is not needed).
- **b- wording**: FR2's "fixed unreviewed" is this reading of `applied`, and AC2's
  "empty reason" check becomes "a dropped finding has its Author Response line"; d- names
  the AC wording change in `b-` (see Owner clarification note there).

### D4 — Reviewer count and security designations in the verdict block
- **Decision**: the `cwf-review` block gains two keys: `findings: <n>` (required with
  `state: findings`) and `security: <n>[,<n>...]` (optional). The report contract
  (`cwf-agent-shared-rules.md` § Report contract) requires each finding to open with a
  top-level line `<n>. **<title>**`, numbered 1 to n, inside its `## Findings` section.
- `CWF::SecurityReview::_valid_verdicts` parses the keys; a new `verdict_detail` returns
  `{state, count, security[]}`. At capture, for `state: findings` only, the count is
  **unreadable** if the numbered top-level lines of the `Findings` section are not
  exactly 1…n, so a numbered line elsewhere in the report does not count; a
  `no findings` report's prose is not checked. Fences for that check use the classifier's own
  independent fence rule (it is a trust-boundary verifier, deliberately apart from
  `CWF::MarkdownParser::fence_map`); `cwf-markdown-reader.md`'s fence-rule roster gains
  its row.
- **Recorded**: `review-report-preserve` writes them into the round record's lens line,
  under the round digest: `lens <name> findings <n> [security <n,...>]`. Readers use the
  record only. A kept report edited before the commit is already refused by the
  kept-report check (`report_matches_staged` via `staged_as_on_disk`); after the commit,
  the record is the authority, so a later report edit changes no routing.
- **Back-compatibility**: `no findings` needs no count; record lines without counts parse
  as count-absent.

### D5 — "At the limit", the recorded limit and the ignored integrity files
- **Decision**: v2.2 round records gain two optional lines after the lens lines and
  before `digest`, written by `review-report-preserve`:
  - `limit <n>`: `round_limit($letter)` at preserve time;
  - `ignored <sha12>`: sha256 over the sorted (path, state) pairs of every
    integrity-relevant file git ignores (`git check-ignore -z --stdin`, NUL-separated per
    `docs/conventions/git-path-output.md`), where state comes from `lstat`: a regular
    file gives its content digest; a missing path or a character device gives `absent`
    (the Claude Code sandbox mounts `/dev/null` over a denied path that does not exist,
    so a sandboxed and an unsandboxed run must agree; both read as empty).
    Any other type (symlink, directory, FIFO, socket), an unreadable file, or
    `git check-ignore` exiting with an error writes `ignored unreadable`, which every
    reader treats as a mismatch.
  Both are optional on read, so records written before this task still parse; their
  absence is an `owner` answer only for a phase at the limit (D6 step 2).
- **Integrity-relevant set**: the union of `CWF::Validate::Security::verified_paths`
  (the recorded paths of `script-hashes.json`, the shared walk) over the manifest in the
  latest round's end tree and the manifest now, plus `.cwf/security/script-hashes.json`
  itself, `.claude/settings.json` and `.claude/settings.local.json`. The union means
  removing a script's entry after the round and editing it is still caught; the
  manifest records no hash of itself, so it is named. Steps 8 and 9 use the same set.
- **`at_limit`**: the counted rounds (terminal or unusable, migrated runs excluded, as
  `third_round_refusal` counts them) are at least the `limit` recorded with the latest
  round, and no binding Re-review names the latest round. A latest round with no `limit`
  line is at the limit by the current `round_limit` (pre-task rounds), and then D6 step 2
  sends the phase to the owner. `third_round_refusal` stays the run-boundary stop and is
  not used to decide eligibility.
- **First round**: the first counted, non-migrated round of the phase.

### D6 — The decision, in order
`limit_decision` answers `not-at-limit` unless `at_limit` and at least one lens of the
latest round is `findings`. A clean round at the limit therefore keeps today's behaviour:
no agent close, no note, and the existing post-round refusal. Otherwise it answers the
first `owner` condition that holds, else `flags-pending` if labels are only missing,
else `agent-close`:
1. Any record unreadable, `at_limit` or the round count fails (NFR5).
2. The latest round's `limit` missing, below 3, or different from the first round's.
3. `ignored` missing, `unreadable`, or different between first and latest round.
4. A lens not `no findings`/`findings`.
5. Count rules per lens (FR5), from the round record.
6. Flags: labels other than `<lens>-1…<lens>-<count>`, or duplicated; a `raised` flag;
   `dropped` on a security finding; `applied` on a security finding in `g-`. (The
   dropped reason is checked at flag time, D3.) (Labels merely missing are
   `flags-pending`, not `owner`.)
7. An unsettled security finding: one flagged `backlog` (FR4b, FR4c).
8. *Not `records_only`*: the `ignored` digest computed now differs from the latest
   round's.
9. *Not `records_only`*: a change after the latest round touches an integrity-relevant
   path. The post-round probe matches its changed paths (worktree, index, deletions,
   both sides of a rename) against the D5 set itself, and adds `integrity <n>` to its
   existing one-line output, so no path list crosses the pipe.

Readers that act re-measure; readers that only report use the records. `control` and
the gate run all nine steps (both run before the commit, so steps 8–9 agree), and a
step 8/9 refusal names the owner's choice (waive or re-review). The status walk and
`validate` always run steps 1–7 (`records_only`), in every phase state:
`phase_review_audit` spawns no git, and a round's end tree is not reachable after the
task's squash. AC17's agreement test names that exception for both readers. A phase committed around `cwf-checkpoint-commit` escapes steps 8–9, as
it escapes every closure check today; that pre-existing gap is a `BACKLOG.md` entry
(c- round 2).

### D7 — `control` lines and the raise criterion
- At the limit, `control` prints `continue` / `agent close: flag each finding (applied,
  dropped, or backlog), then commit the phase`, or `ask-user` / `owner-choice: waive or
  re-review (<condition in glossary terms>)`.
- FR16 is text: the Step 8a paragraph of the b, c, d, f and g skills and the helper's POD
  say `raised` is for important, truly ambivalent findings only.

### D8 — Status walk, retrospective and validate
- **Status walk**: the agent close is derived in `phase_review_audit` (the shared
  gate/walk seam, beside `_flags_owed_round`), not in `code_review_disposition_get`,
  which parses written disposition records only. The aggregator renders it in the
  existing `code review:` line format as `AGENT-CLOSED (round <key>; fixed unreviewed
  <n>, dropped <n>)` for a Finished phase only, since the close is the commit (D2);
  before that it shows `agent close eligible` or `flags pending`. It renders from
  records alone, and the JSON kind matches (FR8c, FR10). It carries no post-round counts: they are not recoverable after the
  commit, and the next phase's changeset shows that diff.
- **Retrospective**: `retrospective-extras.md` Step 6a gains its own `AGENT-CLOSED`
  bullet: the phase's last fixes were not reviewed in it; check that the next reviewed
  phase's review covered them (none follows `g-`).
- **validate**: in `CWF::Validate::Workflow`'s existing per-file pass (`_check_file`), so
  there is one task walk and one unreadable-directory reporter. For every v2.2 Finished
  phase whose latest round carries a `limit` line, is `at_limit` and has no owner record,
  unless every lens is `no findings`, `limit_decision(records_only => 1)` must answer
  `agent-close`; otherwise it reports the phase through `_violation` (FR9, AC9). Pre-task
  rounds carry no `limit` line and are not examined (AC19).

### D9 — One home in the docs
The glossary's `round limit` entry states the conditions (D6, in prose). Each term b-
defines gets its own entry: `at the limit`, `agent close`, `flag`, `settled finding`,
`important finding` (with minor), `security designation`, `security finding`, `finding`
and `integrity-relevant file`. `agent close` and `code-review waiver` link to each
other; `mark`, `review end` and `code-review waiver` say an agent close is neither. Every
other FR15 file states its own step's action and links to the glossary.

### Alternatives rejected
- **A written agent-close record**: forgeable by its writer; a third review-end kind.
- **A separate `fixed-unreviewed` flag**: the same act as `applied` at the limit.
- **A reason field in `resolutions`**: duplicates the Author Response line.
- **Reviewer-assigned importance**: FR3.
- **A trigger instead of a number**: Task 304.
- **Comparing reports against the record in every reader**: the kept-report check
  already covers the uncommitted case.

## System Design
### Component Overview
- **`CWF::TaskState`**: `limit_decision` and `at_limit` (new); `compose_round` and
  `_round_parse` (lens counts and designations, `limit`, `ignored`); resolutions grammar
  (`dropped`, `security`); branches in `finding_resolution_refusal` and
  `_post_round_refusal`.
- **`CWF::SecurityReview`**: `findings:`/`security:` parsing; `verdict_detail` with the
  numbering check.
- **`review-report-preserve`** and `CWF::ReportPreserve::preserve_round`: the new round
  lines.
- **`cwf-record-finding-resolution`**: `dropped`, `--security`, the refusals in D3.
- **`security-review-changeset`**: the probe's `integrity <n>`; the `note agent-closed`
  context line.
- **`status-aggregator-v2.1`** (via `phase_review_audit`),
  **`.cwf/scripts/command-helpers/workflow-manager.d/control`**,
  **`CWF::Validate::Workflow`**: readers.
- **Docs and agents**: glossary; shared-rules report contract; the 10 reviewer agent
  definitions; plan-review, security-review, checkpoint-commit, retrospective-extras;
  `cwf-markdown-reader.md` fence roster; the b/c/d/f/g/j skills.

### Data Flow
1. Reviewer report with `findings:`/`security:` → capture hook → scratch `.out`.
2. `review-report-preserve` → `verdict_detail` → round record (lens counts, `limit`,
   `ignored`), digest-bound, staged.
3. Author → `cwf-record-finding-resolution` → `resolutions`; Author Response lines in the
   kept report.
4. `control` → `limit_decision` → `owner_question` → `continue` or `ask-user`.
5. `cwf-checkpoint-commit` → closure gate → `limit_decision` (steps 1–9) → commit or
   exit 4.
6. Later: status walk, retrospective, `validate` → `limit_decision(records_only)`.
7. Next phase: `security-review-changeset` → context line for the agent close.

## Interface Design
### Commands
- `cwf-record-finding-resolution … --resolution=dropped`
- `cwf-record-finding-resolution … --finding=<lens>-<n> --security`
- `security-review-changeset --probe` output gains `integrity <n>`

### Data Models
```
round (v2.2, new or extended lines, before digest):
  lens <name> findings <n> [security <n,...>]
  limit <n>                       (optional on read)
  ignored <sha12>|unreadable      (optional on read)
resolutions (new lines):
  finding <lens> <sha12> dropped
  security <lens> <sha12>
cwf-review block (new keys):
  findings: <n>
  security: <n>[,<n>...]
```
`limit_decision($task_dir, $family, $letter, $file, %opt)` →
`('not-at-limit')` | `('flags-pending', {labels})` | `('agent-close', {round, fixed,
dropped})` | `('owner', {condition, detail})`. `at_limit($task_dir, $family, $letter, $file)` → 0/1,
or dies with a cause.

## Constraints
- Every changed `.cwf/` library, helper, hook and the 10 agent definitions are
  hash-recorded: each change refreshes `script-hashes.json` in the same commit.
- Core Perl only; no new dependency.
- The owner's waive/re-review routes and their prompting are unchanged.
- Digests stay unkeyed (accepted risk, b- Out of scope).

## Decomposition Check
- [ ] **Time**: no; about a day of exec.
- [ ] **People**: no.
- [ ] **Complexity**: no; D1–D8 serve one decision; D9 is its documentation.
- [x] **Risk**: yes; the closure gate changes. Kept in place: D1 isolates it in one
      function with one test matrix.
- [ ] **Independence**: no; the verdict-block, record and gate changes depend on each
      other.

One signal: no subtasks.

## Validation
- [ ] Design review completed
- [ ] Integration points verified (D2's mark behaviour is confirmed by a test in d-/e-)

## Review: design

Run key: `37a464b62140-1794410388`

### Security Review

**State**: no findings

Summary: the design fails closed on every unreadable or missing record, sends every security finding the agent cannot settle to the owner, and now states the pre-existing bypass of committing without the checkpoint helper accurately, tracked as a backlog entry that the gate will put to the owner

### Best-Practice Review

**State**: findings

Summary: the design says both that the status walk runs the post-round integrity checks until the phase is finished and that it renders from records alone in every state, so its agreement with the next-step helper is untestable; every caught failure, including a code defect, reaches the owner labelled as an unreadable record with a waive option and no cause shown

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/design/37a464b62140-1794410388/best-practice.md`

### Improvements Review

**State**: findings

Summary: the design has the status walk re-measure post-round integrity changes for unfinished phases, spawning git and the probe from a roll-up documented as pure over records; have the status walk always judge from records and leave re-measuring to the next-step helper and the closure gate

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/design/37a464b62140-1794410388/improvements.md`

### Robustness Review

**State**: findings

Summary: the post-round integrity check reads one unstated copy of the hash manifest and omits the manifest itself, so removing a script's entry after the round and editing it escapes; a clean third round with no findings counts as an agent close in the status walk but not in validate, and loses today's refusal of post-round changes

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/design/37a464b62140-1794410388/robustness.md`

### Misalignment Review

**State**: findings

Summary: the dropped-reason check makes the hand-edited Author Response block machine-read, against its documented no-parser design and the record-only reader rule, with no named parser or dropped vocabulary; the design lets the status walk run the git-spawning integrity steps through an audit seam documented as spawning no git

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/design/37a464b62140-1794410388/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
One decision function, `limit_decision`, feeds all four readers. Round 3 waived.

## Lessons Learned
Naming the shared decision early made the agreement test (AC17) cheap.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived round 3 at the limit: all 12 findings applied, security clean; the fixes fall in the d- review window.

```text
round 37a464b62140-1794410388 digest-of-round 58688eceb2fc
digest 5a0f4f7699e7
```
