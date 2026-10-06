<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 301
     Plan revision: 4743dc6863404f262fe5ee4a4f67acce24641d99   Run key: 4743dc686340-1791270700
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 retire refusal unspecified / shared lookup: applied — FR13b states retire's refusal, NFR3 puts it in the shared lookup, AC7 asserts it.

I reviewed the requirements plan with the misalignment lens. I checked it against the alignment set, the current `CWF/Backlog.pm` and `backlog-manager` code, and both change records.

**Previous round.** The prior report is marked for the misalignment lens. All four of its items were applied, and I confirmed each in the current file:
- FR11 no longer cites run keys as precedent; it justifies the suffix on its own terms.
- NFR4 now mirrors `add`: inline or file form, with the skill directing agents to the file form.
- The hash-updates citation is kept only for hash-recorded files.
- FR13a adds the glossary entry.

**This round's edits.** The uncommitted edits add FR13b (validate reports a `## Task N:` that appears more than once), FR13c (a one-off merge of the Task 243 duplicate) and matching changes to AC6 and AC7. The Task 243 duplicate is real: it is at `CHANGELOG.md:7416` and `:7508`, as the plan says. FR13b keeps the existing rule that only structure rules block writes (`%STRUCTURE_RULE`, `backlog-manager:67`), so "writes that do not touch that task still work" fits current behaviour. Making FR13c a human edit is consistent with FR13b's "no mechanical repair" decision and doesn't reinvent anything.

One finding.

1. **FR13b gives `retire` a new refusal that nothing else in the plan specifies, and it skips the shared lookup both callers use** (FR13b, last bullet).
   - FR13b says "Only `retire` and the writer refuse it (FR14)". FR14 specifies the writer's refusal, but no requirement or AC specifies `retire`'s. FR10 and AC5 are silent, and AC7 covers only validate and `normalise`.
   - Today `retire` does not refuse. It calls `find_changelog_entry_by_task_num` (`backlog-manager:592`), which returns the **first** match (`.cwf/lib/CWF/Backlog.pm:851-859`). So on a duplicate it silently writes into whichever entry comes first. The plan reads as if this is existing behaviour; it is a change.
   - NFR3 says the writer and `retire`'s bootstrap share one CHANGELOG entry-creation path. The natural place for the duplicate refusal is therefore that one lookup: have it return every match, or refuse when there are several. That avoids two separate checks that could drift apart.
   - Fix:
     - State `retire`'s refusal explicitly, in FR10 or FR13b. It should name the matching lines and point to the human-mediated merge.
     - Add an AC assertion that `retire` against a duplicated task number writes nothing.
     - Have NFR3 require the shared lookup to detect the duplicate, rather than leaving each caller to check for itself.

Notes:
- The alignment set has one defect: the `applies-when` for `central-template-pool` is truncated. It does not bear on this plan.
- No inputs were missing that I needed. The two `plan_source_history` keys `BACKLOG-008/009` and `CHANGELOG-006/007` are validation rule IDs, not file paths.
- I did not read the committed-history artefact or the source-history artefacts. The uncommitted diff and the current file covered this round's change, and no finding turned on history.

```cwf-review
state: findings
summary: the plan says retire refuses a duplicated CHANGELOG task entry, but no requirement or acceptance test specifies it, and today retire silently picks the first match through the shared lookup that should carry the refusal for both callers
```