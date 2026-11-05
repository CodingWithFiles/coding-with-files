# Exclude reviewed wf step files from exec changesets - Implementation Plan

**Task**: 244 (feature)

## Task Reference

- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.2

## Goal

Turn `c-design-plan.md` into an ordered, checkable build. Patterns first → test → minimal
implementation → refactor green → commit explains why.

## Deviations And Amendments, Recorded

**A new module, against `c-` D7's "no new module".** D7 was written about *interface*
surface — no new CLI option, config key, or call shape. It collides with the design's own
top priority once implementation is concrete: `classify_wf_files` is specified as pure and
must be table-testable, but a sub inside a `#!` script cannot be `require`d by a `.t`
file, and there is no in-repo precedent for `do`-ing a helper script to unit-test it. The
established answer is `.cwf/lib/CWF/` — `Common`, `TaskPath`, `TaskState`,
`ArtefactHelpers`, `WorkflowFiles` are all `use`d by these helpers, and the helper already
carries `use lib "$FindBin::Bin/../../lib"`. The CLI, config and call shape stay exactly as
D7 requires.

**Amendment to `c-` D5 — record lines carry basenames, not full paths.** The task
directory is stated once in the header; each record line then carries only an enumerated
basename from the closed `get_workflow_files` set plus a hex sha. Every field is a literal
from a closed set or a sha, injection-proof by construction rather than by quoting. The
`unsafe-path` guard is **retained anyway** as defence in depth, with a comment at
`render_block` recording why, so a later reader does not remove it on the reasoning that
the input set is closed — the resolved task directory is still interpolated into the
header, and defence that costs one guard is not worth deleting.

**Amendment to `c-` D6 — the absent-block detector lives in `security-review-classify`,
not in two SKILL bodies.** `missing:` and `error` are already emitted by that deterministic
helper, which runs exactly once per REDUCE. Putting the sibling check in two session-cached
SKILL prose copies would make a gate that must fire depend on an agent applying it —
against this project's own preference, recorded in `b-` FR6, for mechanism over prompt
wording. One place, mandatory, and one fewer artefact subject to the session-caching risk.

## Files to Modify

| File | Change | Hash-recorded |
|---|---|---|
| `.cwf/lib/CWF/ChangesetReduction.pm` | **new** — pure classifier, reason codes, block render | **yes** — sha256 only, no `permissions` key |
| `.cwf/scripts/command-helpers/security-review-changeset` | collectors, wiring, header banner | **yes** |
| `.cwf/scripts/command-helpers/security-review-classify` | absent-block detection (D6 amendment) | **yes** |
| `.cwf/docs/skills/security-review.md` | invariant at :35, block contract, absent-block remedy | no |
| `t/changeset-reduction.t` | **new** — table tests for the pure classifier | no |
| `t/security-review-changeset.t` | end-to-end subtests over synthetic repos | no |
| `t/security-review-classify.t` | absent-block detection | no |
| `t/alignment-resolve.t` | the reduced artefact still parses (see Step 7) | no |
| `.cwf/security/script-hashes.json` | refresh two, add one | n/a |

**The hash-recording correction.** An earlier draft of this plan marked the new module
"not hash-recorded", generalising the `use`d-module convention from "no `permissions` key"
to "no entry at all". That was wrong, and three reviewers caught it independently. Every
one of the modules under `.cwf/lib/CWF/` carries a `sha256` record — `CWF::SecurityReview`
and `CWF::TaskState` verified directly in `.cwf/security/script-hashes.json`. What is
optional for a `use`d module is the `permissions` key, not the hash. This would not have
been caught by the gate: `cwf-manage validate` is **allowlist-based** — it checks only
recorded files and never scans for unrecorded ones — so the omission would have shipped a
module with no integrity coverage and a green `validate`. And this module is the arbiter
of what the security reviewer is permitted to see.

The five `cwf-*-reviewer-changeset.md` agent definitions are **not** modified. Under `c-`
D6 reading (a) the disclosure block discharges the consistency obligation, which keeps five
hash-recorded, session-cached files out of the change.

## Implementation Steps

### Step 1 — Patterns first (no code)

- [ ] `CWF::TaskState::expected_files($task_dir, $task_type)` — read its POD. It is the
      documented single source of truth for "which files should be here" and it already
      routes v2.0/v2.1 by probing for `f-implementation-exec.md`. **Call it**; do not copy
      the routing idiom, which would be re-deriving the thing it exists to own. Its POD
      also warns off `TaskPath::detect_format`, whose rule is broader and disagrees.
- [ ] `t/security-review-changeset.t` `make_synthetic_repo` (:57) and the
      `run_helper` / `changeset_of` accessors — new subtests extend these.
- [ ] `capture_git` / `git_check` (helper :487–528) — pin the non-fatal variant.
- [ ] `alignment-resolve` `apply_path_filter` / `usable_changeset` (:431–530) — the
      changeset consumer this change affects (Step 7).
- [ ] A sibling module's shape for the new one: `use Exporter 'import';` +
      `our @EXPORT_OK`, `=head1 NAME/SYNOPSIS/DESCRIPTION` POD, and `our $VERSION`
      (repo practice is split on `$VERSION`; take it, and say so).

### Step 2 — `CWF::ChangesetReduction` (pure), tests first

- [ ] Write `t/changeset-reduction.t` before the module. Table-driven, literal inputs, no
      repository fixture.
- [ ] **Signature**: `classify_wf_files(history => \%h, state => \%s, candidates => \@c)`.
      Three arguments — the task type is **not** among them. Nothing in the nine reason
      codes is type-dependent and Step 4 already consumes the type upstream to build the
      candidate list; passing it again is a parameter no branch reads. Named arguments are
      retained for readability, and `croak` (not `die` — library code reports from the
      caller's location) on a missing or unrecognised key, since named arguments lose
      arity checking and a typo would otherwise pass silently.
- [ ] `history` carries the collector's `$ok` flag. Without it, a failed history pass
      hands the classifier an empty map, every candidate looks like "no commits touched
      this file", and `unresolvable-history` is **unreachable** — the block would then lie
      about why a run was fully included.
- [ ] **Ordered guard precedence** — the codes are not mutually exclusive (a deleted path
      also fails `-f`; `|L|>2` with a dirty tree is both `changed-after` and
      `uncommitted-modification`; `unsafe-path` co-occurs with anything). Fix the order so
      the output is defined rather than implementation-dependent:

      1. `unsafe-path`   2. `not-regular-file`   3. `deleted`
      4. `unresolvable-history`   5. `untracked`
      6. `never-authored` / `unchanged-since` / `changed-after` (the `|L|` rule)
      7. `uncommitted-modification`

      Precedence is not cosmetic: without it, a candidate with `|L|==2`, a clean tree and a
      newline in its path satisfies the omitting rule and is omitted, reintroducing the
      forged-record injection the guard exists to prevent.
- [ ] Table rows: one per reason code, **plus overlap rows** — `|L|==2` + clean + unsafe
      path ⇒ supplied; `|L|==2` + clean + symlink ⇒ supplied; `|L|>2` + dirty tree ⇒ the
      precedence-defined code; `$ok` false ⇒ every candidate supplied under
      `unresolvable-history`.
- [ ] Boundary rows: empty candidate set; `--wf-step=a` (nothing lettered earlier); `|L|`
      of 1, 2, 3; missing required key ⇒ croak.
- [ ] Return: a list of `{ path, verdict, review_point, reason_code }` hashrefs; empty list
      when there is nothing to classify, never `undef`.
- [ ] `render_block(\@records)` — header carries the task directory once; record lines
      carry basenames (D5 amendment). Pure string work, tested in the same file.
- [ ] `use strict; use warnings; use utf8;` — unconditional, per project convention.

The omitting rule is one line: `|L(f)| == 2` and a clean working tree, **after** guards 1–5
have passed.

### Step 3 — Collectors in the helper

- [ ] `collect_wf_history($task_dir)` — one
      `git log --full-history --format=%H --name-only -z -- <task_dir>` pass, parsed into
      `{ path => [shas oldest-first] }`.
- [ ] **`--full-history` is required, not decorative.** Default history simplification
      under a pathspec can prune a commit that touched the path, and merge commits emit no
      `--name-only` output at all. Most undercounts are fail-safe (`|L|<2` ⇒ supplied), but
      a pruned intermediate modification leaves exactly 2 entries for a file modified three
      times — the one direction that wrongly omits. Safe in this repo (linear task
      branches, merge commits banned) but the helper ships to consumer repos that merge.
      Record the merge-commit decision explicitly at the call site.
- [ ] **Unbounded, not `<anchor>..HEAD`** — `c-` D1 states why: the anchor is read from
      inside `a-task-plan.md`, itself a candidate, so bounding by it lets a tampered `a-`
      conceal its own tampering. TC-244-8 is the proof.
- [ ] Non-fatal capture. `capture_git` exits 1 on any non-zero git status, which would turn
      an unreadable history into *no* changeset — smaller than smaller, against NFR5.
      **Returns `({}, 0)` on failure** — an explicit empty hashref, not a bare `return;`.
      A bare `return;` yields the empty list, so `my ($data, $ok) = …` would bind `$data`
      to `undef` and the caller would dereference it. The two-value shape must stay total.
- [ ] `collect_wf_state($task_dir, \@candidates)` — **one**
      `git diff --name-only -z HEAD -- <task_dir>` parsed into a set, not a fork per
      candidate. Membership answers `uncommitted-modification` and surfaces working-tree
      deletions in the same pass. The `-l`/`-f`/existence loop stays (no fork). `untracked`
      is set membership against the helper's existing `@untracked` — no new git process.
- [ ] **Ordering and insertion point, named exactly.** The working-tree probe must run
      before `git add -N` (helper :267), and candidates need `@included`, which is not
      assembled until :274. The only window satisfying both is between
      `my @untracked = list_untracked_files();` (:260) and `capture_git('add','-N',…)`
      (:267), using `(@changed, @untracked)` directly rather than `@included`. Leaving this
      implicit is how the ordering silently regresses.
- [ ] Encoding: git-output handles carry `:encoding(UTF-8)`. `use utf8;` governs source
      encoding only.
- [ ] Note at the call site: `git log --name-only` reports only the post-rename path, so a
      renamed wf file reads as `never-authored` and is supplied — the safe direction, and
      recorded so it is not later mistaken for a bug.

### Step 4 — Candidate derivation

- [ ] Take `type` from `$task_info` (`resolve_num` already returns it; the helper reads
      only `full_path` today).
- [ ] Candidate set = `CWF::TaskState::expected_files($task_dir, $type)` entries lettered
      strictly earlier than `--wf-step`, intersected with `(@changed, @untracked)`. Letter
      ordering is the array index — no second step→letter map alongside `%WF_STEP`.
- [ ] **Correction**: an unknown or empty type does **not** yield nothing.
      `get_workflow_files` is `return $WORKFLOW_FILES{$task_type} || $WORKFLOW_FILES{feature};`
      — it falls back to the `feature` list. An earlier draft's fail-safe reasoning rested
      on an unreachable branch. State the true direction: names are matched against the
      changed/untracked sets, so a type mismatch can only widen the *candidate* set, never
      the *omitted* set beyond files that exist and pass every guard. Add an assertion for
      an unknown/absent type.
- [ ] Non-regular files are **classified**, not pre-filtered — otherwise
      `not-regular-file` is unreachable and the disposition never reaches the record.

### Step 5 — Wire the primary artefact

- [ ] Partition into omitted, drifted, rest.
- [ ] Primary diff over the rest (unchanged call shape).
- [ ] Append one `git diff W(f) -- f` per drifted candidate. **Invariant: any failure
      downstream of classification returns the candidate to the primary diff.** This call
      would otherwise inherit fatal `capture_git`, so a drifted candidate already removed
      from the primary diff whose own diff then fails would convert a working run into
      exit 1 with the file's content dropped — FR8 violated at the one point the plan had
      asserted it only for collection.
- [ ] Prepend `render_block`.
- [ ] **Production count runs over the unreduced `(@changed, @untracked)`** — deliberately
      untouched, so the cap cannot move in either direction (NFR5). The single most
      regression-prone line in the change.
- [ ] **`$line_count` contract**: the artefact is assembled in full — block, primary diff,
      drift hunks — and `tr/\n//` runs **last**, so the printed `wrote <N> lines` still
      equals `wc -l` of the file. Same for the `-docs.out` `<D>` line, which both exec
      SKILLs parse.
- [ ] stderr summary gains `, reduced <K> wf files`; `--verbose` gains one line per
      candidate.

### Step 6 — Wire `-docs.out`

- [ ] At the `-docs.out` call site only (helper ~:421):
      `capture_git('diff', $anchor, '--', $doc->{include}, @omit_specs)`, each spec
      `:(exclude,literal)<path>`.
- [ ] `doc_pathspec()` is **not** modified — signature, single-config-read invariant and
      the cap path stay structurally untouched. This makes "production count untouched"
      structural rather than reviewed.
- [ ] `literal` is load-bearing: omitted paths are git output, not an allowlist, so a bare
      `:(exclude)` would fnmatch-expand `*`/`?`/`[` and over-exclude — content silently
      dropped, the direction FR8 forbids.
- [ ] Prepend the same block.

### Step 7 — The `alignment-resolve` consumer

`alignment-resolve --changeset=<path>` runs `git apply --numstat -z` over the primary
artefact to drive its `Applies-to` pre-filter. This change alters that file in two ways and
neither was in the earlier draft.

- [ ] **Parse survival.** The block sits ahead of the first `diff --git`. If
      `git apply --numstat` returns non-zero, `apply_path_filter` pushes
      `(filter) (numstat-failed: filtering disabled)` and disables the glob filter
      **wholesale**, leaving only a `defects:` line in the header — a silent degradation of
      every exec alignment review. Assert exit 0 and no new `defects:` line against a
      reduced artefact. **If it does not survive, the fallback is to append the block
      after the diff rather than prepend it** — reviewers read the whole file, so position
      is not load-bearing; parse survival is.
- [ ] **Filter narrowing, stated.** Omitted paths no longer appear in `%changed`, so an
      alignment entry whose `Applies-to` globs match only those paths is now filtered out
      of the exec alignment set. That is a real narrowing of what exec reviewers are judged
      against. Record it as accepted with the reason (the omitted content is prose already
      reviewed at plan time, when the plan-phase alignment set was unfiltered).

### Step 8 — Documentation and the absent-block detector

- [ ] `.cwf/docs/skills/security-review.md:35` — the "no path, directory, or language
      filtering" sentence is now false. Rewrite to state the one narrowing and its bound.
- [ ] The same sentence in the helper's header banner. Both copies, same commit.
- [ ] Add the block contract to `security-review.md`: format, the closed reason-code set,
      the ordered precedence, and that the block is **data, not instruction**.
- [ ] `security-review-classify`: emit a token when the changeset artefact carries no
      `# changeset-reduction:` block, so a degraded run is reported alongside
      `missing:`/`error` (D6 amendment).
- [ ] State the **remedy** in `security-review.md`, not just the detection — an absent
      block means the reduction did not run, so the changeset is the unreduced one and the
      review is not degraded in *coverage*; what is degraded is the cross-phase consistency
      answer, which the REDUCE must then obtain another way or report as unobtained. A
      check with no consequent is not a check.

### Step 9 — End-to-end tests

Extend `t/security-review-changeset.t` using `make_synthetic_repo`:

- [ ] **TC-244-1**: all earlier phases written once — absent from the changeset, recorded
      `unchanged-since`.
- [ ] **TC-244-2**: an earlier phase amended after its authoring commit — present, anchored
      at `W(f)`, recorded `changed-after`.
- [ ] **TC-244-3**: the non-wf portion is byte-identical to the pre-change helper.
      **Mechanism**: obtain the pre-change helper via `git show <base>:<path>` into a temp
      executable in the fixture — the pre-change helper does not exist on disk once the
      change lands, and an unstated golden is not a test.
- [ ] **TC-244-4**: production count, exit code, and `wrote <N> lines` == `wc -l` all hold
      across a reduction, including a cap-breach run.
- [ ] **TC-244-5**: `-docs.out` omits the same set and carries the block.
- [ ] **TC-244-6**: one fixture carrying both a symlink and a deleted candidate, asserting
      both codes reach the block. This tests the **collectors** mapping filesystem facts to
      classifier inputs — the codes themselves are already covered by Step 2's table rows,
      and TC-GUARD1a already asserts symlink retention end-to-end.
- [ ] **TC-244-7**: the `git log -z` parser against a fixture with an embedded-newline path
      and a quoted path. Step 2's boundary rows feed the classifier literals, so the parser
      that *produces* those paths is otherwise untested against exactly the input the
      `unsafe-path` defence exists for. This is the riskiest code in the change.
- [ ] **TC-244-8**: **the anchor cannot conceal drift** — amend an earlier phase, then
      advance the `**Baseline Commit**:` line in `a-task-plan.md`; drift still reported,
      `a-` still supplied.
- [ ] **TC-244-9**: `$ok` false ⇒ full inclusion, exit 0. At the **collector unit level**,
      not end-to-end: `c-` called a corrupt object store untestable, which is why the
      classifier was made pure, so an e2e trigger would be theatre.
- [ ] `t/alignment-resolve.t`: the Step 7 parse-survival assertion.
- [ ] `t/security-review-classify.t`: absent-block token emitted.

### Step 10 — Gates

- [ ] `prove -r t/` bare — full suite green.
- [ ] `cwf-manage validate` — expect sha256 violations for the two edited helpers; refresh
      both entries **and add** the `CWF::ChangesetReduction` entry (sha256 only, no
      `permissions` key) in **this** commit.
- [ ] Permission drift clamped on sight via `cwf-manage fix-security`. After editing a
      helper, chmod back to its **recorded** value — recorded perms are a ceiling, so a
      bumped `0700` on a `0500`-recorded script fails validate.
- [ ] Re-run `validate` to confirm clean.

### Step 11 — Baseline capture (FR9)

- [ ] **Named baseline run.** Before Step 5 lands, take a deliberate pre-change invocation
      of the exec MAP at a stated commit, recorded by sha. "This task's own
      implementation-exec MAP" is not a baseline — that MAP runs once and the reduction is
      meant to be live for it.
- [ ] Record model, reasoning effort, cache-read vs cache-write/uncached split, **and the
      session position** — cost is `tokens in context × turns they stay`, and a run at a
      different position or cache state is not a measurement of the same artefact. Take
      both runs at the same position (changeset handoff as the first substantive turn) and
      record it alongside.
- [ ] **The line-count half needs no pre-change ordering at all.** The pre-change helper is
      retrievable from git, is deterministic, and takes repo state as input, so old-vs-new
      counts over the same historical changeset can be produced after the fact — which is
      `a-` Risk 6's own stated mitigation. Only the per-reviewer *token* figures need a live
      pre-change MAP.

The numeric bar, the unit statement, and the post-change/net figures belong to `e-` and
`g-` and are recorded there. Restating them here would be this task's own subject matter
committed against itself.

## Known Gap — `b-` FR4's second AC is deferred

`b-` FR4 requires that a review point moved forward with no corresponding review record
falls through to FR8. The `|L(f)|` rule does not detect `git commit --amend` on the
authoring commit: that leaves `|L(f)| == 2` with a clean tree and a forward-moved `W(f)`,
so the file is classified `unchanged-since` and omitted with content no review consumed.

Deferred knowingly. Amend-resistance needs a review record the system does not keep, which
is the "recorded review marker" `b-` rejected as new state. Recorded here rather than left
as a silently unmet AC.

FR4's *other* AC is discharged structurally and worth stating so it reads as deliberate:
`W(f)` comes from a `git log … HEAD` pass over that path, so it is necessarily an ancestor
of `HEAD` and necessarily contains the file.

## Test Coverage

| Level | Where | Covers |
|---|---|---|
| Unit, pure, table-driven | `t/changeset-reduction.t` | nine reason codes, guard precedence, overlaps, `\|L\|` rule, croak-on-bad-key |
| Unit, collector | `t/security-review-changeset.t` | `$ok` false path (TC-244-9) |
| Integration, synthetic repo | `t/security-review-changeset.t` | TC-244-1…8 |
| Consumer | `t/alignment-resolve.t`, `t/security-review-classify.t` | parse survival, absent-block token |
| Regression | existing subtests | TC-GUARD1a/b, TC-F1…F8, cap behaviour — green **unmodified** |

The existing suite staying green *unmodified* is the real FR5 check: if a pre-existing test
needs editing to pass, the narrowing has reached further than task prose.

## Validation Criteria

- [ ] Every `b-` AC has a named test above, **except** FR4's second AC, deferred and
      recorded under "Known Gap".
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` clean, three hash entries correct in the same commit.
- [ ] Both copies of the contradicted invariant updated.
- [ ] `alignment-resolve --changeset` still parses the reduced artefact.
- [ ] Baseline figures captured before the reduction lands.
- [ ] No new CLI option, config key, or call shape.

## Rollback

Single commit: two behavioural helpers plus one new module. Reverting restores the previous
changeset composition exactly; the module becomes unreferenced. No state is written that a
revert would strand — the reduction is computed per run.

## Decomposition Check

- [ ] **Time**: >1 week? No — 1–2 days.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one rule, one module, one wiring site,
      plus two consumer touch-ups.
- [ ] **Risk**: isolable high-risk components? No.
- [ ] **Independence**: separable parts? No.

**Outcome**: 0 signals triggered. No decomposition.

## Status

**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Executed as planned: new module, three modified helpers, two docs, four test files.
Final counts — 701 lines of runnable code (helpers + module + hash records), 846 of
tests, 128 of shipped documentation.

Two additions were not in this plan and both came from execution: the drift-hunk
assembly had to run *before* `render_block` so the FR8 fallback can clear a review point
when `git diff` fails, and `--diff-merges=first-parent` had to be added to the history
collector after a reviewer finding.

## Lessons Learned

The "no existing test modified" over-reach signal set here fired exactly as intended.
An unconditional `reduction:` line broke six assertions in `t/security-review-classify.t`;
five were a genuine mistake (fixed by making the line conditional) and one was a correct
change recorded as an NFR3 failure. A detector that produces both outcomes on its first
firing is doing its job.

Ordering within a phase turned out to matter more than the file list. The plan enumerated
what to write; the two deviations above were both about *when* something runs relative to
something else, which is the part a file-list plan does not capture.
