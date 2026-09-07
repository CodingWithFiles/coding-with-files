# Give the run marker identity and a lifetime - Testing Plan
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Template Version**: 2.1
- **Review Anchor**: 7db6371cb2271ac105c013ce25ff7d4a6860298d

## Goal
Define how each acceptance criterion in `b-requirements-plan.md` is demonstrated, and
which cases must be seen **red for the stated reason** before they are allowed to go
green.

## Test Strategy

### Test Levels
- **Unit (library)** — `CWF::Common`'s marker and ledger contract, and
  `CWF::ArtefactHelpers::begin_review_run`. Pure functions plus filesystem work under
  a localised `our $SCRATCH_BASE`. This is where most of the evidence lives, because
  it is the only level at which the contract can be exercised without a live run.
- **Component (script)** — each hook and helper driven through its real entry point
  with a synthetic payload or argv, in a temporary tree.
- **Integration** — the run-A-start / run-B-boundary / stop sequence that is the whole
  point of the ledger, driven end to end through the library and the two hooks.
- **Regression** — `prove -r t/` whole, with particular attention to
  `t/security-review-changeset.t`'s `TC-WFSTEP-ACCEPT`.
- **Manual, fresh session** — the `agent_id` correlation gate. It is not automatable:
  no test can make the harness emit a real `SubagentStart`.

### Two rules that bind this plan
1. **No test writes into the live scratch parent.** Task 272 destroyed five reviewer
   reports with a test that invoked `security-review-changeset` for real. Every test
   here localises `$SCRATCH_BASE` to a temporary tree; a test that needs a run
   boundary calls `begin_review_run`, which exists partly so that is possible.
2. **A green test proves nothing until it has been seen red for the stated reason.**
   Task 271 recorded two invalid red demonstrations — a `use lib` that put the fixed
   module ahead of the pre-fix copy, and decoy directories that were empty so the
   case passed for an unrelated reason. Each red-first case below names *what* must
   fail and *why*, so a pass for the wrong reason is visible.

### Coverage targets
- **Every refusal token is exercised**: `absent`, `malformed`, `legacy`, `expired`,
  `symlink_parent`, `unledgered`, `foreign-run`, plus the classifier's
  attribution-unavailable conditions and `ledger-unavailable`. A token with no test is
  a token that will be emitted wrong.
- **Both sides of every edge**, not just the refusing side — an expired marker *and* a
  marker still inside the bound; a foreign run *and* a native one.
- **Both call contexts** for every new library sub (list and scalar).
- Existing suite: no test modified to accommodate this change. A test that needs
  changing is evidence the design was misread.

## Test Cases

### Functional — the marker contract (AC1, AC5)
- **TC-1 — one path per family, derived not spelled**
  - **Given**: `$SCRATCH_BASE` localised to a temp tree.
  - **When**: `run_marker_path('changeset')` and `run_marker_path('plan')`.
  - **Then**: two distinct paths under the same parent, and the writer and reader
    agree on each **without either naming it** — the test asserts agreement through
    the accessor, never against a literal.
- **TC-2 — phase sets are pairwise disjoint**
  - **Given**: `%RUN_MARKER` as shipped.
  - **When**: the two families' admitted phase sets are intersected.
  - **Then**: empty. Red first by temporarily adding a shared phase, which must make
    `run_marker_family_for_phase` ambiguous — the failure this invariant prevents.
- **TC-3 — serialise/parse round trip**; **TC-4 — repeated key is `malformed`**
  (appending a second `run=` line must not be honoured last-wins); **TC-5 —
  unrecognised key is ignored** (this is what lets an old hook read a new marker).
- **TC-6 — run-id charset**: trailing newline, empty, non-ASCII digit and a path
  separator are each rejected. Red first: with `^…$` anchors the trailing-newline
  case passes, which is the specific bug `\A…\z` under `/aa` exists to stop.
- **TC-7 — return shape in both contexts**: list context gives `($result, undef)` /
  `(undef, $reason)`; **scalar context gives `$result`**. Red first against the
  un-`wantarray`'d version, where `my $p = run_marker_path($f) or …` takes the error
  branch on success.

### Functional — lifetime (AC4)
- **TC-8 — inside the bound is accepted.** A marker whose run epoch is `now - 600`
  (a realistically slow MAP) is usable. This is the side the first draft did not test.
- **TC-9 — beyond the bound refuses `expired`.** `now - RUN_MARKER_TTL - 1`.
- **TC-10 — future-dated refuses `expired`.** `now + 3600`; a well-formed far-future
  value must not disable the bound.
- **TC-11 — unparseable or absent epoch refuses**, distinctly from `legacy`.

### Functional — the ledger (AC2, AC3)
- **TC-12 — N concurrent writers, N readable entries.** Fork five writers against one
  ledger. Red first against a whole-file `atomic_write_text` implementation, which
  must lose entries — the failure that would leave the straggler check off in its
  normal case while looking enabled.
- **TC-13 — `agent_id` charset** is validated at write and at lookup; an invalid one
  is refused by rule, never compared as arbitrary bytes.
- **TC-14 — duplicate `agent_id`** is a refusal, matching the marker's repeated-key
  rule.
- **TC-15 — the ledger survives a run boundary.** An entry written under run A is
  still readable after a run-B `begin_review_run`. **Red first against a truncating
  boundary** — this is the case that would otherwise make `foreign-run` reachable only
  from planted fixtures.
- **TC-16 — expired entries are compacted away** at the boundary, by their own run
  epoch.
- **TC-17 — oversize, non-regular, or symlinked ledger** is refused; an unreadable
  ledger is distinct from an absent one.

### Functional — the straggler, end to end (AC3, the task's reason for existing)
- **TC-18 — the Task 239 sequence.**
  - **Given**: run A's marker and a ledger entry for reviewer R under run A.
  - **When**: a run-B boundary runs (marker rotates, ledger compacts but keeps R's
    entry), then R stops.
  - **Then**: R's report is refused `foreign-run`, nothing is written, one diagnostic.
  - **Red first, and the reason must be exactly this**: before the change, R's report
    is written under run B's name and — landing first — makes the genuine run-B
    report fail the monotonic gate as a non-upgrade. A red for any other reason (a
    missing fixture, an unwritable dir) does not count.
- **TC-19 — the native case still works.** R started under run B stops under run B:
  report written exactly as today.
- **TC-20 — `unledgered` fails open.** No entry for the stopping `agent_id`: capture
  proceeds, one diagnostic. This is the guaranteed first-round case, since hooks load
  at session start.

### Functional — read-time attribution (AC3, AC7)
- **TC-21 — a report predating the run epoch is not counted**, and emits `missing:`.
- **TC-22 — a report written during the run is counted** — the both-sides pair.
- **TC-23 — marker names another task**, **TC-24 — another phase**, **TC-25 —
  unmapped `--phase`**, **TC-26 — unreadable marker**: four *separately diagnosed*
  attribution-unavailable conditions, each printing today's verdicts rather than
  discarding the round.
- **TC-27 — `ledger-unavailable`**: when *no* reviewer in the round has an entry, one
  line for the round rather than N copies of `unledgered`. This is the standing guard
  for the Step 2 gate's assumption lapsing in a later Claude Code build.

### Functional — the capture hook's existing guarantees (AC6, regression)
- **TC-28 — the monotonic gate is unweakened**: "cannot tell" still refuses; an
  `error` report is still upgradeable to one carrying a verdict.
- **TC-29 — the hook never dies**, for every malformed-marker and malformed-ledger
  class, absent `agent_id`, and non-JSON stdin. Each leaves exactly one diagnostic.
- **TC-30 — no marker-derived value appears in any diagnostic line** — assert on the
  log's content, since an embedded newline would forge lines in a file an agent reads
  at the closure gate.

### Functional — registration (AC8 and the silent-failure class)
- **TC-31 — a `SubagentStart` directive registers under `SubagentStart`.** Red first
  against the current allowlist, where it silently lands on `Stop`.
- **TC-32 — an unknown event is not silently downgraded** without a warning.
- **TC-33 — the two hooks' `cwf-hook-matcher` values are byte-identical** and agree
  with `changeset_reviewers`. A drift here shows up only as an `unledgered`
  diagnostic, never as an error.

### Non-Functional
- **Performance (NFR1)**: the capture path gains one ledger read per stop; the
  classifier gains one `stat` per report — cheaper than the `sysopen` the dropped
  sidecar would have cost. No test needed beyond asserting no additional marker read
  is introduced per stop.
- **Security (NFR4)**: TC-6, TC-13, TC-17, TC-30 are the security cases;
  `symlink_parent` (TC-34: a symlinked scratch base or parent refuses, with no
  creation on the read path) covers the intermediate-level redirect that `O_NOFOLLOW`
  does not.
- **Reliability (NFR5)**: fail-open on the capture path (TC-20, TC-29) and fail-closed
  at the run boundary (TC-35: a marker that cannot be written exits non-zero).
- **Usability (NFR2)**: TC-36 — each refusal names its token and the reviewer, and the
  four attribution-unavailable conditions are distinguishable from one another in the
  log without reading code.

## Test Environment

### Setup
- Perl core only; `prove -r t/` with `PERL5OPT=-CDSLA` already in the session env.
- `our $SCRATCH_BASE` localised per test file; fixtures under `File::Temp` dirs.
- `CWFTest::Fixtures` for task trees, as the existing suite does.
- Concurrency (TC-12) via `fork`; a child that fails to exec uses `POSIX::_exit`,
  never `exit`, so inherited END blocks cannot rmtree the parent's tempdir.

### What cannot be automated, and how it is covered instead
The `agent_id` correlation gate and the live hook path need a **fresh session** —
hooks, agent definitions and skill files load at session start, so the producing
session cannot prove either. Both are recorded as **gates on the merge**, with the
evidence written into `f-implementation-exec.md`, not as phase passes. TC-27 exists
precisely because that manual evidence is not read by anything at runtime.

## Validation Criteria
- [ ] Every AC1–AC9 in `b-requirements-plan.md` maps to at least one TC above
- [ ] Every red-first case was observed red **for the reason stated**, and that is
      recorded in `g-testing-exec.md`
- [ ] `prove -r t/` green; before/after file and test counts recorded
- [ ] `cwf-manage validate` clean, with every edited hashed script back at its
      **recorded** mode (a bumped 0700 fails: recorded permissions are a ceiling)
- [ ] No test wrote into the live scratch parent — asserted by the absence of any
      un-localised `$SCRATCH_BASE` use in the new tests
- [ ] The two merge gates are recorded as open, with their evidence, rather than
      being closed by a green suite

## Decomposition Check
- [ ] **Time**: >1 week? No.  **People**: >2? No.  **Risk**: isolation? No.
- [ ] **Complexity**: 3+ concerns? The test surface is wide but single-subject.
- [ ] **Independence**: separable? No.

**0 of 5 signals — no decomposition.**

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases executed; results in `g-testing-exec.md`. Suite moved from 106
files / 1967 tests to 108 / 2061, green, with `cwf-manage validate` clean.

**Nineteen red-first mutations** were run — remove one rule, run the suite, confirm
red on the *named* case, restore. Seventeen went red immediately. The two that
stayed green were test defects rather than surplus rules, and both were fixed
until red:

- the symlink case asserted the *target* file survived, which `unlink` never
  threatens; rewritten to assert the planted link itself is left in place;
- `defined $now_opt ? … : time` collapsed to `$now_opt || time` stayed green
  because every case passed a truthy `now`; a `now => 0` case was added.

Four failures during the run were fixture problems rather than defects, and two of
them were worth resisting: 35 capture-hook failures came from legacy two-field
marker fixtures (making the reader tolerant would have cleared them and defeated
the migration signal), and six classifier failures came from the new
always-emitted `run-attribution:` line (suppressing it would have hidden a wrong
`--dir`). Both were fixed at the fixtures.

## Lessons Learned
Red-first mutation testing paid for itself at a rate worth recording: two of
nineteen mutations exposed tests that could never have failed, and neither would
have been found by reading them — both sat in cases that read as thorough.

The plan's § "What cannot be automated, and how it is covered instead" was the
right shape and is still the open edge of this task: hooks load at session start,
so no test in this suite can exercise the live hook path, and the ledger's
`agent_id` correlation is unreachable from a green suite by construction.
