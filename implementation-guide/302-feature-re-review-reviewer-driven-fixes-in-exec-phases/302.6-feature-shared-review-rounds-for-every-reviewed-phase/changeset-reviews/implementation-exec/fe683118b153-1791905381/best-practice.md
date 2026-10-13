<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.6
     Review anchor: fe683118b153e7230ddea26f7b869b557b42fa6f   Run key: fe683118b153-1791905381
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Best-practice review: changeset for task 302.6, implementation-exec round 3**

I found six divergences from the Perl best-practice sources. The two that matter most are both places where a failure gets treated as "nothing found" (findings 1 and 2).

**Inputs**
- Changeset: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.6/security-review-changeset-implementation-exec.out`, 38 files in the review window.
- Source list: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.6/best-practice-context-implementation-exec.out`. Every listed directory was found by Glob and could be read.
- No previous best-practice report for this phase was supplied, so I reviewed the changeset as it stands.

**What I read**
- **Perl** (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`): all 21 files. This is the source that applies, because the changeset is Perl modules, a Perl migration script, Perl tests, one shipped doc and the task's own wf file.
- **Claude Code** (`.../claude-code-best-practice/best-practice-analysis/` and `explainers/`): all files. The changeset touches no skill, agent, hook, settings or CLAUDE.md file. The `versioning-standard.md` change swaps a link that doesn't resolve once installed for a prose reference, which fits `explainers/session-token-economics.md` § "Know the Reader's Tool Access". No finding.
- **Go and Postgres**: the changeset has no Go or SQL. From Go I read only the cross-language error-handling, API-design and testing-design files; nothing in them adds to the Perl findings. I listed the other Go files and the 7 Postgres files but did not read them, judging them out of scope by language. They were readable, so this was my choice, not a failed read.

**Findings**

1. **`_records_changed` silently skips status records it cannot parse** (`.cwf/lib/CWF/PhaseSetHistory.pm`). The line `my ($xy, $path) = $r =~ /\A(..) ([^\0]+)/s or next;` drops any record that doesn't match.
   - `CWF::Common::status_records` documents that stderr is merged, so a git warning that exits 0 (e.g. "could not open directory") arrives as a record the caller must refuse. A warning line like that fails this pattern and is skipped.
   - The result is that validate can read an unreadable directory as clean. That contradicts the comment added in this same changeset ("A history that cannot be read is reported, never read as clean").
   - The migration's `changed_paths` in this same changeset reads the same helper and refuses such records (`push @dirty, '(git: …)'`), so the two readers now disagree.
   - Sources: `error-handling.md` 171/175 (failure must not be silently ignored); `io.md` 129 (check every outcome).

2. **`_first_raise` treats every `git show` failure as "the file is absent at that commit"** (`PhaseSetHistory.pm`, `next if $bc != 0;`).
   - A commit that deletes the plan file legitimately has no blob, so skipping that case is right.
   - But a real git failure on the true first raise is skipped the same way. A later raise then becomes "first" and can pass the migration-commit check: it fails open.
   - Fix: tell "path absent at this commit" apart (e.g. `ls-tree` or `cat-file -e`) from "git failed", and return `{why => 'git-failed'}` for the latter.
   - Source: `error-handling.md` 171/175.

3. **Moving the argument check into `CWF::TaskState` makes errors point at the wrong place.** `check_named_args` now croaks from package `CWF::TaskState`.
   - When `ReportPreserve::previous_round_disposition` or `classify_report` calls it, Carp blames the first frame outside TaskState. That is the call line inside `ReportPreserve.pm`, not the script that passed the bad key. Before this change, the croak was raised in ReportPreserve and so blamed the script's call line.
   - Fix: add `our @CARP_NOT` in ReportPreserve naming `CWF::TaskState`, or another way of skipping the ReportPreserve frame.
   - Smaller point: both functions' comments still say "Unknown keys die." Missing required arguments now die too.
   - Sources: `error-handling.md` 176 (report from the caller's location); `documentation.md` 96 (comments drift).

4. **`roll_back` uses a cascaded ternary to choose between actions with side effects** (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`). The expression `defined $head_bytes ? write_one(...) : lstat(...) ? remove_one(...) : ''` writes or deletes files.
   - Guideline 79's "when not" covers exactly this: when each branch does work, use `if`/`elsif`.
   - In the same sub, `my ($dir, $name) = $w->{path} =~ m{\A(.*)/([^/]+)\z};` uses the captures without checking the match succeeded.
   - Sources: `control-structures.md` 79; `regular-expressions.md` 161.

5. **One-line multi-statement `or do { push @dirty, ...; next }` in `changed_paths`** (migration script). It packs two statements into one line of roughly 140 characters.
   - Sources: `code-layout.md` 9 (line limit) and 12 (one statement per line).

6. **New failure paths have no tests.**
   - `roll_back`'s refusal, where a stopped run's tree also holds foreign edits, is not exercised. This is the path behind the "a forged `writing` skips nothing" claim.
   - The `_provenance_check` early return on a git error is not exercised either.
   - The subtest name "an interrupted write resumes byte-identically" and the assertion "a partly written tree resumes" still describe the old resume behaviour; it is now undo-and-redo.
   - Source: `testing-debugging.md` 232 (write tests that fail).

Already consistent with the sources, no action:
- `map +{ … }, LIST` is the disambiguation `builtin-functions.md` 111 endorses.
- The `rev-parse` exit check and the updated EXIT STATUS POD satisfy `io.md` 129 and `command-line.md` 190.
- `check_named_args` is exported by request only, per `modules.md` 223.

```cwf-review
state: findings
summary: phase-set validate silently skips git status records it cannot parse and treats any git-show failure as file-absent, so unreadable history can read as clean; moving the argument check into TaskState makes ReportPreserve misuse errors point inside the library; migration roll-back picks file writes or deletes through a ternary; new refusal paths untested
```