<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 299
     Review anchor: 493d81457f0dfa819c27f57fc83f1e6f1bf7c8bb   Run key: 493d81457f0d-1791206155
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 return undef in list context: applied in g- — bare `return` in canonical_refusal, canonical_error, _first_line_diff; grep-defined dropped.
- 2 cwf-new-subtask order: applied in g- — mkdir, then Write, then create.
- 3 --exact-title description: applied in g-.
- 4 unescaped cleanup path: applied in g- — `printable`.

## Best-practice review: Task 299, implementation-exec

**Sources consulted.** I enumerated all five listed directories, and every one could be read.
- **Perl** (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`): I read `error-handling.md`, `command-line.md`, `io.md`, `regular-expressions.md` and the return-value section of `subroutines.md`.
- **Claude Code** (`/home/matt/analysis/claude-code-best-practice/`): I read `explainers/skill-smells.md` and `best-practice-analysis/tool-use-requirements.md`.
- **Go and Postgres** (`golang-best-practice/`, `postgres-best-practice/`): I enumerated these but did not apply them, because the changeset contains no Go or SQL.

**What checked out clean against the sources:**
- **Catching errors.** Every new `eval` uses either `eval { …; 1 } or …` or copies `$@` into a lexical at once (`error-handling.md` §184). The changeset doesn't move to `try`/`Try::Tiny`, but that is justified: the project only allows core modules and must run on older system Perls.
- **I/O.** Decoding uses `Encode::decode(..., FB_CROAK)`, so bad UTF-8 is rejected (`io.md`, encoding section). Every `unlink` result is checked and warned on (`io.md` §129).
- **Regexes.** The new patterns anchor with `\A`/`\z` where it matters, use negated classes in `_lines_of`, and use Unicode properties in `$LINE_BREAKING` (`regular-expressions.md` §149/150/157/159).
- **Help text.** `cwf-checkpoint-commit` keeps `Getopt::Long` with an explicit `Configure`. All three helpers' usage/help text was updated for the new `-file` options (`command-line.md` §189/190).
- **Option parser.** `backlog-manager`'s hand-rolled parser still diverges from `command-line.md` §189, but that predates this change. The new `-file` branch rejects unknown keys by name, so I did not count it as a finding.

**Findings**

1. **`return undef` in a sub that is called in list context.** In `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/backlog-manager`, `canonical_refusal` ends `return undef if @$errs || …`. `cmd_validate` calls it in list context and has to filter with `grep { defined } canonical_refusal(...)` to drop the stray `(undef)` element. That is the hazard `subroutines.md` §124 describes: a bare `return;` gives an empty list there and makes the `grep` unnecessary. `canonical_error` (`or return undef`) and `_first_line_diff` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Backlog.pm` follow the same pattern, though their current callers use them in scalar context. Low severity: it matches the module's existing `return undef` style, and the workaround is correct today.

2. **The steps in `cwf-new-subtask` are out of order.** In `/home/matt/repo/coding-with-files/.claude/skills/cwf-new-subtask/SKILL.md` (lines 91–101), the prose says "Create the scratch leaf first…, Write the description… with the Write tool, then:", and the `mkdir -m 0700 -p` block only appears after that "then:". Read literally, that means Write first and `mkdir` second. If the Write tool creates the leaf directory itself, it gets umask permissions, and the later `mkdir -m` won't tighten an existing directory. That loses the 0700 leaf that `tmp-paths.md` calls for, and `read_free_text_file` does not check the leaf. The `cwf-new-task` version of the same procedure has the right order: mkdir, then Write, then create. This is the Stepless Workflow smell in `explainers/skill-smells.md`, where steps are not set out in order.

3. **The `--exact-title` description no longer matches its signature.** In `/home/matt/repo/coding-with-files/.claude/skills/cwf-backlog-manager/SKILL.md`, the `modify` signature now reads `(--id=SLUG | --exact-title-file=PATH)`, but the unchanged description under it still says "`--exact-title` matches exactly". The helper's own `usage_modify` lists all three forms. The skill should be updated to match, which `command-line.md` §190 asks for. This is minor.

4. **The path in the cleanup warning is not escaped.** The new cleanup warning in `backlog-manager` `main` (`could not remove $p: $!`) prints the path raw. Every other new message in this changeset escapes caller-supplied paths with `printable()`, and so does the shared reader. The `template-copier` and `cwf-checkpoint-commit` cleanup warnings print raw too. This is inconsistent with how the change formats its other error messages (`error-handling.md` §177). It is minor and only matters for a scratch filename containing control characters.

```cwf-review
state: findings
summary: backlog-manager's new canonical check returns `undef` in list context and filters it with grep-defined instead of a bare return; cwf-new-subtask tells the reader to Write the description before the mkdir, which can leave the scratch leaf not 0700; skill text still cites the inline --exact-title form; cleanup warnings print paths unescaped
```