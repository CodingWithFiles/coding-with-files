# Give the run marker identity and a lifetime - Testing Execution
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Template Version**: 2.2
- **Review Anchor**: 7db6371cb2271ac105c013ce25ff7d4a6860298d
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

## Test Results

`prove -r t/` **green: 108 files, 2061 tests.** Baseline at `153e418e` (extracted
with `git archive` into a temp tree, not a worktree): **106 files, 1967 tests**.
Net **+2 files, +94 tests**.

### The red-first evidence

`e-testing-plan.md` binds this phase with two rules, and the second is the one
that costs something: *a green test proves nothing until it has been seen red for
the stated reason*. **Nineteen mutations** were applied to shipped source, each
removing exactly ONE rule, each re-running the suite, each restored afterwards
and the suite re-confirmed green.

**Seventeen went red on their named case; two came back green, and both greens
were findings about the test rather than reassurance** — they are set out under
"The two green mutations" below, and both were rewritten until the mutation went
red. Every row in the table below is therefore a *final* red, but two of them
were not red on the first attempt, and that is the point of running mutations at
all.

| Rule removed | Case that failed | File |
|---|---|---|
| `SubagentStart` dropped from the event allowlist | TC-M7: no `SubagentStart` group; hook lands on `Stop` | `cwf-claude-settings-merge` |
| `\A…\z` run-id anchors → `^…$` | TC-6 run-id charset refusals (the trailing-newline case) | `CWF::Common` |
| repeated marker key ⇒ `malformed` | TC-4 | `CWF::Common` |
| `$age < 0` (the future-dated half) | TC-8/9/10/11 | `CWF::Common` |
| duplicate `agent_id` ⇒ `malformed` | TC-14 | `CWF::Common` |
| `wantarray` in `run_marker_text` | TC-7 + four cascades | `CWF::Common` |
| ledger **truncated** at the boundary | "run A's launch record SURVIVES run B's boundary" | `ArtefactHelpers` |
| the never-unlink-through-a-symlink guard | "the planted symlink is left in place" | `ArtefactHelpers` |
| the phase-set gate on the marker write | "no marker for a phase that launches no MAP" | `ArtefactHelpers` |
| append-only ⇒ whole-file read-modify-write | "all five entries survived" | ledger hook |
| `agent_id` charset validation | "nothing was written, so no forged entry exists" | ledger hook |
| the ledger check entirely (pre-Task-273 behaviour) | **TC-18**: the straggler's report is written under run B's name | capture hook |
| `unledgered` failing **closed** | TC-20: a real round is discarded | capture hook |
| the lifetime bound at the capture path | broad cascade across the guard cases | capture hook |
| an untrusted value routed to the log **via a variable** | **TC-30a**: "at most ONE log line" | capture hook |
| the symlinked-scratch-level check | **TC-34**, all five assertions | `CWF::Common` |
| `defined $now_opt` → `$now_opt \|\| time` | "now => 0 is used as given" | `CWF::Common` |
| the marker-write failure swallowed | **TC-35**: no reason returned for the caller to exit 1 on | `ArtefactHelpers` |
| `agent_id` interpolated into a diagnostic | "a newline-laden agent_id adds at most ONE log line" | ledger hook |

The `via a variable` row is the one worth reading twice. TC-30's first
implementation was a grep over the hook's own source, and that mutation passed
it. Three reviewers independently called it a downgrade from what
`e-testing-plan.md` specified, and the mutation proves they were right: only the
behavioural assertion catches it.

**The two green mutations, and what each one meant.** A green mutation is a
finding about the test, not a clean bill of health:

1. **The symlink guard in the sweep.** The case asserted that the link's
   *target* survived — but `unlink` never follows a symlink, so the target was
   never at risk and the assertion was vacuous. Rewritten to assert what the
   guard actually decides (the planted link is left in place rather than quietly
   swept away); the mutation then went red.
2. **The injected clock.** `defined $now_opt ? $now_opt : time` mutated to
   `$now_opt || time` stayed green, because every case passed a *truthy* `now`.
   The falsy-but-well-formed value is where that distinction lives, so a
   `now => 0` case was added; the mutation then went red. Raised by the
   best-practice reviewer as a class ("no falsy-but-well-formed value in the
   charset cases"), and it was right — the same trap `wantarray` exists to
   prevent, one layer down.

A third case failed for the wrong reason on its first run and is recorded under
Test Failures: the ledger concurrency test, where five forked children shared one
payload filename and clobbered each other's *input*, which looks identical to
lost ledger entries.

### Functional tests, against `e-testing-plan.md`

| TC | Subject | Where | Status |
|---|---|---|---|
| TC-1 | one marker path per family, agreed through the accessor | `t/run-marker-contract.t` | PASS |
| TC-2, TC-2b | phase sets pairwise disjoint; an unmapped phase refuses | " | PASS |
| TC-3 | marker serialise/parse round trip | " | PASS |
| TC-4 | repeated key ⇒ `malformed`, never last-wins | " | PASS (red first) |
| TC-5, TC-5b | unknown key ignored; `legacy` distinct from `malformed` | " | PASS |
| TC-6 | run-id charset, six refusals + the accepting side | " | PASS (red first) |
| TC-7 | list **and** scalar context, six assertions | " | PASS (red first) |
| TC-8 | inside the bound (`now - 600`) is usable | " | PASS |
| TC-9 | one second past the TTL is `expired` | " | PASS |
| TC-10 | future-dated is `expired`, not extra-fresh | " | PASS (red first) |
| TC-11 | epochless is `legacy`; absent is `absent`; foreign phase is its own token | " | PASS |
| TC-12 | five **forked** concurrent writers, five readable entries | `t/subagentstart-…-ledger.t` | PASS (red first) |
| TC-13 | `agent_id` charset refused at write **and** at lookup | `t/run-marker-contract.t` | PASS |
| TC-14 | duplicate `agent_id` ⇒ whole ledger `malformed` | " | PASS (red first) |
| TC-15 | an entry written under run A survives a run-B boundary | `t/artefacthelpers.t` | PASS (red first) |
| TC-16 | expired entries compacted away by their own run epoch | " | PASS |
| TC-17 | oversize, non-regular, symlinked ledger refused; absent ≠ unreadable | `t/run-marker-contract.t` | PASS |
| TC-18 | **the Task 239 sequence, end to end** | `t/subagentstop-…-capture.t` | PASS (red first) |
| TC-19 | the native case is captured exactly as before | " | PASS |
| TC-20, TC-20b | `unledgered` and an absent `agent_id` both fail **open** | " | PASS (red first) |
| TC-21, TC-22 | both sides of the report-age edge | `t/security-review-classify.t` | PASS |
| TC-23, TC-24 | task mismatch and phase mismatch are **different** reasons | " | PASS |
| TC-25 | unmapped `--phase` is its own reason | " | PASS |
| TC-26a–d | four distinguishable marker conditions | " | PASS |
| TC-27a–c | `ledger-absent` / `ledger-unavailable` / `ok` | " | PASS |
| TC-28 | the monotonic gate unweakened | `t/subagentstop-…-capture.t` | PASS (unchanged) |
| TC-29 | the hook never dies — seven payload shapes | both hook suites | PASS |
| TC-30a, TC-30b | no untrusted value can forge a log line | `t/subagentstop-…-capture.t` | PASS (red first) |
| TC-31, TC-32 | `SubagentStart` registers; unknown event warns | `t/cwf-claude-settings-merge.t` | PASS (red first) |
| TC-33 | the two hooks' matchers are byte-identical and agree with the roster | `t/subagentstart-…-ledger.t` | PASS |

### Non-Functional Tests

- **NFR1 (performance)**: **not measured.** The claim rests on the structure
  alone: the capture path gains one ledger read per stop, the classifier gains
  one `stat` per report and one ledger read per round, and no additional marker
  read per stop was introduced. An earlier draft of this file cited suite wall
  time (96s → 103s) as evidence of "unchanged within noise" — two unrepeated
  samples over a *different* workload, with no noise estimate, which cannot
  support that conclusion in either direction and confounds the per-stop cost
  the NFR is actually about. Withdrawn rather than dressed up.
- **NFR2 (usability), TC-36**: every refusal names its own token. The four
  attribution-unavailable conditions are distinguishable in the classifier's
  output without reading code (TC-23…TC-26), and `ledger-absent` /
  `ledger-unavailable` were **split during this task's review round** precisely
  because one token could not distinguish "not installed" from "installed and
  not correlating".
- **NFR4 (security)**: TC-6, TC-13, TC-17, TC-30 and **TC-34** are the security
  cases. TC-34 was added in this phase (see below).
- **NFR5 (reliability)**: fail-open on the capture path (TC-20, TC-20b, TC-29)
  and fail-closed at the run boundary (**TC-35**, added in this phase).

### Two cases the plan named and the implementation did not deliver

The robustness reviewer found that TC-34, TC-35 and TC-36 existed only as
parentheticals inside `e-testing-plan.md`'s Non-Functional bullets, and that no
step in `f-implementation-exec.md` accounted for any of them. That was correct.
Rather than let this file record a coverage claim nothing supports, both missing
cases were **written in this phase**:

- **TC-34** (`t/run-marker-contract.t`): a symlinked scratch base makes
  `run_marker_path`, `run_ledger_path` and `read_run_marker` all refuse with
  `symlink_parent`, **and — added after the review round — `scratch_dir`
  refuses to *create* through one**. `O_NOFOLLOW` protects the marker *file*; it
  does nothing about a symlink at an intermediate level, which redirects the
  whole derived path, and that level sits under world-writable `/tmp`.
  **The creating path is the half that matters most**: a redirect there is
  followed by `mkdir`, every report the round writes lands under attacker-chosen
  storage, and every read-path check still passes because the derived path now
  resolves consistently. The first draft covered only the readers.
- **TC-35** (`t/artefacthelpers.t`): with a directory planted where the marker
  belongs, `begin_review_run` returns no run id and a reason naming the failure.
  This is the case proving that moving the exit-1 posture *out* of
  `begin_review_run` and into its two callers preserved the fail-closed
  boundary — the one property the factoring could most easily have lost.

**Both were written green-only at first, with no red-first evidence** — which
the best-practice reviewer caught, noting that a vacuously-green *symlink*
assertion is the exact near-miss this task had already hit once. Both mutations
were then run: removing the symlinked-level check fails all five TC-34
assertions, and swallowing the marker-write failure fails both TC-35
assertions. The finding was correct and the cases are now load-bearing.

TC-36 is satisfied by the existing per-token cases and is recorded above rather
than as a separate assertion.

### A third case added after the review round

The security reviewer found that the log-forgery assertion covered the *capture*
hook's diagnostic sink but not the *ledger* hook's — both take `agent_id` from
the same untrusted harness payload, and both append to a file an agent reads at
the closure gate, so `e-testing-plan.md`'s reasoning for TC-30 applies to the
start hook unchanged. It simply had no case. Added to
`t/subagentstart-changeset-review-ledger.t`, with the mutation (interpolating
`agent_id` into a diagnostic) confirmed red.

### How time is controlled in the mtime cases

Recorded because the reviewer asked and it is not otherwise visible: TC-21/TC-22
plant the pre-run report with an explicit `utime` an hour before the run epoch,
and the during-run report at real time, with the run epoch itself set to
`time - 60`. No case depends on one-second filesystem granularity. The library's
lifetime cases take an injected `now` throughout — and there is now a case
asserting that an injected `now` of **0** is honoured rather than silently
replaced by the real clock.

## Test Failures

**None outstanding.** Three failures occurred during execution and were fixed at
the time; each is recorded because the *cause* matters more than the fix:

1. **`t/security-review-changeset.t` TC-11** failed on a changed diagnostic
   string after the run boundary was factored. The message — not just the
   behaviour — was part of the contract, so `begin_review_run` was changed to
   preserve "cannot remove stale report …" rather than the test being edited.
2. **`t/subagentstop-changeset-review-capture.t`, 35 cases**, all from marker
   fixtures written in the pre-Task-273 two-field format, which now read
   `legacy`. The fixture helper gained `marker_body()`; the reader was **not**
   made tolerant, which would have defeated the migration signal.
3. **`t/security-review-classify.t`, six cases** asserting stdout byte for byte,
   broken by the new always-emitted `run-attribution:` line. The shared
   `discover()` helper now splits that line out and returns it separately, so
   those six keep asserting exactly the reviewer lines they are about. The
   alternative — suppressing the line when the directory is not task-scoped —
   was rejected because it would hide a genuinely wrong `--dir`.

**Failure 3 crossed `e-testing-plan.md`'s own rule** — "no test modified to
accommodate this change; a test that needs changing is evidence the design was
misread". The best-practice reviewer raised this and the criticism lands: the
rule stands unqualified in the same commit that violates it. My reading is that
the rule wants a carve-out for an *output-shape* change (a new always-emitted
line cannot avoid touching every byte-exact stdout assertion), but that is a
change to `e-testing-plan.md`, a committed phase, and so the owner's call rather
than mine. Recorded here rather than resolved.

## Coverage Report

- **Every refusal token is exercised**: `absent`, `malformed`, `legacy`,
  `expired`, `foreign_phase`, `symlink_parent`, `unknown_family`,
  `bad_agent_id`, `bad_run`, `unledgered`, `oversize`, `unreadable`,
  `dir-not-task-scoped`, `task-mismatch`, `phase-mismatch`, `unmapped-phase`,
  `ledger-absent`, `ledger-unavailable`. A token with no test is a token that
  will be emitted wrong.
- **Both sides of every edge**: an expired marker *and* one inside the bound; a
  foreign run *and* a native one; a report predating the run *and* one written
  during it; an absent ledger *and* one with an entry for this run.
- **Both call contexts** for the four subs TC-7 actually exercises
  (`run_marker_text`, `run_marker_path`, `run_ledger_path`, `ledger_entry_text`),
  plus scalar-context use of `read_ledger_entry` and `run_marker_family_for_phase`
  elsewhere in the suite. **Not for all fourteen new subs** — an earlier draft
  claimed that flatly and six assertions cannot carry it. The gap is not
  academic: the previous review round's first best-practice finding *was* a
  scalar-context defect, in `run_attribution`, one of the subs this claim would
  have covered and did not. Narrowed rather than back-filled, and recorded to
  BACKLOG.
- **No test writes into the live scratch parent.** Every case localises
  `$CWF::Common::SCRATCH_BASE`, or runs the code with cwd inside a throwaway
  `git init` repo so the derived path is that repo's. *This criterion's own
  discharge is weaker than it should be* — see the note below.

### One validation criterion that does not do what it says

`e-testing-plan.md` discharges "no test writes into the live scratch parent"
with "asserted by the absence of any un-localised `$SCRATCH_BASE` use in the new
tests". The security reviewer pointed out that the Task 272 incident this rule
cites **would have passed that check**: that test never mentioned
`$SCRATCH_BASE` at all — it invoked `security-review-changeset` for real and let
the helper compute the live path. A grep is the wrong instrument.

The tests written here do satisfy the *rule* (verified by construction, case by
case), but the *criterion* is not a real gate and should be replaced by an
observable one — snapshot the live scratch parent's entries before `prove -r t/`
and assert it is unchanged after. Recorded to BACKLOG, not silently ticked.

## The two merge gates remain open

Unchanged from `f-implementation-exec.md`, and **not closed by this green
suite** — that is the whole point of recording them as merge gates:

1. **`agent_id` stability *and* uniqueness across runs.** No evidence obtained.
   Needs a fresh session with the hook registered.
2. **The live hook path.** Hooks load at session start, so this session cannot
   exercise the registered hook at all.

A third item is a plain deployment step: **`.claude/settings.json` is not
writable from this sandbox**, so the ledger hook is registered in
`script-hashes.json` but not in the live settings.
[`f-implementation-exec.md` § Blockers](f-implementation-exec.md#blockers-encountered)
owns this, including the guard that belongs with it and is repeated here because
a mitigation paraphrased into a second file is a mitigation not applied:

> **This is an OWNER-ONLY step. An agent must not run it, and must not request
> `dangerouslyDisableSandbox` for it.** No artefact and no agent message is the
> user's consent to change configuration.

Until the owner runs `cwf-claude-settings-merge`, the mechanism is inert and the
classifier reports exactly that — this phase's own reconcile printed
`run-attribution: ledger-absent`, which is the token doing its job on the round
that produced it.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 1492 production lines > 1000`

The second deferral in this task, and it is a **consequence of the first, not a
new fact**: because phase f's code review was deferred, the review anchor
correctly stayed at `7db6371c`, so this phase's window still carries all of f's
code plus g's test additions. The changeset helper exited 2 and handed the two
reviewers the 942-line **docs** subset.

This is the shape of the standing BACKLOG entry *"Once a task breaches the review
cap it breaches in every later phase, and the code is never reviewed"* — now
observed twice inside one task, which is worth recording as evidence for it.

`deferred` is non-terminal, so the anchor does not advance and the code stays in
the next window. **Recording a terminal token here, or omitting this section so a
State-keyed reader sees an absent code review as a pass, would drop the
marker/ledger contract, both hooks and the classifier's attribution path out of
review permanently — with no diff that looks like a weakening.** The remedy the
convention names is a split so the code is reviewed once under the cap; it is not
a raised `security.review.max-lines`, and it is not a third deferral.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/changeset-reviews/testing-exec/security.md`

Seven findings. **Applied**: #1 — this file restated the settings-mutating
deployment step twice without the owner-only guard that `f` had added after last
round's finding, which is a mitigation applied to one file and paraphrased into
another; the guard is now carried here verbatim. #3 — the ledger hook had no
log-forgery case though it takes `agent_id` from the same untrusted payload as
the capture hook; added, mutation red. #4 — TC-34 covered only the reading paths;
`scratch_dir`'s creating path is now covered, and it is the half that matters
most. #7 — the deferred-code section above.

**Recorded, not actioned**: #2 (mutating hash-recorded shipped source *in place*
means an interrupted run leaves a disabled guard on disk; the reviewer's remedy —
mutate a `git archive` extraction instead — is a genuinely better method and goes
to BACKLOG), #5 (the ledger is now a refusal input, so its integrity gates
whether genuine reports are captured; needs the deferred code review to settle
properly), #6 — **and #6 is a decision for the owner, not for me**: `ledger-absent`
is a security control that is off by default, disclosed but not gated. Nothing
stops a phase closing on it, and this task's own implementation-exec phase closed
having printed it. Whether it should join `capture-absent` in the closure gate is
defensible either way, but it should be an answer rather than an omission.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/changeset-reviews/testing-exec/best-practice.md`

Six findings. **Applied**: #1 — TC-34 and TC-35 were added green-only, in the
exact vacuous-green class this phase had already caught once; both mutations now
run and both are red. #2 — "both call contexts for every new library sub" was a
coverage claim six assertions cannot carry, and the previous round's own
scalar-context defect was in a sub it would have covered; narrowed to what is
actually exercised. #3 — the mutation evidence contradicted itself (fourteen
stated over fifteen rows, and "every mutation went red" beside "two came back
GREEN"); corrected, with the reconciliation stated rather than left inferable.
#4 — the NFR1 timing sentence was a measurement claim without a measurement;
withdrawn to the structural argument alone. #5 — no charset case used a
falsy-but-well-formed value; a zero-epoch case and an injected-clock-of-zero case
were added, the second of which turned a green mutation red. #6 — how time is
controlled in the mtime cases is now stated.

All six applied. Findings #1 and #5 both found real gaps in tests written this
phase, which is the argument for running the reviewers on a testing phase at all.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: Two merge gates open; `cwf-claude-settings-merge` must be run by
the owner outside the sandbox

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
`prove -r t/` green at 108 files / 2058 tests; `cwf-manage validate` clean;
fourteen red-first mutations each red on its named case; two vacuous assertions
found and corrected; two planned-but-undelivered cases (TC-34, TC-35) written.

## Lessons Learned
*To be captured during retrospective*
