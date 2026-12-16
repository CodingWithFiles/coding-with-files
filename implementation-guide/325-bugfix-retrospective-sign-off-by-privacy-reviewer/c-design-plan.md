# Retrospective sign-off by privacy reviewer - Design
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Retrospective sign-off by privacy reviewer.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `.cwf/lib/CWF/Seal.pm`: changes (D2–D6). A bookkeeping pathspec, a pass check for j
  seals, a post-seal rule for the squash, and the round-limit decision in `closure`.
  Adds checks; weakens none (Correct over Simple: about 60 lines).
- `.cwf/lib/CWF/WorkflowFiles.pm` round table: changes (D1). One entry,
  `retrospective => 'j'` in the changeset family.
- `.cwf/lib/CWF/TaskState.pm`: changes (D1, D7). `%PHASE_LENS_OVERRIDE` gains
  `j => ['Privacy']`. `%CUTOVER_DEFAULT` gains a j round cutover key. The path-taking
  round wrappers apply it. j's findings always go to the owner (D6).
- `.cwf/lib/CWF/Versioning.pm`: changes (D4). One exported sub that answers "do these
  two configs differ in anything but the version key". The key and file path stay in
  this module only.
- `.cwf/scripts/cwf-manage`: changes (D7). The validate cutover note loops over the
  table `TaskState` owns, not its own list of two keys.
- `security-review-changeset`: changes (D3). For j, the window uses the bookkeeping
  pathspec, and a non-bookkeeping change since the tip refuses before any reviewer runs.
- `review-report-preserve`: stays. The family and stem come from the round table.
- `checkpoints-branch-manager`: changes (D5), one line: the squash check judges letter
  `j`, not `g`.
- `retrospective-extras.md`: changes (D8), with the new step order. The skill
  `.claude/skills/cwf-retrospective/SKILL.md` changes too, as an owner patch.
- Tests (`t/seal.t`, `t/seal-closure.t`, `t/checkpoints-branch-manager.t`): change,
  new cases only (FR6: no existing f-/g- case edited).
- Found here, not named in a-: the glossary (`seal`, `review window`, `round limit`),
  `security-review.md` § "The window" and `checkpoint-commit.md` § "The closure gate":
  change (FR7). `cwf-set-status` and `cwf-checkpoint-commit`: stay. They already call
  `closure` for any letter whose rounds are kept, so j's close is gated with no edit.
  `.cwf/security/script-hashes.json`: changes, refreshed for each hashed file touched.

### Architecture Choice
- **Decision**: j becomes a round-keeping phase of the changeset family, with a
  one-lens set, so it uses the existing producer, preserve, seal, flag and closure path
  (D1). Two rules bound what its privacy-only seal may sign off: a pass check on the
  seal's range (D4) and a post-seal rule at the squash (D5). The round-limit fix (FR8)
  makes `closure` take the same `limit_decision` that `control` takes (D6).
- **Rationale**: the b- constraint gives j no new command, refusal message or route.
  Joining the exec chain makes the j seal the chain tip, and the squash check already
  reads that tip.
- **Trade-offs**: Correct over Simple. The bookkeeping boundary costs two checks
  (~40 lines) that no other phase needs; without them a privacy-only seal would credit
  code. Reversibility is good: the cutover and table entries come out cleanly.
- **Rejected**: (a) excluding CHANGELOG and `cwf-project.json` from the squash range:
  j-'s text would stay unreviewed (a-). (b) A separate j chain: a second tip, plus a
  squash check that reads two chains (more code, same result).

### D1 — j as a round-keeping phase
- `WorkflowFiles` round table: `changeset => { implementation-exec => 'f',
  testing-exec => 'g', retrospective => 'j' }`. So `chain_of('j')` is `exec`, its rounds
  live in `changeset-reviews/retrospective/<key>/`, and the phase stem `retrospective` is
  admitted by the producer.
- `%PHASE_LENS_OVERRIDE{j} = ['Privacy']`. `_round_problem` already fails a seal whose
  expected lens is missing, `error` or `capture-absent` (FR4 d). It gains one generic
  rule: a recorded lens outside the phase's set fails the seal (FR1). That rule holds for
  f and g already; any round of theirs breaking it would be a defect.
- **Cutover (D7)**: j keeps rounds only in v2.2 tasks whose top-level number is at or
  above the configurable cutover `workflow.closure.retrospective-round-cutover-task`
  (`%CUTOVER_DEFAULT`, shipped default 325).
  - **Read like the other cutovers.** Through `_configured_cutover` (working tree,
    the existing validity rule and cache). If j- raises the value, the task goes
    pre-cutover. Today's squash rule then applies, and its pathspec includes
    `cwf-project.json`, so the raise itself refuses the squash with the owner's
    waiver line, and the owner sees the config diff. A value below
    `PRIVACY_LENS_CUTOVER` (318) is invalid for this key and falls back to the default,
    since j's only lens does not exist below it.
  - **One derivation.** The task number is `_task_num_of_path` (top-level part). The
    vintage compare is as `_round_problem` does it.
  - **Every caller passes `num`.** The path-taking wrappers (`round_letter`,
    `round_family`, `stem_round`, `resolves_findings`) derive it from their path. The
    three direct callers pass it too: `Seal::closure`'s first `keeps_rounds` check,
    `_at_limit` and `third_round_refusal`. `compose_round` stops reading
    `$KEEPS_ROUNDS` directly and calls `keeps_rounds` with `num`.
  - **Fail closed.** The bare `keeps_rounds($version, $letter)` stays for the migration
    only, with `pre_cutover => 1`. For j, a call with neither that nor `num` dies.
  - **Validate note.** `TaskState` owns a key → description table for the cutovers, and
    `cwf-manage` loops over it instead of its hand-kept two-key list. The j entry names
    the adopter's remedy: set the key to the next task number before upgrading. A
    project whose v2.2 tasks are already numbered above 325 would otherwise see every
    closed j- judged unreviewed.
  - **Why a cutover.** Without it, every closed v2.2 task (302.6–324) would show an
    unreviewed j- and validate would judge it.

### D2 — the bookkeeping pathspec (one definition)
`chain_specs($rel, 'bookkeeping')` returns `:(top,glob)$rel/[a-j]-*.md`,
`:(top,literal)CHANGELOG.md`, `:(top,literal)BACKLOG.md` and `:(top,literal)` +
`CWF::Versioning::config_shown()` (the project config, `implementation-guide/
cwf-project.json`). Round output is left out, as the producer already leaves it out of
every window. A second name, `'non-bookkeeping'`, is the complement: `:(top)` with
each of those four, the config file included, and both `*-reviews/` trees, excluded.
A config change is judged by content in D4 instead. The two uses are the j window (D3) and the range check
(D4). `chain_specs($rel, 'exec')`, `'plan'` and `'squash'` are unchanged (FR6).

### D3/D4 — one range check, two callers
`Seal::bookkeeping_offenders($ctx, $from, $to)` returns the paths in `$from..$to` that a
j seal cannot sign off:
- every path from `_git diff --name-only -z --no-renames $from $to --
  chain_specs($rel, 'non-bookkeeping')`, the `seal_waiver` form, so a rename into the
  bookkeeping glob still shows its deleted source;
- plus `cwf-project.json`, when it changed and
  `CWF::Versioning::differs_beyond_version($octets_from, $octets_to)` is true. That sub
  decodes each blob through `CWF::IO` (`decode_text` plus `JSON::PP` decode), deletes
  the version key, drops a `versioning` object left empty, and compares the decoded
  structures recursively, with no encoder. A file missing at exactly one end, or one
  that does not parse, counts as differing.
- plus `a-task-plan.md`, when its Baseline Commit (`baseline_from_lines`) differs
  between the two ends: a j seal never credits a moved baseline. The wider exposure
  of a moved baseline predates this task and is in BACKLOG ("Seal chain trusts the
  working-tree Baseline Commit").
  
Callers:
- **D3, the producer** with `--phase-stem=retrospective`: anchor = the exec chain
  tip (the `tip` call it already makes), window = `chain_specs($rel, 'bookkeeping')`.
  Before writing the changeset it calls `bookkeeping_offenders($ctx, $tip, 'HEAD')`. If
  any path is listed it exits as for `uncommitted`, with cause "work changed since the
  last review or waiver", the paths, and the route of a g- round or the owner's
  `waive_line`. No reviewer runs on a window it cannot sign off.
- **D4, `Seal::records`**: a j review seal gets one more `problem` check,
  `bookkeeping_offenders($ctx, CwF-Start, CwF-End)` non-empty: "a j seal covers
  non-bookkeeping paths: …". A failing j seal is not on the walk, so the tip falls back
  to the g seal (or waiver) and the squash refuses the code as it does today (FR3).

### D5 — after the j seal: one rule for j's close and the squash
`closure($task, 'j')` (from `cwf-set-status` and `cwf-checkpoint-commit`) and
`closure($task, 'j', squash => 1)` (from `checkpoints-branch-manager`) use the same
comparison when the chain tip is a j review seal. Every tracked path (`:(top)`) is
compared with the seal's end, the untracked-file refusal of `changed_since` is kept, and
two exemptions apply:
- the j round's own directory (`$seal->{dir}`), for the resolutions record and Author
  Response lines (stated limit in b-);
- `j-retrospective.md`, when `review_record_masked_hash` (called with the task's version
  and number) at the seal's end equals that of the working tree. The mask removes the
  Status line (valid values only), the strict-form Next Action line and the review
  record: lens sections' State/Summary/Report/qualifier lines in their strict forms,
  Reviewers launched/skipped, Review Anchor, Run key and block headings, and the
  disposition record. Those are written by tools after a round and are accepted after
  the seal. Free prose is not masked, and neither is a Status line with trailing text.

Anything else refuses with the existing cause and route (FR5). When the tip is not a j
seal (j waived, or a pre-cutover task), today's rule applies unchanged. When the newest
exec-chain seal is a failing j review seal, its `problem` is added to the cause, so a
privacy round that passed but was not credited says why.

### D6 — j findings, and closure at the round limit (FR4, FR8)
- **Every j finding goes to the owner.** In `finding_resolution_refusal`, for letter j a
  tip round with any findings lens returns route `owner`, whatever the flags. So j
  closes only on a clean round (after a fix round) or on the owner's waiver; an agent
  flag of `declined`, `backlog` or `applied` never closes it. `_limit_decision`
  answers `owner` for any j finding at the limit, alongside the g-only security rule
  it already has.
- **The round limit.** In `Seal::closure`, before `finding_resolution_refusal`, when the
  tip is this phase's own review seal, it calls `limit_decision($dir, $family, $letter,
  $wf)`:
  - `agent-close`: no finding refusal;
  - `flags-pending`: route `flag`;
  - `owner`: refuse, with the text `owner_question` would print (the repair text
    when `limit_repair_text` has one, else the owner text and the waiver line);
  - `not-at-limit`: today's `finding_resolution_refusal`.

  `control` reads the same decision and text, so the two give the same answer.

### D8 — the retrospective's step order
1. The status sweep (Step 6) and Step 6a, unchanged.
2. Step 7: write j- prose, every phase file's Actual Results and Lessons Learned, and
   j-'s final `**Next Action**:` value (it is not masked, so it must precede the seal).
3. Step 8: CHANGELOG, backlog retire and add.
4. Step 9: version bump.
5. New Step 9a, the privacy round: `cwf-seal work <N> j` (this commits all of the
   above), then the producer with `--phase-stem=retrospective`, then one
   `cwf-privacy-reviewer-changeset` agent, then preserve (seal), classify, and
   `control`. Each finding goes to the owner (D6): either the owner has the text fixed
   and a fix round runs, or the owner waives. The round limit is as at g-.
6. The retrospective checkpoint commit: `cwf-set-status … Finished`, which is gated
   by `closure` for j. Then stage only `j-retrospective.md` and the j round directory,
   not the whole task directory, because everything else was committed in step 5.
7. Step 10: checkpoints `create` (squash check, D5), then the squash.
8. Step 11: tag, unchanged.

The checkpoint commit at item 6 moves from "the whole task directory" to "the phase
file plus its round". So a stray edit after the round is refused at the squash instead
of being swept in unread.

## System Design
### Component Overview
- **Round table, lens set, cutover** (WorkflowFiles, TaskState): data that makes j a
  one-lens round-keeping phase from Task 325.
- **Seal** (`Seal.pm`): the bookkeeping pathspecs, `bookkeeping_offenders`, the j
  pass check, the one post-seal rule for j, and the limit decision in `closure`.
- **Versioning** (`Versioning.pm`): `differs_beyond_version`.
- **Producer** (`security-review-changeset`): the j window and its early refusal.
- **Squash gate** (`checkpoints-branch-manager`): judges letter j.
- **Docs and skill**: the j step order, the window, and the closure-at-limit rule.

### Data Flow
1. j- writes prose, CHANGELOG, backlog and the version bump, then commits them with `cwf-seal work`.
2. The producer diffs the exec tip to HEAD over the bookkeeping pathspec, giving the
   changeset.
3. The privacy reviewer reads it. Preserve writes the round and commits the j seal
   (Start = exec tip, End = HEAD).
4. `records` judges the j seal: lens set, round file and bookkeeping-only range.
5. `cwf-set-status j Finished` → `closure(j)`: a clean tip round (D6), then the D5
   comparison.
6. Checkpoints `create` → `closure(j, squash)`: the tip is the j seal; only masked j
   lines and the j round directory may differ, so the squash runs.

## Interface Design
### Interfaces changed
- `CWF::TaskState::keeps_rounds($version, $letter, %o)`: for a cutover letter, one of
  `num => N` or `pre_cutover => 1` is required, else it dies. The path wrappers pass
  `num`.
- `CWF::Seal::chain_specs($rel, 'bookkeeping' | 'non-bookkeeping')`: two new names.
- `CWF::Seal::bookkeeping_offenders($ctx, $from, $to)` → list of paths.
- `CWF::Versioning::differs_beyond_version($octets_a, $octets_b)` → boolean.
- Config: `workflow.closure.retrospective-round-cutover-task` (default 325, at least
  318), read as the other cutovers are.
- `CWF::Seal::closure($task, 'j', squash => 1)`: the squash gate's call.
- `security-review-changeset --phase-stem=retrospective`: admitted via the round table.
- Config: `phase_config.retrospective.max_review_rounds` is a valid key, through the
  existing round-table derivation.

### Data Models
None new. A j round file, resolutions record and seal trailers (`CwF-Phase: j`) have
the existing shapes.

## Constraints
- Core Perl only (`JSON::PP`), with decoding through `CWF::IO` and no JSON encoder
  outside it.
- Each hashed file touched has its `script-hashes.json` entry refreshed in the same
  commit.
- The skill change is an owner patch written to scratch at f-.
- Size: ≤150 production lines net (b- NFR3). Estimate ~120.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: j's seal (D1–D5) and
  the limit fix (D6) share one function, `closure`.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? D6 could, but it shares the
  touched function and test files; splitting it would cost more than it saves.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: `closure` callers (`cwf-checkpoint-commit`,
  `cwf-set-status`, `checkpoints-branch-manager`); `keeps_rounds` callers (`round_letter`,
  `round_family`, `stem_round`, `resolves_findings`, `third_round_refusal`, `_at_limit`,
  `compose_round`, `Seal::closure` (both calls), the migration); the validate cutover
  note in `cwf-manage`. Tests to name in e-: `cwf-set-status j Finished` on a
  pre-cutover v2.2 task (unchanged), the producer with `--phase-stem=retrospective`,
  `at_limit` for j at or above the cutover, a raised cutover at j- (refuses the squash
  with the waiver line), a cutover below 318 (falls back), a moved Baseline Commit line
  in a j range (an offender), and the validate note for the new key; `round_family` callers (validate,
  status-aggregator, control, finding resolution, producer).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, plus an exact-name bookkeeping predicate and a strict mode rule that the reviews added. Closed by owner waiver.

## Lessons Learned
A literal pathspec also matches files under a same-named directory; name checks need an exact match.
