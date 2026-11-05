<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 303.1.4
     Window start: 853b2f390129292ef48d203774d271a467783acf   Run key: 853b2f390129-1792320116
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Best-practice review of the 303.1.4 implementation-exec changeset, round 3. The window runs from 853b2f39 to the worktree and covers the second fix round:
- `_runner_ok` now fails closed, using the new `_program_base` and the split into `%SHELLS` and `%SHELL`.
- The scanner skips `\&…::run_cmd` references.
- `CWFTest::Fixtures::have_git()` replaces the git probes.
- The `slurp` forwarders became `read_file` imports.
- `run_cmd` in `phase-set-consumers.t` is renamed `run_child`.

**Prior round.** I read `.../changeset-reviews/implementation-exec/543f42e4cfc8-1792319616/best-practice.md`, and its marker names the best-practice lens. Its single finding was that seven tests called `CWF::IO::run_quiet` without loading `CWF::IO`. All seven git probes now go through `have_git()`, so that finding is resolved for the probes. One residual call remains (finding 1).

**Sources.** I could read all of them.
- **Perl:** these apply. I read in full `subroutines.md`, `error-handling.md`, `regular-expressions.md` and `static-analysis.md`, and in part `testing-debugging.md` and `naming-conventions.md`.
- **Claude Code, Go and Postgres:** I opened `coding-best-practices.md`, `explainers/skill-smells.md`, `testing-implementation.md` and postgres `concurrency.md` to confirm they are readable. They don't apply: the changeset touches no `.claude/`, Go or SQL files.

**Consistent with the sources:**
- `_program_base` signals "no literal word" with a bare `return;` (subroutines 124).
- `have_git` throws when the fork fails or git is killed by a signal, instead of returning a sentinel (error-handling 171). Plain `die` is right there, because the failure comes from the environment, not from a caller's misuse (176 "when not").
- The new regexes anchor with `\A`…`\z` (149/150).
- The quoted-program match uses the negated class `"([^"]*)"` (159).
- `$SHELLS{$base}` replaces the regex alternation of shell names with a hash lookup (170).
- The fail and pass seeds cover the new `qw(sh -c)`, `q{sh}`, `"$bin/sh"`, `$^X` and interpolated-path shapes (testing 232/233).

**Considered and not raised:**
- Double blank lines are left where `slurp` subs were removed (code-layout 13; cosmetic).
- `my $git_available = (CWFTest::Fixtures::have_git());` has redundant parentheses.
- The postfix `unless` on `plan skip_all` is a house-style choice (static-analysis notes vetoing that ban is normal).

**Findings (advisory)**

1. **One unloaded `CWF::IO` call remains.** `t/report-preserve.t:76` calls `CWF::IO::encode_text` but the file has no `use CWF::IO ();` (lines 14–28). It works only because `CWFTest::Fixtures` loads the module. The fix round moved this file's git probe onto `have_git()` but left this call, which is the same pattern the prior finding raised.
   - The line is outside this window's hunk, but the file is in the window.
   - Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/static-analysis.md` line 137 (`Modules::RequireExplicitInclusion`). Sibling tests touched in this window declare it, for example `t/pretooluse-changeset-review-capture.t:32`.
   - Fix: one line.

2. **`have_git`'s new failure branch has no test.** `t/lib/CWFTest/Fixtures.pm:699-703` was added to close a fail-open: a failed fork used to be read as "no git", which skipped the whole file and reported it passed. Nothing exercises the `$rc < 0` die, and a grep of `t/` finds `have_git` only at call sites. A test that locally overrides `CWF::IO::run_quiet` to return -1 and -2 and asserts the die would pin it.
   - Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` §232 (assert the failure on error paths) and §234 (a fix gets a test that fails before it).

3. **The scanner's new reference skip has no direct seed.** `.cwf/lib/CWF/Validate/PerlConventions.pm`, `_find_shell_spawns`, adds `next if … \\\s*&\s*(?:\w+::)*\z`. `t/validate-perl-conventions.t` has no seed for `\&CWFTest::Fixtures::run_cmd`, either as a pass or as a boundary check that a nearby real call still fires. Coverage is indirect only: the suite's self-scan of `t/pretooluse-bash-tool-check.t:90` and `t/pretooluse-planning-write-guard.t:79`.
   - Source: `testing-debugging.md` §232/§233.

4. **`%SHELL` and `%SHELLS` are easy to confuse (low weight).** `PerlConventions.pm` now has `%SHELLS` (shells only) next to `%SHELL` (shells plus wrappers). The names differ by one letter, and the singular one is the larger set, so `$SHELL{$base}` doesn't tell the reader it includes `env`, `timeout` and so on. Renaming it to something like `%SHELL_OR_WRAPPER` would remove the ambiguity.
   - Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/naming-conventions.md` §26 (name a set by how its subscript reads) and §31 (avoid ambiguous names).

```cwf-review
state: findings
summary: one test still calls CWF::IO::encode_text without loading CWF::IO; the new have_git die-on-failed-fork branch and the scanner's skip for \&run_cmd references have no direct tests; %SHELL vs %SHELLS names differ by one letter with the singular being the larger set
```