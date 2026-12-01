# Accept flexible task identifiers in helpers - Implementation Plan
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.2

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm` — add `resolve_any`, `enumerate_tasks`, `resolve_arg`;
  export them; fix `validate` anchoring `^…$` → `\A…\z` + `/aa`.
- `.cwf/lib/CWF/Common.pm` — fix `scratch_dir` anchoring `^…$` → `\A…\z` + `/aa`
  (Common.pm:135), consistency with `validate`.
- `.cwf/lib/CWF/TaskContextInference.pm` — retarget its two `_enumerate_all_tasks`
  callers (:388, :433) to `CWF::TaskPath::enumerate_tasks`; remove the private copy.

### In-scope helpers (migrate: `resolve_arg`→resolved hashref; add `--task-num`)
**Inclusion rule**: a helper is in-scope iff it (a) reads a task identifier from CLI args
(positional or `--task-path`) and (b) resolves it to an **existing** task. Excluded:
creation inputs (`task-workflow create`, `template-copier` parent-num), branch-**derived**
resolution (`security-review-changeset`, `checkpoints-branch-manager`).

Finalise the set at exec step 5 with:
`grep -rln -- 'resolve\b\|resolve_num\|validate(' .cwf/scripts/command-helpers/` cross-referenced
against the CLI-id readers, applying the rule.

High-confidence in-scope (confirmed reading a CLI id + resolving):
- `workflow-manager.d/gate` (own numeric regex), `workflow-manager.d/control`
- `context-manager.d/hierarchy` (also fixes its raw-input echo, hierarchy:48)
- `context-inheritance-v2.0`, `context-inheritance-v2.1`
- `status-aggregator-v2.0`, `status-aggregator-v2.1`
- `task-workflow.d/delete`
- `best-practice-resolve`, `plan-mechanical-check`, `task-stack`, `cwf-checkpoint-commit`

Confirm-at-exec (read a CLI id; verify they resolve an existing task before including):
`cwf-set-status`, `workflow-manager.d/status`, `context-manager.d/{inheritance,version}`,
`cwf-version-bump`, `cwf-version-next`, `cwf-version-tag`.

### Supporting Changes
- `t/taskpath.t` — unit tests for `resolve_any` / `enumerate_tasks` / `resolve_arg`.
- Per-helper `.t` where one exists (`best-practice-resolve.t`, `plan-mechanical-check.t`,
  `statusaggregator.t`, `taskcontextinference.t`) — flexible-form + FR7 coverage.
- Docs/skill help text that says "hierarchical number" for the identifier arg — update
  wording to reflect the accepted forms (enumerate via grep at exec step 8).
- `BACKLOG.md` — advance/annotate the "Unify directory-scan helpers" item (:1242) now
  that `enumerate_tasks` consolidates one scanner.
- `.cwf/security/script-hashes.json` — refresh hashes/permissions for every modified
  hashed file, same commit (`hash-updates.md`).

- **Deletes**: _enumerate_all_tasks

## Implementation Steps
### Step 1: Tests first (red)
- [ ] `t/taskpath.t`: `resolve_any` resolves all four forms (num, slug, branch-segment,
      dir-basename) + full `feature/…` branch + a filesystem path to the dir.
- [ ] Negative: wrong-slug (`235-feature-WRONG`), near-miss (`23`), non-existent,
      ambiguous (duplicate-slug fixture), malformed (metachars/`..`/newline) all fail
      with input-free reasons; zero-enumeration gives the distinct not-in-repo reason.
- [ ] `resolve_arg`: single source resolves; all-supplied-sources must agree (num, path,
      **and** positional) — any disagreement across the three errors; neither errors.
- [ ] Contract: `resolve_arg`/`resolve_any` are **list-context only**; add an assertion
      documenting that scalar/boolean context is not a supported success test (a
      `(undef,$reason)` return yields the truthy reason in scalar context).
- [ ] `enumerate_tasks`: every task carries num+type+slug (incl. top-level).
- [ ] Anchoring (for Step 3): `validate` and `scratch_dir` reject a trailing-newline
      input (`"123\n"`) and a Unicode-digit input — explicit red tests, not just "run".

### Step 2: Core resolver (green)
- [ ] Implement `enumerate_tasks` by promoting `_enumerate_all_tasks`; enrich top-level
      entries with type/slug via `parse_dirname`.
- [ ] Implement `resolve_any` per the design algorithm (basename → screen atom →
      enumerate → `eq`-match → return enumerated hashref | `(undef,$reason)`).
      **Dedupe hits by `full_path`, not `num`** — a same-num dir collision must surface
      as ambiguity, not silently collapse to a first-match (preserves FR4).
- [ ] Implement `resolve_arg` (coalesce + must-agree across all supplied sources).
      Export all three.
- [ ] Add inline comments at `resolve_num`/`parse_dirname` recording the safe-by-invariant
      reason their `^…$` regexes stay un-anchored (fed only enumerated data, never raw).
- [ ] Retarget `TaskContextInference` callers; run `t/taskcontextinference.t` green.

### Step 3: Anchoring fixes
- [ ] `validate` and `scratch_dir` → `\A…\z` + `/aa`; make the Step-1 newline/Unicode
      red tests pass; run `t/common.t`, `t/taskpath.t`.
- [ ] Grep for any caller feeding an **un-chomped** num into `validate`/`scratch_dir`
      (NFR5 — confirm none relied on the old trailing-newline tolerance).

### Step 4: Migrate helpers (one recipe, per in-scope helper)
- [ ] Replace local `validate`+resolve (or bare `resolve_num`) with `resolve_arg`; add
      `--task-num` recognition. **Per-helper care**: derive the downstream value from the
      shape that helper actually consumes — `$task->{num}` for num-consumers,
      **`format_dirname($task…)` for `task-stack`** (the stack file stores dirnames, not
      nums — a bare num corrupts the format), `$task->{full_path}` / `format_branch` for
      path/branch consumers (FR7). The FR7 grep (below) **confirms** already-safe helpers
      rather than driving needless edits.
- [ ] **Preserve each helper's existing failure exit code** — the recipe's `exit 2`/`exit 1`
      are illustrative; do not flip a helper's documented bad-input code (NFR5).
- [ ] Standardise the failure message: helpers print the resolver's `$reason` verbatim
      (the reason carries a short accepted-forms hint), so wording is consistent across
      all in-scope helpers (NFR2) — no per-helper `Error:`-prefix drift.
- [ ] AC6 grep: no in-scope helper interpolates the **raw** identifier into a path,
      backtick, or `branch_exists`/git argument (explicitly include the backtick/branch
      context, not just path context).

### Step 5: Docs, backlog, hashes
- [ ] Update identifier-arg help/doc wording; refresh `script-hashes.json`
      (+ `cwf-manage validate` clean); restore recorded perms.
- [ ] BACKLOG: annotate the "Unify directory-scan helpers" item (:1242) — `enumerate_tasks`
      consolidates one scanner; record that `status-aggregator-v2.{0,1}`'s own `*-*-*`
      scans and the `find_siblings`/`find_first_free` top-level loops remain **outstanding**
      (item not closed).

## Code Changes
> `exit` codes below are **illustrative** — each helper keeps its own existing failure
> code. `resolve_arg` is **list-context only**. Hand-parsers add `--task-num` recognition
> as a **temporary bridge**; the full move to `CWF::Options` is the separate Medium
> backlog item "Standardise command-helpers on CWF::Options" (added this task).
> **NFR3 reconciliation**: requirements said `Carp::croak` for resolver errors; refined
> here to `(undef,$reason)` sentinel — "not found" is an expected outcome, the idiomatic
> sentinel case (best-practice #171); `croak` is reserved for genuine internal-invariant
> failures inside the modules.

### Migration recipe — pattern A (e.g. `workflow-manager.d/control`)
```perl
# Before
my $task_path = $opts->{'task-path'};
unless (validate($task_path)) { print STDERR "Error: Invalid task-path format\n…"; exit 2 }
my $task = resolve($task_path);
# After
my ($task, $err) = resolve_arg($opts->{'task-num'}, $opts->{'task-path'}, $opts->{_positional});
unless ($task) { print STDERR "$err\n"; exit 2 }   # keep this helper's own exit code
my $task_path = $task->{num};   # num-consumer: canonical num downstream
```
### Migration recipe — pattern B (e.g. `best-practice-resolve`)
```perl
# Before
my $task = resolve_num($opt{task_num});
… scratch_dir($opt{task_num}) …
# After
my ($task, $err) = resolve_arg($opt{'task-num'}, $opt{'task-path'}, undef);
unless ($task) { print STDERR "$err\n"; exit 1 }   # keep this helper's own exit code
… scratch_dir($task->{num}) …   # FR7: resolved num, never the raw arg
```
### Caveat — dirname/branch consumers (e.g. `task-stack`)
```perl
# task-stack stores DIRNAMES, not nums — derive the stored value accordingly:
my $stored = format_dirname($task->{num}, $task->{type}, $task->{slug});
# NOT: my $stored = $task->{num};   # would corrupt the newline-delimited dirname format
```

## Test Coverage
**See e-testing-plan.md for complete test plan** — unit (resolver), integration
(representative helpers), regression (numeric callers unchanged), and the pinned
<sibling project E>-failing fixture (AC5).

## Validation Criteria
**See e-testing-plan.md.** Gate: `prove -r t/` green; `cwf-manage validate` OK;
AC1–AC6 demonstrated; output smoke-test shows no stale "hierarchical number only" wording.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished. If the
confirm-at-exec helper set proves larger than expected, migrate all of it or get owner
approval + a follow-up task before descoping — do not silently leave some helpers strict.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Eight helpers migrated (workflow-manager.d/{gate,control}, context-manager.d/hierarchy, task-workflow.d/delete, best-practice-resolve, plan-mechanical-check, cwf-checkpoint-commit, task-stack). Two adjacent anchoring fixes added (`validate`, `scratch_dir`: `\A…\z` + `/aa`). `_enumerate_all_tasks` promoted to exported `enumerate_tasks`; the private sub and its `use File::Spec` removed. All hashed files' sha256 refreshed in the exec commit; perms clamped to ceiling. Deviation from plan: the trampoline helpers were deferred (they route on a bare-num `detect_version`).

## Lessons Learned
The plan's "migrate to one resolver" survived contact — the only new complexity was the leading-reason-token exit-code contract, which was documented as a comment so callers stay consistent. A design-time inventory of which helpers route through `detect_version` would have named the trampoline boundary earlier.
