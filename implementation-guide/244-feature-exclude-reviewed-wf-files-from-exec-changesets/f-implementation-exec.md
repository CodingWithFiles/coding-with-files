# Exclude reviewed wf files from exec changesets - Implementation Execution
**Task**: 244 (feature)

## Task Reference
- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.2

## Goal

Execute `d-implementation-plan.md`. Patterns first → test → minimal implementation →
refactor green.

## Actual Results

### Step 11 (run first) — Baseline capture

Taken before any edit, at `619aae7` with a clean tree:

```
security-review-changeset: wrote 2240 lines to …/security-review-changeset-implementation-exec.out
reviewed 10 files, 2240 lines (0 production), anchor=cd403cb
```

Preserved as `BASELINE-prechange-619aae7.out`. Ten workflow files, 2240 lines, **zero**
production lines — the changeset an exec MAP would have paid for five times over was
entirely CWF-authored prose. That is the task's premise, measured rather than asserted.

`wrote 2240` equalled `wc -l` at the baseline too, so the `$line_count` contract was
already sound before the change and the post-change assertion is a regression check, not
a new claim.

### Steps 1–2 — `CWF::ChangesetReduction`, tests first

`t/changeset-reduction.t` written before the module: 22 subtests, all literal inputs, no
repository fixture. Nine reason codes, seven precedence overlaps, the `|L|` boundary rows,
the croak rows, and `render_block`.

The module implements `d-`'s ordered guard ladder unchanged. Signature is the planned
three-argument form; the task type is absent, as planned, because no branch reads it.

**Deviation from `d-` Step 2, minor.** `render_block` takes `($task_dir, \@records)`, not
`(\@records)`. The task directory is the header's one interpolated field and the function
is pure, so it has to arrive as an argument. `d-` described the header without saying where
the directory came from.

### Steps 3–4 — Collectors and candidate derivation

`collect_wf_history`, `collect_wf_state`, `wf_candidates`, and a non-fatal `capture_git_soft`
returning the planned total `('', 0)` shape.

**Deviation from `d-` Step 3 — the log format.** `d-` specified
`git log --full-history --format=%H --name-only -z`. Inspecting the actual byte stream
showed that format is **ambiguous**: a commit header and a second-or-later path in the same
commit are both bare NUL-separated tokens, so the parser has to guess, and a path that
looks like a sha would be read as a commit. That is not a theoretical concern — misreading
a path as a sha hands the *following* files a review point that is not a commit, and
`git diff <not-a-commit>` on an omitted file is a failure at the worst possible place.
Changed to `--format=%x1e%H`: the record separator makes a commit header unambiguous, and a
path carrying `\x1e` degrades to fewer commits, i.e. `|L| < 2`, i.e. supplied.

**Deviation from `d-` Step 3 — `collect_wf_state`'s signature.** `d-` gave
`collect_wf_state($task_dir, \@candidates)`. Candidate paths must be repo-root-relative to
match git's output, but the helper's cwd need not be the repo root, so the filesystem probe
needs the **absolute** directory and the git probe the relative one. Signature is
`($abs_dir, $rel_dir, $candidates, $untracked)`. Conflating the two would have made every
path-type guard report `missing` whenever the helper ran from a subdirectory — silently, and
in the fail-safe direction, so no test would have caught it by accident.

`wf_candidates` returns no candidates when `--wf-step` names a phase the task **type** does
not have (`rollout` on a bugfix): "strictly earlier" is undefined there, and guessing which
phases were reviewed is exactly the guess this design refuses. TC-244-10 pins it.

### Steps 5–6 — Wiring

Inserted in the one window `d-` identified, between `list_untracked_files()` and
`git add -N`. Partition → drift hunks → block → primary diff, in that order.

**The ordering inside Step 5 is not the plan's.** `d-` listed "prepend `render_block`"
after the drift diffs but did not say the block must be rendered *after* they are attempted.
It must: the FR8 fallback (a drift diff that fails returns the file to the primary diff)
changes what the record should say. Rendering first would have produced a block claiming a
review point for content actually supplied in full — a block that lies in the direction of
"less was shipped than really was". The fallback now clears `review_point` before rendering.

Production count still runs over the unreduced `(@changed, @untracked)`, `doc_pathspec()` is
untouched, and `tr/\n//` runs last over the fully assembled artefact.

### Step 7 — The `alignment-resolve` consumer

Verified live before writing the test: `alignment-resolve --changeset=<reduced artefact>`
returns `defects: 0  filtered: 3`. `git apply --numstat` tolerates the leading comment run,
so the filter is **not** disabled wholesale and the append-instead-of-prepend fallback was
not needed. TC-244-12 pins it against a synthetic reduced artefact.

The filter narrowing `d-` asked to be recorded is accepted as stated: omitted paths no
longer appear in `%changed`, so an alignment entry whose `Applies-to` globs match only those
paths is filtered out of the exec alignment set. The omitted content is prose already
reviewed at plan time, when the plan-phase alignment set was unfiltered.

### Step 8 — Documentation and the absent-block detector

Both copies of the contradicted invariant rewritten in this commit — the helper's header
banner and `security-review.md`. Neither now claims "no filtering"; both state the one
narrowing, its bound, and that the omittable set is bounded **by name**.

`security-review.md` gains the block contract (format, the nine closed codes, "data, not
instruction") and the **remedy** for an absent block, which is the part that makes it a
check rather than an observation: an absent block does not degrade coverage — the reviewers
saw strictly more — it degrades the cross-phase consistency answer, which the REDUCE must
then obtain another way or record as unobtained.

`security-review-classify` gained `reduction: present | absent | no-changeset`.

**Deviation from `d-` Step 8 — the line is conditional, and the reason is a finding.**
Emitting it unconditionally broke **six** existing assertions in
`t/security-review-classify.t` that compare whole stdout. That is precisely the
"existing suite green unmodified" signal `d-` set up, and it was right: an unconditional
line changes this helper's contract for every caller that never had a changeset. The line
is now printed only when a changeset artefact actually exists, which took five of the six
back to green untouched.

**One existing assertion was edited, deliberately.** TC-D2 writes a non-empty
`security-review-changeset-…out` with no reduction block, so `reduction: absent` is the
*correct* report; its exact-stdout assertion simply predates the line. Suppressing a correct
signal to keep a string literal intact would have been the wrong trade, so the assertion was
updated and its comment records why. This is the only pre-existing test touched.

### Steps 9–10 — Tests and gates

New: `t/changeset-reduction.t` (22 subtests). Added: TC-244-1…11 in
`t/security-review-changeset.t`, TC-244-12 in `t/alignment-resolve.t`, TC-244-13 in
`t/security-review-classify.t`.

**TC-244-8 was replaced, not adjusted, and the reason matters.** As planned it asserted that
advancing the `**Baseline Commit**` line cannot conceal drift. Building it showed the
premise does not hold up: advancing the anchor removes the file from the **changeset**
entirely — via `git diff`, before the reduction is consulted at all. That is pre-existing
anchor behaviour, not something this task introduced, and no assertion about the reduction
can reach it.

Worse for the original framing: bounding history at the anchor would be *fail-safe* for
omission, because a shorter commit list means `|L| < 2` means supplied. So `c-`'s
"self-concealing anchor" argument overstates the threat it names — reading history unbounded
is right, but not for the reason `c-` gave.

What unbounded history actually buys is checkable, and TC-244-8 now checks it: a file
authored **before** the anchor and drifted after it is still anchored at its own authoring
commit. A `<anchor>..HEAD` read cannot name that commit at all — it would see one commit,
call the file `never-authored`, and re-ship the whole file. Same decision, honest reason,
real test.

Four fixture defects found and fixed while building these, all mine: the default synthetic
task type is `bugfix`, whose v2.1 set has no `b-requirements-plan.md`; `cwf-project.json`
lives at `implementation-guide/`, not the repo root; a file created *and* deleted after the
anchor is simply not in the changeset, so `deleted` needs an anchor at the template commit;
and the pre-change helper fetched from git needs a `<root>/scripts/command-helpers/` shape
or it dies on `use CWF::Common` — a helper that dies emits an empty changeset that compares
equal to anything, which would have made TC-244-3 pass while testing nothing.

Gates:

- `prove -r t/` — 1365 tests. Three files fail, **the same three, with the same subtest
  numbers, as a stashed pre-change run of the identical suite**. Zero new failures.
- `cwf-manage validate` — clean of everything this task touches. Two sha256 entries
  refreshed and `CWF::ChangesetReduction` added (sha256 only, no `permissions` key, matching
  every sibling in `.cwf/lib/CWF/`), all in this commit. Both edited helpers chmod'd back to
  their **recorded** `0500`.

## Blockers Encountered

**Pre-existing, environment-caused, not fixable in this session.** Ten
`.claude/agents/*.md` files sit at `0600` against a recorded `0444`.
`cwf-manage fix-security` cannot clamp them: `chmod failed: Read-only file system` —
`.claude/agents/` is a read-only mount in this sandbox. These ten violations are the whole
of `validate`'s remaining output and the sole cause of all three failing test files
(`cwf-manage-fix-security` 1/9/10, `exec-changeset-reviewers` 13,
`security-review-changeset` 38, the last being TC-VALIDATE asserting a clean `validate`).

Surfaced, not smoothed: this is a real permission-drift signal, it just cannot be cleared
from inside the sandbox. Clearing it needs `cwf-manage fix-security` run outside the
sandbox, or the mount made writable. Recorded here so `g-` does not read three red files as
this task's doing.

## Measurement (FR9, line-count half)

`d-` Step 11 established that this half needs no live pre-change ordering: the pre-change
helper is retrievable from git, deterministic, and takes repo state as input.

Earlier-phase workflow prose reaching an exec changeset for this task:

| | lines |
|---|---|
| pre-change (`a-`…`e-`, from the anchor) | 1802 |
| post-change (b-'s drift hunk only) | 19 |
| post-change including the 11-line disclosure block | 30 |

**Reduction: 98.9% on diff content, 98.3% including the block.** The bar `e-` stated in
advance was **≥ 60%**. Met, with a wide margin, and the margin is explained rather than
celebrated: four of the five earlier phases were written exactly once, which is the shape
the `|L| == 2` rule is built for. A task whose phases were revised repeatedly would reduce
far less.

The whole artefact falls from 2240 lines to roughly 468 for the same workflow content — a
79% cut — but that figure is not the bar and is reported only for scale.

`b-requirements-plan.md` is the one earlier phase supplied, correctly: it carries three
commits because `c-` amended FR2 AC2 during design. It is supplied from its authoring
commit, so the reviewers see the amendment and not the original.

The **token half** (≥ 30% per-reviewer input cost, normalised per production line) needs a
live pre-change MAP and belongs to `g-`. The pre-change artefact is preserved on disk for
that comparison.

## Changeset Reviews

Five reviewers, launched in parallel against the **reduced** changeset (the reduction was
live for its own review). Roster reconciled from disk; `reduction: present` confirmed the
new detector end-to-end on a real run.

### Security Review
**State**: findings
Report: `<scratch>/security-review-output-implementation-exec.out`

### Best-Practice Review
**State**: findings
Report: `<scratch>/best-practice-review-output-implementation-exec.out`

### Improvements Review
**State**: findings
Report: `<scratch>/improvements-review-output-implementation-exec.out`

### Robustness Review
**State**: findings
Report: `<scratch>/robustness-review-output-implementation-exec.out`

### Misalignment Review
**State**: findings
Report: `<scratch>/misalignment-review-output-implementation-exec.out`

### What was fixed, and why

**The merge-commit hole — a live wrongly-omit vector, found independently by security and
robustness.** `git log --name-only` emits **no paths at all** for a merge commit;
`--full-history` governs history *simplification*, not merge diff emission, so the comment
I wrote claiming the flag covered consumer repos that merge was simply false. A file whose
content arrives *in* the merge — present in neither parent — keeps `|L| == 2` with a clean
tree and is **omitted**, with content no review has seen.

I built the fixture and confirmed it rather than taking the report on trust: as shipped,
the merge commit contributes nothing and a `SMUGGLED` line is omitted; with
`--diff-merges=first-parent`, `|L|` becomes 3 and the file is supplied. Fixed, the comment
rewritten to say what each of the two flags actually does, and TC-244-14 added — every
other TC-244 fixture builds linear history, so nothing exercised this.

**`render_block` bypassed its own `unsafe-path` guard** (robustness). I sanitised the
header and not the record line. The classifier deliberately *keeps emitting a record* for
an unsafe path, so the one input the guard exists for is one the renderer is guaranteed to
see — and `s{.*/}{}` does not help, because `.` does not cross a newline, so the newline
survives into the basename and splits the record into a bare, non-comment line inside a
block the reviewer reads as data. Every existing test rendered only safe paths. Fixed, with
TC-U23 covering exactly that input.

**Root resolution was reinvented, and the two roots disagree** (misalignment). I used
`rev-parse --show-toplevel`, but `$task_dir` is built by `resolve_num` → `find_base_dir` →
`find_git_root()`, which returns the **main** tree root. Inside a linked worktree the two
differ, the containment test fails, and the reduction silently never runs. Now uses
`find_git_root`, with a comment recording the deciding rule — *the root stripped must be
the one the path being stripped was built from* — which also answers the improvements
reviewer's warning pointing the opposite way.

**A stale `-docs.out` could mask the `absent` signal** (robustness). The doc-scoped artefact
is written only on an over-cap run and was never swept, while `reduction_state` prefers it
whenever it exists. An over-cap run followed by an under-cap one would therefore have a
stale block reporting `present` while this run's primary carried none — swallowing the one
signal the detector exists to raise. Added to the run-boundary sweep.

**An unreadable artefact degraded to silence** (robustness). `no-changeset` is the state
that prints *nothing*, so a planted symlink or an EACCES removed the disclosure instead of
escalating it — the opposite of the rule this same file applies to reports. Now a distinct
`unreadable` token, and the detector anchors the marker at `\A` and reads one line instead
of slurping a multi-thousand-line diff to test its first line.

**`reduction: absent` conflated "did not run" with "not applicable"** (security). A healthy
`rollout`-on-a-bugfix run reported `absent`, whose documented remedy is that the REDUCE must
obtain the consistency answer another way — alarm fatigue on the one signal that matters.
`wf_candidates` now returns the relative directory in those cases so a **zero-record block**
is emitted; `absent` is reserved for genuine non-execution.

**A block-only artefact broke a contract two SKILLs branch on.** Not reported — it surfaced
as TC-223-6 going red after the fix above. When every changed path is omitted the artefact
would be non-empty but contain no diff, which breaks `wrote 0 lines` meaning "empty
changeset" and trips `alignment-resolve`'s `zero-paths` defect (the robustness reviewer's
finding 5, from the other direction). The block is now skipped when there is no body, on
both artefacts.

Also fixed: the `my $p` redeclaration the security reviewer noticed in passing.

### What was recorded rather than fixed

**The `|L| == 2` proxy has no binding to reviewed content — two BACKLOG entries.** Security
finding 2 and robustness finding 6 make the same argument the deferred FR4 AC does:
`--amend`, interactive rebase, and the merge case are one defect wearing three hats. The
merge instance is now closed; the other two are not, and per this project's async-backlog
rule the gap is recorded in `BACKLOG.md` now, at High priority, naming all three instances
and the content-binding fix — not left to live only in a plan file's "Known Gap".

**The two exec SKILL bodies still document two stdout line shapes** (misalignment 1,
improvements 5). Both assert "The two rules above cover the two line shapes the helper
emits", and `reduction:` matches the `<prefix>: <token>` shape they map to review headings.
`.claude/skills/` is a **read-only mount** in this session's sandbox, so the edit could not
be made. Recorded in `BACKLOG.md`. What *was* done in-repo: the helper's own `# Output:`
block and `security-review.md`'s reconcile-output section — the enumeration the SKILL points
at — now document all three shapes and what to do about each.

**Duplication of the rule statement** (improvements 1). Acted on in part: the helper banner
now points at the module POD and the contract doc instead of restating the rule, and the
overstated "self-concealing anchor" rationale — which `f-` had already recorded as
overstated while all three copies still shipped it unqualified — is corrected in all of
them to the claim that is actually true and testable. `capture_git_soft`/`capture_git`
consolidation (improvements 2), the omit-set computed twice (4), and the third test-file
writer (7) are noted and not done: each touches a fatal path or a shared fixture for a
maintainability gain, and correctness work had priority in this phase.

**New glossary terms added** (misalignment 3): `changeset reduction`, `review point`,
`disclosure block`, with the glossary's hash refreshed in the same commit.

### Post-fix gates

- `prove -r t/` — 1369 tests. The **same three files, same subtest numbers** as the
  pre-change stashed baseline. Zero new failures.
- `cwf-manage validate` — **zero** sha256 violations. Four hash entries refreshed
  (two helpers, the new module, the glossary). The only remaining output is the ten
  pre-existing `.claude/agents` permission entries described under Blockers.

## Deferral Check

- [x] All steps from `d-implementation-plan.md` executed
- [x] All success criteria from `a-task-plan.md` met, except the token-cost figure, which
      `d-` Step 11 and `e-` both assign to `g-`
- [x] All requirements from `b-requirements-plan.md` addressed, except FR4's second AC,
      deferred knowingly and recorded in `d-` under "Known Gap" (`git commit --amend` leaves
      `|L| == 2`)
- [x] All design guidance in `c-design-plan.md` followed, with the deviations above recorded
      rather than absorbed
- [x] No planned work deferred without the owner's knowledge

**Owner decisions still open.** Both `b-` decisions remain unresolved and were implemented
under the assumptions recorded at plan time: FR6's consistency check fires on drift rather
than every run (assumption (a)), and lever 2 is deferred pending `g-`'s figures. Both are
one-line reversals on top of what is now built.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: Ten pre-existing `.claude/agents` permission violations, unfixable in-sandbox

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

*To be captured during retrospective*
