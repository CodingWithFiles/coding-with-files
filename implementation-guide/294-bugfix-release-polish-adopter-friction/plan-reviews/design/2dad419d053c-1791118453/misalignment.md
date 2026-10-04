<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 294
     Plan revision: 2dad419d053c00728cf54cc8893947a6ec1b8953   Run key: 2dad419d053c-1791118453
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 parallel pool scanner: applied — the block goes into t/status-terminality.t.
- 2 Text::Wrap unexplained: applied — D1 records why it was rejected (three globals,
  including unexpand-to-tabs).
- 3 use_ok import and removal checklist: applied — D5 lists line 16 and cites
  design-alignment.md.

Misalignment review: c-design-plan.md, Task 294 (design)

The predecessor report's marker names misalignment and requirements, so it is the right input. All three of its findings show as applied in this design: FR3 is widened in D1, D3 now cites the existing "check you could not perform" section rather than restating the scratch location, and D5 names both lookups. None of them is re-raised here.

The alignment set is degraded: `defects: 1`, because the `applies-when` for `central-template-pool` was truncated. D2 edits a pool template, so I judged that entry on its summary. The design is consistent with it, because D2 edits the single pool file.

**Aligned with the codebase:**
- The `atomic_write_text` bytes contract in D4 matches the existing note at `plan-mechanical-check:142`. The fix for `best-practice-resolve:158` reuses that file's `Encode::encode` pattern at the call site.
- Deleting `WorkflowFiles::status_to_percent` in D5 consolidates onto the existing `TaskState::status_percent` without adding a third lookup.
- Exit 2 for a usage error in D1 is already used by 15 command-helpers.
- The attribution form in D1 matches `docs/conventions/commit-messages.md`.
- Hash bookkeeping cites `hash-updates.md`.
- No new module or abstraction is proposed. None of the dead-code plan-time heuristics fire, and the one removed export has no remaining production caller.

**Findings:**

1. **D2's "new pool-scan test" duplicates an existing pool-hygiene test.** `t/status-terminality.t` (lines 23–49) already globs `.cwf/templates/pool/*.md.template` and checks every shipped status token (the FR4b "template hygiene" block from Task 222). The verdict-token guard (`PASS`/`FAIL`/`✓`/… in table cells and in `Result`/`Verdict`/`Outcome` fields) is the same kind of check over the same files. Add it as a further block in that file, reusing its `@templates` list, and do not create a parallel scanner. Update Component Overview ("a new pool-scan test") to match.

2. **D1's hand-rolled 72-column wrap does not say why core `Text::Wrap` was not used.** This is the "parallel implementation" heuristic in `.cwf/docs/dead-code-audit.md`. `Text::Wrap` is a core module, so `docs/conventions/perl.md` allows it. It keeps existing newlines, and `$huge = 'overflow'` lets a word wider than the limit stand alone, which is the behaviour D1 specifies. It also counts characters on decoded strings. There is no in-repo wrapper either way (grep finds none). Either use `Text::Wrap` (note that `$columns` is the limit plus one), or record in D1 the specific behaviour it gets wrong, such as list indentation, so the hand-rolled version is a deliberate choice.

3. **D5 removes an exported symbol without the removal audit in `docs/conventions/design-alignment.md`, and it misses one reference.** That entry applies because D5 removes a named, exported sub. D5 lists the subtests at `t/workflowfiles.t:42–58` but not the import at `t/workflowfiles.t:16` (`use_ok('CWF::WorkflowFiles', qw(... status_to_percent ...))`). With that import left in place, the test fails once the export is gone. Cite the convention's checklist in D5 and add the `:16` import to the deletion list.

```cwf-review
state: findings
summary: template verdict-token guard should extend the existing pool-hygiene test in t/status-terminality.t rather than add a parallel scanner; hand-rolled commit wrap ignores core Text::Wrap without saying why; removing status_to_percent misses its use_ok import in t/workflowfiles.t
```