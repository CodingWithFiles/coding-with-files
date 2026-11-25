# Finding resolution weighed by objectives - Implementation Plan
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 43e45b9efa6b75171f0665b199e4a64f39f7e4f4
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Carry out c- DD1–DD7 (b- FR1–FR8).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskState.pm` — `%RESOLUTION`/`$RESOLUTION_LINE_RE` gain `declined`
  (keep `dropped`); new private `_is_declined_resolution` and exported `round_labels`,
  `counted_rounds`; `_limit_decision` step 5 calls `round_labels`, steps 6–7 use the
  predicate and count `declined`; `finding_resolution_refusal` gains the declined-round
  path (c- DD4); `phase_review_audit` roll-up counts `declined`; `control` text L3629.
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` — `declined` replaces
  `dropped` (refused with a pointer); label range check for every value; objective
  check; step-back gate; limit computed for `g-` `applied` only; POD.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — L377, L390, L435, L688.

### Supporting Changes
- `.cwf/docs/skills/plan-review.md` — new `#### Weighing a finding` under § The header,
  and the Author Response block; vocabulary paragraph rewritten; REDUCE steps 3–4 link.
- `.cwf/docs/glossary.md` — `flag`, `settled finding`, `important finding`,
  `security finding`, round-limit condition 6.
- `.cwf/docs/skills/retrospective-extras.md` L69.
- `.claude/skills/cwf-requirements-plan/SKILL.md`, `.claude/skills/cwf-design-plan/SKILL.md`,
  `.claude/skills/cwf-implementation-plan/SKILL.md`,
  `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`
  — Step 8a usage line and at-limit paragraph (sandbox-blocked path: the edit may prompt;
  not in `script-hashes.json`, so no hash refresh).
- `.cwf/security/script-hashes.json` — every hashed file above.
- `BACKLOG.md` — two "Task 312.3:" notes (b- FR8).
- Tests: `t/cwf-record-finding-resolution.t`, `t/limit-decision-agreement.t`,
  `t/limit-decision-units.t`, `t/closure-gate.t`, `t/status-aggregator-walker.t`.

New parts, with trade-off (312 b- NFR3): one private predicate (`_is_declined_resolution`
holds the alias in one place; nothing outside the module needs it); two exported subs
(`round_labels` replaces an inline map, net ~0 lines; `counted_rounds` is a 6-line
wrapper so the recorder does not reach a private sub); one
resolution value; one doc subsection. No new file, helper or record.

## Implementation Steps
### Step 0: Integrity baseline
- [ ] `cwf-manage validate` clean except the 3 sibling-branch CONSISTENCY items (baseline);
      `git log <manifest-last>..HEAD -- .cwf/security/script-hashes.json` noted.

### Step 1: Tests first (red)
- [ ] Recorder: `declined` below and at the limit; refusals — no line, wrong verb, no
      reason, no objective, security (lens, `security:` key, `--security`),
      `--resolution=dropped`, `<lens>-<count+1>` for `applied` and `declined`; a lens with
      no readable count: `declined` refused with its cause, `applied`, `backlog` and
      `raised` recorded; step back — round 2 without it refused, with it recorded, only
      in a reviewer body refused, wrong verb, empty text, second report used when first
      unreadable, two reports both lacking it → refusal names each with its cause,
      `raised` not gated, `--security` alone not gated (also with the phase file
      missing), round 1 not gated, migrated predecessor not gated,
      uncountable (unreadable migrated-rounds record; missing phase file) refused; every new
      refusal's message names the missing line (b- NFR2).
- [ ] Gate below the limit (`finding_resolution_refusal` via `control`): {declined},
      {declined, backlog}, {backlog} close; {declined, applied} → `fix`; {declined,
      raised} → `owner`; partly flagged lens with a decline → `flag`; unmapped decline,
      no-count lens with a decline, declined security, decline then `--security` → `owner`;
      owner-and-flag mixed → `owner`; `raised`+unflagged and `raised`+`applied` → `owner`;
      {declined, backlog with no entry} → `owner`.
- [ ] At the limit: {declined, applied} agent-closes with `declined 1`; decline then
      `--security` → owner; legacy pair kept byte-unchanged in
      `t/limit-decision-agreement.t` plus one added row (minor `dropped` agent-closes);
      adding a flag to a legacy record leaves its `dropped` line.
- [ ] Walk: decline count below and at the limit; legacy `dropped` counts one.
- [ ] Migration: a finished v2.1 g- with a count-less round and one backlog per lens
      passes `closure_refusal` as today.
- [ ] Rename the recorder-level `dropped` cases in `t/limit-decision-agreement.t` AC2 to
      `declined`; update `t/limit-decision-units.t` TC-16 if a skill's links move.

### Step 2: `CWF::TaskState` (c- DD2, DD4, DD6)
- [ ] Value, predicate, `round_labels` (extract L3979–3986), `counted_rounds`.
- [ ] `_limit_decision` uses both; `finding_resolution_refusal` declined-round path,
      route order owner → flag → fix; roll-up and `control` text.

### Step 3: Recorder (c- DD3, DD5)
- [ ] Range check before the per-value blocks, against `round_labels($rec)`: a label not
      in the map is refused for every value; a lens whose count is unreadable refuses
      `declined` only (c- DD3), the other values pass as today.
- [ ] `declined` block; objective regex `\b(?:Useful|Correct|Simple|Efficient)\b`.
- [ ] Step-back gate, inside the `if (defined $res)` branch and only for `applied`,
      `declined` and `backlog` (so `raised` and `--security` alone never reach it):
      `review_wf_file` and `counted_rounds` inside one eval; a failure of
      either refuses `applied`, `declined` and `backlog` with its cause and "Put this to
      the owner"; then `author_response_line(…, 'step-back', …)` over the round's
      `findings` reports.
- [ ] Limit computed for `g-` `applied` only; update the tests of the dropped
      "cannot tell the limit" refusal; POD.

### Step 4: Aggregator (c- DD6)
- [ ] Four sites; JSON key `declined`.

### Step 5: Docs (c- DD1, DD7)
- [ ] `plan-review.md` subsection; glossary; `retrospective-extras.md`; five skills
      (Step 8a cites `plan-review.md#weighing-a-finding`, usage line, at-limit paragraph
      cut to the command and owner route).
- [ ] Rename sweep (`design-alignment.md` § 3): `git grep -n dropped` over `.cwf/`,
      `.claude/`, `t/`; only the legacy reader, its tests and unrelated senses remain;
      run the walk and `control` and grep their output.

### Step 6: Hashes and backlog
- [ ] Refresh every touched hashed file per `hash-updates.md`, same commit as the edits.
- [ ] Two backlog notes.

### Step 7: Gates
- [ ] `prove -rQ t/` green; `cwf-manage validate` shows only the baseline items;
      `backlog-manager validate` clean.

## Code Changes
### Before
```perl
my %RESOLUTION = map { $_ => 1 } qw(applied backlog raised dropped);
```

### After
```perl
my %RESOLUTION = map { $_ => 1 } qw(applied backlog raised declined dropped);
sub _is_declined_resolution {
    my ($r) = @_;
    return defined $r && ($r eq 'declined' || $r eq 'dropped') ? 1 : 0;
}
```

## Test Coverage
Step 1's list; e- maps it to b- ACs.

## Validation Criteria
Step 7, plus the rename sweep's empty result.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `c0817b714d33-1795539645`

### Improvements Review

**State**: no findings

Summary: this round only adds tests for behaviour the design already requires and says where the step-back check sits; the reused round-count, label-map and author-line code exists as cited, and no smaller option holds up

### Misalignment Review

**State**: no findings

Summary: the plan extracts the existing label map, wraps the private round count as the round-limit check already is, puts the step-back check inside the recorder's existing resolution branch so a security designation alone bypasses it, and reuses the author-line reader and security test

### Robustness Review

**State**: no findings

Summary: the step-back check now runs only for applied, declined and backlog, with tests that a security designation on its own is exempt and that a refusal names each report's own cause; owner escalation stays open whenever the round's reports cannot be read

### Security Review

**State**: no findings

Summary: the step-back check now runs only when a resolution is recorded, so marking a finding as security or escalating it to the owner cannot be blocked by an unreadable phase file or round count; declining a security finding is still refused and sent to the owner, and the plan adds no attack surface

### Best-Practice Review

**State**: no findings

Summary: the final round only adds failure-path tests and narrows the step-back check to the resolutions it governs, consistent with test-first and error-path testing practice; the exported round-count wrapper asked for at design is in place

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 312.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
