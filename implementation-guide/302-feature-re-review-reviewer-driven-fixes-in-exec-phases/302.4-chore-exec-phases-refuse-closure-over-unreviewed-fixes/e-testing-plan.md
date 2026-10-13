# Exec phases refuse closure over unreviewed fixes - Testing Plan
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Template Version**: 2.1
- **Review Anchor**: 5b02acd8bc966bb27a541e3043c296457327fa8c

## Goal
Define test strategy and validation approach for Exec phases refuse closure over unreviewed fixes.

## Test Strategy
### Test Levels
- **Unit (pure)**:
  - `review_record_masked` (strict forms);
  - `latest_end` gate mode;
  - the resolutions and owner-record grammars and transitions;
  - `finding_resolution_refusal`, `third_round_refusal`;
  - `closure_refusal`'s clauses against a **stub probe**;
  - the `ReportPreserve` staged-versus-disk comparison;
  - `control`'s routing table.

  All are driven from constructed records, with no live review.
- **Integration (scratch repo, `t/lib/CWFTest/Fixtures.pm`)**:
  - `capture_cmd` / `capture_git` and the lifted `stage`;
  - `security-review-changeset --probe` and its third-round stop;
  - `cwf-record-code-review-disposition --round`;
  - `cwf-record-finding-resolution`;
  - `plan-mechanical-check`'s stop;
  - both closure entry points (`cwf-set-status`, `cwf-checkpoint-commit`), with exit 4;
  - `cwf-claude-settings-merge`'s generated grants.
- **System (live)**:
  - this subtask's own `f-`: an edit after the round → refused → fix round → closes;
  - its `g-`, in a fresh session after the owner's settings merge, closes through finding
    resolution (`d-` Step 8).

### Test Coverage Targets
- Every parent `e-` § 302.4 case, every `d-` Step 1–6 case, and every refusal class and
  `route` value has a test.
- `control`: **every combination** of its inputs has a row in the routing table, and an
  unlisted combination fails the test (owner decision after `d-` round 9).
- Each refusal has a passing twin, so "always refuses" cannot pass: round → record →
  checkpoint closes (TC-4.4), and a clean second round closes without a question.
- Regression: 302.1–302.3's tests (`t/latest-end.t`, `t/security-review-changeset.t`,
  `t/review-report-preserve.t`, `t/closure-gate.t`) stay green. The edits allowed are
  TC-3.3's revision (the gate mark) and TC-2.12 goldens only where a fixture line breaks the
  strict forms.

## Test Cases
### Functional Test Cases
**Parent cases, owned there** (parent `e-` § 302.4, not copied): TC-4.1–4.25. They cover:
- the post-round edit refuses, and a fix round or a waiver clears it;
- recording alone closes, and a non-record edit refuses;
- the excluded stub; the index side; unusable and pre-design rounds; a partial round;
- the over-cap fix round; probe failure; the six explain bodies;
- the `d-` gate; finding resolution; the third-round stop;
- owner-route and judgement-helper security, `control`, the generated grants, and
  uncorroborated reports.

Each asserts the class from `closure_refusal` **and** exit 4 from both entry points.

**This subtask's own** (`d-` Decisions 1–4, "Decided here", Steps 1–6):

- **TC-L1 — `capture_cmd` and `stage`** (Step 1)
  - **Given** `capture_cmd` and `capture_git`, then the lifted `stage`
  - **When** each runs a child
  - **Then**:
    - the existing `capture_git` tests pass unchanged;
    - `unset` and `chdir` act in the child only;
    - a `GIT_CONFIG_KEY_0`/`VALUE_0` pair is scrubbed on both paths;
    - an explicit `env` entry still sets a name back;
    - a status from a signal decodes to `-2`;
    - `stage` sees a `git add` lock message through `merge`, retries once, and confirms
      with `ls-files -z`;
    - the `review-report-preserve` tests pass unchanged.
- **TC-L2 — mask strictness** (Decision 2)
  - **Given** each of `**Status**:`, `Summary:`, the qualifier and `Report:`, in strict form
    and not in it: over the cap, a fence, `<!--`, an invalid status, a free-text `Report:`
    prefix, multi-byte text at 500 octets
  - **When** the file is masked
  - **Then** the strict form is deleted, and every other form stays and changes the hash.
- **TC-L3 — gate mark and shared builder** (Decided here; Step 3)
  - a `g-` round narrowed from `f-`'s end is the gate's tip (TC-3.3 revised);
  - step 0's 302.3 cases pass through the shared builder;
  - a `--round` waiver of a partial `f-` round feeds `g-`'s mark;
  - over-cap waive → round → `--round` waive keeps the chain;
  - a superseded round waiver whose round record changed is unusable.
- **TC-L4 — the probe** (Decision 1; Step 3)
  - **Given** a scratch repo with a recorded round
  - **When** `--probe` runs
  - **Then**:
    - its output follows the grammar;
    - FR4 holds: index and worktree unchanged, no `.out`, marker or ref, and its own private
      index;
    - a reviewed but unstaged edit counts 0 on the index side;
    - an inherited `GIT_WORK_TREE` is ignored;
    - `BACKLOG.md`:
      - a finding's new entry, staged, counts 0;
      - an edit to a pre-existing flagged entry counts;
      - a stray heading or unclosed fence counts;
      - the round trip compares equal;
    - reports:
      - filling `# Author Response` leaves the round usable, multi-byte text included;
      - an edit to the body before or after a heading, a boundary deletion, or a second
        anchor in the body makes it unusable;
      - a staged blob with no header is unusable.
- **TC-L5 — gate clauses** (Step 4), against a stub probe:
  - clause order D-E/D-I then D-J;
  - a relative helper path is refused;
  - a Waived record clears `post-round-probe-failed` and `round-not-terminal`;
  - `cwf-set-status` run from outside the repo;
  - D-I `enumeration-failed` → `round-end-unusable`;
  - a present, non-verifying `resolutions` file → refusal naming its cause;
  - each `route` (`flag`, `owner`, `fix`) and its explain body.
- **TC-L6 — owner routes and the judgement helper** (Decisions 3–4; Step 5)
  - **Given** the latest round
  - **When** `--waive --round` / `--re-review --round` / the helper record
  - **Then**:
    - the waiver's ends are looked up, never copied;
    - a malformed key, another letter's round, or a stale digest makes the waiver
      unusable;
    - Re-review may name an unusable newest directory;
    - the Decision 4 transitions hold;
    - the helper refuses to replace a `raised` line and refuses to rewrite a non-verifying
      file;
    - a `backlog` flag stages `BACKLOG.md`.
- **TC-L7 — third-round stop and `control`** (Step 6)
  - **Third-round stop**:
    - a usable round, then an unusable directory, then Re-review → the stop clears;
    - a failed count exits 4 and opens no round, in both helpers.
  - **`control` routing table**, every combination of:
    - the D-J result: none, `round-not-terminal`, or `finding-unresolved` with each `route`;
    - the owner record: none, Waived or Re-review;
    - the `third_round_refusal` result: pass, needs-owner or failed;
    - a `die` or unreadable record;
    - no round yet.

    Named rows:
    - a clean second round asks nothing;
    - `applied` + `raised` with the fix already edited → owner-choice;
    - no round → today's output, exactly;
    - every row prints exactly two lines.

### Non-Functional Test Cases
- **Performance (parent NFR1)**:
  - the gate spawns one probe;
  - `finding_resolution_refusal` reads one `resolutions` file and one `BACKLOG.md`.
- **Security (parent NFR4)**:
  - TC-4.21/4.22/4.24: `--round` is refused with `--halt`, and the owner routes are
    unseeded;
  - TC-L1: the scrub is kept;
  - TC-L4: the probe's environment, and anchors that cannot be moved;
  - TC-L6: a `raised` flag is sticky, and keys are resolved only for their own phase.
- **Usability (parent NFR2)**:
  - TC-4.15 and TC-L5: every class names its phase, reason and route, in plain words;
  - the `post-round-probe-failed` body tells the agent to wait for the owner.
- **Reliability (parent NFR5)**:
  - every failure mode refuses or asks; none passes.
  - The passing twins above prove the gates can open.

## Test Environment
### Setup Requirements
- Scratch repositories through `t/lib/CWFTest/Fixtures.pm`; no real task tree is read from
  `t/`.
- A stub probe (a script whose exit code, signal and stdout each test sets), selected via the
  package-variable override with `local`.

### Automation
- `prove -rQ t/`; one new file, `t/cwf-record-finding-resolution.t`, and the existing files
  named in `d-` § Supporting Changes.
- Live: `d-` Step 8, recorded in `f-` and `g-`.

## Validation Criteria
- [ ] Parent TC-4.1–4.25 and TC-L1–L7 pass; `prove -rQ t/` green.
- [ ] The `control` routing table covers every combination, with none unlisted.
- [ ] `cwf-manage validate` OK; no sha256 drift.
- [ ] Live: an edit after the round is refused in `f-` and a fix round clears it; `g-` closes
      through finding resolution in a fresh session.

## Decomposition Check
No signals beyond `a-`'s; the cases follow `d-`'s steps one to one.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every case passes (see `g-`). TC-4.13 is covered by composition only.

## Lessons Learned
Citing the parent's cases "by reference" hid four with no end-to-end test. Map every referenced case to a test at `e-`.
