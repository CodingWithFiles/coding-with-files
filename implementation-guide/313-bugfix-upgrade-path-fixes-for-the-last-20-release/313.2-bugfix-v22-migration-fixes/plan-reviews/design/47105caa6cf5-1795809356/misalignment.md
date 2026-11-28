<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 313.2
     Window start: 47105caa6cf500aff989a9392f31c119e5296583   Run key: 47105caa6cf5-1795809356
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — resolved by improvements-1: the comparison no longer uses the parser, so it needs no extension for the Changes and Untouched lists (Correct)

Misalignment review: design plan for task 313.2 (round 3)

What I checked: the plan as it stands; the alignment set (18 entries, 0 dropped, 1 defect: `central-template-pool`, whose applies-when was truncated and which does not apply here); my previous-round report; and the changeset. The changeset touches only the plan file (production 0), so there was nothing for the changeset rubric to run on. I checked the plan's claims against `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (`record_state`, `write_record`, `changed_paths`, lines 169/222, `%cause` at 330–331), `.cwf/lib/CWF/IO.pm` (`$DISPLAY_ESCAPE`, `display`, `read_stdin_line`) and `CWF::TaskPath::diag_path`. Of the 8 in-scope sources, 3 were not supplied because of the path cap. That did not affect this review, because I read the files directly.

Last round's findings are both applied:
- D3's git-failed line now takes its cause text from the file-scope `%cause`.
- D1 now cites the file reads' list-context shape and leaves `read_stdin_line` as it is.

New this round, and aligned:
- D6 adds U+061C to the existing `$DISPLAY_ESCAPE` class rather than adding a second escaper.
- D3 routes the clean-tree refusal and the `unreadable` listing through `display`. That matches the script's other listings (lines 183, 211–213). The listing at line 222 currently uses `diag_path`, which escapes C0 controls only.
- The `present` key is derived from the `defined $octets` test that `record_state` already makes.
- Hash refresh follows `.cwf/docs/conventions/hash-updates.md`.

## Findings

1. **D4 step 4 compares on lines that `record_state`'s parser does not read**
   D4 says the planned record and the working copy are both parsed by `record_state`'s line parser, split out as `parse_record`, and compared on the id → `found` maps and on the `## Changes` and `## Untouched` lines. The parser today (`migrate-v2.1-to-v2.2:515-523`) reads only `State:`, `HEAD:`, `### id`, `reason:` and `- found:`. It ignores the `- <change>` lines that `write_record` writes under `## Changes` and `## Untouched` (lines 538–539). So splitting out the existing parser, as written, gives a comparison that cannot see a change-list difference, and the stale-change-list case this round added would still be missed. Fix: say that `parse_record` is extended to collect the `## Changes` and `## Untouched` lists, with the same whitespace trimming as `- found:` so the comparison stays like with like. Also say that `record_state`'s other callers (the waiver fallback, D3) ignore the new keys.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the record comparison is said to reuse the existing record parser on the change and untouched lists, but that parser does not read those lists, so it must be extended or a stale change list is still missed
```