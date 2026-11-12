# Apply the FR8 review-round stopping rule - Implementation Plan
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: 1085313dce3b714dff0796d3ef29261004c195ad
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Build c- D1–D9: one decision, `limit_decision`, lets the agent close a phase at the round
limit on its own flags. The owner is asked only for the D6 owner conditions. Every file
below is named in c- or b- FR15.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Each step writes its failing tests first (e- names them), then the code. `prove -rQ t/`
stays green at every step boundary. A step that edits a hash-tracked file refreshes its
`script-hashes.json` entry in the same step (`.cwf/docs/conventions/hash-updates.md`), and
restores the recorded mode.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/SecurityReview.pm`:
  - `_valid_verdicts` parses `findings: <n>` and `security: <n>[,<n>...]`;
  - new `verdict_detail` returns `{state, count, security[]}`;
  - the 1…n numbering check covers top-level `<n>. **…**` lines of the `## Findings`
    section only (c- D4). The section runs from that heading to the next heading of
    level 2 or above, outside fences. The walk skips every fenced block, so this
    module's length rule is extended from `cwf-review` openers to any backtick or tilde
    opener. It stays independent of `CWF::MarkdownParser::heading_extent`, being a
    trust-boundary verifier.
  - These cases leave `state` valid and make the count **unreadable**, which is
    `owner` at the limit and changes nothing below it:
    - `state: findings` with no `findings:` key;
    - no `## Findings` heading (today's reports use a bold `**Findings**` line);
    - numbering that is not 1…n;
    - a `security:` index that is 0, duplicated or above the count;
    - `state: no findings` carrying `findings:` or `security:`.
    A reviewer whose cached agent definition predates the contract therefore still
    classifies.
- `.cwf/lib/CWF/ReportPreserve.pm`:
  - `preserve_round` writes these lines (c- D4, D5):
    - `lens <name> findings <n> [security <n,...>] body <len> <sha12>`, where `body` is
      the byte length and digest of the kept report after `$AUTHOR_STUB`, as preserved;
    - `limit <n>`;
    - `ignored <sha12>|unreadable`. `integrity_set` and `ignored_digest` die with a
      `CWF::Validate::Security` manifest-failure prefix for the expected causes
      (manifest missing, undecodable or not an object; `check-ignore` failure). Here
      only those are caught: the round record is written with `ignored unreadable`,
      and the one-line cause goes to stderr. Any other death propagates, so a code
      defect is not recorded as a damaged manifest.
  - new `author_response_line($report, $label)` returns the line
    `- <label>: <verb> — <reason>` as `{verb, reason}` (c- D3).
    - It is the block's only parser, and reads only the text the author inserted: the
      on-disk copy between `$AUTHOR_STUB` and the final `<len>` bytes, which must hash
      to the recorded `body` digest.
    - A line inside the reviewer's own body therefore cannot supply a reason.
    - The bound comes from the round record, not the index, so a re-stage after the
      response is written does not move it.
    - If the suffix does not match, it returns nothing and names the cause, and
      `dropped` is refused.
- `.cwf/lib/CWF/Validate/Security.pm`, beside `verified_paths` and `_sha256`, exported:
  - new `integrity_set($end_tree_manifest, $current_manifest)` (c- D5): the union of
    `verified_paths` over both manifests, plus the manifest itself and the two settings
    files.
    - It also includes the in-repo target of every recorded path that is a symlink:
      `_sha256` follows links, and git reports an edit under the target's path.
    - It **dies** if either manifest is missing, will not decode, or is not a JSON
      object. It never returns a set shrunk to the named files.
    - The current manifest is read through `CWF::IO::read_json` with a size cap, as
      `CWF::GitHooks::load_template_hashes` reads it (no symlink follow, no FIFO block,
      object required).
    - The end-tree manifest is read through `pinned_git` `ls-tree -z` and
      `cat-file blob`, with a regular-file mode required, as `CWF::CommittedStore`
      does.
    - Both go into `verified_paths`.
  - new `ignored_digest`: runs `git check-ignore -z --stdin` through
    `CWF::IO::capture_cmd`'s `stdin` option.
    - Exit 0 (some paths ignored) and exit 1 (none ignored) both succeed; any other exit
      or a signal gives `unreadable`.
    - Each path is classified by `lstat` (c- D5).
- `.cwf/lib/CWF/TaskState.pm`:
  - `compose_round` and `_round_parse` handle the new lens fields, `limit` and
    `ignored`. All three are optional on read.
  - The resolutions grammar gains `finding <lens> <sha12> dropped` and
    `security <lens> <sha12>`.
  - New `at_limit` and `limit_decision`, with `%opt` through `check_named_args`
    (`records_only`) (c- D1, D5, D6).
    - The round count moves out of `third_round_refusal` (`TaskState.pm:3614-3627`)
      into one private helper: records, then the migrated set, then counted rounds, then
      the Re-review check. `third_round_refusal` and `at_limit` both call it. They differ
      only in the limit they compare with: the current `round_limit` for
      `third_round_refusal`, the round's recorded `limit` for `at_limit`.
    - When the latest round has no `limit` line (rounds written before this task),
      `at_limit` compares with the current `round_limit` (c- D5). D6 step 2 then sends
      an at-limit phase to the owner. Tests cover a no-`limit` round below and at the
      limit.
    - A v2.1 task answers `not-at-limit`, so FR13 holds: v2.1 `d-`, `f-` and `g-` keep
      today's refusals.
  - `_post_round_refusal` and `finding_resolution_refusal` take their at-limit branches
    from one `limit_decision` call, which spawns the probe once.
  - `$PROBE_OUT_RE` gains `integrity <n>`.
  - `phase_review_audit` derives `agent-close`, `agent close eligible` and
    `flags pending` with `records_only` (c- D8).
  - `limit_decision` builds every `detail` through `_one_cause`, as `third_round_refusal`
    does (`cause => _one_cause($@)`), so it is one line wherever it is printed. Readers
    print it as given, and AC17 asserts one line for every `owner` answer.
  - `owner_question` maps the answer to the D7 lines and stays pure.
  - new `is_security_finding($lens, $n, $round_lens, $resolutions)`, beside
    `resolves_findings` and `finding_resolution_refusal`. It reads only the round
    record's lens line and the resolutions record, both owned here, so
    `CWF::SecurityReview` stays a verdict-text classifier and no new module edge is
    added. It returns true when:
    - the lens is `security`; **or**
    - `$n` is in the lens line's `security` list; **or**
    - a `security <lens> <sha12>` resolution line names the finding.

    It is the only test of "security finding" (b- FR4). The helper's refusals and
    `limit_decision` steps 6–7 both call it, so a security-lens report with no
    `security:` key is still all security.
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution`:
  - adds `--resolution=dropped` and `--security`, plus the D3 refusals: dropped below
    the limit, dropped on a security finding, dropped with no valid Author Response
    line, `applied` on a security finding in `g-` at the limit, and withdrawing a
    designation;
  - when `at_limit` dies, it refuses `dropped`, and `applied` on an at-limit round;
  - POD: one clause for `raised` that links to the glossary `flag` entry, the
    criterion's only home.
- `.cwf/scripts/command-helpers/security-review-changeset`:
  - `--probe` matches its changed paths against `integrity_set` and prints
    `integrity <n>`;
  - writes a `note agent-closed <phase> <report-path> <label>[,<label>...]` or
    `note agent-closed undetermined <phase>` line per agent close in the window;
  - the header legend (line ~2171) gains that note form.
- `.cwf/scripts/command-helpers/review-report-preserve`: passes the verdict detail,
  limit and ignored digest through to `preserve_round`.
- `.cwf/scripts/command-helpers/workflow-manager.d/control`: passes `limit_decision`'s
  answer to `owner_question`, and prints the D7 lines with the owner `detail`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1`: renders the D8 `code review:`
  forms and their JSON kind from `phase_review_audit`.
- `.cwf/lib/CWF/Validate/Workflow.pm` `_check_file`: the D8 validate check, through
  `_violation`.

### Supporting Changes
- **Docs** (FR15, c- D9):
  - `.cwf/docs/glossary.md`: the conditions go in `round limit`. New entries: `at the
    limit`, `agent close`, `flag`, `settled finding`, `important finding`, `security
    designation`, `security finding`, `finding`, `integrity-relevant file`. Cross-links
    from `mark`, `review end` and `code-review waiver`. The FR16 raise criterion is
    defined once, in the `flag` entry. The `integrity-relevant file` entry says that
    Claude Code writes `.claude/settings.local.json` whenever the owner approves a
    permission, so an approval between the round and the commit sends the phase to the
    owner (D6 step 8). This fails safe, and f- records how often it happens.
  - `.cwf/docs/skills/cwf-agent-shared-rules.md` § Report contract: the `findings:` and
    `security:` keys, and the numbered `## Findings` list. This is the only copy; the
    10 agent definitions link to it and hold no verdict-block example.
  - `.cwf/docs/skills/plan-review.md`: the Author Response vocabulary gains `dropped`;
    the at-limit step.
  - `.cwf/docs/skills/security-review.md`: the `note agent-closed` token and the
    at-limit step.
  - `.cwf/docs/skills/checkpoint-commit.md`: the agent close at commit.
  - `.cwf/docs/skills/retrospective-extras.md` Step 6a: an `AGENT-CLOSED` bullet.
  - `.cwf/docs/reference/cwf-markdown-reader.md`: update the existing
    `security-review-classify` fence-roster row (line ~386) rather than adding one.
    Re-site it to `CWF::SecurityReview`, and fill its section-scoping column with how
    `## Findings` is bounded and why it stays independent.
- **Agents**: no edit. The FR15 sweep confirms that each of the 10 still links to the
  Report contract and says nothing that conflicts with it.
- **Skills** (FR16, FR15): `.claude/skills/cwf-{requirements-plan,design-plan,
  implementation-plan,implementation-exec,testing-exec}/SKILL.md` Step 8a:
  - the `dropped` flag and `--security`;
  - the at-limit `control` lines;
  - for `raised`, one clause, "only an important, truly ambivalent finding", linking to
    the glossary `flag` entry;
  - a guard against rationalising a drop: never drop an important or security finding.
  `.claude/skills/cwf-retrospective/SKILL.md` Step 6a: names `AGENT-CLOSED`.
- **Hashes**: `.cwf/security/script-hashes.json`, one entry for every hash-tracked file
  above.
- **Task files**: `i-maintenance.md` holds the FR14 inversion conditions (written in
  i-). `BACKLOG.md` gets an entry for the next check date.
- **Search sweep** (FR15): every other hit for `round limit`, `third-round`,
  `max_review_rounds` or `cwf-review` is checked, and changed where it states the rule.
- **Tests**: listed in e-, against `t/v22-rounds.t`, `t/round-limit.t`,
  `t/closure-gate.t`, `t/cwf-record-finding-resolution.t`,
  `t/workflow-manager-control.t`, `t/review-report-preserve.t`, `t/report-preserve.t`,
  `t/security-review-module.t`, `t/security-review-changeset.t`,
  `t/statusaggregator.t`, `t/validate-workflow.t`, `t/reviewer-report-contract.t` and
  one new `t/limit-decision-agreement.t` (AC17).

## Implementation Steps
### Step 1: Verdict detail (c- D4)
- [ ] Add `findings:`/`security:` to `_valid_verdicts`, plus `verdict_detail`, the
      `## Findings` numbering check with the any-fence skip, and the unreadable cases.
- [ ] Update the existing fence-roster row in `cwf-markdown-reader.md`.

### Step 2: Round record lines (c- D4, D5)
- [ ] Extend `compose_round` and `_round_parse`; old records still parse.
- [ ] Add `integrity_set` (fail-closed manifests, symlink targets) and `ignored_digest`
      (exit 0/1 success, `lstat` classes) in `CWF::Validate::Security`.
- [ ] Make `preserve_round` and `review-report-preserve` write the new lines.

### Step 3: Resolutions and the flag helper (c- D3)
- [ ] Add the `dropped` and `security` lines to the resolutions grammar; the `security`
      line is raise-only.
- [ ] Add `is_security_finding` in `TaskState`; the helper and `limit_decision` call
      only it.
- [ ] Add `author_response_line` in `ReportPreserve`, limited to the author-inserted
      region.
- [ ] Move the round count into the shared private helper; add `at_limit` on it, with
      v2.1 → `not-at-limit`.
- [ ] Add to `cwf-record-finding-resolution`: `dropped`, `--security`, the D3 refusals
      and the FR16 POD text.

### Step 4: The decision (c- D1, D6)
- [ ] Add `limit_decision`, steps 1–9, with one failure home (`detail` = cause).
- [ ] Probe: add the `integrity <n>` output and update `$PROBE_OUT_RE`; spawn it once
      per call.
- [ ] Gate: at the limit, `_post_round_refusal` and `finding_resolution_refusal` defer
      to the answer. `flags-pending` uses the existing `flag` route. Below the limit,
      nothing changes.

### Step 5: Readers (c- D7, D8)
- [ ] `control` → `owner_question` → the D7 lines.
- [ ] `phase_review_audit` and `status-aggregator-v2.1` → the D8 forms (records-only).
- [ ] `CWF::Validate::Workflow::_check_file` → the D8 check.
- [ ] `security-review-changeset` → the `note agent-closed` line and its legend entry.

### Step 6: Docs, agents, skills (c- D9, FR15, FR16)
- [ ] Glossary entries first, then each file links to them.
- [ ] Report contract (the agents only link to it).
- [ ] Step 8a in the five skills; Step 6a in `retrospective-extras.md` and the j skill.
- [ ] The FR15 search sweep, with each hit recorded in f-.

### Step 7: Validation
- [ ] `prove -rQ t/` and `cwf-manage validate` pass, and Task 304's records validate
      (AC19).
- [ ] Hash entries are refreshed and modes match those recorded.

## Code Changes
`limit_decision` returns (c- Data Models):

```
('not-at-limit') | ('flags-pending', {labels}) |
('agent-close', {round, fixed, dropped}) | ('owner', {condition, detail})
```

Before, at the limit, `control` always printed:

```
ask-user
owner-choice: waive or re-review (round limit 3 reached, set by the default)
```

After, it prints one of these:

```
continue
agent close: flag each finding (applied, dropped, or backlog), then commit the phase
```

```
ask-user
owner-choice: waive or re-review (<condition in glossary terms>: <detail>)
```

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
One signal, Risk (as in b-): the gate change is the task's core and cannot be split.
No subtasks.

## Review: implementation

Run key: `6320a36c1e5f-1794411949`

### Security Review

**State**: no findings

Summary: every security-lens finding now counts as a security finding through one shared check; both hash manifests are read through existing fail-closed readers; a manifest failure while saving the round record goes to the owner

### Best-Practice Review

**State**: findings

Summary: when the integrity-file set cannot be built at preserve time, every failure, including a code defect, is caught and recorded only as an unreadable ignored-file digest with no cause, so the owner later sees the same label for a damaged manifest and a bug before choosing to waive

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/implementation/6320a36c1e5f-1794411949/best-practice.md`

### Improvements Review

**State**: findings

Summary: the single security-finding test is placed in the verdict-classifier module although it reads only round and resolutions records owned by the task-state module, adding a dependency the code avoids on purpose; define it beside the resolutions parser instead

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/implementation/6320a36c1e5f-1794411949/improvements.md`

### Robustness Review

**State**: no findings

Summary: the author's reason for a drop is now found using a length and digest recorded when the report was preserved, so re-staging the report no longer refuses every drop; rounds with no recorded limit fall back to the current limit and go to the owner; an unreadable hash manifest at preserve time is recorded as unreadable and the round is still written

### Misalignment Review

**State**: findings

Summary: the security-finding test is placed in the report-classifier module although all its inputs are task-state records and both callers already use task-state, adding a new dependency that closes a module cycle; put it beside the existing resolution helpers in task-state

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/implementation/6320a36c1e5f-1794411949/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified
## Actual Results
Steps followed; the FR14 content moved to i- as planned. Round 3 waived.

## Lessons Learned
Every e- case should land with its step; seven were added in g-.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived round 3 at the limit: 3 minor findings applied, security and robustness clean; the f- review covers the code built from them.

```text
round 6320a36c1e5f-1794411949 digest-of-round ae8cd3084d05
digest 6c81949a6798
```
