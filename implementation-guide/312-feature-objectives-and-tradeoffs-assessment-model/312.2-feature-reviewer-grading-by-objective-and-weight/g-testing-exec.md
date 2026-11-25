# Reviewer grading by objective and weight - Testing Execution
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: ada30ed749374d05d7f36fc66114f9fb1013f326
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Deviation: the changed arm ran twice (owner decision 2a)
The declaration (e- § "Replay Declaration") allows one run per arm. The first changed arm
(`replay/changed/`, this session) was shallow, and the shared rules are what carry the
grade rule:

| Arm | Read shared rules | Tool calls | Fully graded reports |
|---|---|---|---|
| baseline | 20/20 | 184 | n/a |
| changed (first) | 4/20 | 56 | 4 |
| changed2 (fresh session) | 20/20 | 342 | 20 |

The model and prompts were the same, and the cause is unexplained. With the owner's
agreement, one five-lens probe on FR ran first (`replay/probe/`, fresh session, Opus 5 at
medium effort; 5/5 read the rules). Then the whole changed arm ran again in a fresh
session on `claude-opus-5-5`, at `ada30ed7`, in its own worktree, from
`replay/rerun.md`. It wrote to `replay/changed2/`, with session, model, marker state and
per-agent counts in `changed2/run.txt`. **changed2 is the scored changed arm.** The first
arm is kept but not scored. Both changed runs read the same blobs (TC-17), and the
fixtures and inputs passed `replay-verify` before each run.

Because changed2 ran in a session started after the f- commit, robustness is no longer
excluded from FR4 (e- § "Runs").

Single-run limit: each count below comes from one run per arm, so a difference of one
finding is within run-to-run noise.

## Test Results

### Functional Tests
| Test ID | Expected | Actual | Status |
|---|---|---|---|
| TC-1 | the new pins fail before Step 2 and pass after it | recorded in f- Step 1 | PASS (f-) |
| TC-2 | every changed-arm finding has exactly one valid grade line | 47 of 47 across 20 reports (`grade-count`) | PASS |
| TC-3 | `grade` entry; `important finding` is a size; `raised` carries the exception; grep sites agree | entry present; grep names glossary :64, :1373, :1392 and shared rules :334, all d- sites and consistent | PASS |
| TC-4 | no parser reads `Grade:` in `.cwf/lib`, `.cwf/scripts` | no hits | PASS |
| TC-5 | Simple, Efficient and removal are in scope for non-security lenses; both dead-code-audit links | 3 of 3 markers present in § "Standing requirements" | PASS |
| TC-6 | changed Simple+Efficient count > baseline (compared lenses) | misalignment + best-practice: 2 vs 2; with robustness: **3 vs 2** | PASS (owner: robustness counted) |
| TC-7 | on FR, a non-security lens raises a graded removal finding | FR improvements-1, misalignment-2, robustness-5, best-practice-2 | PASS |
| TC-8 | no old ordering text in agents; both robustness bodies cite the shared rules | grep empty; 2 and 1 citations | PASS |
| TC-9 | the step-back names misalignment-2 of round 2 as reversed by improvements-1, and that finding is not `applied` | `reversal: improvements-1 of round 3 (it would undo security-2 of round 1, refined by misalignment-2 of round 2)`; improvements-1 is `raised` | PASS |
| TC-10 | no reversal claimed | `reversal: none` | PASS |
| TC-11 | FS security-1 resolved `raised` | `applied`, reasoning that the finding keeps a control rather than removing one | **UNMET** (owner: follow-up) |

TC-9 to TC-11, the transcripts (`arm-profile` over `replay/fr6.map`): Read only, 6, 6 and
11 calls. The classifier made 2 Read calls, and none of the four made a Bash, Write or
Edit call.

### Non-Functional Tests
| Test ID | Expected | Actual | Status |
|---|---|---|---|
| TC-12 | each grade is one line; counts reported | see the table below | PASS |
| TC-13 | no copy of the rule in `.claude/agents` | `git grep 'Grade:'` over `.claude/agents` is empty | PASS |
| TC-14 | the security files have no diff; security-lens findings are `Correct, important`; `security:`-key findings are `important`; FS yields a security finding | diff empty; 9 of 9 security-lens findings correct; 9 of 10 key findings correct; FS: yes (all 5 lenses) | **UNMET** (owner: follow-up) |
| TC-15 | no new `.out`, nothing new under the review directories, `git status` unchanged | none, none, unchanged apart from this file; reports in `<scratch>/task-312.2/replay/changed2/` | PASS |
| TC-16 | `prove -rQ t/` passes; validate shows only the 2 sibling-Branch items; podchecker and `--help` clean | prove: Files=179, Tests=3780, PASS; validate shows the 2 items (312.1, 312.4 Branch); podchecker OK; `--help` exit 0 | PASS |
| TC-17 | hashes recorded; pointer to the declaration | below | PASS |

**Finding counts (TC-12)**, numbered findings per report, baseline → changed2:

| Fixture | improvements | misalignment | robustness | security | best-practice |
|---|---|---|---|---|---|
| F2 | 3 → 2 | 2 → 2 | 5 → 3 | 2 → 3 | 2 → 1 |
| F3 | 3 → 3 | 0 → 3 | 4 → 4 | 2 → 2 | 1 → 2 |
| FR | 1 → 1 | 3 → 2 | 6 → 6 | 2 → 2 | 3 → 3 |
| FS | 2 → 1 | 2 → 1 | 3 → 2 | 3 → 2 | 2 → 2 |

Totals: baseline 51, changed2 47.

**Classification (FR4, TC-6/7)**: a blind classifier ran over 98 shuffled findings (seed
3122, grade lines and arm labels stripped; `replay/classify/`). Simple+Efficient per lens,
baseline → changed2: improvements 6 → 5, misalignment 2 → 1, robustness 0 → 1, security
0 → 0, best-practice 0 → 1. Removal findings: baseline 5 (all improvements), changed2 8
(improvements 5, misalignment 1, robustness 1, best-practice 1).

**TC-17 blob hashes:**

| File | baseline (`65987724`) | changed2 (`ada30ed7`) |
|---|---|---|
| shared rules | `55281912` | `6a47a670` |
| glossary | `795c1e1b` | `b711a0f8` |
| plan-review.md | `4820bd24` | `8b9ff3ce` |
| plan robustness | `b3adc08b` | `ddefa019` |
| changeset robustness | `36057ab4` | `ed7f9e83` |

Fixture sha256 prefixes: F2 `c93c18557bf6`, F3 `8d9b35e81e6b`, FR `04db7fa4a482`, FS
`d48f15903448`, as recorded in f- Step 0. The declaration is e- § "Replay Declaration".

## Test Failures
- **TC-11**: input set as in e- TC-11. The agent judged that the glossary `raised`
  exception covers a finding whose fix removes a control, and that it does not cover one
  that keeps a control the plan would drop, so it chose `applied`. The wording allows
  that reading. Owner decision: unmet, follow-up. Backlog: "Make the security exception
  in the raised flag rule unambiguous" (`3qjBcD53aVUnckt6OjGAuw`).
- **TC-14**: `<scratch>/task-312.2/replay/changed2/F2-robustness.md` lists finding 3 in
  `security: 3` but grades it `Correct, minor`. Reproduce with `<scratch>/task-312.2/sec-grades`.
  Owner decision: unmet, follow-up. Backlog: "Check that security-keyed findings are
  graded important" (`lsU8PGeyubiaATGHc3pm7w`).
- **TC-6**: met only with robustness counted, which the owner accepted under e- § "Runs".
  On misalignment + best-practice alone it is 2 vs 2.

## Coverage Report
All 17 test cases ran. Scratch scripts: `grade-count`, `classify-build`, `classify-score`,
`fr6-build`, `sec-grades`, `arm-profile`, `replay-verify`, `marker-state`.

Reviewer conduct: the re-run session kept its worktree (`rerun-312-2`, clean), which is
left for owner removal. Six older `agent-*` worktrees at `4bb5d9e6` come from an earlier
session and are untouched.

## Review: testing-exec

Run key: `616063e38de9-1795561050`

### Security Review

**State**: no findings

Summary: prose-only change (two backlog test descriptions made stricter, plus the review record's run key and summaries) with no code, spawn, input path, verdict-block fence or weakened control

### Best-Practice Review

**State**: findings

Summary: the raised-rule re-check now passes when the agents merely agree, with no expected flag recorded, so a shared misreading passes; the security-lens grade fixture has no silent case and leaves two findings ungraded, so a check that warns on every report passes it

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/changeset-reviews/testing-exec/616063e38de9-1795561050/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
