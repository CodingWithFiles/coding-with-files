# Accept flexible task identifiers in helpers - Design
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.2

## Goal
Design the resolver and helper migration that lets any of the four identifier forms
(task-num, slug, branch-segment, dir-basename) resolve, with exact-match and ambiguity
rejection, without weakening the current injection guard.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Key Decisions

### Decision 1 — Match by equality against enumerated tasks; do not parse the input
- **Decision**: Add one resolver, `CWF::TaskPath::resolve_any($input)`. It enumerates
  every existing task once, computes each task's canonical atoms, and selects the task
  whose atom the input **`eq`**-equals. It does **not** parse the input into
  `num`/`type`/`slug` first, and it returns the **enumerated hashref directly** (not a
  round-trip through `resolve_num`, which first-matches on a glob — TaskPath.pm:130).
- **Rationale**: The failure modes the reviewers found all come from *parsing* — the
  branch-segment `235-accept-…` mis-parses through `parse_dirname` (reads `accept` as
  the type), and `resolve_branch`/`resolve_path` discard the tail and resolve
  num-authoritatively (a wrong slug still resolves). Equality-against-known-good forms
  removes both and delivers FR2 (exact match), FR4 (ambiguity/zero rejected), and FR6
  (no echo) in one mechanism. This is the best-practice "prefer `eq` to a fixed-pattern
  regex" guidance.
- **Trade-offs**: One directory enumeration per resolution. Negligible at CWF's task
  counts; enumeration is local globbing only.

### Decision 2 — Resolution returns the canonical task; callers use resolved-derived values
- **Decision**: `resolve_any` returns the `resolve_num`-shaped hashref
  (`num`, `type`, `slug`, `full_path`, …). Migrated helpers derive **all** downstream
  path/filename/shell/git arguments from that hashref — `$task->{num}` for scratch
  paths/filenames, `$task->{full_path}` and `format_branch($task…)` where a path or
  branch is needed (FR7).
- **Rationale**: Once accepted input is no longer digits-only, the raw argument must not
  flow into derived values. This is primarily **functional correctness** — e.g.
  `CWF::Common::scratch_dir` already re-validates `^[0-9]+(\.[0-9]+)*$` and fails closed
  (`bad_num`, Common.pm:135), so a raw slug would *break* the helper, not inject — with
  path-injection defence-in-depth on top. Helpers that interpolate a path/branch into
  backticks (`status-aggregator` `$task_dir` from `full_path`; `task-workflow delete`
  `$task_branch` from `format_branch`) stay **fed by resolved-derived values**, safe by
  invariant; the migration must preserve that, not repoint them at the raw arg.
- **Trade-offs**: Every in-scope helper's raw-arg uses must be repointed to the resolved
  hashref — mechanical, grep-verified (AC6).

### Decision 3 — A coalescer taking plain candidates (not a `CWF::Options` hash)
- **Decision**: Add `CWF::TaskPath::resolve_arg($num_cand, $path_cand, $positional)`.
  It picks the one supplied identifier; if both `--task-num` and `--task-path` values are
  present it resolves each and requires equal `->{num}` (FR5), else returns an error; if
  none, it returns the "missing identifier" error. It calls `resolve_any` once.
- **Rationale**: Only 4 of the ~11 in-scope helpers use `CWF::Options`
  (`workflow-manager.d/{gate,control}`, `status-aggregator-v2.{0,1}`); the rest hand-parse
  `@ARGV`. Taking plain scalars — not an Options result hash — lets **both** kinds call
  the same coalescer. Options-users add a `--task-num` option to their spec; hand-parsers
  add `--task-num` recognition in their existing parse loop. No forced `CWF::Options`
  migration.
- **Trade-offs**: Hand-parsers gain a few lines to recognise `--task-num`; still far
  smaller than converting them to `CWF::Options`.

### Decision 4 — Keep `validate()` strict for creation; fix the `$`-anchor holes
- **Decision**: `validate()` stays the format check for **creation** inputs
  (`task-workflow create`, parent-num checks in `template-copier`) — you cannot resolve a
  not-yet-existing task, so creation `--task-num` is **out of scope** for flexible forms.
  Change its regex `^…$` → `\A…\z` with `/aa`; apply the **same** anchor fix to
  `CWF::Common::scratch_dir` (Common.pm:135), which shares the hole, for consistency.
- **Rationale**: Separates "resolve existing" (flexible) from "validate new number"
  (strict), and closes the trailing-newline hole in both copies rather than one.

## System Design

### Component Overview
- **`resolve_any($input, $base_dir?)`** (new, `CWF::TaskPath`): the flexible resolver.
- **`enumerate_tasks($base_dir?)`** (new, `CWF::TaskPath`): returns every task
  (top-level + all descendants) as `{num,type,slug,full_path}`. **Promotes**
  `CWF::TaskContextInference::_enumerate_all_tasks` (TaskContextInference.pm:581) into
  `TaskPath` rather than adding a fifth parallel `implementation-guide/*-*-*` scanner;
  its two existing callers (TaskContextInference.pm:388,433) retarget to the new home,
  and this advances the backlog "Unify directory-scan helpers" item (BACKLOG.md:1242).
  Enrichment gap to close in the promotion: `_enumerate_all_tasks` fills `type`/`slug`
  only for descendants; the equality set needs all three for **every** task — trivial,
  as it already calls `parse_dirname` (which yields num/type/slug).
- **`resolve_arg($num_cand,$path_cand,$positional)`** (new): the synonym coalescer with
  the must-agree rule (FR5).
- **Migrated helpers** (route their identifier arg through `resolve_arg`→`resolve_any`,
  then use the resolved hashref): `workflow-manager.d/{gate,control}`,
  `context-manager.d/hierarchy`, `context-inheritance-v2.{0,1}`,
  `status-aggregator-v2.{0,1}`, `task-workflow.d/delete`, `best-practice-resolve`,
  `plan-mechanical-check`, `task-stack`. Final set enumerated at implementation-plan.
  One migration recipe covers both today's `validate`+resolve sites and the direct
  `resolve_num` sites — the coalescer collapses the distinction.
- **Unchanged**: `resolve_num/resolve_branch/resolve_path/parse_*` remain (other callers
  depend on them); `resolve_any` is additive.

### resolve_any algorithm (security-critical — spec, not prose)
```
resolve_any(S):
  1. atom = S; strip one trailing '/'; if atom contains '/', atom = last path component
       (basename — a pure string op, no stat/open; unifies full-branch `type/num-slug`
        and filesystem path `.../num-type-slug` down to the trailing atom)
  2. reject-malformed screen on the ATOM (defence-in-depth, minimal — the eq-match in
     step 4 is the real guarantee):
       atom matches \A[\w./-]+\z with /aa (ASCII), 1..128 chars, no '..'
       else -> return (undef, "invalid identifier")            # atom NOT echoed
     (charset covers parse_dirname's grammar: type \w+, kebab slug, dotted num)
  3. tasks = enumerate_tasks()
       if @tasks == 0 -> return (undef, "cannot enumerate tasks (not in a CWF repo?)")
  4. hits = [ T for T in tasks if atom eq any of:
                 T.num, T.slug, "T.num-T.slug"(branch-seg), "T.num-T.type-T.slug"(dir) ]
       (eq only — no regex, prefix, or case-fold)
  5. distinct = unique hits by T.num
       @distinct == 1 -> return (T, undef)          # the enumerated hashref itself
       @distinct == 0 -> return (undef, "no task matches identifier")   # NOT echoed
       else           -> return (undef, "ambiguous identifier; candidates: <nums>")
```
- Basename precedes the screen (step 1→2) so a long/upper-case absolute path form is
  reduced before the ASCII/length check — else a valid FR1 path is wrongly rejected.
- Zero-enumeration (step 3) is distinguished from zero-match (step 5) so a cwd/repo error
  is not misreported as a bad identifier.
- `235-feature-WRONG-SLUG` equals no real task's dir-atom ⇒ falls to the step-5 zero-match
  error (FR2). No input reaches a shell or `branch_exists`.

### Data Flow
```
helper CLI args
  → (CWF::Options::parse | hand-parse) — both learn to accept --task-num
  → resolve_arg($num_cand, $path_cand, $positional)   # coalesce + must-agree (FR5)
  → resolve_any(identifier)                            # basename → screen → enumerate → eq
  → ($task {num,type,slug,full_path}, $err)
  → helper: on $err print (input-free) message + exit; else derive every path/branch
    from $task (num / full_path / format_branch)       # FR7
```

## Interface Design

### `resolve_any($input, $base_dir?) → (\%task, undef) | (undef, $reason)`
Returns the enumerated hashref on a unique exact match; otherwise `(undef, $reason)` with
a safe, **input-free** reason string (invalid / not-in-repo / no-match / ambiguous+nums).
Two-value return (not `croak`) keeps the module's existing undef-sentinel convention,
gives helpers clean control of message + exit code (FR6), and avoids non-core
`Try::Tiny` / the 5.34+ native `try` (macOS system-perl portability).

### `resolve_arg($num_cand, $path_cand, $positional) → (\%task, undef) | (undef, $reason)`
Both long values present ⇒ resolve each, require equal `->{num}`. Exactly one source ⇒
resolve it. None ⇒ `(undef, "missing task identifier")`.

### CLI contract (per in-scope helper)
`--task-path=<form>` still accepted; `--task-num=<form>` newly accepted; both take any of
the four forms; positional identifier unchanged; success-path stdout unchanged.

## Constraints
- Perl core-only (`File::Basename` core); POSIX; conventions per requirements. New subs
  follow the module's `my (…) = @_;` idiom — no `feature 'signatures'` (portability).
- Extend `CWF::TaskPath` only; no parallel resolver or fifth directory scanner.
- `resolve_num/parse_dirname` keep their un-anchored `^…$` regexes — safe **by invariant**
  because `resolve_any` feeds them only enumerated on-disk data, never raw input. State
  this so no future caller routes raw input through them.
- `task-workflow delete`'s `branch_exists` calls receive only resolved-derived branch
  names (safe by invariant). Migrating them to the list-form `rev-parse --verify` pattern
  (`parent_branch_ancestry`) is desirable pre-existing hardening but is **out of scope**
  for this task's raw-input threat.
- Hashed scripts + the module get a same-commit hash/permission refresh (`hash-updates.md`).

## Decomposition Check
- [ ] Time >1wk? No. [ ] People >2? No.
- [x] Complexity 3+? Yes (resolver, enumerator promotion, coalescer, migration) —
      cohesive; single task.
- [ ] Risk isolate? No — security lives in `resolve_any`, one place.
- [ ] Independence? Migration is mechanical once the resolver exists; not worth splitting.

## Validation
- [ ] `resolve_any`: four forms resolve; wrong-tail & ambiguous & zero rejected; basename
      precedes screen; zero-enumeration distinguished.
- [ ] `enumerate_tasks` promotes `_enumerate_all_tasks`; callers retargeted; top-level
      entries enriched with type/slug.
- [ ] Every in-scope helper derives paths/branches from the resolved hashref (FR7).
- [ ] `validate` and `scratch_dir` anchoring fixed; no entry point echoes raw input.
- [ ] Backward-compat: numeric callers unchanged.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The equality-against-enumerated design was implemented as specified: `resolve_any` matches `$input`'s basename by `eq` against each enumerated task's num, slug, `{num}-{slug}` branch-seg, and full dir name; `resolve_arg` coalesces `--task-num`/`--task-path`/positional with must-agree. The "how to split `{num}-{slug}` from a digit-leading slug" open question dissolved — no parsing occurs. `enumerate_tasks` was promoted from `TaskContextInference` rather than a new scanner added.

## Lessons Learned
Choosing to never parse the input — only compare it — was the load-bearing decision: it simultaneously satisfied the security (no raw input to any sink), correctness (no ambiguous split), and simplicity goals. Reusing the existing enumerator honoured the reuse-over-duplication priority.
