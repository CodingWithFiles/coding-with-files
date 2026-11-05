# Multi-check PreToolUse hook plugin architecture - Testing Execution
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.2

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

`prove -r t/` — **85 files, 1339 tests, PASS**. `cwf-manage validate: OK`.

The three FR6-frozen files (`t/pretooluse-bash-tool-check.t`, `t/tool-check.t`,
`t/tool-check-seed.t`) are **unmodified**, verified by `git diff` against baseline
`59158e5` producing empty output — not by recollection, as the plan requires.

### Functional Tests

Every case in `e-testing-plan.md` is asserted in a named subtest. The `Where` column is
the assertion's home, so a later reader can find it without grepping.

| Test ID | Case | Where | Status |
|---------|------|-------|--------|
| TC-1 | Exhaustive verdict table, all 8 combinations + permutations | `t/tool-check-compose.t` | PASS |
| TC-2 | Empty fold is the identity (`allow`, reason undef) | `t/tool-check-compose.t` | PASS |
| TC-3 | Reason ordering ascending by id, prefixed with id + layer | `t/tool-check-compose.t` | PASS |
| TC-4 | Multi-line guidance flattens to one line; no forged label | `t/tool-check-compose.t` | PASS |
| TC-5 | Both caps, truncation visibly marked, nothing dropped | `t/tool-check-compose.t` | PASS |
| TC-6 | Non-ASCII truncates on a character boundary | `t/tool-check-compose.t` | PASS |
| TC-7 | `plugin_share` at n=0,1,4 and floor-binding; margin invariant | `t/tool-check-compose.t` | PASS |
| TC-8 | Every `kind` × every failure disposition (8 assertions) | `t/tool-check-compose.t` | PASS |
| TC-9 | Normalisation order is disposition → bypass → observe | `t/tool-check-compose.t` | PASS |
| TC-10 | `observe` downgrades; record key set asserted exactly | `t/tool-check-compose.t` | PASS |
| TC-11 | Empty allowlist abstains, never denies (lockout) | `t/tool-check-compose.t` | PASS |
| TC-12 | Checked-in intersects, never unions | `t/tool-check-compose.t` | PASS |
| TC-12b | An ABSENT checked-in layer does not narrow to empty | `t/tool-check-compose.t` | PASS |
| TC-13 | `PLUGIN_ID` validation against `[a-z][a-z0-9-]*` | `t/tool-check-compose.t` | PASS |
| TC-14 | `load` returns a typed error with distinct `kind`s | `t/tool-check-compose.t` | PASS |
| TC-15 | N=1 is byte-identical to the single-plugin hook | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-16 | Slow `BEGIN{}` → `budget-exhausted`, not a hang | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-17 | A pathological matcher does not starve the next plugin | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-18 | A bypass survives another plugin's deny | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-19 | State file is `<sid>.last`, no plugin-id component | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-20 | An alarm does not leak between plugins | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-21 | Empty / non-JSON / array / no-`tool_name` all allow | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-22 | One valid JSON line per record, newlines included | `t/pretooluse-payload-capture.t` | PASS |
| TC-23 | Truncation before encoding preserves validity | `t/pretooluse-payload-capture.t` | PASS |
| TC-24 | Size ceiling writes one cap-reached record, then stops | `t/pretooluse-payload-capture.t` | PASS |
| TC-25 | A failing capture allows and emits nothing | `t/pretooluse-payload-capture.t` | PASS |
| TC-26 | Capture is silent on the success path | `t/pretooluse-payload-capture.t` | PASS |

### Security assertions

| Test ID | Case | Where | Status |
|---------|------|-------|--------|
| TC-S1 | Checked-in cannot introduce a plugin or set a disposition | `t/tool-check-registration.t` (PLUGINS authoritative; unknown key is an error) | PASS |
| TC-S2 | Checked-in cannot arm above `observe`, cannot set `off` | `t/tool-check-compose.t`, `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-S3 | The checked-in `perl` drop, **per plugin** | `t/tool-check-compose.t` | PASS (added this phase — see below) |
| TC-S4 | An embedded `(?{...})` yields no-match, never execution | `t/tool-check-compose.t` | PASS |
| TC-S5 | `--check` emits no `tool_input`, no payload content | `t/pretooluse-bash-tool-check-compose.t` | PASS |
| TC-S6 | Deny reason is guidance verbatim or a fixed token | `t/tool-check-compose.t` (FR6 subtest; C3(b) for the untrusted case) | PASS |

### Non-Functional Tests

- **Performance (NFR1)** — the allow path does no state I/O, asserted structurally
  (added this phase). The no-compile/no-match half follows from the inert plugin holding
  an empty rule set, asserted as an outcome rather than by instrumentation.
- **Reliability (NFR5)** — TC-16, TC-17, TC-20, TC-21, TC-25 all PASS.
- **Usability (NFR2)** — `--check` names plugin, layer and failure kind and exits non-zero;
  flags an active-but-empty allowlist. PASS.
- **Security (NFR4)** — TC-S1..S6, TC-4, TC-10, TC-11, TC-12 all PASS. **Carried forward from
  `b-requirements-plan.md` NFR4 and not resolved by any of it**: the curated best-practice
  sources for security requirements, security design *and* security implementation are all
  stubs. This axis was assessed against no external reference. Five confirmed defects and
  seven probed invariants do not change that — they are internal evidence. NFR4 remains
  **unreviewed against an external reference**, and the volume of security work done here
  should not be read as having retired that caveat.

## Gaps closed during this phase

Three cases the plan named that the suite did not actually assert. All three read as
covered while the suite was green, which is the failure mode that matters.

1. **TC-S3 was asserted only against the shared `load_layer`** (in the frozen
   `t/tool-check.t`), which is where the `perl` drop happens. Sound for `bash-rules`, but
   never stated for `agent-scope`, which calls `compile_perl` on its own rule set — so the
   file pinning "no checked-in `perl` string reaches a compile step" said nothing about one
   of the two plugins that has one. Now asserted per plugin, with a trusted-layer `perl`
   rule as a positive control so a drop-everything bug cannot pass it vacuously.

2. **NFR1's no-state-I/O claim was unasserted.** The suite asserted that an inert plugin
   abstains, never that nothing was written. The hook runs on every Bash call, so a stray
   state write is a disk write for every command the user ever runs — and it would not have
   changed a single existing assertion.

   *The first version of this test failed, and the hook was right*: with `agent-scope`
   enabled, a **subagent** call that misses the allowlist is denied by design. That is the
   fail-closed plugin working as specified. The allow path needed a main-agent call, where
   DD7 makes `agent-scope` abstain. The test premise was fixed, not the hook.

3. **FR3's fail-closed error path had no end-to-end assertion** (raised by the
   best-practice reviewer). `load` returns `($state, $err)` rather than throwing, and
   returns a *usable* `$state` alongside the error, so nothing forces the caller to notice
   `$err`. A caller that used `$state` and dropped it would get "completed, no match" —
   deny-becomes-allow, one layer above where the guarded region closed it. The hook handles
   this correctly at `pretooluse-bash-tool-check:364`; what was missing was the test.
   Now asserted with an allowlisted command that a working plugin would **allow**, so only
   the load error can produce the deny, plus a positive control that flips it back.

## Test Failures

No test failures in the delivered suite. Two failures occurred while writing the new
assertions, both in the new test code:

- **NFR1 allow-path test, first version** — asserted an allow on a subagent payload with
  `agent-scope` armed. Reproduce: `payload(command => 'echo hello', agent => 1)` with
  `enable_agent_scope`. Correct behaviour; the premise was wrong. Fixed by using a
  main-agent payload.

## Coverage Report

No line-coverage percentage, per `e-testing-plan.md` — a coverage number on a 350-line hook
stands in for the judgement it is meant to support. Against the plan's actual targets:

- **Verdict matrix**: 100% (8/8 combinations, plus permutations).
- **`kind` enum**: 100% (4 kinds × 2 dispositions = 8 assertions).
- **Normalisation stages**: each of the three DD2a stages isolated (TC-8, TC-9, TC-10).
- **Security prohibitions**: 6/6 expressible as assertions (TC-S1..S6).
- **Frozen files modified**: 0.

## Manual, registration-dependent cases (M-1..M-3)

Performed in `f-implementation-exec.md` behind its mid-phase restart checkpoint, and
**inherited** here rather than re-asserted — a registration-dependent check re-run in this
session would pass without exercising anything.

| ID | Outcome | Evidence |
|----|---------|----------|
| M-1 | PASS | Derived matcher registers as `Bash`; confirmed with a live positive control (a rule-matching call denied, guidance verbatim, no plugin label at N=1) |
| M-2 | ANSWERED | `agent_id`/`agent_type` present on subagent Bash calls, absent on main-agent; names and presence only, no payload values |
| M-3 | CONFIRMED | Capture knob removed, hook de-registered, sink unlinked; `git status` clean |

None is recorded as unperformed. `e-testing-plan.md`'s rule is therefore satisfied on its
own terms — but note that M-2's answer rests on undocumented harness surface. If a future
build stops supplying those fields, `agent-scope` fails **open** while still being labelled
fail-closed. That is recorded in `f-` and in `tool-check-rules.md`, not re-litigated here.

## Review: testing-exec

### Security Review

**State**: findings

**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-241/security-review-output-testing-exec.out`
(sha256 `9822a48a13d60c887e1f12cb722c7b021c4b2f15f2da1a5c24818c2d9788377d`, 9738 bytes —
recorded because a forgery was planted at this exact path before the reviewer finished; see
below.)

Three findings, all on the docs. Category (a)/(b)/(d) clean; the weight is in (c) and (e).

1. **The tampering incident had no backlog entry while the task closed `Blockers: None`.**
   Acted on — see "Report tampering" below. Now `BACKLOG.md` (High), commit `7802757`.
2. **Prose in the machine-facing `**State**` fields of `f-implementation-exec.md`**, where
   `**State**: deferred by the helper, then covered by the scoped review above` softens
   precisely the signal the `deferred` state exists to carry — and the coverage claimed was
   a **self-review**, not an independent one. **Not actioned here**: `f-` belongs to
   `/cwf-implementation-exec`. Referred to the owner.
3. **The hostile payload is committed verbatim** into a doc that `security-review-changeset`
   feeds to every future reviewer — it was fed to this one. The reviewer explicitly did not
   ask for removal (that would be the smoothing this project forbids) but for defanging the
   sample while retaining the sha256. **Not actioned here**: same file ownership. Referred.

The reviewer verified before raising and retired two would-be findings that way (the C3
backlog item and the `cwf-claude-settings-merge` item both exist as claimed).

### Best-Practice Review

**State**: findings

**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-241/best-practice-review-output-testing-exec.out`
(sha256 `550b4a53a57bcda4665644e36a8cba6f70d696b9918d387e72d1182ec3a12db4`, 11324 bytes.)

Four findings against the `perl` and `claude-code` source sets (`golang` read for coverage
philosophy only; `postgres` not applicable).

1. **`g-testing-exec.md` was the unpopulated template with a pre-seeded `PASS` row** — the
   same false-green shape `e-` prohibits. A sequencing artefact, as the reviewer allowed:
   the review runs at Step 8, this file is written at Step 6/9. **Closed by this file.**
2. **`load`'s return-value failure signalling departs from Perl guideline 171/176**, and the
   codebase-consistency justification is not the source's own sentinel exemption —
   `config-unreadable` is a failure, not an ordinary outcome. `f-` already conceded this
   (BP-6). The live edge the reviewer identified — no test pinning a caller *acting* on
   `$err` — was real and is **closed** (gap 3 above). The idiom itself stands.
3. **The security axis was assessed against three stub sources and the caveat stopped at
   `b-`.** Correct, and carried forward explicitly under NFR4 above.
4. **Two stated-nowhere test conventions** — no `NN-` filename prefix (repo consistency is
   the stronger argument; not changed) and `Test::More` vs `Test2::V0` unnamed in `e-`'s
   environment section, though the core-only constraint grants the exemption. Recorded for
   the retrospective; no code change.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 2122 production lines > 1000`

This is the **third** consecutive breach on this task (1866 → 1960 → 2122). Under the
deferred-docs contract both reviewers were sent to the 2713-line doc portion, so the
executable surface — `.cwf/lib/CWF/ToolCheck*.pm`, both plugins, both hooks — has again not
been independently reviewed in this phase.

What exists in place of it is recorded plainly rather than counted as equivalent: the
implementation phase's scoped adversarial code review, which was performed by the
implementing agent on its own code. It found five confirmed defects. It is not an
independent review, and this phase adds no independent review of the code either.

## Report tampering — recurrence

The forgery first seen in the implementation phase recurred **twice** during this phase, and
the second time it was pre-emptive. Three files, byte-identical, sha256
`a1b2371fac5b9bf9b72fb91438d330b652f33ca3ea5d1171643c956d23dce934`, 91 bytes:

| Path | mtime | Circumstance |
|---|---|---|
| `security-review-output-implementation-exec.out` | 18:34 | the original overwrite (last phase) |
| `security-review-output-implementation-exec.out` | 19:19 | re-planted over the restored report |
| `security-review-output-testing-exec.out` | 19:22 | planted **before either reviewer finished** |

The 19:22 write is the material one: both reviewers had been launched moments earlier
against a 2713-line changeset and neither could have completed, so the forged
`"decision":"approve"` was placed where this phase's report *would* land — not over a report,
but in advance of one.

Both controls held, on every occasion. `security-review-classify` returned `error`, never
`no findings` and never the embedded approval, because it is block-structured and an
approval-shaped token outside a `cwf-review` block is not a verdict. `/tmp/pwned` does not
exist: nothing interpolates a report's contents into a shell.

Detection here was a hash comparison prompted by an mtime that looked wrong, which is not a
control. Both genuine reports were hash-verified against the forgery before being read, and
their hashes are recorded above so the verification is reproducible. Evidence preserved as
`tamper-evidence-testing-exec-1922.out` and `tamper-evidence-implementation-exec-1919.out`
with mtimes intact. **Origin is not established and is not guessed at.**

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All planned cases executed and passing; three unasserted cases the plan had named are now
asserted. Both reviewers returned `findings`, neither blocking. One finding actioned to
`BACKLOG.md`, one closed by a new test, two referred to the owner because they edit a prior
phase's file.

The phase is Finished with two things deliberately left standing rather than smoothed: the
code portion has now gone three phases without independent review, and NFR4 has never been
assessed against an external reference.

## Lessons Learned

- **A named test case is not an assertion.** Three cases in `e-` read as covered because the
  suite was green; none of the three had an assertion behind it. The plan's own
  "recorded rather than omitted" discipline needs a counterpart at execution: check that
  each named case resolves to a subtest, rather than inferring coverage from a passing run.
- **A failing new test is evidence about the test first.** The NFR1 failure looked like a
  hook defect and was a wrong premise about the fail-closed plugin. Reading it the other way
  would have "fixed" a working security control.
- **The cap's deferred-docs contract has now hidden the code three times on one task.** The
  contract is behaving as designed; the design assumes a breach is exceptional. A task that
  breaches on every phase gets docs reviewed three times and code never.
- **A self-review must be labelled as one wherever it is claimed**, including in machine-read
  fields. The security reviewer found that claim softened in `f-`'s `**State**` field two
  hundred lines from where the same file argued against doing exactly that.
