<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 289.5
     Review anchor: a1199de38e5041f2b2ad920d105e5770c8554c2d   Run key: a1199de38e50-1790929083
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 overlong comment line in TaskLayout: applied — rewrapped.
- 2 `_check_hook_trap` four args, two channels: applied — the walk slurps and reports an unreadable file; `_check_hook_trap($src, $rel, $violations)` has one output.

**Best-practice review of the 289.5 implementation-exec changeset: 2 low-severity findings, advisory only.**

I read every listed source. The changeset contains only Perl code, Perl tests, task docs and `BACKLOG.md`, so the Perl sources are the ones that apply. No Go or SQL appears, so the golang and postgres sources don't apply. The claude-code sources cover `.claude/` configuration and hook registration, which this changeset doesn't touch: the hooks it validates are CwF's own scripts.

**Where the changeset follows the Perl sources:**
- **Regex flags and anchors** (`regular-expressions.md`):
  - `$TASK_NUM_RE` gains `/aa`. This is the "/a or /aa when you mean ASCII" advice, and the comment correctly notes that a `qr//` keeps its flags wherever it is interpolated.
  - New patterns anchor the whole string with `\A`/`\z`, never `\Z`.
- **Catching errors** (`error-handling.md`):
  - `$@` is copied into a lexical before it is inspected (184).
  - Errors that aren't ours are re-thrown, both through `rethrow_if_broken` and through `die $err` (182).
  - `eval { …; 1 } or …` avoids the false negative when an error value is false.
  - `WorkflowFiles::list` reports failure with `croak` (176), so the message points at the caller.
- **Raising errors**: `list` now separates ENOENT from other `lstat` failures and throws on the rest instead of treating an unchecked directory as empty (171 and 175).
- **Scoped globals** (`variables.md` 53/54): `local $SIG{__WARN__}` is localised and set in one statement, inside the loop body.
- **Imports and modules** (`modules.md` 223/227): `use Errno ()` and `use CWF::TaskPath ()` import nothing, and only core modules are used.
- **Documented exit codes** (`command-line.md` 190, `documentation.md` 178): the change from exit 3 to exit 1 is written into the POD `EXIT STATUS`, and a test checks that text.
- **Failure-path tests** (`testing-debugging.md` 232/233): there are tests for each unreadable case, for an error that carries the prefix text without starting with it, and for a source-rule check after a heredoc line reading `__END__`.

**Checked and not raised:**
- **Text-matching on the unreadable prefix.** Matching `$UNREADABLE_PREFIX` text rather than an exception class goes against `error-handling.md` 179/180. All three earlier best-practice rounds marked it out of scope, and the BACKLOG entry "One unreadable-directory handler in TaskPath" tracks it. This change makes the match safer by requiring the prefix at the start.
- **Parsing File::Find's "Can't opendir" warning text.** This also ties the code to message wording (179/180). If the wording changes, the warning gets through rather than being swallowed. The per-directory mode check still reports the directory, so nothing fails open, and TC-6 asserts that no warning escapes. Acceptable.
- **`$!` handling.** It is turned into a string at each call site before anything can overwrite it. `diag_path` and `_slurp` (on its failure return) make no system calls that would change `$!`.
- **Consistency.pm.** Removing the `File::Basename` import leaves no `basename` call in that module.

**Findings:**

1. **One comment line far exceeds the file's wrap width** (`code-layout.md` #9, line-width limit; #13, code in paragraphs). The edit to the `report_label` header comment joined two lines into one of about 128 columns. The neighbouring lines wrap at about 78. Re-wrap it to match. Location: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskLayout.pm:124`.

2. **`_check_hook_trap` now takes four positional arguments and reports through two channels** (`subroutines.md` 116, named arguments beyond three parameters). It pushes `hook_trap` rows straight into `$violations` but sends unreadable files through the `$report` callback. It is a private helper with one caller, so this is minor. Having it return a status, or always use `$report`, would give it one output path. Location: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm`, `_check_hook_trap` and its call in the hook walk's `wanted` callback.

```cwf-review
state: findings
summary: one header comment in TaskLayout.pm is joined into a ~128-column line where the file wraps at ~78, and the hook-trap checker takes four positional arguments and reports problems through two different routes; both minor
```