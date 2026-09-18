<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 275.3
     Review anchor: 01aa9e21133d8d391920f27db7f5ab0f3e220a13   Run key: 01aa9e21133d-1789648752
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

I checked the changeset against existing code, looking for anything it duplicates or could have reused. Mostly it removes duplication rather than adding it:
- The copied heading-parsing functions in context-inheritance-v2.0 and v2.1 are deleted; both scripts now use `CWF::ContextInheritance::Core`.
- Three copies of the Template Version reader are replaced by `CWF::WorkflowFiles::template_version`.
- Three versions of the Task Reference heading pattern are replaced by `$TASK_REFERENCE_RE`.
- `cwf-markdown-reader` now uses `headings` and `heading_extent` from `CWF::MarkdownParser`.
- `_task_reference_key_scan` and `_task_reference_insert_point` are merged into `_task_reference_locate`.

A search of `.cwf/` still turns up a few separate copies:
- The "any heading ends a lens" pattern is written twice: `.cwf/lib/CWF/TaskState.pm:3036` and `.cwf/scripts/command-helpers/security-review-changeset:1289`.
- `context-manager.d/version:76-78` has its own presence checks.
- `CWF::Common::md_section` finds section ends separately.

Each has a recorded reason for staying separate in `.cwf/docs/reference/cwf-markdown-reader.md:377-430`, so I did not count them as findings.

Findings (advisory, all minor):

1. **Unused fallback in `write_tree`** (`.cwf/lib/CWF/Backlog.pm:467`). When a tree has no `_kind`, it guesses the kind from whether any entry has a `task_num`. Every tree that reaches `write_tree` comes from `_parse_tree`, which always sets `_kind`. That covers the six call sites in backlog-manager, both tests in `t/backlog-structure.t` and the POD example. Removing the guess, or refusing a tree with no `_kind`, is less code and can't guess wrong (R3).

2. **`heading_text` matches each heading twice** (`.cwf/lib/CWF/MarkdownParser.pm`). It calls `heading_of`, which strips the line ending and matches `$HEADING_RE`, then does both again to get the raw text. One private helper returning the `#` run and the raw text would keep that logic in one place (R2/R3). Only `CWF::Backlog` uses it.

3. **Anchor reads and writes scan the Task Reference section twice** (`anchor_get` and `_task_reference_set` in `.cwf/lib/CWF/TaskState.pm`). `_task_reference_locate` already builds the fence map and finds the section's bounds. `find_field_line_lines` then does both again to find the exact field line. Reusing the located bounds would avoid the second scan (R4). This is only equivalent if the whole section is searched for the exact pattern, not just the locator's first rough match. The cost is small, so I'd leave it unless that code is being changed anyway.

Nothing else re-adds a helper that already exists.

```cwf-review
state: findings
summary: the changeset mostly removes duplicate heading and section-end code; three small leftovers: write_tree guesses a tree kind that every parsed tree already carries, heading_text runs the heading match twice, and anchor reads and writes scan the Task Reference twice
```