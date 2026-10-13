<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.6
     Review anchor: 748f231c37a964c0082a602dda673dc38c6b7cb4   Run key: 748f231c37a9-1791909881
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Best-practice review: implementation-exec, task 302.6 (round-6 fix diff)**

**What the diff contains.** There are three code changes, plus a hash refresh and an f-file disposition note:
- `CWF::Common::paths_differing_from_head` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm:516-546`) now handles paths in batches of 200. It does one `lstat` per path, and it refuses an `ls-tree` record it cannot parse.
- `migrate-v2.1-to-v2.2` `changed_paths` (line 440) now compares bytes only for phase files and review-directory files.
- `/home/matt/repo/coding-with-files/t/migrate-v21-to-v22.t:155-160` adds a test for a committed symlink.

**Sources used.** All five listed directories were readable; I enumerated each with Glob.
- **Perl:** I read `error-handling.md`, `control-structures.md`, `builtin-functions.md`, `regular-expressions.md`, `testing-debugging.md` (§229–234), `values-expressions.md` (§37) and `code-layout.md` in full or by the relevant section.
- **claude-code:** I read `coding-best-practices.md`. I judged the rest inapplicable from their topics, and did not read them.
- **golang and postgres:** inapplicable. The window has no Go, no SQL, and no `.claude/` agent, skill, hook or settings change.

**Checked and consistent with the sources:**
- **Regexes (regular-expressions.md #149/#150/#162):** the record regex is anchored with `\A…\z`, and its positional captures are list-assigned from a small fixed pattern.
- **Output parsing:** `ls-tree -z` output is split on NUL. The `hash-object` lines use `^…$` under `/m`, which is correct for line parsing.
- **Builtins and loops (builtin-functions.md #111; control-structures.md #64/#81):** `grep` and `map` use block form, and postfix `if` is used only for `return` and `next`.
- **Precedence:** `defined … && lstat "…" && -f _` parses correctly, because `defined` and `lstat` bind tighter than `&&`.
- **Error returns (error-handling.md #171):** the `(undef, $why)` failure pair is the existing CWF::Common convention, the only caller dies on it at once, and the new "unreadable" refusal fails closed. I did not raise this.
- **ASCII classes:** I did not raise the missing `/a` on `\d`/`\w`, because git emits ASCII there.

**Findings (advisory):**

1. **The phase-file regex is now copied a third time, unnamed and inconsistent.** Source: `regular-expressions.md` #164/#165 (build patterns from named `qr//` pieces).
   - Line 440 adds `m{/[a-j]-[a-z-]+\.md\z}` beside the copies at lines 265 and 279. A named `qr//` already exists as `$NAME_RE` in `PhaseSetHistory.pm:66`.
   - The copies already differ. The new one is not anchored to the tree prefix (`\A\Q$rel\E/`) that the other two use. It also lacks the `/aa` that `PhaseSetHistory` and `TaskState` use.
   - Matching too much is harmless here (more files get checked). The real cost is that three hand-written copies can drift apart when the phase-file naming rule changes.

2. **The batch size is an unnamed number and disagrees with an existing one.** Source: `values-expressions.md` #37, the part that still holds: name your magic values.
   - `splice @rest, 0, 200` hard-codes 200. The same argument-length limit is already handled by `argv_batches` in `security-review-changeset:1157-1159`, which uses 256 and records why.
   - Two limits for one constraint, one without its rationale. This overlaps the improvements lens's argv-batcher finding; the best-practice point is the naming.

3. **The tests cover less than the change claims.** Source: `testing-debugging.md` #232 (test the failure paths) and #233 (test boundaries).
   - **Merged assertion:** the symlink case shares one `is` with the existing skip-worktree case. A regression in either gives the same failure.
   - **Narrowed check not pinned:** an ordinary edit to a tracked file outside the byte-checked set is now caught only by `git status`, and no test pins that.
   - **Non-regular file inside the set:** a symlink or other non-regular file inside a review directory or phase-file position must still be refused. Untested.
   - **Batch boundary:** more than 200 paths, where results from one batch must carry into the next. Untested.
   - **Disposition claims:** the f-file disposition claims a committed submodule and a filtered file cannot refuse a clean tree. Only the symlink case has a test.

```cwf-review
state: findings
summary: the migration's phase-file regex is hand-copied a third time with different anchoring and flags instead of a named qr//; the 200-path batch size is unnamed and differs from the existing 256 limit; the tests merge the new link case into the skip-worktree assertion and miss the outside-set edit, inside-set symlink and batch-boundary cases
```