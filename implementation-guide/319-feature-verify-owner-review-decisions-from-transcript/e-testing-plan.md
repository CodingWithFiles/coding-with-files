# Verify owner review decisions from transcript - Testing Plan
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Review Anchor**: 850b3ed961507ef20ff9e85eadf4c611c3e2ad92

## Goal
Prove that an owner decision records from the question dialog only when the owner picked
the bound option in this session, that every other case refuses and records nothing, and
that the owner route still works for the owner alone, up to the residuals the plans name.

## Test Strategy
### Test Levels
- **Unit** (`prove`): `CWF::OwnerDialog` against fixture transcripts; `denies_trusted`;
  the TrustFiles rules; the TaskState path line; `is_answered`, `shell_quote`,
  `registered_matcher` and the id patterns in their new homes.
- **Integration** (`prove`): the recorder run as a process with a fixture home (the
  `HOME_OF` seam), fixture settings files and a fixture transcript, checking exit code,
  the one stderr/stdout line, and the record written or not written.
- **System** (g-, owner present): the seeded denies refuse a Write by attempt in a fresh
  session; a real dialog decision records on the task branch.
- **Acceptance**: each b- AC maps to the cases below; the AC is met when its cases pass.

### Test Coverage Targets
- **Refusal set**: every FR2/FR3/FR6/FR8 refusal has its own fixture test (NFR3: this set
  is the gate, not a percentage).
- **Relied-on fields**: each transcript field the verifier or the stop hook reads has a
  renamed and a mistyped fixture that fails a test.
- **Regression**: the full suite (`prove -rQ -j16 t/`) passes; existing owner-route and
  pre-task record tests pass with only the `--owner-route` flag added.

## Test Cases
### Functional Test Cases
Fixtures are small JSONL files built from real record shapes with synthetic text
(`t/fixtures/owner-dialog/`). "Refuses" means: exit 5 (or 6 where stated), one stderr
line naming the kind and the owner route, no transcript text in output, phase file and
records unchanged.

- **TC-1 Dialog records (AC1)**
  - **Given**: a fixture where the latest bound ask on the active chain has the owner's
    label answer, controls present.
  - **When**: `--dialog` runs for that round (and, separately, for a window decision).
  - **Then**: exit 0, one stdout line; record carries `path dialog session <uuid> call
    <id>`; a waive/defer with no `--reason` gets the fixed reason.
- **TC-2 Not the owner's choice (AC2)**: one test each refuses — pre-filled `answers` in
  the input; answer in Bash output only; sidechain ask; other round's run key; other
  window; other task; changed question text, label or description; two questions;
  multi-select; label naming a different decision.
- **TC-3 Location (AC2, FR8)**: one test each refuses — session id malformed, with
  traversal, unset or empty; `HOME` unset or not the password-database home;
  `CLAUDE_CONFIG_DIR` resolving elsewhere; zero or two matching files; symlinked
  `~/.claude`, `projects`, project directory or file; FIFO; file not owned by the user.
  A `CLAUDE_CONFIG_DIR` resolving to `<home>/.claude` is accepted.
- **TC-4 Free text (AC3)**: an "Other" answer refuses, names the owner route, and the
  free text appears in neither stdout nor stderr.
- **TC-5 Owner route (AC4)**:
  - The recorder with `--owner-route` records `path owner-route` (owner run).
  - `--waive`/`--re-review`/`--defer` without `--owner-route` exit with usage.
  - TrustFiles denies an agent Bash call with `--owner-route`, `-owner-route`,
    `+owner-route`, `--owner-"route"`, and under `script -c`.
  - `sh some-copy.sh` is allowed: asserts the named residual is exactly that.
  - Staging on exit 5: `owner-route-<key>.sh` written 0600 only when the script denies
    are present, refuses any argument but a route, arguments quoted; inline command
    printed otherwise.
- **TC-6 Fail closed (AC5)**: one test each refuses — missing transcript; unreadable;
  no matching question (exit 6); timed out (`afkTimeoutMs`); errored result; declined
  (no result); renamed relied-on field; mistyped relied-on field; `tool_use` id with a
  newline or a code fence. Does **not** refuse: an unknown record type; a truncated last
  line.
- **TC-7 Record path line (AC6)**: each form renders and verifies; digest covers the line;
  stripping it without recomputing the digest fails; a malformed `path ` line is
  unverified; a pre-task record still verifies and clears its gate; a dialog record
  clears its gate after its transcript is deleted.
- **TC-8 Active chain (AC7)**: re-ask, latest decides; answer on a rewound branch ignored;
  answered then timed-out re-ask records nothing; an answer not on the chain ending at
  the verifier's call ignored; trailing PreToolUse attachment skipped when finding the
  leaf; ask before a compaction boundary still found.
- **TC-9 Controls (AC8)**: `--dialog` refuses with sandbox off; a transcript deny
  missing; settings unreadable or malformed (sub-kind names the file); hook matcher
  `undef` or `Write` (refuse) versus `''`, `Bash`, `Bash|Write` (accept). Each repair line
  says to start a new session after the merge. TrustFiles denies agent Bash naming the
  transcript in every home spelling, `$CLAUDE_CONFIG_DIR/projects`,
  `${CLAUDE_CONFIG_DIR}/projects`, quoted or not, and `memory/../`.
- **TC-10 Arguments and question (AC9)**: `--question` prints the exact JSON per decision
  kind with fixed labels; `--question`/`--dialog` refuse each route flag and each other.
  The five SKILLs, `plan-review.md` and `checkpoint-commit.md` point at "Putting an owner
  choice", which says: ask, re-ask once on exit 6, otherwise name the owner route and
  stop. The seven TaskState refusal texts and `sandboxing.md` no longer print a route
  command; a grep for the three route flags finds no other printed form.
- **TC-11 Settings merge**: both deny lists seeded once and idempotently; `--dialog` and
  `--question` grants written; `--halt`, `--dialog`, `--question` grants pruned when the
  helper is gone and kept when present.
- **TC-12 No behaviour change in moved helpers**: `acceptance_ledger_trusted` ledger
  cases, the stop hook's unrecognised/unanswered cases, `cwf-apply-artefacts` quoting,
  ActiveHours and `pretooluse-bash-tool-check --check` tests pass unchanged.

### Non-Functional Test Cases
- **Performance (AC10, NFR1)**: one-off in g-: time `--dialog` against a 100 MB
  transcript (a real long session or a generated file); under 3 s; recorded in g-, not a
  suite gate.
- **Security (NFR4)**: TC-2, TC-3, TC-5, TC-9; plus a check that no test output or record
  holds fixture free text (TC-4) and `cwf-manage validate` is clean.
- **Usability (NFR2)**: every refusal test asserts one stderr line, non-zero exit, no CwF
  internal names; success asserts one stdout line, exit 0.
- **Reliability (NFR5)**: TC-7 pre-task records; every refusal test asserts the phase
  file and record directory are byte-identical before and after.

## Test Environment
### Setup Requirements
- Fixture home per test (temp dir) through the `HOME_OF` seam; fixture
  `.claude/settings*.json`; fixtures created at 0600 and owned by the test user.
- No test reads the real `~/.claude/projects`.

### Automation
- `prove -rQ -j16 t/` in the background; new `t/owner-dialog.t` plus the extended files
  named in d- Supporting Changes.
- `cwf-manage validate` after the hash refresh.

### Owner steps in g- (on the task branch, fresh session after the settings merge)
- Write to a `~/.claude/projects/<key>/x.jsonl` path and to a staged `owner-route-*.sh`
  refused; NotebookEdit coverage recorded (d- Step 8).
- AC1 live: the owner taps waive or re-review in a real dialog and the record lands.
- AC10 timing.

## Validation Criteria
- [ ] TC-1 to TC-12 pass in the full suite
- [ ] Every FR2/FR3/FR6/FR8 refusal has its own test (NFR3)
- [ ] AC10 measured under 3 s
- [ ] Live deny and live dialog owner steps done and recorded in g-
- [ ] `cwf-manage validate` clean; regression suite green

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All cases executed in g-; AC10 failed its worst case first (28.75 s) and passed after the fix (0.03 s). `not-owned` stays untested (needs a second uid).

## Lessons Learned
The AC10 timing case was planned as one measurement; it should have named the worst case (ask early, long session after) explicitly.
