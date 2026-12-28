<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 348
     Window start: 80ecfd93e9b690f42cf50c945292a8e61edf95df   Run key: 80ecfd93e9b6-1798465458
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; D4 names the four retention comments and the prose under the table (Correct)

I checked the design against the alignment set, the code it changes (`read_ledger`, `ledger_state`, `_compact_lines`, `belongs_to_run`, the start hook) and every place in the shipped docs, skills and scripts that states the attribution values or the retention rule.

The alignment set is slightly degraded: its header reports `defects: 1`, a truncated `applies-when` on `central-template-pool`. This plan touches no template or phase set, so the defect does not affect the review.

**Aligned**
- D1 changes one existing branch in `read_ledger`. It adds no second parser and no new read in the start hook.
- D2 stays in `_compact_lines`, the one function the ledger and the capture record both use. The capture record has no `agent_id`, so judging its lines alone preserves today's behaviour. `_compact_ledger` already sends the oversize case there.
- D3 reuses the reader's existing reason tokens and the existing `unavailable (<reason>)` form. The classifier prints the value as it receives it, so no consumer needs a new branch.
- D4 replaces copies with a pointer to one table, which is the repository's single-source pattern (`docs/conventions/cross-doc-references.md`).
- The plan adds no new helper, config setting, extension point or export, so none of the plan-time dead-code heuristics fires.

## Findings

1. **The design's list of statements to update misses several that D2 and D3 make false**
   D4 and "Existing code" name the reference table, the glossary's launch-ledger entry, the id-reuse paragraph, two `Common.pm` comments and the value lists. These also go stale:
   - `.cwf/lib/CWF/Common.pm`, comment above `REVIEW_RETENTION` (lines 819-821): it says ledger lines are dropped once their own run id's epoch is older than retention. The comment above `$RUN_LEDGER_BASENAME` (lines 799-802) says compaction is "by each entry's own run epoch". D2 makes both untrue for a resumed reviewer. The plan's "two comments in `Common.pm`" are the two that state D1's repeated-id rule (lines 1468 and 1683), not these.
   - `.cwf/lib/CWF/ArtefactHelpers.pm`, header comments of `_compact_ledger` (lines 385-393) and `_compact_lines` (lines 423-428): both state the per-line rule. The plan lists `_compact_ledger` as "stays", so its comment is easy to miss.
   - `.cwf/docs/skills/security-review.md` § "Run attribution", prose under the table: "The last two are deliberately separate tokens" (line 513) stops being correct once a row is added. The sentence saying `ledger-absent` and `ledger-unavailable` do not refuse the round (lines 531-533) must also cover `ledger-unusable`. The plan mentions only the table rows and the id-reuse paragraph.

   What to do: in D4, add the retention comments in `Common.pm` and `ArtefactHelpers.pm` to the D2 bullet, and say that the prose under the table is updated with the new row. Otherwise the acceptance criterion that every document matches the table can be ticked while the table's own section contradicts it.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: design reuses the existing reader, compactor and value format; its update list misses code comments that state per-line retention and the prose under the attribution table, which would contradict the new behaviour
```