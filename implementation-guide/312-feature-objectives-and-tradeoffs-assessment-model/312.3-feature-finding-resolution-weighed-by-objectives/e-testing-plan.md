# Finding resolution weighed by objectives - Testing Plan
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 79f9ec82a93f939b22d98938ebedb8bcf5b76b81

## Goal
Map d- Step 1's fixtures to b- AC1–AC11 and plan the AC9 replay.

## Test Strategy
### Test Levels
- **Unit/integration** (`prove`): the recorder run as a process against fixture task
  dirs (existing `t/cwf-record-finding-resolution.t` harness); gate and walk through
  `control`, `limit_decision` and `status-aggregator-v2.1` on fixture records.
- **Acceptance**: AC9 replay of Task 303.3 d- in a scratch copy; AC1 and the rename
  sweep by grep.

### Coverage Targets
- Every new refusal has a failing fixture whose message names the missing line (NFR2).
- Every cell of the c- DD4 route matrix has one fixture.
- Legacy pair in `t/limit-decision-agreement.t` byte-unchanged (FR6).

## Test Cases
### Functional Test Cases
- **TC-1 (FR2, recorder `declined`)** — Given a round-1 report with a `findings` lens;
  When `declined` is recorded with/without an Author Response line, wrong verb, no
  reason, reason naming no objective; Then only the line with a reason naming an
  objective records; each refusal names the line to write.
- **TC-2 (FR5, security)** — Given a security-lens finding, a `security:` key finding,
  and `--security` in the same call; When `declined`; Then refused, at and below the limit.
- **TC-3 (FR6, rename)** — When `--resolution=dropped`; Then refused naming `declined`.
  Given a legacy record with `dropped`; Then the walk counts one decline and the
  legacy at-limit pair decides as before; adding a flag leaves the `dropped` line.
- **TC-4 (DD3, labels)** — `<lens>-<count+1>` refused for `applied` and `declined`;
  a lens with no readable count refuses `declined` only; `applied`, `backlog`,
  `raised` record.
- **TC-5 (FR4, step back)** — Given a round-2 phase; When `applied`/`declined`/`backlog`
  without a `step-back:` line in the author part, Then refused; with it, recorded;
  answer only in a reviewer body, wrong verb, empty text → refused; first report
  unreadable, second holds it → recorded; both lacking → refusal names each with its
  cause; `raised` and `--security` alone (with and without the phase file) not gated;
  round 1 and a migrated predecessor not gated; unreadable migrated-rounds record or
  missing phase file → refused with "Put this to the owner".
- **TC-6 (FR3, gate below the limit)** — via `control` on fixture rounds: {declined},
  {declined, backlog}, {backlog} → close; {declined, applied} → fix; {declined, raised},
  unmapped decline, no-count lens with a decline, declined security, decline then
  `--security`, owner-and-flag mixed, `raised`+unflagged, `raised`+`applied`,
  {declined, backlog with no entry} → owner; partly flagged lens with a decline → flag.
- **TC-7 (FR3, at the limit)** — {declined, applied} agent-closes with `declined 1`;
  decline then `--security` → owner; added legacy row: minor `dropped` agent-closes.
- **TC-8 (FR7, counts)** — walk and audit roll-up show `declined <n>` below and at the
  limit; JSON key `declined`; a legacy `dropped` counts one.
- **TC-9 (migration)** — finished v2.1 g- with a count-less round and one backlog per
  lens passes `closure_refusal` unchanged.
- **TC-10 (FR1, AC1)** — `plan-review.md#weighing-a-finding` exists; the five skills'
  Step 8a and the glossary `flag` entry link it; `t/limit-decision-units.t` TC-16 pins
  the links; grep shows no second weighing passage.
- **TC-11 (FR6 sweep)** — `git grep -n dropped -- .cwf .claude t` leaves only the
  legacy reader, its tests and unrelated senses; walk and `control` output grepped too.
- **TC-12 (FR8)** — two "Task 312.3:" notes in `BACKLOG.md`; `backlog-manager validate`
  clean.
- **TC-13 (AC9 replay)** — Given a scratch copy of Task 303.3 d- round 1 (14 findings);
  When each is re-resolved under FR1 and rounds 2–8 get a step-back answer; Then
  recorded in g-: fewer than 14 `applied`, ≥1 `declined`, every reason names an
  objective, no security finding declined (security set listed the way
  `is_security_finding` decides), ≥1 step-back answer names a change of shape or why
  none applies. Judgement work, no fixture; the scratch copy is never committed.

### Non-Functional Test Cases
- **Usability (NFR2)**: TC-1/4/5 assert message text; skill Step 8a asks only for the
  flag, the Author Response line and, from round 2, the step-back line (read check).
- **Security (NFR4)**: TC-2, TC-5 reviewer-body case; no reviewer text on a command line.
- **Reliability (NFR5)**: full suite green, validate shows only the 3 baseline items.
- **Performance (NFR1)**: n/a.

## Test Environment
- Perl core only; fixtures under `t/` tempdirs as the existing tests build them.
- AC9 scratch copy under `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-312.3/`.

## Validation Criteria
- [ ] TC-1–TC-12 pass in `prove -rQ t/`/grep; TC-13 recorded in g- and passes
- [ ] `cwf-manage validate` only the baseline items; `backlog-manager validate` clean

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
