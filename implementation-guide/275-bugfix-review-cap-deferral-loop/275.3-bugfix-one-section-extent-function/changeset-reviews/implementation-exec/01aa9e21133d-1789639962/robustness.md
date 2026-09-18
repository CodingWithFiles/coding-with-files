<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 275.3
     Review anchor: 01aa9e21133d8d391920f27db7f5ab0f3e220a13   Run key: 01aa9e21133d-1789639962
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

I checked the production part of the changeset (lines 204–2453): Backlog.pm, MarkdownParser.pm, TaskState.pm, ContextInheritance/Core.pm, WorkflowFiles.pm and TaskPath.pm, plus the scripts `backlog-manager`, `cwf-checkpoint-commit`, `cwf-record-code-review-disposition`, `security-review-changeset`, `cwf-markdown-reader` and the migration script. I checked each change against its callers and inputs in the live code.

**What holds up:**
- **`anchor_get`:** every caller uses list context, so none can hit the scalar-context croak; I grepped the whole repo outside the tests. When the Task Reference section is cut short, each caller stops and says why. None of them silently falls back to the wider review window.
- **`write_tree`:** it won't write a tree whose parse hit a structure error. Before writing anything, it also checks that its output reads back as the same tree. `backlog-manager` checks both files before writing either.
- **`_task_reference_set`:** it refuses before any branch that writes, so a cut-short section can't get a second key.
- **`plan_review_states_get`:** an undecidable record returns an empty map. `plan-round-resolve` then reports the earlier result as "not supplied", which only means more review work.
- **Review-round readers:** the rule for where a lens section ends now agrees between `_collect_review_states` and `read_verdicts`. `_judge_round` checks for an undecidable record before the paths that could let a round close.
- **Imports:** there are no import cycles, and `carp` and `croak` are imported where they are used.
- **Section patterns:** `$REF_SECTION_RE`, `$STATUS_SECTION_RE`, `$DISPOSITION_HEAD_RE` and the Task Reference pattern in Consistency.pm can only match real headings. The new croak in `section_bounds` can't fire for them.

**Findings (all low severity, advisory):**

1. **A project file can crash `alignment-resolve`.** In MarkdownParser.pm (changeset ~1050), `section_bounds` croaks when its pattern matches a line that isn't a heading, and the comment says only a programming error can cause that. But the pattern at `alignment-resolve:110` is `^##\s+Index Entry\s*$`. Its `\s+` accepts a vertical tab, form feed or CR, and the heading rule allows only a space or tab. A project convention file with such a line makes `has_section` croak (`alignment-resolve:250`). The whole run aborts, where an unreadable file would just score 0. The fix is to change the pattern's `\s+` to `[ \t]+`.

2. **A correct exec file can be refused, and the message gives no line.** In TaskState.pm `_collect_review_states` (~1633–1640), once a lens has been seen, a `**State**:` line under a heading of another level makes the round undecidable. That applies anywhere later in the file, for example an unfenced quote in Lessons Learned. Before this change such a line was ignored. Refusing is the safe direction, but the `carp` in `_judge_round` (~1360) names only `orphan-state`, so the user has to hunt for the line. The fix is to include the line number in the returned class.

3. **`cwf-markdown-reader` fails to start if run through a symlink.** At ~2165 it finds its library relative to the path it was invoked by. Through a symlink that path is wrong, and the script dies at compile time with `Can't locate CWF/MarkdownParser.pm`. The old reader was a single standalone file. The skills call it by its repo path, so the normal workflow is unaffected. `.cwf/docs/reference/cwf-markdown-reader.md:240-254` does not mention this limit; either document it or resolve the symlink.

**Optional hardening (not findings):** `write_tree` guesses the file kind when `_kind` is missing (~508). A hand-built tree could be required to state it. The "would read back as a different tree" refusal could also name the first entry that differs.

```cwf-review
state: findings
summary: an Index Entry heading separated by a vertical tab or form feed in a project convention file crashes alignment-resolve through a croak documented as programmer-only; orphan-state refusal gives no line; reader breaks when symlinked
```