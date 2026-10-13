<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 302.6
     Plan revision: 8519e7aea988262c9cb0fc096a77963db25f1d19   Run key: 8519e7aea988-1791886426
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — stated as an extension of _replay keeping the add commits of migrated, blank and migration-record paths; migration commit defined as the commit changing the headers to 2.2.
- misalignment-2: applied — renamed migrated-rounds record (file `migrated`); added to the glossary list with migration commit; disposition fixed.

I found two problems under the misalignment lens. The first is that the design says the boundary and blank records' provenance check reuses the existing phase-set history replay. That replay cannot do the check. The second is that the new "boundary" record takes a name the glossary already uses for something else, and D4 still uses blank-record text for migrated phases.

**Inputs**
- **Alignment set:** the header shows `defects: 1`, because central-template-pool's `applies-when` is cut off. I applied it on the part that is visible. I also applied the glossary, design-alignment, perl and shell-hygiene entries.
- **Last round's misalignment report:** its marker names misalignment. Its one finding has been applied. D9 now splits the version check the way phase sets are split: a header-only check on every call, refusing mixed headers, and `format-version-changed` reported by `cwf-manage validate` from `CWF::PhaseSetHistory`'s `_replay`. `format_version_of_task` makes no git call.
- **Requirements-phase misalignment report:** its marker names misalignment. All three findings are still honoured: the `Template Version` header, the v2.2 vocabulary, and the migrations-directory pattern with library writers (D10).
- **Change records:** read as context only. The uncommitted change is just the status line.
- **Source histories:** none was needed. Both findings rest on `.cwf/lib/CWF/PhaseSetHistory.pm` and `.cwf/docs/glossary.md`, which I read at HEAD. `PhaseSetHistory.pm` is not in the plan's cited source set.
- **`b-` amendments (FR10, FR11, NFR4):** these match D9 and D10. That covers header-only refusal on every call, created-version detection in validate, the boundary record, report mode keeping the reasons, re-running the closure gate, and the new accepted risk.

**Findings**

1. **The provenance check for boundary and blank records is a new history rule, but the plan says it comes from the existing replay.** (Component Overview, `CWF::PhaseSetHistory` / `cwf-manage validate` bullet; D10, "Boundary and blank records grant nothing…"; Refusal and report classes, validate line.)
   - `_replay` (`PhaseSetHistory.pm:211–284`) only records where carrier plan files came from. At `:275–276` it drops every added path that is not `a-task-plan.md`, `a-plan.md` or `plan.md`. It never records the commit that added `<family>-reviews/<phase>/boundary`, `blank`, or `.migrations/v2.2/<tree>.md`.
   - So the check needs a rule the code does not have. That contradicts "no new history rule" in D9 and in "Not chosen".
   - "The tree's migration commit" is also undefined, and D10's own commit steps make it ambiguous. When a tree has judgement items, the migration record is first committed in the judgement commit, step (1). The boundary and blank records land later, in the mechanical commit, step (2). Keying on the commit that added the record would therefore report every boundary in such a tree.
   - **Action:** say this is an extension of `_replay`, not a reuse. The same single `log --diff-filter=ADR` pass over `implementation-guide/` already outputs these paths, so keep their add commits instead of dropping them at `:276`. Then define the migration commit precisely, for example as the commit that changed the tree's headers to `2.2` (the mechanical commit). Drop "no new history rule", or reword it to "no second history walk".

2. **"Boundary record" reuses an existing glossary term, and the related text is now out of step.** (D10 item 3; D4 dispositions; Component Overview, glossary list.)
   - The glossary already uses "boundary" for the producer's run boundary (`glossary.md:603`, and in the same sense at `:669` and `:805`). The design has a run boundary of its own: D2, and Data Flow step 2. A file named `boundary` sitting beside run directories, and counted against them, will be read as that.
   - D4's disposition for a migrated phase is still `not supplied: this record intentionally blank, reason v2.2 migration backfill`. Since `previous_round` now returns `migrated` from the boundary record, that text is wrong for every migrated phase that does have records.
   - The glossary list does not include the new record.
   - **Action:** give the record a name that does not collide, such as "migrated-rounds record". Add it to the glossary list. Make D4's `migrated` disposition use the record's own fixed text.

```cwf-review
state: findings
summary: the migration-provenance check for boundary/blank records is claimed to reuse the phase-set history replay, but that replay only tracks plan-file creation and drops every other added path, and 'the migration commit' is ambiguous because the record and the boundaries land in different step commits; the new 'boundary' record also collides with the glossary's existing 'run boundary', and the migrated-phase disposition still quotes the blank-record text
```