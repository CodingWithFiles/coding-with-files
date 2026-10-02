<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 289.4
     Review anchor: 159e05dcd0987147aaab8b8df2a45395df4fe324   Run key: 159e05dcd098-1790873069
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 croak text parsed three ways: applied (`4139bfa5`) — one `CWF::TaskPath::unreadable_detail`, used at all three sites. The croak is not given a reason field: a helper beside the prefix is the smaller change, as the report says.
- 2 bare array from `select`: applied — `scalar @p`.

## Best-practice review: Task 289.4, implementation-exec

**What I read.** The whole changeset (all 3139 lines), plus every listed source:

- **Perl** (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`): I read `error-handling.md`, `io.md`, `subroutines.md`, `builtin-functions.md`, `regular-expressions.md` and `testing-debugging.md` in full, and checked `variables.md` for its scope rules.
- **Claude Code** (`/home/matt/analysis/claude-code-best-practice/best-practice-analysis/` and `explainers/`): I read `coding-best-practices.md` and searched the tree. These sources cover Claude Code configuration, and the changeset touches none of it (no `.claude/`, CLAUDE.md, hooks or agents), so nothing there applies.
- **Go and Postgres** (`/home/matt/analysis/golang-best-practice/best-practice-analysis/`, `/home/matt/analysis/postgres-best-practice/best-practice-analysis/`): both were readable. The changeset has no Go and no SQL, so neither applies.

**What the changeset does well against the Perl sources:**

- **Error handling (`error-handling.md`):**
  - Every trap copies `$@` into a lexical first (`if (my $err = $@)`, rule 184).
  - Every trap rethrows anything it doesn't recognise, and checks the broken-tree object before the string prefix (rule 182).
  - `-d` pre-gates are replaced by opening first and branching on `$!{ENOENT}`/`$!{ENOTDIR}`. This matches rule 171: an unreadable directory no longer reads as an empty one.
  - The code still catches with raw `eval`, which `error-handling.md` calls dated. The alternatives are native `try` (Perl 5.34+) or the non-core Try::Tiny, and the project is limited to core modules on older system Perls, so I am not raising it.
- **Regexes:** new patterns anchor with `\A`/`\z` (`of_phase`, `/\.md\z/`), per `regular-expressions.md` rules 149–150.
- **Exports:** new ones go through `@EXPORT_OK` only.
- **Tests:** each step records a failing run before its fix (`testing-debugging.md` rules 229, 232 and 234). TC-19 is honestly reclassified as a guard rather than a fail-first case.
- **State:** the new warned-once set is a file lexical, not a package variable (`variables.md` rules 51–52).

### Findings

1. **Three call sites read data back out of a formatted croak, each with a different regex.** Source: `error-handling.md` rules 179–180 ("Parsing data back out of a formatted message is brittle and couples the handler to the exact wording"). The sites are:
   - `.cwf/lib/CWF/TaskContextInference.pm`, `_infer_workflow_step`: `$err =~ /: ([^:\n]+?)(?: at \S+ line \d+\.)?\n?\z/`.
   - `.cwf/scripts/command-helpers/cwf-checkpoint-commit`, `phase_files`: `/\A\Q$CWF::TaskPath::UNREADABLE_PREFIX\E: ([^\n]*?)(?: at \S+ line \d+\.)?$/m`.
   - `.cwf/scripts/migrations/record-phase-sets`: a first-line match, then `s/ at \S+ line \d+\.\z//`.

   Each regex depends on two things about the croak text:
   - the exact wording of the croaks in `CWF::TaskPath` (`resolve_task_root` and the listing croaks); and
   - Carp's ` at FILE line N.` suffix, which is only there because those croaks have no trailing newline.

   Rewording a croak, adding a `\n`, or putting a `:` in the errno text changes what each site extracts, and each degrades differently. Checking for the prefix with `index` is an existing project pattern and isn't the problem. The problem is the new part: pulling the reason (the errno text) out of the message, three times over. The source's remedy is to let the handler get the reason without parsing:
   - one shared helper in `CWF::TaskPath` (e.g. `unreadable_reason($err)`); or
   - having the unreadable croak carry the reason as a field.

   The first is the smaller change.

2. **Consistency's `select` callback returns a bare array.** In `.cwf/lib/CWF/Validate/Consistency.pm`, `validate` passes `select => sub { my @p = parse_dirname($_[0]); @p }`. Source: `subroutines.md` rule 119 ("force scalar context on the returned expression: `return scalar @results;`"). It works today only because `walk_task_tree` calls `select` in boolean context (`next unless $opt->{select}->(...)`). The equivalent callback already in `.cwf/lib/CWF/TaskPath.pm:797` writes `scalar @p`, so this one diverges from both the source and the existing code. Minor.

### Considered, not raised

- **Consistency now returns an empty list when the tree can't be read.** Taken alone, rule 171 would argue against this. But it was decided at design (S3): Workflow is the one reporter of an unreadable directory. The pairing is documented in Consistency's header and in `cwf-manage`, and pinned end to end by `t/validate-walker.t` TC-7d.
- **`phase_files` returns `(undef, $reason)` instead of throwing.** Both callers handle it straight away, which is the checked-return exception `error-handling.md` accepts in Schwartz's dissent on rule 175.
- **`/^[a-j]-.*\.md$/` in `_infer_workflow_step` keeps `$`.** Its input has already passed `list_md_files`' `/\.md\z/`, so a trailing-newline name can't reach it.

```cwf-review
state: findings
summary: three sites (task inference, checkpoint-commit, record-phase-sets) pull the errno reason out of TaskPath's croak text with three different regexes tied to its wording and Carp's line suffix; Consistency's select callback returns a bare array instead of scalar
```