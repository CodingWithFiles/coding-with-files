<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 283.2
     Review anchor: 687e5cf6d8617c7e6058bc2321744d79e60bc2b9   Run key: 687e5cf6d861-1790344905
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Scope.** I read the whole changeset: 85 files, 2110 production lines, the owner having accepted the cap breach. I checked it against the sources listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-283.2/best-practice-context-implementation-exec.out`:
- **Perl:** `/home/matt/analysis/perl-best-practices/best-practice-analysis/`. I read the chapters that apply in full: subroutines, error-handling, modern-perl-preamble, io, variables, testing-debugging, control-structures, builtin-functions, command-line, modules, documentation, static-analysis, regular-expressions and miscellanea. I did not read the object-oriented chapters, because the changeset has no OO code.
- **Claude Code:** `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/` and `.../explainers/`. I read hooks design, implementation and requirements; security design and requirements; configuration design and implementation; coding-best-practices; context-management-implementation; workflow-patterns design and implementation; tool-use-requirements; prompt-engineering-implementation; skill-smells; and the opening of session-token-economics. I did not open claude-md-*, the remaining context-management and prompt-engineering files, configuration-requirements, workflow-patterns-requirements, GLOSSARY or BIBLIOGRAPHY, as nothing in the changeset touches those topics.
- **Go and Postgres:** both directories are readable (I sampled one file from each). They do not apply: the changeset contains no `.go` or `.sql` files and no Go or SQL code.

**Where the changeset agrees with the sources.**
- **SessionStart hook.** It is registered with no matcher, inside the usual group wrapper (hooks-design.md). It is read-only, and it prints only when something is wrong, as one fixed-text paragraph. That avoids the "ignoring hook output" anti-pattern in hooks-requirements.md.
- **Reads outside the sandbox.** The hook runs outside the Bash sandbox (security-design.md) and reads files a branch controls. Every such read is bounded and refuses symlinks.
- **Skill edits.** The new-task and new-subtask skills gain a check (`symbolic-ref`) and a STOP guard, which addresses the NVS/NG smells in skill-smells.md. `/cwf-current-task` points to the one statement of the rule instead of repeating it.
- **Perl structure.** `task-stack` now uses a dispatch table (control-structures.md 78). Errors are caught with `eval {…; 1} or do`. `local $HELD = 1` follows variables.md 53/54. Every new test was written to fail first (testing-debugging.md 229/234).

**Not raised.**
- **`return undef` (subroutines.md 124).** There are 13 new instances, but every caller uses scalar context. The codebase already has 121 of them, and static-analysis.md records `ProhibitExplicitReturnUndef` as a policy teams commonly switch off.
- **Signatures and `try`/`catch`.** The codebase's existing idioms and its system-Perl target take precedence.
- **`select undef,undef,undef,0.5` in two tests.** builtin-functions.md 110 prefers `Time::HiRes`, but it also records a dissent.
- **Unchecked `close` in the new test fixture.** It follows the existing pattern in Fixtures.pm.

**Findings.** All are advisory.

1. **Failure kinds are decided by pattern-matching error-message text** (error-handling.md 179/180: pulling data back out of a formatted message is brittle and ties the handler to its wording).
   - `CWF::TaskStack::read_stack` and `CWF::GitHooks::_read_copy` both check `read_regular`'s `$detail` against `/symbolic links|not a regular file/`. `CWF::Common::read_regular` documents that slot as human-readable diagnostic text, and "symbolic links" is the operating system's error-message text for a symlink.
   - `CWF::Validate::Security::_copy_violation` then checks `cwf_hook_copies`' `why` text against `/\A(?:unreadable|cannot be examined)/` and `ne 'no recorded template'` to choose between `file`, `githooks` and `sha256` violations.
   - The kind of failure therefore passes through three pieces of prose before it is decided. A reason code next to the prose (for example, extending `read_regular`'s `$why` values, or a `code` field on each copy record) would remove that dependency.
   - Files: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskStack.pm`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/GitHooks.pm`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Security.pm`.

2. **Repeated code past the Rule of Three** (modules.md 220). In `TaskStack.pm`:
   - "The frame below any `DETACHED`" (`my @frame = @$lines; pop @frame if @frame && $frame[-1] eq DETACHED`) is written out in `check`, `end_guard` and `delete_check`, with variants in `delete_pop` and `_pop_frame_top`.
   - The list-equality test `join("\n", @$x) eq join("\n", @$y) && @$x == @$y` appears three times: as `check`'s `$same` closure, and inline in `sync_head` and `delete_pop`.
   - `finish_removed_task` in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-workflow.d/delete` re-derives the frame outside the module. That cuts against the module's own statement that it is "the one implementation" of the stack (NVR3).

3. **Broken warning text in delete** (error-handling.md 177, 184). Step F and `finish_removed_task` put the raw `$@` into `die_partial("task-stack: $@; rerun to complete cleanup")`. `$@` already starts with "task stack:" and ends with a newline, so the warning reads "task-stack: task stack: …" and breaks onto a new line before "; rerun…". Check 10 in the same file strips the newline (`$@ =~ s/\n\z//r`); these two call sites do not.

4. **Unchecked `mkdir`** (error-handling.md 172/173, io.md 129). In `with_lock`, the result of `mkdir dirname($lock), 0700` is not checked. If it fails (for example, EACCES), the next `sysopen` reports ENOENT, so the error names the wrong cause.

```cwf-review
state: findings
summary: failure kinds are chosen by regex-matching read_regular's diagnostic prose and copy-status text; frame and list-equality logic is repeated 3-5 times in TaskStack; delete's partial-failure warning doubles its prefix and splits the line; the lock-dir mkdir is unchecked
```