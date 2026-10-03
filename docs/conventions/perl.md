# Perl

## Index Entry
- **Summary**: Perl under `.cwf/`: `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`, `use utf8;`, core modules only, `split /^/`, `opendir`/`readdir`, and `capture_git` rather than an interpolating backtick.
- **Applies-to**: .cwf/**
- **Applies-when**: a change adds or edits a Perl script or module under `.cwf/`.

The glob is the whole tree, not `**/*.pm`, because the command-helpers are extensionless
— a glob pinned to an extension would miss every one of them.

Universal rules for every Perl file (script or module) under `.cwf/`.

## Convention

Every Perl file in scan roots (`.cwf/scripts/`, `.cwf/lib/CWF/`) uses:

- **Shebang**: `#!/usr/bin/env perl`. No hardcoded `-C` flags on the kernel
  shebang line.
- **Source pragma**: `use utf8;`. Declared on every Perl file unconditionally,
  not only ones that currently hold non-ASCII literals.
- **Runtime I/O flags**: set via the `PERL5OPT` environment variable, not via
  the shebang. The recommended value is:

  ```
  PERL5OPT=-CDSLA
  ```

  Configured in your project's `.claude/settings.json` under `"env"`
  (installed automatically by CWF via `cwf-claude-settings-merge`), or your
  shell's startup file for invocations outside a Claude Code tool call.

- **Line model**: one producer, `split /^/` (or `readline`, which yields the
  same list). Not `split /\n/`.

  A split **owes the file's line model** when its output is **written back**, or
  when **positions in it are reported** (`line N`). Those must preserve
  terminators, and **both the split and its reassembly are part of the
  conversion** — a `split /^/` left with a `join "\n"` beside it doubles every
  newline, and a blanking sentinel of `''` glues its neighbours together.

  A split **owes nothing** when it **classifies and discards** — extracting a
  token, deciding a boolean, matching a pattern — because no terminator survives
  into the answer. Command output is the usual case (see
  `docs/conventions/git-path-output.md`).

- **Directory enumeration**: `opendir`/`readdir` with Perl-side filtering. Not
  Perl's built-in `glob`, and not the `<...>` form.

  Perl's default glob is `File::Glob::csh_glob`, which applies **csh word
  splitting** to the pattern before expanding it. A directory path containing a
  space, a tab, or a shell metacharacter therefore fragments into several
  patterns, none of which matches anything — and the call returns the **empty
  list**, which is indistinguishable from "the directory is empty". Under
  `/home/u/my repo` that made every CWF task lookup answer "not in a CWF repo".

  For task trees the enumerators are `CWF::TaskPath::walk_task_tree` (the whole
  tree), `::enumerate_tasks` (every task), `::resolve_num` (one task by number)
  and, for one directory, `::list_md_files` and `::list_files` (its `*.md`
  files, or all its regular files). Each has its own return shape, and all
  share one rule: an absent directory is legitimately empty, and any other
  failure to read one is **never** the empty answer a caller cannot tell from
  success. The one-directory listers return full paths sorted by basename
  (`readdir` order is the filesystem's, which is not an order) and raise
  `CWF::TaskPath::Unreadable`, trapped with `trap_unreadable`; the walker
  reports an unreadable directory below its start to its `on_unreadable`
  callback and carries on.

  To walk a whole task tree, use `CWF::TaskPath::walk_task_tree`. It shares the
  traversal, symlink containment, unreadable-directory policy and the task-tree
  check (`check_task_level` on every task level), and leaves only "which
  directories to descend into" to the caller's optional `include` regex, matched
  against each basename (default: every name; dot-named entries are never
  listed). For task directories only, pass `$CWF::TaskPath::TASK_DIRNAME_RE`,
  the regex `parse_dirname` matches with. The **name
  rule is not the caller's**: a valid task name is `parse_dirname`'s, and a
  task-shaped name that fails it is a broken tree. It is for **read-only**
  enumeration: a caller that deletes, chmods or writes must re-verify each path
  (`lstat` plus a dev/ino match) just before acting. Containment holds **below**
  the start only: the walker refuses a symlinked start. **Every caller may
  resolve the task root** (`find_base_dir` does from the current repository, and
  `CWF::TaskPath::resolve_task_root` does for a caller-supplied path), because a symlinked `implementation-guide/` is
  configuration, not tree content. A **writer** that refuses symlinks on its
  path by walking it from the git root (`CWF::DirWalk`) must walk the path as
  configured, not the resolved one, and so must any reader relating a task path
  to its base by prefix: re-root the resolved path first with
  `CWF::TaskPath::reroot`, which answers undef for a path not under the base.

  Reach for them when you are asking **their question** — "which task
  directories does this hold", "which workflow files does this task hold" — not
  merely when you need an `opendir`. A site whose grammar is deliberately
  different (looser, narrower, or sourced from config) is not a duplicate of
  these and should keep its own filter: `CWF::Validate::Workflow` walks with
  `qr/\A\d/a` as its `include` on purpose, and `CWF::TaskContextInference` filters
  `list_md_files` by `/^[a-j]-.*\.md$/` on purpose.
  Borrowing a function for its implementation rather than its meaning is how the
  next caller inherits a filter it did not want. The enforcement rules below see
  `glob` and the walker's primitives, so this distinction is yours to make, not
  the validator's.

  `list_task_dirs` and `read_task_level` are the primitives `walk_task_tree` is
  built from, and are called from `CWF::TaskPath` only (`@SOURCE_RULES` row 8,
  `task_tree_listing`): a hand recursion over them is a second walker with its
  own containment and unreadable policy. The row is call-shaped, so a walker
  written with `opendir`, `File::Find`, `IO::Dir` or `bsd_glob`, or reaching a
  primitive through a code reference, is not caught; review is the guard there.
  Inside `CWF::TaskPath`, `read_task_level` is the one directory listing
  (row 8b, `task_tree_second_listing`, flags a second `opendir` there).

  Do not gate on `-d` before opening: it is false for `ENOENT` *and* for
  `EACCES` on an ancestor component, so it reinstates the silent empty list.
  Open first and branch on `$!{ENOENT}`.

  **The one exception is a site that ALLOCATES**, where every direction the gate
  can fail in is the safe one. `CWF::TaskPath::next_task_num` keeps a
  `-d $scan_dir` guard for exactly that reason: an absent directory would
  otherwise enumerate empty, yield `max == 0`, and hand out `1` as a task number
  — a plausible value silently colliding with whatever tag or branch already
  carries it. Fail-closed beats an accurate errno there. There is no exemption
  list for this; state the reason at the guard, as that site does.

  **No site in the tree needs pattern expansion**, and none uses `bsd_glob`.
  `alignment-resolve` looked like the exception and was not: its `@SOURCE_GLOBS`
  is three "every `*.md` in a fixed directory" entries and one literal filename,
  all of which `readdir` answers directly. If a genuine fnmatch requirement ever
  arrives, `File::Glob::bsd_glob` is the answer — it does not word-split — with
  its flags pinned rather than inherited from `$File::Glob::DEFAULT_FLAGS`
  (process-wide package state any importer can mutate) and the reason recorded at
  the call. Until then the rule below has **no exemption set at all**, which is
  worth more than a documented exception.

- **Capturing git**: `CWF::Common::capture_git(\%opt, @args)`. Never a backtick
  or `qx` that **interpolates a variable** into a git command.

  A backtick builds a **shell command string**, so every byte a variable
  contributes is re-parsed by `/bin/sh`. Unquoted, a value containing whitespace
  splits into several arguments and a metacharacter executes; quoted, a value
  containing that quote escapes it. `capture_git` hands each argument to
  `execvp` whole, so there is no shell to escape to.

  It also **decodes the child's status rather than shifting it**: `$? >> 8` is
  `0` for a signal-killed child, so the hand-rolled form reports a crash as
  success. `$code` is the exit status, `-1` when the fork failed and `-2` when
  the child did not exit normally; `$detail` carries `$!` or the signal number.
  A non-interpolating capture is outside this rule but shares that second
  defect — check the status wherever you read one.

  `capture_git` makes **no policy about a git failure**: what one means differs
  per caller (abort, degrade, or never abort at all), so the disposition stays at
  the call site. A file with many call sites may keep a thin **delegating
  adapter** holding its own policy — `security-review-changeset` and `cwf-manage`
  each do — provided the adapter contains no `fork`, no `exec` and no `$?`
  arithmetic. That is a wrapper, not a second copy of the idiom.

  One exception is recorded, at `cwf-detect-merges`: its contract is that it
  *always* exits 0 because a detection failure must not abort its caller, and it
  is launched during `cwf-manage update`. Adding a library dependency would make
  a half-written lib tree a compile-time death during the very migration that
  contract protects, so it keeps a local copy.

The `-CDSLA` flags decode `STDIN`, `STDOUT`, `STDERR`, the default
I/O layer, and `@ARGV` as UTF-8. The `A` flag matters: it is what allows a
Perl script to read non-ASCII bytes from `@ARGV` correctly (the failure mode
fixed in Task 137 — without `A`, a literal `→` arrow passed as a CLI
argument becomes `â†'` mojibake).

## Why

The kernel shebang line is unreliable as a place to configure flags:

- **`Too late for -CDSLA`**: when `PERL5OPT` already supplies some `-C`
  flags and the shebang tries to add `A`, perl rejects the post-init flag
  addition. Empirically observed during Task 137.
- **Kernel shebang-argv parsing variance**: Linux (pre-5.10), macOS, and
  several BSDs differ on whether `-CDSL` is passed as one token or split.
  `env perl` plus `PERL5OPT` bypasses this entirely.
- **Single source of truth**: with `PERL5OPT` as the canonical place for I/O
  flags, a user upgrading their preferred I/O setup changes one env var
  instead of editing 30+ shebangs.

Source-level `use utf8;` is independent of `PERL5OPT`. Without it, a literal
like `⚠` (three UTF-8 bytes in the file) is read as three separate Latin-1
codepoints and re-encoded as UTF-8 on output → double-encoded mojibake.
Default-on prevents the latent failure where a future literal silently
breaks. `PERL5OPT=-CDSLA` controls I/O encoding only, *not* source encoding.

## Enforcement

`CWF::Validate::PerlConventions` enforces this convention on every
`cwf-manage validate` run, which itself runs after every workflow checkpoint
commit. The check walks `.cwf/scripts/` and `.cwf/lib/CWF/` and asserts:

- `use utf8;` is declared in every Perl file (unconditional).
- Every Perl script under `.cwf/scripts/hooks/` and
  `.cwf/templates/install/githooks/` (the git hook parts, a second scan root
  read for this rule only) carries the line
  `{ no warnings 'once'; $CWF::TaskPath::TRAP_BROKEN_TREE = 1 }` after its `use`
  lines, so a broken task tree takes the hook's own error path rather than
  `broken_tree`'s exit 65. A required-presence rule: a hook gets it whatever it
  happens to reach today.
- Every Perl script's shebang is `#!/usr/bin/env perl`. Any hardcoded
  `-C` form is rejected.
- No `split /\n/` on file contents. Exempt sites live in
  `%CWF::Validate::PerlConventions::LINE_MODEL_EXEMPT`, each with its reason —
  the rule cannot see intent, so a genuinely new classify-and-discard split is
  *expected* to be added there rather than to defeat the rule. Same hard-coded
  idiom as `@GRANDFATHERED`: extending it is a source edit, visible in review.
- No call to Perl's built-in `glob`, nor to `csh_glob`, which is the same
  function under its own name. The paren call, the bare-string form and the
  scalar-variable form are matched. `bsd_glob` is deliberately outside the rule,
  which is why the exemption set is **empty**: a site that needs expansion
  changes function rather than acquiring an entry. Two residuals, both stated at
  the row: the rule cannot reliably match the `<...>` form (lexically ambiguous
  with `readline`), and it decides on the character after the name, so
  `glob @list` and `glob join(...)` are unmatched. Neither shape exists in the
  scan roots.
- No interpolating shell capture **of a git command**. The rule is **anchored on
  `git`** and this narrows it, stated rather than implied: a non-git
  interpolating capture is not reported. That was measured, not judged — over the
  scan roots the unanchored form hit 11 sites, 3 true and 8 false, and buying
  those 3 would have cost an eight-entry exemption list of real code that must
  keep working. Anchored, it hits exactly the 3 and the exemption set is
  **empty**. Two residuals, both stated at the row: a capture whose `git` token
  is itself in a variable is invisible to it, and so is the non-interpolating
  spelling `qx''` (which needs no rule). The scan roots are also the whole of the
  coverage: `t/` is not scanned, so a test fixture that shells out is caught by
  review or not at all.
- Path-emitting `capture_git` calls carry `-z`, the same requirement the backtick
  and `open '-|'` forms already carried. Exempt calls live in
  `%CWF::Validate::PerlConventions::GIT_Z_CALL_EXEMPT`, which — unlike every
  other exemption set here — is keyed on the **file and the call text**, each
  with its reason. Today that is two entries covering three call sites, all in
  one file, which is the point: a file-keyed entry would switch the rule off for
  that whole file including its compliant calls and every one written after it.
  Two residuals, stated at the arm: the subcommand must be a **literal** argument
  and it must be the **first** one, so an assembled argument list and a call
  leading with `-c`/`-C` are both unmatched. Neither is signalled.
- POD is well-formed, checked with core `Pod::Checker`. (`Test::Pod` is not
  installed and this project is core-modules-only, so the obvious tool is the
  one the constraint forbids.) A file with no POD at all is not a failure.

Grandfathered exceptions live in
`@CWF::Validate::PerlConventions::GRANDFATHERED` — a hard-coded list that
requires a source edit to extend (no comment-marker opt-out). Grandfathered
files still must declare `use utf8;` and use the canonical shebang;
grandfathering only relaxes git-path-output rules (see
`docs/conventions/git-path-output.md`).

## See also

- `docs/conventions/git-path-output.md` — rules for scripts that capture
  path-emitting `git` output (`-z`, `split /\0/`).
