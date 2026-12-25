# Perl

## Index Entry
- **Summary**: Perl under `.cwf/`: `#!/usr/bin/env perl`, `use utf8;`, I/O through `CWF::IO`, no shell spawns, core modules only, `split /^/` and `opendir`/`readdir`.
- **Applies-to**: .cwf/**
- **Applies-when**: a change adds or edits a Perl script or module under `.cwf/`.

The glob is the whole tree, not `**/*.pm`, because the command-helpers are extensionless
— a glob pinned to an extension would miss every one of them.

Universal rules for every Perl file (script or module) under `.cwf/`.

## Convention

Every Perl file under `.cwf/scripts/`, `.cwf/lib/` and the installed git hooks uses:

- **Shebang**: `#!/usr/bin/env perl`. No hardcoded `-C` flags on the kernel
  shebang line.
- **Source pragma**: `use utf8;`. Declared on every Perl file unconditionally,
  not only ones that currently hold non-ASCII literals.
- **I/O**: file and process I/O goes through `CWF::IO`, the one place bytes
  become text and text becomes bytes. A script calls `CWF::IO::init_script`
  first; it puts UTF-8 layers on `STDOUT` and `STDERR` and keeps `STDIN` and
  `@ARGV` as bytes, for `CWF::IO` to decode. Files are
  read and written with `read_bytes`, `read_text`, `read_json`, `each_line`,
  `write_bytes`, `write_text`, `write_json` and `append_text`; a program runs
  through `capture_cmd` or `run_quiet`, Perl code under a time limit through
  `call_in_child`, and git through `CWF::Common::capture_git`. Outside `CWF::IO` there is no raw `open`,
  `sysopen`, `sysread`, `syswrite`, `binmode` or `pipe`, no `Encode::` or
  `utf8::encode`/`decode`, no JSON encoder of its own, no temp file and no read
  through a link (`follow => 1`). A raw call that has to stay is listed in
  `%CWF::Validate::PerlConventions::IO_BYTES_EXEMPT` with its reason.
- **No shell**: a child is spawned in list form, with a plain program name
  first (`system('git', @args)`), or in block form with the program in a
  variable (`system { $prog } @args`). Never a command string, a shell as the
  program, a backtick or a `qx`: each is parsed by `/bin/sh`, so a value
  containing whitespace splits into several arguments and one containing a
  metacharacter or a quote runs. This holds inside `CWF::IO` too. A program
  that runs its arguments as a command (`env`, `timeout`, `nice`, `xargs`, …)
  counts as a shell.
- **Modules**: internal libraries / modules are allowed, perl core modules are
  allowed, cpan / external modules are not.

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

- **Capturing git**: `CWF::Common::capture_git(\%opt, @args)`. It hands each
  argument to `execvp` whole, so there is no shell to escape to (see **No
  shell** above).

  It also **decodes the child's status rather than shifting it**: `$? >> 8` is
  `0` for a signal-killed child, so the hand-rolled form reports a crash as
  success. `$code` is the exit status, `-1` when the fork failed and `-2` when
  the child did not exit normally; `$detail` carries `$!` or the signal number.
  Check the status wherever you read one.

  It adds `--ignore-submodules=untracked` to each command that shows a diff, so
  no setting hides a submodule's change from a review; a caller's own value
  wins. Code that runs such a command another way carries the option itself.
  `git status` is not covered, as its default differs: a `status` call that feeds
  a refusal passes `--ignore-submodules=none`. The exception is a repository that
  is not trusted: `none` runs git inside the submodule, under its config, so such
  a call passes `dirty` and its caller refuses a submodule by name
  (`migrate-v2.1-to-v2.2`).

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

`init_script` is what lets a script read non-ASCII from `@ARGV` correctly
(the failure mode fixed in Task 137: undecoded, a literal `→` passed as an
argument becomes `â†'` mojibake).

## Why

The kernel shebang line is unreliable as a place to configure flags:

- **Kernel shebang-argv parsing variance**: Linux (pre-5.10), macOS, and
  several BSDs differ on whether `-CDSL` is passed as one token or split.
  `env perl` bypasses this entirely.
- **`Too late for -C`**: a `-C` on the shebang conflicts with any `-C` the
  environment already supplies, and perl refuses it. Observed in Task 137.

Source-level `use utf8;` is independent of how I/O is decoded. Without it, a literal
like `⚠` (three UTF-8 bytes in the file) is read as three separate Latin-1
codepoints and re-encoded as UTF-8 on output → double-encoded mojibake.
Default-on prevents the latent failure where a future literal silently
breaks. `init_script` decodes I/O only, *not* source.

## Enforcement

`CWF::Validate::PerlConventions` enforces this convention on every
`cwf-manage validate` run, which itself runs after every workflow checkpoint
commit. The check walks `.cwf/lib/`, `.cwf/scripts/` and
`.cwf/templates/install/githooks/` once. A file there is Perl when it has a
perl shebang (a script) or a `package` line in any namespace (a module); every
other file is skipped. On every Perl file it asserts:

- `use utf8;` is declared in every Perl file (unconditional).
- Every Perl script under `.cwf/scripts/hooks/` and
  `.cwf/templates/install/githooks/` (the git hook parts) carries the line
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
- No process is spawned through a shell (`no_shell_spawn`), `CWF::IO`
  included, with no exemption set. Each hit is reported with its line. The
  CwF runners (`CWF::IO::capture_cmd` and `run_quiet`, the tests' `run_cmd` and
  `run_cmd_bytes`) exec their program with no shell, so the rule reads only
  their program: a shell or wrapper named there is a spawn, except a shell
  given `-c` and a literal script, which a value can reach only as a positional
  parameter. `script(1)` takes none, and reads any later argument as an option,
  so it passes only as `-c` with every argument literal; a value reaches it
  through the environment. `open2`/`open3` given a literal program and further
  arguments exec with no shell, so they take the same rule. A program in a
  whole variable, or an element subscripted by a word or a variable
  (`$HELPER`, `@cmd`, `$o{script}`, `$a[0]`, `@{ $a{cmd} }`), passes, as in block form, and so does an interpolated string, judged by its
  last path component when that is literal. A program in any other form
  (`qw()`, `q{}`, a bareword, an expression, a quoted key) is not read, so it is
  a spawn.
- No file or process I/O outside `CWF::IO` (`io_boundary`). `CWF::IO` itself is
  exempt; every other raw call that stays is in
  `%CWF::Validate::PerlConventions::IO_BYTES_EXEMPT`, keyed on the file, the
  enclosing sub and the call text, each with its reason. An entry that matches
  more calls than its count is `exemption_ambiguous`, and one that matches fewer,
  or names a file the walk does not reach, is `exemption_unused`.
- Every Perl script calls `CWF::IO::init_script` (`init_script`). Nothing else
  sets up the standard streams and `@ARGV`, and a session that still sets
  `PERL5OPT` hides a missing call.
- `no_shell_spawn` and `io_boundary` read the source with comments, POD and the contents of every
  literal that does not run blanked, so a word in a string is not a call, nor is
  a name after `$` or `@` (`for my $pipe (@p)`), nor one after `&`, `*` or `%`
  (`\&CORE::open`, `*CORE::GLOBAL::open = ...`) unless an argument list follows
  (`&open(...)`); a
  backtick, a `qx`, an `s///e` replacement and interpolated `@{[ ]}` code are
  kept, because they run. The scanner **fails closed** on the forms it knows
  it cannot read: a literal open at the end of the file, unbalanced brackets, a
  heredoc form it does not handle, a `<<WORD` after a term with a `WORD` line
  following, a quote operator with a comment before its delimiter, a code
  block in a pattern, a `format`. Each is `unparsed`, and the
  fix is in the scanner, never an exemption. Elsewhere it reads Perl by
  heuristics (a word after a user sub, for one, is taken as a term), so review
  still matters. A program missing from its shell and wrapper list passes.
  `IO::File` and `FileHandle` are a spawn unless used by `use`, `require` or
  `no`, or called as `->new`, `->open` or `::open` with a file or mode that is a
  literal with no `|`; a bare `->new` is one. Any `->open(...)` method call is
  held to the same test, and `POSIX::system` is always a spawn.
  `cwf-manage validate` does not walk `t/`; the suite checks itself (see
  [The test suite](#the-test-suite-t)).
- A file or directory that cannot be read, or a symlink, under the walked roots
  is `unreadable`, never skipped.
- Path-emitting `capture_git` calls carry `-z`, the same requirement the backtick
  and `open '-|'` forms already carried. Exempt calls live in
  `%CWF::Validate::PerlConventions::GIT_Z_CALL_EXEMPT`, which, like
  `%IO_BYTES_EXEMPT`, is keyed on the **file and the call text**, each with its
  reason. That is the point: a file-keyed entry would switch the rule
  off for that whole file including its compliant calls and every one written
  after it.
  Two residuals, stated at the arm: the subcommand must be a **literal** argument
  and it must be the **first** one, so an assembled argument list and a call
  leading with `-c`/`-C` are both unmatched. Neither is signalled.
- POD is well-formed, checked with core `Pod::Checker`. (`Test::Pod` is not
  installed and this project is core-modules-only, so the obvious tool is the
  one the constraint forbids.) A file with no POD at all is not a failure.

### The test suite (`t/`)

`t/test-suite-io.t` runs the same scanner over `t/`, with `t` added to its roots
and `t/lib/CWFTest/IOExempt.pm`'s `%EXEMPT` merged into the product table, so
the suite is held to `no_shell_spawn`, `io_boundary`, `unreadable`, `unparsed`
and the exemption tally like the product. Every `IOExempt` key is under `t/`,
each entry with its reason; `no_shell_spawn` takes no exemption here either. The test also asserts that every file directly
under `t/` or under `t/lib/` is Perl (shebang or `package`) and declares
`use utf8;`, and that every `t/*.t` calls `CWFTest::Fixtures::tap_utf8()`.

Test IO goes through `CWFTest::Fixtures`, which speaks text: `run_cmd` returns
decoded output and dies on invalid UTF-8, `write_file` encodes, `read_file`
decodes. The byte variants (`run_cmd_bytes`, `write_file_bytes`,
`must_read_bytes`) are for a test whose subject is the bytes, each call with its
reason.

A TAP test calls `tap_utf8()` instead of `init_script`: Test::Builder copies
`STDOUT` and `STDERR` when it loads, so layers set on those afterwards never
reach the handles TAP is printed on, and a non-ASCII test name would print as
Latin-1 without `PERL5OPT`. `tap_utf8()` sets UTF-8 on Test::Builder's own
handles. The scanner's `init_script` check is therefore not applied under `t/`.

`t/lib/reader-inc-probe` is the one non-TAP script in `t/`: a program that
`t/cwf-markdown-reader.t` runs to report which modules the reader loads, so it
must load nothing the reader does not.

Grandfathered exceptions live in
`@CWF::Validate::PerlConventions::GRANDFATHERED` — a hard-coded list that
requires a source edit to extend (no comment-marker opt-out). Grandfathered
files still must declare `use utf8;` and use the canonical shebang;
grandfathering only relaxes git-path-output rules (see
`docs/conventions/git-path-output.md`).

## See also

- `docs/conventions/git-path-output.md` — rules for scripts that capture
  path-emitting `git` output (`-z`, `split /\0/`).
