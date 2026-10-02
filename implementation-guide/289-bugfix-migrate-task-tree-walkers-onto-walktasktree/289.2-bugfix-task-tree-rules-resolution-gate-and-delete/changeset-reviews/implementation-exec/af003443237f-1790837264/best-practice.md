<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 289.2
     Review anchor: af003443237f94cd7777291de1eebb4246b6e39c   Run key: af003443237f-1790837264
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 find_children returns sort: applied; it returns through an array.
- 2 BrokenTree test copied: applied (`is_broken_tree`).
- 3 library exit unless trapped: rejected as a defect, as the report itself notes. It is the parent design's D3 trade-off (one fixed exit code without wiring every script).
- 4 six positional arguments: rejected. `_validate_tree` is a private, single-caller extraction, and the test helper is local to its file.
- 5 `return undef` in a map: applied; it is a bare `return`.
- 6 unchecked chmod/mkdir in fixtures: applied to the cases named.

---

**Best-practice review: implementation-exec changeset, task 289.2**

**What I checked.** I read the shared rules, the source list and the whole changeset: 5,111 lines covering TaskPath, the validators, the delete helper, cwf-manage, all 12 hooks, record-phase-sets and the tests. I skimmed the wf-doc diffs for context only.

Sources I read:
- **Perl:** all 21 files in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`.
- **Claude Code, in full:** `hooks-{requirements,design,implementation}.md`, `security-{requirements,design}.md`, `coding-best-practices.md`, `tool-use-requirements.md` and `workflow-patterns-implementation.md`, all in `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/`. Also both files in `/home/matt/analysis/claude-code-best-practice/explainers/`.
- **Claude Code, by Grep only:** the claude-md, configuration, context-management and prompt-engineering files. Nothing in them applies, because the changeset touches no CLAUDE.md, settings, skill, agent or prompt.
- **Go and Postgres:** I opened a sample from each (`golang-best-practice/.../error-handling.md`, `postgres-best-practice/.../concurrency.md`) to confirm they are readable. Neither applies: the changeset has no Go and no SQL.

**What already matches the sources.**
- **Exception object.** `CWF::TaskPath::BrokenTree` is a structured exception object (error-handling 179–180). It uses two-argument `bless` (class-hierarchies 209), overloads `""` with `fallback` (objects 206) and is caught by type, not by text (180).
- **`$@` handling.** Every new `eval` catch copies `$@` into a lexical straight away (error-handling 184). Raw `eval` rather than `try` is acceptable given the project's core-Perl/macOS constraint.
- **Regexes.** Patterns use `\A…\z` with `/aa` (regex 149–150, plus `/a`). `$TASK_NUM_RE` is built with `qr//` (164–165).
- **Naming.** `_diag_path` was promoted to public `diag_path` (naming 32).
- **Context returns.** `list_task_dirs` and `list_md_files` keep a deliberate `wantarray` scalar return (subroutines 120).
- **Mechanical enforcement.** The new hook-trap rule is enforced by a validator, in the spirit of static-analysis / code-layout 22.
- **Tests.** There are failure-path tests for each new refusal (testing 232).
- **Hooks.** They stay deterministic, and the write guard denies with a fixed token (`hooks-requirements.md`).

**Findings (advisory)**

1. **`find_children` returns `sort` directly, so its result in scalar context is undefined.**
   - Where: `.cwf/lib/CWF/TaskPath.pm:1238`.
   - Before: `return @children`, which gave a count in scalar context. Now: `return sort { … } map { … } …`. Perl leaves `sort` in scalar context undefined.
   - Every current caller uses list context, so nothing breaks today. But this is a refactor that changed an exported function's scalar behaviour.
   - Sources: subroutines.md 119/120 and miscellanea.md 255 (keep semantics across a refactor, including list vs scalar context).
   - Fix: assign to an array, then `return @sorted`.

2. **The "is this a `BrokenTree`?" type test is written out three times.**
   - Where: `TaskPath.pm:529` (`rethrow_if_broken`), `.cwf/scripts/cwf-manage:669` and `.cwf/scripts/hooks/pretooluse-planning-write-guard:170`. All three spell out `Scalar::Util::blessed($err) && $err->isa('CWF::TaskPath::BrokenTree')`.
   - The changeset itself treats this test as correctness-critical (the "by type, never by text" comment).
   - Source: modules.md 220 says to centralise correctness-critical code on its second use, not wait for a third.
   - Fix: export an `is_broken_tree($err)` predicate and use it in all three places.

3. **By default the library ends the process, and callers opt in to an exception through a package variable.**
   - What happens: `broken_tree` calls `exit 65` unless `$CWF::TaskPath::TRAP_BROKEN_TREE` is set.
   - That inverts error-handling.md 171/175 (always throw; the caller's handler decides recovery).
   - It also makes a package variable part of the module's interface, against modules.md 225 and variables.md 51–52. `PerlConventions::_check_hook_trap` now requires that exact line in every hook, which ties a dozen files to the variable's name.
   - Mitigations already in place: callers use `local …= 1` where scoped (variables 53/54), and the validator catches hooks that forget the line.
   - I am flagging this as a trade-off the design accepted (D3: one exit code without wiring each script), not as a defect.

4. **`_validate_tree` takes six positional arguments.**
   - Where: `.cwf/scripts/cwf-manage`, `_validate_tree($git_root, $verbose, $security, $reader, $reader_verified, $reader_flagged)`.
   - The test helper `refused_unchanged` in `t/task-workflow-delete-containment.t` takes eight.
   - Source: subroutines.md 116 recommends named arguments once a sub has more than three parameters.

5. **`_task_record` returns `undef` on failure and is called inside `map`.**
   - Where: `TaskPath.pm`, `_task_record`: `… or return undef`. It is used in `map { _task_record($_) }` in `find_children`, `find_siblings`, `find_descendants` and `enumerate_tasks`.
   - In list context `return undef` puts an `undef` element into the list. Schwartz gives exactly this `map` example in subroutines.md 124.
   - It cannot happen today, because every input has already passed `parse_dirname`. A bare `return;` would make it impossible.

6. **Some new test fixtures don't check `chmod`/`mkdir`.**
   - Where: `t/phase-set-history.t` (TC-6.6, `chmod 0000, $sub;`) and the `t/task-workflow-delete-containment.t` TC-1.1 setup subs (`mkdir "$_[0]/sub"; chmod 0000, …`, `mkdir "$_[1]/other";`). Other fixtures in the same files use `or die`.
   - Sources: error-handling.md 172 and io.md 129.
   - Impact is low. A failed setup call would show up as a misattributed test failure, not a false pass.

```cwf-review
state: findings
summary: find_children now returns sort directly, so a scalar-context call is undefined where it used to return a count; the BrokenTree type test is copied in three places; the library exits 65 unless callers set a package-variable flag; plus minor Perl-style divergences
```