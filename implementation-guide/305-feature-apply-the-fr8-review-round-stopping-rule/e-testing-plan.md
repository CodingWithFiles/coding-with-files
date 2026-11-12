# Apply the FR8 review-round stopping rule - Testing Plan
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: ebc025eed1360fed60e91e0b9e2b97c320660af7

## Goal
Prove c- D1–D9 as built by d-: every b- acceptance criterion (AC1–AC20) has at least
one automated test, and every condition that sends a phase to the owner gives the same
answer through the closure gate, `control`, the status walk and `validate`.

## Test Strategy
### Test Levels
- **Unit**: the pure functions, each called directly, with fixture records and no git:
  - `verdict_detail`, `author_response_line`, `is_security_finding`;
  - `compose_round` and `_round_parse`, and the resolutions grammar;
  - `at_limit` and `limit_decision(records_only => 1)`, `owner_question`.
- **Integration**: the helpers run as commands against a temporary git repo built with
  `t/lib/CWFTest/Fixtures.pm` (`write_file`, `run_cmd`, `commit_all`, `sealed_disposition`),
  as `t/v22-rounds.t` and `t/closure-gate.t` do:
  - `review-report-preserve`;
  - `cwf-record-finding-resolution`;
  - `security-review-changeset --probe`;
  - `workflow-manager control`;
  - `cwf-checkpoint-commit` (the gate);
  - `status-aggregator-v2.1`;
  - `cwf-manage validate`.
- **Agreement** (AC17, NFR3): one new `t/limit-decision-agreement.t` builds one fixture
  phase per condition and asserts that the gate, `control`, the status walk and
  `validate` agree. The walk and `validate` are records-only, so the conditions of steps
  8–9 are asserted for the gate and `control` alone.
- **Acceptance**: the ACs below, plus Task 304's committed records (AC19) and the
  FR15 doc checks.

### Test Coverage Targets
- Every b- AC maps to at least one test case below.
- Every D6 step (1–9) has one owner-producing case, and one case where that step alone
  passes.
- Every new refusal in `cwf-record-finding-resolution` has one test that names its
  message.
- **Regression**: `prove -rQ t/` passes with no existing test changed, except where a
  test asserts text this task replaces. Each such change is named in g-. AC1 requires
  `t/round-limit.t` unchanged.

## Test Cases
### Functional Test Cases
Each case is one fixture phase at the limit (three counted rounds, default limit 3)
unless it says otherwise. "Owner" means `limit_decision` answers `owner`, `control`
prints `ask-user` naming the condition, and the gate exits 4.

- **TC-1 (AC1, FR1)**: below the limit nothing changes.
  - **Given** a round-2 phase with `applied` flags;
  - **When** the gate, `control` and the existing round-limit tests run;
  - **Then** results match today's, `dropped` is refused (AC2), and `t/round-limit.t`
    passes unchanged.
- **TC-2 (AC7, AC16, FR7)**: the agent closes the phase.
  - **Given** every lens is `findings` with a readable count, and every label is
    flagged `applied` or `backlog` (no security finding);
  - **When** `control` runs, then `cwf-checkpoint-commit`;
  - **Then** `control` prints `continue` / agent close, and the commit succeeds with no
    owner record and no command beyond the flags plus the one commit.
  - Then a tree change after the commit refuses closure (FR8a).
- **TC-3 (AC2, FR2)**: the drop rules.
  - `dropped` with a valid line `- robustness-2: dropped — <reason>` succeeds at the
    limit.
  - It is refused when:
    - the line is missing;
    - the reason is empty after the dash;
    - the verb is not `dropped`;
    - the line sits only in the reviewer body. This is the security case: the author
      region is empty, and the reviewer text contains the line;
    - the preserved `body` digest does not match.
  - A re-stage of the report after the response is written still accepts the drop
    (`body` bound).
- **TC-4 (AC2, NFR4)**: designations.
  - `--security` writes a `security <lens> <sha12>` line.
  - A later flag call whose composed record would lose it is refused.
- **TC-5 (AC4, FR4)**: security findings.
  - Each of these is a security finding:
    - a security-lens finding with no `security:` key;
    - a best-practice finding in the reviewer's `security:` list;
    - a finding with only an author designation.
  - For each one:
    - `dropped` is refused;
    - `applied` in `g-` is refused;
    - `backlog` sends the phase to the owner (step 7).
  - An owner waiver then closes the phase.
  - In `f-` and in `c-`, `applied` on each lets the agent close.
- **TC-6 (AC5, FR5)**: counts and labels. Each of these sends the phase to the owner:
  - one label missing → `flags-pending`, not owner. `control` prints `continue`/flag,
    and the gate uses the `flag` route;
  - an extra label, or one out of range;
  - a duplicated label;
  - `findings` with count 0, or with no `findings:` key;
  - no `## Findings` heading;
  - numbering 1,3;
  - a numbered line outside `## Findings`. This does not count, so a correct report
    stays readable;
  - a fenced block inside `## Findings` holding `1. **x**`, which is skipped;
  - `security:` 0, a duplicate, or an index above the count;
  - `no findings` with `findings: 2` or with `security:`;
  - a report edited after capture so that its count differs (the record wins; before
    the commit, the kept-report check refuses).
  - A `no findings` lens with no count does not stop the close.
- **TC-7 (AC6, FR6, NFR5)**: each FR6 condition alone sends the phase to the owner:
  - `raised`;
  - a lens `error`;
  - `limit` missing, `limit 2`, or the first round's `limit 4` with the latest round's
    `limit 3`;
  - `ignored` different between the first and latest round;
  - `ignored unreadable`;
  - a hashed script edited after the round (step 9, `integrity <n>`);
  - `.claude/settings.local.json` changed after the round (step 8);
  - lowering the configured limit after the latest round, which changes nothing;
  - each NFR5 input unreadable: the round, the verdict, the count, the designation,
    the resolutions, the probe failing, the round count failing. In each case `detail`
    names the cause, and the new flags are refused.
- **TC-8 (AC6, c- D5)**: the integrity set and the ignored digest.
  - `git check-ignore` exit 1 (nothing ignored) gives a digest, not `unreadable`;
    exit 128 gives `unreadable`.
  - `lstat` classes:
    - a regular file gives its digest;
    - a missing file is `absent`;
    - a character device is `absent`;
    - a symlink, a FIFO or a directory is `unreadable`.
  - The end-tree manifest:
    - missing, corrupt or a non-object makes `integrity_set` die;
    - the probe then fails, and the phase goes to the owner;
    - at preserve time, the record is written with `ignored unreadable` and a stderr
      cause.
  - A non-manifest death at preserve time propagates.
  - An entry removed from the manifest after the round, with its script then edited,
    is still caught.
  - An edit to the manifest itself is caught.
  - An edit under a symlinked recorded path's target is caught.
- **TC-9 (AC8, FR8b, FR8c)**: the next review sees the fixes.
  - After an agent close in `f-`, `g-`'s changeset contains its post-round fixes.
  - Likewise from `b-` to `c-`.
  - From `d-` to `f-`, a `note agent-closed d …` line names the close's security labels.
  - An unresolvable close writes `note agent-closed undetermined <phase>`.
- **TC-10 (AC9, FR9)**: re-derivation.
  - A well-formed close over an ineligible round is refused by the gate. The status
    walk does not show `AGENT-CLOSED`, and `validate` reports a violation.
  - Raising the configured limit after a valid close leaves it valid in all three.
- **TC-11 (AC10, FR10)**: reporting.
  - The status walk shows `AGENT-CLOSED (round <key>; fixed unreviewed <n>, dropped
    <n>)` only once the phase is Finished; before that it shows
    `agent close eligible` or `flags pending`.
  - The JSON kind matches.
  - retrospective-extras Step 6a carries an `AGENT-CLOSED` bullet.
- **TC-12 (AC11, NFR2)**: `control` lines.
  - One distinct line per answer: `not-at-limit`, `flags-pending`, `agent-close`, and
    each owner condition.
  - Each line names its next command, uses no decision IDs, and is a single line.
    The `detail` is passed through `_one_cause`, so it holds no newline.
- **TC-13 (AC12, FR12)**: owner overrides.
  - After an agent-close-eligible state, an owner waiver closes the phase as a waiver.
  - An owner Re-review opens round 4. The old close no longer applies, and round 4 is
    at the limit again.
  - A clean round at the limit (every lens `no findings`) answers `not-at-limit` and
    keeps today's post-round refusal.
- **TC-14 (AC13, FR13)**: a v2.1 `f-` at the limit answers `not-at-limit`, so today's
  refusals stand.
- **TC-15 (AC14, FR14)**: `i-maintenance.md` holds each of the four inversion
  conditions, with its measure, data source, threshold and next check date. A
  `BACKLOG.md` entry carries the date. This is checked by a test that reads both files.
- **TC-16 (AC15, AC20, FR15, FR16)**: doc checks.
  - A test greps the FR15 files. The rule's conditions appear only in the glossary
    `round limit` entry. Each listed file links to the glossary. The raise criterion
    appears only in the glossary `flag` entry, and the five skills' Step 8a and the
    POD link to it.
  - The FR15 sweep's hits are recorded in f-.
- **TC-17 (AC17, NFR3)**: `t/limit-decision-agreement.t` runs every TC-6 and TC-7
  condition, and the AC17-relevant TC-5 conditions, through all four readers.
  - It asserts one answer per condition, steps 8–9 aside.
  - It asserts one-line `detail` on every `owner` answer.
- **TC-18 (AC18, NFR4)**: the `--waive` and `--re-review` routes still prompt (the
  existing tests pass). No agent route (flags, preserve, control, checkpoint) writes an
  owner record.
- **TC-19 (AC19, NFR5)**: Task 304's committed records parse, and `cwf-manage validate`
  passes over them unchanged. Their rounds, which have no `limit` line, are not
  examined by the D8 check.
- **TC-20 (c- D5, no-limit round)**: a round with no `limit` line compares with the
  current `round_limit`. Below the limit it gives `not-at-limit`; at the limit it gives
  `owner` (step 2). `third_round_refusal` still stops the run boundary at the same
  count.

### Non-Functional Test Cases
- **Performance**: none required (b- omits NFR1). The status walk spawns no git: the
  TC-11 fixture asserts that the walk runs with git absent from `PATH`.
- **Security**:
  - TC-3: reviewer text cannot supply a drop reason.
  - TC-5: every security case is enforced.
  - TC-8: integrity fail-closed, including symlinks and manifest edits.
  - TC-18: the owner routes are unchanged.
  - A `note agent-closed` line with a hostile path goes through the existing scrub.
    This is the existing scrub test, extended.
- **Usability**: TC-12; each refusal message names the next command (TC-3 to TC-7
  assert the text).
- **Reliability**: the TC-7 NFR5 cases, the TC-8 failures, and TC-19.

## Test Environment
### Setup Requirements
- Temporary git repos via `File::Temp` and `CWFTest::Fixtures`, following
  `t/v22-rounds.t` and `t/closure-gate.t`. No network and no real task directories.
  TC-19 reads the committed Task 304 directory read-only.
- The character-device case (TC-8) cannot be created without root. The `lstat`
  classification is therefore a pure function of the mode, and is unit-tested with the
  `Fcntl` `S_IFCHR`, `S_IFIFO`, `S_IFDIR` and `S_IFLNK` constants. The integration
  cases cover regular, missing and symlink files on disk.
- Core Perl only.

### Automation
- `prove -rQ t/`, run in the background during g-.
- `cwf-manage validate` after each f- step, as d- Step 7 requires.

## Validation Criteria
- [ ] Every TC passes, and every AC1–AC20 maps to at least one passing TC.
- [ ] `prove -rQ t/` is green. Any changed existing test is named in g- with its reason.
- [ ] `cwf-manage validate` passes, including over Task 304's records.
- [ ] Hash entries match for every edited tracked file.
- [ ] Any skipped case is recorded in g- with its reason.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
14 of 20 cases full, 4 partial, TC-15 passed in i-, TC-9 found a defect.

## Lessons Learned
Version-gated fixtures must set every phase file.
