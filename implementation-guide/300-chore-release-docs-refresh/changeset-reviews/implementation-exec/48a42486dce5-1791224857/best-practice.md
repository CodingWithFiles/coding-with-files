<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 300
     Review anchor: 48a42486dce5bb94baa461017ee5bf1d290acafa   Run key: 48a42486dce5-1791224857
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

The changeset diverges from one best-practice source, in one line. It is minor and advisory.

**What I reviewed.** The changeset touches only docs and task files: BACKLOG.md, CHANGELOG.md, CLAUDE.md, COMMANDS.md, CWF-PROJECT-SPEC.md, DESIGN.md, INSTALL.md, README.md, `docs/conventions/design-alignment.md`, `docs/dead-code-audit-perl.md` and the Task 300 d-/e-/f- files and evidence. It contains no Perl, Go or SQL. All five listed source directories were readable. For the Claude Code sources I read the CLAUDE.md requirements, design and implementation docs, tool-use-requirements, security-requirements, security-design, configuration-design, context-management-design, coding-best-practices and both explainers, and grepped the rest of that directory for applicable guidance. I opened a sample file from each of the Go, Postgres and Perl directories to confirm they could be read. None of the three applies to a change with no code in it.

**What is consistent with the sources:**
- **CLAUDE.md Test line.** Changing `Manual validation` to `prove -r t/` removes a "stale instruction" (`claude-md-requirements.md`, Anti-patterns) and adds a test runner Claude can't guess (`claude-md-design.md`, Include table).
- **README.** Replacing the duplicated `cwf-manage` list and the per-type phase chains with links to COMMANDS.md and the template symlinks follows "link to docs instead" (`claude-md-design.md`). Removing the `autoload.yaml` configuration layers removes stale content.
- **INSTALL.md.** Running `fix-security` after the link loops and saying "stop" on failure matches the advice to vet before you install and to treat anything installed as code you have not read (`security-requirements.md`, Three Trust Boundaries, and the Third-Party Skills section).
- **BACKLOG/CHANGELOG.** These are audit text. `session-token-economics.md` ("Audit text should not be optimised for tokens") supports keeping the full retired bodies and the delivering-task notes.

**Finding.**

1. **The new CLAUDE.md test command has no quiet flag.** `CLAUDE.md` line 15 (changeset line 1130) now reads `prove -r t/`.
   - `claude-md-design.md` ("Document Commands With Their Quiet Flags") says to write the commands you run all day "quiet flags included".
   - `tool-use-requirements.md` ("Command Output as Persistent Context") and `session-token-economics.md` ("The Command Output Threshold") explain why. Test-runner output under the 30,000-character spill threshold stays in every later turn, and per-test progress lines are the example they give.
   - Bare `prove -r` prints one progress line per test file. That is about 156 lines on this suite (f- records 156 files), and the testing phases run it every task.
   - Possible fix: `prove -r -Q t/` or similar. Before adopting it, check that failure diagnostics still show. The project's existing convention is bare `prove -r t/` (the bare part is about not setting PERL5OPT inline, not about verbosity), so this is the owner's call.

```cwf-review
state: findings
summary: the newly documented CLAUDE.md test command `prove -r t/` has no quiet flag, so ~156 per-file lines stay in context every run, against the "document commands with their quiet flags" practice; the rest of the docs changes follow the cited sources
```