<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 303.1.4
     Window start: 01e5512b37fb74ca137487197cc283deec5a2c51   Run key: 01e5512b37fb-1792324832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Best-practice review of the 303.1.4 implementation-exec changeset, round 6 (window 01e5512b..worktree, 17 production lines). In production code the only change is that `_is_call_word` in `.cwf/lib/CWF/Validate/PerlConventions.pm` now treats any sigil-name followed by `(` as a call. The rest of the changeset:
- `docs/conventions/perl.md` moves the sigil sentence into the bullet that both rules share.
- `t/validate-perl-conventions.t` gains new seeds.
- A comment is removed from `t/status-set-one-read.t`.
- The hash entry is refreshed.

**Prior round.** I read `.../e9d47a231563-1792323148/best-practice.md`, and its marker names the best-practice lens. Its one finding is resolved in the code as it stands:
- `&open(...)`, `\&CORE::open(...)` and `&system(...)` are now fail seeds.
- `\&CORE::open` and `local *CORE::GLOBAL::open = sub` are now pass seeds.
- The sigil sentence now sits in the `perl.md` bullet shared by `no_shell_spawn` and `io_boundary`.

**Sources.** I enumerated all five listed directories with Glob, and every one could be read.
- **Perl (applies):** I read `testing-debugging.md` (§229–234, §238), `regular-expressions.md` (§149–162) and `references.md` (§145).
- **Claude Code, Go and Postgres (do not apply):** I opened `coding-best-practices.md`, `skill-smells.md`, `testing-implementation.md` and `concurrency.md` to confirm they can be read. They do not apply, because the changeset touches no `.claude/`, Go or SQL files.

**Consistent with the sources.** The new pattern is anchored with `\z` (#149, #150) and captures nothing (#160). The old `$1` read is gone, so #161 no longer arises. The `2*CWF::IO::run_quiet(...)` fix arrives with a fail seed (#232, #234).

**Findings (advisory)**

1. **The new rule turns a `for` loop variable into a call.**
   - **Where:** `PerlConventions.pm:1393`, `return 0 if $before =~ /[\$\@%&*](?:\w+::)*\z/ && $after !~ /\A\s*\(/;`.
   - **What happens:** the paren test allows whitespace, and it now applies to every sigil, not just `&`. So `for my $pipe (@pipes)` or `foreach my $open (@x)` is reported as an `io_boundary` hit: `_find_raw_io` sees `pipe`/`open`, the paren check at :1707 passes, and `_is_call_word` returns 1. `for my $system (@cmds)` and `for my $exec (...)` hit `no_shell_spawn` the same way.
   - **Why it is new:** before this round a `$`/`@`/`%` sigil always meant "not a call". This is a fail-closed false positive, not a hole.
   - **Doc claims:** the comment at :1386-1388 says "no sigil's name takes an argument list", and the new `perl.md` text says a name after a sigil is not a call "unless an argument list follows". Both are wrong for `foreach my $name (LIST)`.
   - **Current impact:** none. A Grep over the repo outside `implementation-guide/` finds no such loop over a scanned word, which is why validate equals the baseline.
   - **Tests:** no pass seed covers this boundary.
   - **Fix:** apply the paren exemption only to `&` and `*` (`$name(` is never a call in Perl), or require `(` directly after the name for `$@%`. Add pass seeds such as `for my $pipe (@p) {}` and `foreach my $system (@c) {}`.
   - **Source:** `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` §233 (cover boundary inputs) and §232.

2. **The workaround outlived its stated reason.**
   - **Where:** `t/status-set-one-read.t:29-30,47`.
   - **What changed:** this round deleted the comment explaining why the overrides are installed through string-named symbolic globs (`*{'CORE::GLOBAL::open'}`, `*{'CORE::GLOBAL::sysopen'}`), namely that the scanner used to read `*CORE::GLOBAL::open = ...` as a call. The scanner now accepts that literal form, and the new pass seed `local *CORE::GLOBAL::open = sub` proves it.
   - **What remains:** the symbolic-ref form stays with no justification. The block-wide `no strict 'refs'` is still needed only for `\*{"main::$_[0]"}` at :35.
   - **Fix:** write `*CORE::GLOBAL::open = sub ...` and `*CORE::GLOBAL::sysopen = sub ...` as hard globs, and narrow `no strict 'refs'` to the :35 statement.
   - **Source:** `/home/matt/analysis/perl-best-practices/best-practice-analysis/references.md` §145 (symbolic refs only for deliberate symbol-table work, scoped and commented) and `testing-debugging.md` §238 (smallest scope).

```cwf-review
state: findings
summary: the Perl scanner's new rule that a sigil-name followed by a paren is a call also matches a loop variable, so for my $pipe (@pipes) or for my $system (@cmds) now fails validation, unseeded and contradicting its comment; a test keeps string-named glob overrides after their stated reason was removed
```