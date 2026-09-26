<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 285
     Review anchor: d792e34adf31a0fb1a9412dc1f6e09a068036409   Run key: d792e34adf31-1790425498
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I read all 22 Perl best-practice files (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`) and the Perl code in the changeset:
- `.cwf/lib/CWF/{TaskLayout,TaskState,WorkflowFiles,SubtaskGate,Validate/Workflow}.pm`
- `.cwf/scripts/migrations/record-phase-sets`
- `status-aggregator-v2.1`, `template-copier-v2.1`, `security-review-changeset`, `cwf-manage`
- the new and changed tests under `t/`

I skipped the ~320 `implementation-guide/**` diffs. They are the migration's one-line `Phase Set` backfill.

The other listed sources don't apply, and I did not review against them. The changeset has no Go and no SQL, so the golang and postgres directories are out. I enumerated the claude-code directories and read `coding-best-practices.md`. They cover `.claude/` configuration, CLAUDE.md, hooks and skills, and the changeset touches none of those. All sources were readable.

**Consistent with the Perl sources:**
- **Command line (command-line.md 187/189/190):** the migration uses core `Getopt::Long` with `no_ignore_case`/`no_auto_abbrev` set, and `--help`/`--usage` come from POD placed after `__END__`. The options, messages and POD agree.
- **In-place rewrite (command-line.md 188, io.md):** the plan file is rewritten through `atomic_write_text`, which writes a temp file and renames it. It is report-only by default and never overwrites an existing record.
- **Reading (io.md encoding rule and 131–133):** `recorded_phase_set` does a bounded read (`read_regular`, 1 MiB cap) and decodes strictly (`decode('UTF-8', …, FB_CROAK)`).
- **Error handling (error-handling.md 171 "when not", 176):** returning sentinel states for expected outcomes is justified. Library warnings go through `carp`.
- **Regex anchoring and flags (regular-expressions.md 149/150, `/a`):** `\z` is used, and the new patterns carry `/a` or `/aa`.
- **Exports and builtins (modules.md 223, builtin-functions.md 111):** only `@EXPORT_OK` is extended, and `map`/`grep` are used in block form.
- **Tests (testing-debugging.md 232/233):** failure and edge cases are well covered (FIFO, symlink, oversize file, NBSP, crafted slugs, unreadable file, root skip).

**Findings (advisory):**

1. **The writer's validation regex lets a newline through, so the POD's guarantee is false.** Source: `regular-expressions.md` #158 ("`\s` also eats newlines"), plus the `\z` discipline in #150.
   - `CWF::TaskState::phase_set_record_set` validates the joined value against `$CWF::WorkflowFiles::PHASE_SET_KEY_RE`, whose separator `,\s*` and tail `\s*\z` both match `\n`.
   - A name with a leading newline, such as `"\nb-requirements-plan.md"`, passes the check. `_task_reference_set` then writes the value verbatim (its own comment says unvalidated values "can write extra physical lines"). The record ends up split across two physical lines, and the reader's strict match rejects the first one as malformed.
   - This contradicts the new POD: "this writer can produce only a line the reader accepts, and a name carrying a newline cannot write a second line."
   - Nothing reaches this today, because every caller passes phase-set names. The guarantee is still stated and not enforced.
   - Fix: use a literal space in the separator (`, ?` or `[ ]*`) and no trailing `\s*` in the key regex. Alternatively, have the writer reject any name that fails `\A[a-j]-[a-z-]+\.md\z` before joining.

2. **Minor, test code only: a write handle is used unchecked.** Source: `io.md` 129/130 (check every open, print and close; a failed flush is only reported at `close`) and 136 (brace the filehandle in `print`).
   - In `t/subtask-gate.t` TC-22 the fixture does `print $fh …; close $fh;`. The print is unbraced, and neither the print nor the close is checked.
   - A lost write would show up as a confusing assertion failure rather than a clear I/O error.
   - Fix: `print {$fh} …; close $fh or die $!`, or use the `write_file` fixture the other new tests already use.

```cwf-review
state: findings
summary: the Phase Set writer's validation regex lets a newline through its separator and tail, so a newline-carrying name can split the record across physical lines the reader rejects, contradicting the writer's documented guarantee; one test fixture writes a file without checking print or close
```