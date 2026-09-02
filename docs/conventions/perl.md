# Perl

## Index Entry
- **Summary**: Every Perl file under `.cwf/` uses `#!/usr/bin/env perl`, relies on `PERL5OPT=-CDSLA` for UTF-8 I/O, declares `use utf8;` unconditionally, and uses core modules only.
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
- Every Perl script's shebang is `#!/usr/bin/env perl`. Any hardcoded
  `-C` form is rejected.
- No `split /\n/` on file contents. Exempt sites live in
  `%CWF::Validate::PerlConventions::LINE_MODEL_EXEMPT`, each with its reason —
  the rule cannot see intent, so a genuinely new classify-and-discard split is
  *expected* to be added there rather than to defeat the rule. Same hard-coded
  idiom as `@GRANDFATHERED`: extending it is a source edit, visible in review.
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
