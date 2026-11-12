# Apply the FR8 review-round stopping rule - Implementation Execution
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: ebc025eed1360fed60e91e0b9e2b97c320660af7
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 1–7 of d-, in order. Results below.

## Step Results

### Step 1: Verdict detail (c- D4)
- **Actual**: `CWF::SecurityReview::verdict_detail` and `_findings_numbers`. The
  `findings:`/`security:` keys never decide validity. An unreadable count leaves the
  state alone and names a `cause`. The fence skip covers backtick and tilde fences.
  The fence-roster row in `cwf-markdown-reader.md` now names `CWF::SecurityReview`.
- **Deviations**: none.

### Step 2: Round record lines (c- D4, D5)
- **Actual**:
  - `compose_round` and `_round_parse` take the lens detail
    (`findings <n> [security …] body <len> <sha12>`), `limit` and `ignored`. Each is
    optional on read and v2.2 only.
  - `CWF::Validate::Security` gains `integrity_set`, `ignored_digest`, `lstat_class`
    and `is_manifest_failure`.
  - `review-report-preserve` writes the new fields.
  - `CWF::ReportPreserve::body_bound` is new.
- **Deviations**:
  - `git check-ignore` refuses `--literal-pathspecs` (exit 128), so that flag is
    dropped there.
  - The embedded JSON decode goes through `CWF::IO::decode_text` (the `io_boundary`
    convention).

### Step 3: Resolutions and the flag helper (c- D3)
- **Actual**:
  - `finding … dropped` and `security <lens> <sha12>` are added to the grammar.
  - `is_security_finding`, `at_limit` and `_round_count` are new.
    `third_round_refusal` now uses `_round_count`.
  - The owner record is read only at or above the limit, so behaviour below the
    limit is unchanged.
  - The helper gains `--resolution=dropped`, a raise-only `--security`, the D3
    refusals and the POD clause linking the glossary `flag` entry.
  - `author_response_line` parses only the region bounded by the recorded body.
- **Deviations**: `--resolution` is optional when `--security` is given alone.

### Step 4: The decision (c- D1, D6)
- **Actual**:
  - `limit_decision` covers steps 1–9. Its one failure home is `owner`/`unreadable`,
    and every `detail` passes through `_one_cause`.
  - The probe now prints `integrity <n|unreadable>`, and `$PROBE_OUT_RE` matches it.
  - In `closure_refusal`, at the limit the decision replaces the post-round and
    findings clauses. A new class, `limit-needs-owner`, has its own explanation.
- **Deviations**:
  - When the manifest cannot be read, the probe prints `integrity unreadable`
    rather than failing. Failing would have refused every below-limit closure in a
    repository without a manifest, which breaks FR1. At the limit, `unreadable` is
    an owner answer.
  - Steps 8–9 find the phase file's repository through `rev-parse` from the file's
    directory, not the process cwd.

### Step 5: Readers (c- D7, D8)
- **Actual**:
  - `owner_question` takes the decision as a fourth argument and prints the D7 lines.
  - `control` calls `limit_decision` first.
  - `phase_review_audit` returns a records-only decision as its fourth value.
  - The status walk prints the `code review:` forms: `AGENT-CLOSED (…)` once the
    phase is Finished, otherwise `agent close eligible`, `flags pending` or
    `owner needed …`. The JSON gains a `round_limit` object.
  - `CWF::Validate::Workflow::_agent_close_violation` is the D8 check.
  - The producer writes `note agent-closed …` lines and its header legend names them.
- **Deviations**: `note agent-closed` names every earlier agent-closed phase, not
  only those whose round end falls in the window. The note is context only, and the
  window test would need a tree comparison.

### Step 6: Docs, agents, skills (c- D9, FR15, FR16)
- **Actual**:
  - Glossary: `round limit` now states the rule. New entries: `at the limit`,
    `agent close`, `finding`, `flag` (the one home of the raise criterion),
    `settled finding`, `important finding`, `security designation`,
    `security finding` and `integrity-relevant file`. `mark`, `review end` and
    `code-review waiver` cross-link to them.
  - Report contract updated. Also updated: `plan-review.md`, `security-review.md`
    (the verdict container, the round stop and the note), `checkpoint-commit.md`,
    `retrospective-extras.md` (the AGENT-CLOSED bullet) and `versioning-standard.md`.
  - Five skills' Step 8a/8c, and the j skill's Step 6a.
- **FR15 sweep** (`round limit`, `third-round`, `max_review_rounds`, `cwf-review`):
  - All 10 agent definitions link the Report contract and hold no verdict example,
    so they need no edit.
  - `versioning-standard.md:48` and `security-review.md:742` now link the glossary.
  - The other hits name the run-boundary exit codes, which are unchanged.

### Step 7: Validation
- **Actual**:
  - `cwf-manage validate` is clean.
  - Hash entries are refreshed for every recorded file edited here, after checking
    that each diff is this task's own.
  - New tests `t/limit-decision-agreement.t` and `t/limit-decision-units.t` pass.
  - The first full `prove -rQ t/` failed only on hash drift, before the refresh. The
    10 affected files then passed.
- **Changed existing tests** (text this task replaces): the probe line grammar in
  `t/closure-gate.t`, `t/v22-rounds.t` and `t/security-review-changeset.t`.
- **Deviations**:
  - The e- cases sit in two new test files rather than in each existing one.
  - The FR14 inversion conditions and the BACKLOG check-date entry are written in
    i-, as d- plans, so TC-15 runs after i-.

### Review round 1 fixes (`70501dc9f9f4-1794415647`)
- 22 findings applied, 2 backlogged ("Share the v2.2 round test fixture", "Link the
  round-limit paragraph from the skills"). The reasons are in each report's Author
  Response block.
- **Integrity (security-1, robustness-1)**: the probe's integrity count diffs the
  working tree against the round end, not E. E resets excluded paths, so an
  exclusion covering a hashed file had hidden its edit. Steps 8–9 read the count
  whatever `files` says. New test: an excluded hashed script edited after the round.
- **One home**:
  - `limit_owner_text` is the only lookup of the condition text.
  - `_at_limit` returns what it read, so the decision reads the records once.
  - Validate and the `note agent-closed` producer call `limit_decision` directly.
  - The agent close carries its applied security labels.
- **Failure wording**: a count that cannot be made is condition `uncountable`, and
  its explanation does not claim the limit. A Finished phase that the decision
  cannot close gets `note agent-closed undetermined`.
- **Git**: the ignored digest and the end-tree manifest read drop the git location
  variables. The digest goes through `capture_git`, and the current manifest through
  `load_template_hashes`.
- **JSON**: the status `round_limit` object omits the free-text `detail`.
- **Docs**: the glossary no longer cites a task file and says "conditions"
  throughout. `wf-phase.md` names the agent close's dependency on the next reviewed
  phase.
- **Test fix**: `t/limit-decision-units.t` encodes through `CWF::IO::encode_text`,
  following the io_boundary rule.

### Review round 2 fixes (`cda285db51c5-1794417247`)
- 12 findings, all applied.
- **Integrity (security-1, robustness-1)**: the count also lists the set's
  untracked paths against the private index. A file new since the round under an
  exclusion has no entry there, so `diff` could not see it. A non-ignored file
  like that which already stood at the round end also counts: no record holds its
  content, so the owner is asked. New test: a settings file created under an
  exclusion after the round.
- **`uncountable`**: control, the gate and validate now name the repair (the round
  records or `max_review_rounds`) rather than waive/re-review, because neither owner
  answer is read before the count fails. An owner record that does not verify is
  `unreadable`, since the phase is then known to be at the limit.
- **Structure**: `@GIT_LOCATION_VARS` moved to `CWF::Common`, and TaskState
  aliases it. `_limit_decision` takes named arguments. The status JSON names the
  limit record in a `do` block.
- **Docs**: the glossary states `uncountable` apart from the at-limit conditions,
  and the POD says "conditions 8 and 9". The wf-phase link text now matches its
  target.

### Review round 3 (`85a6b65fc769-1794418339`): the round limit
- 9 findings, all applied, and none reviewed by a round of their own (agent close
  rule). Robustness found nothing.
- **security-1**: the `uncountable` repair text has one home,
  `$UNCOUNTABLE_REPAIR`. It routes the repair through the owner, because a damaged
  round record may be tampering. Control, the gate and validate all print it.
- **Structure**:
  - TaskState imports `@GIT_LOCATION_VARS` through Common's `@EXPORT_OK`.
  - `_limit_decision` checks its named arguments.
  - An owner record that does not verify is a tagged death.
- **Docs**: the glossary limits `uncountable` to the at-limit decision. The Common
  comment names CWF::IO's scrub.
- **Defect found after the round, while checking control's answer**: the integrity
  count's live-index side compared the whole live index with the round end, so
  every unstaged edit to a hashed file counted (20 here, against 5 real). It now
  counts a live-index path only when it is staged (differs from HEAD), as
  `probe_measure`'s index side does. The agreement test now runs its rounds over
  unstaged work.

### Review round 4 (`5632b7e7a1ab-1794438143`): the owner's re-review
- The owner chose to re-review round 3. Round 4 found 6 issues, all applied.
- **security-1 (owner's choice: record HEAD)**: the round-3 narrowing of the
  live-index side left a gap. A commit since the round, with the working tree
  reverted, was invisible. Each round now records `head <sha>`.
  - At the limit, `_committed_since` counts integrity paths that differ between
    the recorded HEAD and HEAD now. An unknown recorded HEAD is a cause, never a
    pass.
  - A round with no `head` line goes to the owner (condition `head`).
  - In the test fixture the commit also moves the review mark, so the probe
    refuses first. `_committed_since` is tested directly.
- **misalignment-1**: at the limit, an invalid `max_review_rounds` is condition
  `limit-config`, the agent's fix (as `round-limit-invalid` is before a round). Only
  rounds that cannot be counted go to the owner.
- **Structure**: the repair text is a lexical table behind `limit_repair_text`. The
  tags have one table and one reader, and `at_limit` strips them. The staged rule
  is one closure in `probe_measure`, shared with `integrity_changed`.
- **Tests**: a staged-only edit, a commit since the round, an unknown HEAD, a
  round with no `head` line, and the `limit-config` routing.

### Review round 5 (`d5d8c9e5b219-1794439756`)
- 10 findings, all applied.
- **security-1 (owner's choice: capture HEAD at production)**: HEAD used to be
  read when the reports were preserved, so a commit made while the reviewers ran
  was folded in. The producer now takes HEAD with E into the run marker (`head=`),
  and preserve transcribes it.
  - `CWF::Common::head_commit` is the one reading of HEAD, on both sides.
  - The commit check skips content equal to E.
  - It is tested through the decision itself, with a probe that sees nothing.
- **Docs**:
  - `plan-review.md` and both exec skills split exit 4: uncountable rounds go to
    the owner, and `round-limit-invalid` is the agent's fix.
  - The `limit_decision` POD names `uncountable`, `limit-config` and `head`.
- **Structure**: the tag table builds the die-site prefixes. A HEAD that cannot
  be read warns at production and at preserve.

### Review round 6 (`014aa7f73d4d-1794472026`)
- 3 findings, all applied. Improvements and misalignment found nothing.
- **security-1 / robustness-1**: the producer read HEAD after building E, so a
  commit landing during its own run was folded in. It now reads HEAD once, before
  the private index is copied. A commit of E's content is excused by the E filter,
  so the early read adds no false positive. That case now has a test.
- **best-practice-1**: `_at_limit_die` uses a plain `die` for its own invariant.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval (FR14 text is i-'s, by plan)
- [x] If work deferred: Follow-up task created and linked (n/a)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `72a414c8e6c9-1794476532`

### Security Review

**State**: no findings

Summary: HEAD is now read before the live index is copied into the reviewed tree; a commit landing after that read is either the reviewed content and excused, or differs from the reviewed tree and is counted, so the post-round commit check fails closed; the plain die and the updated hashes add no exposure

### Best-Practice Review

**State**: findings

Summary: the new HEAD read in the changeset producer was inserted between the private-index lead comment and its code, so the probe-name comment now heads the wrong paragraph; last round's croak-for-own-invariant issue is fixed

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/changeset-reviews/implementation-exec/72a414c8e6c9-1794476532/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the HEAD read now happens before the reviewed tree is built but still uses the one shared helper and the existing run-marker field, and the new test reuses the file's own helpers, so nothing is duplicated or added beyond need

### Robustness Review

**State**: no findings

Summary: the changeset producer now reads HEAD before it copies the index, so any later commit counts against the round and a commit of reviewed content is excused; the tag-table invariant fails safe to the owner, and a new test covers committing exactly the reviewed content

### Misalignment Review

**State**: no findings

Summary: the round-six fixes reuse the shared HEAD helper and the module's own die-for-invariant rule, and every edited hashed file has its manifest entry refreshed; no reinvented utility or convention divergence found

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Closed by an agent close at round 7, dropped 1 (best-practice-1).

## Lessons Learned
Later rounds were mostly about the last fix, as Task 304 found.

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 014aa7f73d4d-1794472026 digest-of-round aa5086d962c6
superseded re-review
superseded re-review
superseded re-review
digest 34ffd231ea7e
```
