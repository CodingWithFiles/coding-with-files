# Finding resolution weighed by objectives - Design
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 9f4da1c51a9a97f7b4f8713394b90afd56ac4a18
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design b- FR1–FR8: one weighing home; `declined` in every round with an enforced reason
naming an objective; below-limit closure on declines; an enforced step back from round 2;
security settlement inherited; legacy `dropped` kept readable; declines counted.

## Key Decisions
### DD1 — The weighing home is a new subsection of `plan-review.md`
`plan-review.md` § "The header, and the Author Response block" gains `#### Weighing a
finding`, holding b- FR1's questions, the step-back question, the `declined` line's
shape and the rule that a `Correct` concern is not declined for `Simple` or `Efficient`.
It is where the author already writes each line; b-, c- and d- already cite
`plan-review.md`, and f- and g- gain a link to `plan-review.md#weighing-a-finding` at
Step 8a (their review docs, `security-review.md`, carry no Author Response vocabulary).
REDUCE steps 3–4, the glossary entries (`flag`, `settled finding`,
`important finding`, `security finding`, round-limit condition 6) and each skill's Step
8a / at-limit paragraph link to it and keep only what is theirs (the command line, the
owner route).
- **Trade-offs**: `Simple` (one copy) over a slightly longer `plan-review.md` (≈+20
  lines, −5 × ~6 lines of skill text) and two new cross-doc links from f- and g-. The standing-requirements
  convention was the alternative home; rejected because it binds every decision, not
  review resolution, and the skills do not cite it at Step 8a.

### DD2 — `declined` is a new value; `dropped` stays a read-only alias
`%RESOLUTION` and `$RESOLUTION_LINE_RE` (`CWF::TaskState`) accept `declined` and keep
`dropped`, so a legacy record parses and a rewrite composes each flag with the value it
was read with (`compose_resolutions` already carries values verbatim). One predicate,
`CWF::TaskState::is_declined_resolution($res)` (true for `declined` and `dropped`), is
the only place the alias is known; every reader calls it. The name keeps it apart from
the existing `is_decline_reason` / `@DECLINE_REASONS` (step 0 declining to narrow a
changeset window), an unrelated sense. The recorder refuses
`--resolution=dropped` with "use --resolution=declined".
- **Trade-offs**: `Correct` (old rounds keep their verdict byte for byte) over `Simple`
  (an alias, held in one predicate). Rewriting old records was rejected: it changes kept,
  digest-bound evidence.

### DD3 — The recorder's `declined` path is `dropped`'s path, unbounded by the limit
In `cwf-record-finding-resolution` the `dropped` block becomes the `declined` block:
the at-limit refusal (L162–163) is removed; the security refusal, the
`author_response_line` read under the lens-body bound, the verb check and the non-empty
reason stay; one check is added: the reason names an objective, matched as a whole word,
case-sensitive, from `Useful|Correct|Simple|Efficient`. Before the per-value blocks, for
every `--resolution`, the label must be in `round_labels($rec)`'s map (`<n>` within the
lens's recorded `findings:` count), so a typo is refused at write time, not routed to the
owner; a lens whose count is unreadable refuses `declined` only, leaving the other values
as today (the gate routes that lens to the owner). Fixtures: `applied` and `declined` on
`<lens>-<count+1>` refused. The limit computation stays for `applied` in `g-` only, so the "cannot tell
the limit, `applied` refused" check goes for b-, c-, d- and f-, where the limit changes
nothing about `applied`; its tests are updated, not kept.
- **Trade-offs**: `Correct` (the model's rule becomes visible) for one regex. A keyword
  test is easy to satisfy; the owner audits the reason itself (DD6).

### DD4 — Below-limit closure settles each finding, through the shared label map
`limit_decision` step 5's map (each `findings` lens's `lens_detail{count}` → the
`finding_key` of `<lens>-1 … <lens>-<count>` → `[lens, n]`, TaskState L3979–3986) moves
into one exported helper, `round_labels($rec)`, returning the map and the lenses whose
count is unreadable; both gates and the recorder (DD3) call it.

**Scope.** Below the limit, a round **with no declined flag** is judged exactly as today
(per lens; `backlog` with its entry settles), so finished phases, count-less older
rounds and the v2.1→v2.2 migration's `closure_refusal` pass are unchanged. A round
holding at least one `is_declined_resolution` flag is judged **per finding**:
- a flag that maps to no finding, a lens with no readable count, a declined security
  finding (`is_security_finding($lens, $n, $rec, $res)`), a `raised` flag, or a
  `backlog` flag whose entry is absent → route `owner` (fail closed, as today for the
  last two);
- else a finding with no flag → route `flag`;
- else any `applied` → route `fix`;
- else (every finding `declined` or `backlog` with its entry) → settled.
Route order is `owner`, then `flag`, then `fix`: flagging cannot clear an owner
condition, so the author is not sent to flag first.
`limit_decision` steps 6–7 use `is_declined_resolution` where they test `dropped`, and
their count key becomes `declined`. Not changed: below the limit, a `backlog` flag on a
security finding still settles, as today; that gap has its own backlog entry ("Agent
backlog flag settles a security finding below the round limit").
- **Trade-offs**: `Correct` (one map, one security rule, two callers) for one extracted
  helper and two judging paths below the limit; the narrower scope keeps old records'
  verdicts (`Correct`) at the cost of leaving today's per-lens looseness where no decline
  is present. Fixtures: partly flagged lens with a decline → `flag`; unmapped decline →
  `owner`; no-count lens with a decline → `owner`; owner-and-flag mixed → `owner`;
  `raised` with an unflagged finding → `owner`; `raised` with `applied` → `owner`; a
  finished v2.1 g- with a count-less round and one backlog per lens passes the
  migration's closure check as today.

### DD5 — The step-back answer is one line in any `findings` report of the round
From a phase's second counted round on, by a new exported
`counted_rounds($task_dir, $family, $letter, $file_path)` that wraps the private
`_round_count` (reading the version itself, as `_at_limit` does) and returns the count or
dies with the cause, so migrated and non-terminal runs do not count, as for
`third_round_refusal` and `limit_decision`. A count that cannot be computed refuses
`applied`, `declined` and `backlog` with the cause and the recorder's "put this to the
owner" wording (fail closed). Fixtures: one counted round after a migrated run is not
gated; an unreadable migrated-rounds record refuses with its cause. Then
the recorder refuses `applied`, `declined` and `backlog` unless at least one `findings`
report of the round has, in its author part, exactly one line `- step-back: yes — <what
changes>` or `- step-back: no — <why>`. It reuses `author_response_line($octets,
'step-back', $bound)`, so the line is read only above the reviewer's bound body, never
from it. The verb must be `yes` or `no` and the text after the dash non-empty. A report
that cannot be read (no bound, missing, digest mismatch, two step-back lines) is skipped,
not fatal; when no report qualifies, the refusal lists each `findings` report with its
own cause. `raised` and `--security` alone are not gated. Any report may hold it, so the
author writes it once where convenient; two reports holding different answers are both
accepted (the line is evidence, not a vote). Fixtures: wrong verb, empty text, answer
only in a reviewer body, answer in a second report when the first is unreadable.
- **Trade-offs**: `Correct` (an optional step gets skipped; this one is enforced) over
  `Simple` (one more refusal). A per-round file was rejected: it is a new record to
  preserve, digest and stage. Requiring it in every report was rejected: five copies.

### DD6 — Declines are counted where agent closes and audits already count
`phase_review_audit`'s per-round `resolutions` roll-up gains `declined` (counting
`is_declined_resolution`), and `status-aggregator-v2.1` L435's per-round `flags:` line
prints it. `dropped` becomes `declined` in: `limit_decision`'s `agent-close` hash; the
aggregator's record copy (L377), AGENT-CLOSED line (L390) and status-JSON field (L688);
the `control` message (TaskState L3629); `retrospective-extras.md` L69; and the
recorder's refusal text and POD (L76, L249, L271–273).
- **Trade-offs**: `Simple` (one name everywhere) over JSON-consumer continuity: no
  consumer of the `dropped` JSON key exists outside this repository's own tests.

### DD7 — Docs and the backlog
The glossary `flag` entry lists `applied`, `backlog`, `declined`, `raised` and notes
`dropped` as the pre-312.3 spelling of `declined` (a resolution value, distinct from the
window step's decline reasons); `settled finding` adds `declined`
(not security); `plan-review.md` § Author Response drops the separate v2.1 vocabulary
sentence (both formats now share `applied | declined`). The five skills' usage line reads
`<applied|backlog|raised|declined>`. Two backlog notes (b- FR8). Hash refresh in the
same commit as the edits.

## System Design
### Component Overview
- **`plan-review.md` § Weighing a finding**: the questions and line shapes (DD1).
- **`cwf-record-finding-resolution`**: records `declined` in any round; enforces the
  reason, the objective, the step back, the security refusal (DD3, DD5).
- **`CWF::TaskState`**: `is_declined_resolution`, `round_labels`, `counted_rounds`; below-limit settlement
  (DD4); counts (DD6).
- **`status-aggregator-v2.1`**: prints the decline count.

### Data Flow
1. Author writes Author Response lines (and the step-back line from round 2).
2. Recorder reads them under the bound, checks, writes the `resolutions` flag.
3. `control` → `limit_decision` (at limit) or `finding_resolution_refusal` (below) →
   close, fix round, or owner.
4. Status walk reads the same records and counts declines.

## Interface Design
### Data Models
- `resolutions` line: `finding <lens> <sha12> declined` (new); `… dropped` still parsed.
- Author Response: `- <lens>-<n>: declined — <reason naming an objective>`;
  `- step-back: yes|no — <text>`.

## Constraints
- Perl core only; `use utf8`. Hash-tracked: `TaskState.pm`, the recorder,
  `status-aggregator-v2.1`, `plan-review.md`, `glossary.md`; the skills' hash status is
  checked in d-.
- `.claude/skills/` is sandbox-blocked for writes: the five skill edits may prompt.
- No change to owner routes, lens detection or grading (312.2).
- FR4(a–e): (a, b) no new process spawn or git parsing; (c) decline and step-back text
  is read only from the author region under the body bound and is never echoed (counts
  only); (d) no new file, the `resolutions` write path is unchanged; (e) fail closed: an
  unmapped flag or a lens with no count settles nothing (DD4).

## Decomposition Check
- [ ] **Time**: No. [ ] **People**: No. [ ] **Complexity**: One concern.
- [ ] **Risk**: bounded by DD4's shared security test. [ ] **Independence**: No.

## Validation
- [ ] Each DD traces to a b- FR: DD1→FR1; DD2→FR6; DD3→FR2, FR5; DD4→FR3, FR5;
      DD5→FR4; DD6→FR7; DD7→FR1, FR6, FR8.

## Review: design

Run key: `ccf4e081a2cc-1795538909`

### Improvements Review

**State**: no findings

Summary: the design reuses the existing decline checks, the label map, the round count and the bounded author-line reader, and adds only what the requirements need; last round's hoisted finding-number check is in place

### Misalignment Review

**State**: findings

Summary: the step-back gate has the recorder script call a private round-count sub that is not exported and returns a list rather than a record, and it never says what happens when the rounds cannot be counted; an exported wrapper and a refusal that goes to the owner, as the round-limit check already does, would align it

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/design/ccf4e081a2cc-1795538909/misalignment.md`

### Robustness Review

**State**: findings

Summary: the below-limit closure list sends a round holding an owner-only raised flag to flag or fix first, contradicting its own owner-first order and today's behaviour, and omits a backlog flag whose entry is missing; the step-back check does not say it refuses when the round count cannot be read, so it could skip silently

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/design/ccf4e081a2cc-1795538909/robustness.md`

### Security Review

**State**: no findings

Summary: the new label check on every resolution value fails closed, a lens with no readable count still refuses declines, unmappable flags and declined security findings still go to the owner, and the narrower per-finding scope and shared round count add no attack surface

### Best-Practice Review

**State**: findings

Summary: the step-back gate makes the resolution recorder, a separate script, call the task-state module's private round-count routine, which takes a version argument and returns a pair; it needs an exported wrapper as the shared label map got

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/design/ccf4e081a2cc-1795538909/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 312.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
