# Git path output

## Index Entry
- **Summary**: Pass `-z` to every path-emitting git subcommand and parse the result by splitting on NUL, so paths containing spaces, quotes or non-ASCII bytes survive intact.
- **Applies-to**: .cwf/**, scripts/**
- **Applies-when**: a change invokes `git` for a list of paths.

The glob includes `scripts/**` as well as the Perl surface because `scripts/install.bash`
also consumes git path output; pinning it to `.cwf/**` alone would hide the convention
exactly where a shell implementation is most likely to get it wrong.

Rules for Perl scripts that consume path output from `git`.

**Prerequisite reading**: `docs/conventions/perl.md` (universal Perl rules).

## Convention

When a Perl script reads paths from a `git` subcommand, use both:

- **Git invocation**: pass `-z` to any subcommand that emits paths
  (`git status --porcelain -z`, `git diff -z --name-only`,
  `git ls-files -z`, …). Records become NUL-separated and paths are
  emitted verbatim — no double-quote wrapping, no backslash/octal escaping
  for any character.
- **Parsing**: `split /\0/, $output` to recover the records. Drop empty
  trailing entries.

Combined with the universal `PERL5OPT=-CDSLA` (which decodes the captured
output as UTF-8), this gives the script paths as proper Perl character
strings, suitable for `substr`, regex, and `length` working on characters
rather than raw bytes.

## Why

`-z` is git's documented mechanism for verbatim, machine-readable path
output. From `git`'s `core.quotePath` man page entry: "Many commands can
output pathnames completely verbatim using the `-z` option."

The alternatives are strictly weaker:

- **Default quoting**: paths with bytes >0x80 come out as
  `"caf\303\251.md"` — literal quote characters and octal escapes that
  must be unescaped on the receiving side.
- **`core.quotepath=false`**: suppresses escaping for bytes >0x80, but
  double-quotes, backslashes, and control characters (newlines, tabs)
  *still* get escaped. Any path containing those characters still needs
  unescaping.
- **`-z`**: nothing is ever escaped. Records are NUL-separated, paths are
  raw bytes.

## Enforcement

`CWF::Validate::PerlConventions` walks `.cwf/scripts/` and `.cwf/lib/CWF/` and
asserts that any script which *captures* output from a path-emitting git
subcommand (`status`, `diff`, `ls-files`, `diff-tree`, `diff-index`) passes `-z`.
The backtick, `qx`, `open '-|'` and `CWF::Common::capture_git` spellings are all
matched.

There are **two** exemption sets for this rule, and they are keyed differently:

- `@CWF::Validate::PerlConventions::GRANDFATHERED` — **whole files**, exempt from
  this rule entirely. One entry, a pre-convention script (below).
- `%CWF::Validate::PerlConventions::GIT_Z_CALL_EXEMPT` — **individual calls**,
  keyed on the file *and* the call text. Added in Task 272 because all three of
  its call sites live in one file, so a file-keyed entry would have switched the
  rule off for that whole file including its compliant calls and every one
  written afterwards.

Adding to either requires a source edit, visible in review, and each entry
carries its reason.

## Pre-convention scripts

`.cwf/scripts/hooks/stop-stale-status-detector` predates this convention
and uses `git diff HEAD --name-only` (no `-z`). It is grandfathered.
New helpers and hooks use the convention; do not replicate the older
pattern.

## See also

- `docs/conventions/perl.md` — universal Perl rules (shebang, PERL5OPT,
  `use utf8;`).
