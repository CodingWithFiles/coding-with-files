<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 289.2
     Plan revision: 3df530945a040f4e464c9dafa5f36d0a487bedcc   Run key: 3df530945a04-1790806413
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 S8 reads as a context-dependent return: applied — enumerate_tasks_ex dropped; enumerate_tasks' return is unchanged and resolve_any uses the parent's on_unreadable callback.

---

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/c-design-plan.md` (design)

**What I checked**

The plan is a Perl-only change. I read these sources in full or in the relevant parts:
- Perl `error-handling.md`, `variables.md`, `objects.md` §205–206 and `testing-debugging.md` §238, all under `/home/matt/analysis/perl-best-practices/best-practice-analysis/`. I also grepped the whole directory for context-sensitive returns, overloading and `exit`.
- Claude Code `hooks-design.md`, under `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/`.

The golang and postgres directories were readable, and I listed their contents. I didn't review against them because nothing in this design touches Go or Postgres.

**Where the plan follows the sources**

- **Trap flag scoping.** S3 and S6 use `local $TRAP_BROKEN_TREE = 1`, which localises and initialises it in the same statement (`variables.md` 53/54).
- **Plain assignment in hooks.** S2 uses a plain assignment inside `{ no warnings 'once'; ... }` rather than `local`. This follows `testing-debugging.md` 238 (turn off one warning category, in the smallest block). The plan's reason for giving up 53 is sound: the assignment is at script file scope, so it lasts as long as the process anyway.
- **`our` without an initialiser.** Declaring `our $TRAP_BROKEN_TREE` with no initialiser is a deliberate package-interface variable, which `variables.md` 52 ("When not") allows.
- **Error object.** `BrokenTree` is an exception object that `rethrow_if_broken` recognises by its class, not by matching message text (`error-handling.md` 179/180). Its `""` overload for the banner is the diagnostic case `objects.md` 206 recommends.
- **Returned lists instead of dying.** `delete_blockers` returns a list, and `enumerate_tasks_ex` returns the skipped subtrees. Both are ordinary outcomes the caller handles on the spot, which is covered by `error-handling.md` 171 ("When not") and the Schwartz note on 175.
- **Hooks.** Nothing in S2 or S5 conflicts with `hooks-design.md`.

**Finding**

1. **S8 is worded as if `enumerate_tasks` changes what it returns depending on context.** S8 says `enumerate_tasks` "In **list** context now also returns whether it skipped anything, through a second export". It then describes a separate function, `enumerate_tasks_ex`, and says `enumerate_tasks`' callers are unchanged. The first half reads as context-sensitive return behaviour, which `subroutines.md` (120/121 and its "aged" table) advises against: prefer one obvious return. The Interface Design section contradicts that reading, so this is a wording fault rather than a design fault. But an implementer could follow the prose and add a `wantarray` branch. Fix: reword S8 so `enumerate_tasks` keeps its current return unchanged (no `wantarray`), and the skipped list is available only from `enumerate_tasks_ex`. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/subroutines.md`.

**Not raised as findings**

- **Library exits by default.** `broken_tree` exits 65 unless a caller sets the trap. A library calling `exit` sits against `error-handling.md` 171/175 (throw, and let the caller decide). This is the parent's decision D3, which this plan explicitly does not re-decide, so I'm noting it here rather than reporting it.
- **Other traps still match error text.** S1 relies on five existing traps rethrowing anything whose message lacks `$UNREADABLE_PREFIX`. That is the text-matching coupling 180 warns against. The plan pins it with a test and leaves those traps unedited, which is proportionate.

```cwf-review
state: findings
summary: the design's wording suggests enumerate_tasks gains a list-context return, inviting a wantarray branch the Perl best-practice guide advises against; otherwise consistent with it
```