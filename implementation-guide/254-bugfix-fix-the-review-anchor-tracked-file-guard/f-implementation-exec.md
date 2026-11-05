# Fix the Review Anchor tracked-file guard - Implementation Execution
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Template Version**: 2.2
- **Review Anchor**: 0277de32d8351e0bf0d7cfc4c2bcf727655ce315

## Goal
Execute the two-term anchor guard and the anchor-outcome diagnostic from
[D1](c-design-plan.md#d1-the-guard-tests-the-field-and-the-successors-own-status-not-the-file)
and [D2](c-design-plan.md#d2-the-checkpoint-states-its-anchor-outcome-on-every-run-that-reaches-the-decision),
red-first, per `d-implementation-plan.md` and `e-testing-plan.md`.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 0: Fixture fidelity
- **Planned**: `wf_file` gains `status => …` defaulting to `'Finished'`; `make_repo`
  passes `'Backlog'`. `prove t/checkpoint-anchor.t` still green against the **unfixed**
  helper.
- **Actual**: Done as planned. 14/14 green against the unfixed helper — the fixture
  change alone moved no existing result, which is what TC0 asserts.
- **Deviations**: one addition, not a substitution. `status => undef` writes **no
  `## Status` section at all**, which is how TC14 induces the `"Unknown"` case without
  hand-writing a malformed file. The three-state option (`'Finished'` default,
  an explicit value, `undef`) is a superset of what the plan specified.

### Step 1: Red — the reproduction and the uncovered rows
- **Planned**: TC11 and TC13 red-first; TC12 and TC14 green-today regression guards;
  TC15 (`Skipped`) and TC16 (unresolvable successor) sited by `e-`.
- **Actual**: six subtests added. Observed against the **unfixed** helper, output saved
  to `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/red-first.out`:

  | subtest | planned | observed against the unfixed helper |
  |---|---|---|
  | TC11 — bulk-committed dir still gets an anchor | red | **red** |
  | TC13 — recorded anchor not clobbered | red | **red** |
  | TC12 — committed, terminal, anchorless successor | green | **green** |
  | TC14 — unreadable status fails wide | green | **red** |
  | TC15 — `Skipped` successor refused | green | **red** |
  | TC16 — unresolvable successor reported | red | **red** |

  `# Looks like you failed 5 tests of 20.`
- **Deviations**: **TC14 and TC15 came out red, not green.** The plan predicted green on
  the reasoning that the old guard also refuses these cases. It refuses them only when
  the successor is *tracked*. Both subtests leave the successor **untracked**, so the
  old `ls-files` probe passes and the old helper **writes an anchor** into a successor
  whose status is unreadable (TC14) or already `Skipped` (TC15).

  This is a better test than the planned one, and deliberately kept: an untracked
  successor isolates the term under test. Committing it would make both subtests pass
  under the old guard *and* under a naive `unless status_is_terminal(...)`, since after
  the fix trackedness is no longer read at all — so the committed variant would assert
  strictly less. Five of six new subtests now carry a demonstrated red state.

  TC12 stayed green exactly as the truth table predicted, and remains a regression guard
  against the rejected anchor-presence-only design.

### Step 2: Green — the guard
- **Planned**: import `status_get`/`status_is_terminal`; replace the `ls-files` probe
  with two terms; refuse on `"Unknown"`; cover `Skipped`/`Cancelled`.
- **Actual**: implemented as specified in
  [Code Changes](d-implementation-plan.md#code-changes), including the `"Unknown"`
  refusal. The stale comment block arguing the trackedness premise is gone, replaced by
  one that argues each term **and names its fail direction**.
- **Deviations**: none at this point. **Superseded by the review round** — term 2 is now
  `status_is_valid`, not `eq 'Unknown'`, and the terminal message says *terminal* rather
  than *completed*. See [Changeset Review](#changeset-review).

### Step 3: Green — the diagnostic
- **Planned**: `next_wf_file` keeps its scalar signature and warns at each anomalous
  `return undef`; split the three cases merged at `:158`; outcome lines on stderr via
  `warn "$PROG: …"`; the `recorded` line names the sha's source.
- **Actual**: all done. `next_wf_file` now has exactly one silent exit — the last phase
  of the type's set, which is by design and is what TC2 pins. The `recorded` line ends
  in either `(this phase's checkpoint)` or `(inherited from <phase>)`.
- **Deviations**: **a thirteenth outcome line**, not in the plan's twelve-row table.
  `expected_files` returning a non-arrayref or an empty list was the one anomalous exit
  the table missed, and leaving it silent would have reproduced this task's own defect
  in a new place. It emits
  `$PROG: could not determine the phase set for task type '<type>'; no anchor recorded`.
  The table's claim was exhaustiveness; it is one row short, and this is the row.

  **This claim was wrong, and the robustness review caught it.** The branch cannot fire —
  `expected_files` always returns a non-empty arrayref. It is kept as a contract guard and
  is now labelled as one; the anomaly it was reached for is filed. See
  [Changeset Review](#changeset-review).

  Also superseded by the review round: the zero-vs-many successor messages are now one
  shape carrying a count, `next_wf_file` uses `return;` throughout, and the glob is
  `opendir`/`readdir`.

### Step 4: Documentation
- **Planned**: no separate doc update — verify by grep at f-exec before claiming it.
- **Actual, first pass (WRONG — corrected below)**: `grep -rn 'already tracked\|ls-files'
  .cwf/docs/ .cwf/templates/` returned two hits, both an unrelated worked example of the
  `git ls-files -z` convention, and I recorded "nothing states the trackedness premise".
- **Correction (misalignment review, finding 3)**: that search could not have found what
  was there. The premise is stated as *"untracked"*, not as *"tracked"* or `ls-files`,
  and the helper's own file was not in the searched roots. Two live statements
  contradicted the fix:
  - `cwf-checkpoint-commit`'s own header block — "write phase N's checkpoint sha into
    phase N+1's file, **which is untracked at this moment**" — twenty lines above the new
    comment saying trackedness "was false for both".
  - `.cwf/docs/skills/security-review.md:74` — "forward into the next phase's **(still
    untracked)** file".

  Both are now corrected. The header block states why the successor is routinely already
  tracked (the pathspec-free `git commit`); `security-review.md` drops the parenthetical.
  Re-verified with `grep -rn 'still untracked' .cwf/docs/ .cwf/templates/ .cwf/scripts/
  .claude/` → zero hits. Editing `security-review.md` pulls in a second manifest refresh,
  taken in the same commit.
- **Deviations**: one doc file edited after all. The plan's "no separate doc update" was
  correct about intent and wrong about fact.

### Step 5: Validation
- **Planned**: pre-refresh verification, sha256 refresh in the same commit, `chmod 0700`,
  `prove -r t/`, `validate`, live proof.
- **Actual**:
  - **Pre-refresh verification**: the last commit touching
    `.cwf/security/script-hashes.json` is `34d7027` (Task 253). `git log --oneline` for
    `.cwf/scripts/command-helpers/cwf-checkpoint-commit` shows its most recent commit is
    `682d711` (Task 252) — i.e. **no commit has touched the helper since the manifest was
    last set**. The only change to hash is this task's working-tree edit.
  - **sha256**: `cwf-checkpoint-commit` `6e0b955a…` → `68f54321…`; and, after the Step 4
    correction, `.cwf/docs/skills/security-review.md` `b2f3c93c…` → `19bf2380…`. Both
    updated in the same commit as the edits.
  - **Permissions**: `chmod 0700` (the recorded value).
  - `prove -r t/`: **90 files, 1469 tests, all successful** (after the review round;
    1467 before it).
  - `.cwf/scripts/cwf-manage validate`: `[CWF] validate: OK`.
  - **Live proof**: `f-` carries `0277de3`, inherited from `d-` — the anchor mechanism
    fired on this task's `c-` and `d-` checkpoints, the first firings on any task.
    `f-` inheriting `d-`'s sha rather than `e-`'s is correct: `e-` has no review block,
    so `review_complete` is false and its content stays inside `f-`'s window. The
    remaining checkpoints are recorded in `g-testing-exec.md`.
- **Deviations**: none.

## Blockers Encountered

None.

## Changeset Review

Changeset: 8 files, 773 lines (135 production), anchor `0277de3` (step 1), includes
uncommitted, 2 excluded. `changeset-context: present`.

All five reviewers returned `findings`. Every finding is adjudicated below; **all but
two were applied in this phase**, and the two that were not are recorded on the BACKLOG
rather than left as prose.

## Review: implementation-exec

### Security Review

**State**: findings

Summary: truth-table row 3a is two cases and only one is safe to write — a successor with
authored, committed content and a non-terminal status gets `HEAD`, starting its own review
window after its own content; and the successor glob returns a wrong path instead of
refusing on a checkout path containing whitespace.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/security-review-output-implementation-exec.out`

- **Finding 1 (row 3a-ii) — accepted as a residual, not built.** Verified reachable: the
  `git commit` at line 69 carries no pathspec, so it commits the whole index. Taken by the
  reviewer's own cheaper path, which is how `c-design-plan.md` D1 handled its other two
  residuals: the comment claiming this function never narrows is **corrected** to state
  the residual explicitly, and a BACKLOG entry carries the candidate third term (compare
  the successor's committed blob against the shipped template). The bound is stated rather
  than glossed — what escapes the window is the successor's own markdown, not production
  code, because the advance to `HEAD` is separately gated on `review_complete`.
- **Finding 2 (glob word-splitting) — fixed.** Verified: `File::Glob` word-splits, so a
  path containing a space yields a truncated non-path that passes `@m == 1`. Safety rested
  only on term 2 incidentally refusing it. `CWF::Validate::Hooks` already carries this fix
  and its reasoning; the diff had rewritten the block without carrying the lesson across.
  Now `opendir`/`readdir` via a shared `phase_files`, applied to **both** call sites —
  including the pre-existing one at line 50, which fails closed but is the same bug.

### Best-Practice Review

**State**: findings

Summary: the diagnostic this task exists to add is itself largely unasserted — the success
line's sha-source suffix and four refusal lines have no test, so it can go silently wrong
the way the mechanism it replaces did.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/best-practice-review-output-implementation-exec.out`

- **Finding 1 (unasserted outcome lines) — fixed, and the sharpest finding of the round.**
  Shipping an untested diagnostic is the exact shape of the defect under repair. Now
  asserted: the success line's `(this phase's checkpoint)` suffix (TC11), its
  `(inherited from …)` counterpart (TC5e), `is not review-complete and has no anchor to
  inherit` (**new TC17**), `'<letter>' is not a phase of this task type` (**new TC18**),
  and the ambiguous-glob branch (TC16, second half).
- **Finding 2 (TC12's dead `$err`) — fixed.** `plan tests => 3` and the assertion
  `e-testing-plan.md` TC12's **Then** already called for.
- **Finding 3 (`return undef` → `return;`, PBP 124) — fixed.** All four sites. The
  reviewer is right that the comment arguing against a list signature makes the case for
  `return;` stronger, not weaker.
- **Finding 4 (compound `unless`) — fixed** by rewriting that guard in positive `if` form
  while it was being edited anyway.
- **Finding 5 (no verbosity control on the outcome lines) — declined, and the reviewer
  framed it as an owner decision rather than a defect.** Per-run visibility is D2's
  explicit deliverable; adding a logging framework to a checkpoint helper is not this
  task. The unnumbered `@{[substr …]}` readability note **is** applied — `my $sha7`.

### Improvements Review

**State**: findings

Summary: the helper keeps a private git-capture wrapper that now duplicates an exported,
unit-tested HEAD resolver, and the new backlog entry re-derives scope two existing entries
already measure.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/improvements-review-output-implementation-exec.out`

- **Finding 1 (`capture_git` duplicates `CWF::Common::resolve_head_sha`) — fixed.**
  Correct and strictly better: the shared resolver is line-for-line equivalent, already in
  `@EXPORT_OK`, and carries unit coverage in `t/common-resolve-head-sha.t` for failure
  modes `e-testing-plan.md` listed as *explicitly not covered*. Deleting `capture_git`
  makes this hunk a net deletion. `d-implementation-plan.md`'s "no symbol is deleted" line
  asked whether `capture_git` went dead, not whether its surviving caller had a shared
  equivalent — it did.
- **Finding 2 (the backlog entry re-derives two existing entries) — surfaced, not
  actioned.** The reviewer is factually right that the citation-style entry overlaps
  "Purge the section-sign citation notation from the live surface" and "Migrate cross-doc
  references to canonical style", and that the three now disagree on the
  `implementation-guide/**` boundary. That entry's scope and wording were set by the
  owner over three turns of correction; folding it into another entry is an owner
  decision, not a reviewer's or mine. **Raised for decision, deliberately not acted on.**
- **Finding 3 (two vocabularies for one condition) — fixed**, converging with security 2:
  one `phase_files_problem` message shape shared by both call sites. The zero-vs-many
  distinction the plan wanted survives in the **count**, so the two repairs stay
  distinguishable without a second vocabulary.
- **Findings 4 and 5 (test fixture noise) — fixed.** TC14/TC15 no longer give the
  successor a review block nothing reads; TC16's assertion that restated its own `unlink`
  is gone, replaced by the ambiguous-glob case that assertion slot is better spent on.

### Robustness Review

**State**: findings

Summary: a new guard branch reports a phase-set failure the underlying helper can never
produce, while the real anomaly it aimed at — an unrecognised task type silently falling
back to the feature phase set — stays silent and surfaces as a mis-attributed message.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/robustness-review-output-implementation-exec.out`

- **Finding 1 (the thirteenth outcome line cannot fire) — accepted; the claim is
  corrected, the branch is kept, the real anomaly is on the BACKLOG.** Verified: both
  `WorkflowFiles` backends end `|| $WORKFLOW_FILES{feature}`, so `expected_files` always
  returns a non-empty arrayref. This directly falsifies the boast in this file's own
  Step 3 — the row was added to close an exhaustiveness gap and cannot print. It is kept
  as a guard on the **callee's contract**, now labelled as such in the code rather than
  advertised as covering the anomaly. The anomaly itself (`parse_dirname` accepts any
  `[a-z]+`; an unrecognised type resolves to the feature set in silence) belongs at the
  fallback, where fixing it corrects every consumer at once — filed.
- **Finding 2 ("completed" vs "terminal") — fixed**, converging with misalignment 2.
  `TaskState` documents that terminal ≠ complete (Cancelled is terminal at 0%); the
  message said "already a completed phase" for a `Skipped` successor and TC15 was pinning
  the inaccuracy in place. Both message and test now say **terminal**.
- **Advisory (success and refusal lines share a stream and prefix) — noted, not
  actioned.** D2 settled the stream question; a distinct success marker is a follow-on
  preference, not a defect, and no reviewer called it one.

### Misalignment Review

**State**: findings

Summary: a non-canonical status string passes the new guard's readability term and lets an
anchor narrow a finished phase's window; the exported `status_is_valid` predicate was the
existing check for exactly that.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-254/misalignment-review-output-implementation-exec.out`

- **Finding 1 (`$status eq 'Unknown'` is too narrow) — fixed, and this one closes a real
  hole rather than tidying one.** `status_get` returns whatever follows `**Status**:`, so
  `Finished (blocked on X)` is neither `"Unknown"` nor terminal: both terms passed and an
  anchor was written into a phase that was in fact done — precisely the narrowing the
  comment above it claimed to prevent. `status_is_valid` (already exported, already used
  this way by `stop-stale-status-detector` after Task 222) subsumes the `Unknown` case and
  closes the non-canonical one with a single existing call. TC14 now covers **both**
  inputs, and its second case was red before this change.
- **Finding 2 ("completed" vs "terminal") — fixed**; see robustness 2.
- **Finding 3 (the untracked premise survives in two live documents) — fixed**; see
  Step 4, where the faulty verification is also corrected rather than quietly re-run.
- **Finding 4 (plain-prose intra-task paths) — fixed.** The Goal's two sibling wf-file
  references are backticked per `docs/conventions/cross-doc-references.md`.

## Corrections to earlier phase files

Recorded here rather than by editing a committed phase file, the same way
`d-implementation-plan.md` recorded its correction to `c-design-plan.md`:

- **`e-testing-plan.md` § Non-functional** states the property *"every unreadable input
  widens the window; none narrows it."* That holds for unreadable inputs, and the guard's
  `status_is_valid` term now makes it hold for non-canonical ones too. It does **not**
  hold for row 3a-ii — a successor with authored, committed content and a non-terminal
  status. The absolute wording is an overclaim; the residual is now stated in the code and
  filed on the BACKLOG.
- **`d-implementation-plan.md` § Files to Modify** states *"No symbol is deleted:
  `capture_git` keeps its `rev-parse` caller."* `capture_git` **is** deleted — its
  surviving caller had a tested shared equivalent in `CWF::Common::resolve_head_sha`.

## Live proof — the diagnostic caught a defect in this very file

The first `f-` checkpoint printed:

```
cwf-checkpoint-commit: recorded review anchor 0277de3 in …/g-testing-exec.md
    (inherited from f-implementation-exec.md)
```

`inherited from`, not `this phase's checkpoint` — so `review_complete(f-)` was **false**.
The cause was in this file: the five review sections had been written as `###` nested
under a `## Changeset Review` parent, while `CWF::TaskState`'s exec shape reads
**top-level** `## <Lens> Review` headings. Five recorded clean lenses were invisible to
the completeness rule.

This is the single best piece of evidence the task could have produced. Under the old
helper the run was silent, the anchor was never written at all, and nothing would have
told anyone. Under the new one the phase said which of two things it had done, the
answer was the wrong one, and the defect surfaced within seconds — which is precisely
the argument D2 was accepted on.

The headings are now `##`. Re-checkpointing `f-` then exercised **term 1**: `g-` already
records `0277de3`, so the guard refused rather than advancing it. That is correct and is
the disjunctive pass condition `e-testing-plan.md` § Live proof specified — the anchor
either equals the checkpoint's `HEAD` or an outcome line names the term that refused.
`g-`'s window stays wider than it strictly needs to be, which is the safe direction.

## Incident: reviewer scaffolding left in the project root

The security reviewer verified its `File::Glob` hypothesis by creating `t.pl`, `t2.pl`,
`gt/my dir/` and `g test/dir/` **in the worktree root**. The verification was the right
move — it is what turned finding 2 from an assumption into a measurement — but the
scaffolding belonged in the per-task scratch dir.

This is not inert. `cwf-checkpoint-commit` commits with no pathspec, so anything left in
the root that a later `git add -A` sweeps up is committed silently. This phase's checkpoint
therefore stages **explicit paths only**; the stray files remain untracked and are not in
the commit. Removing them was attempted and declined by the tool sandbox, so they are
still on disk — flagged to the owner rather than left unmentioned. Filed as a High
backlog entry: the scratch rule belongs in `cwf-agent-shared-rules.md`, where it binds
every Bash-holding reviewer at once.

## Items raised for owner decision

- The improvements reviewer finds that the *"Move markdown-target references to markdown
  links"* backlog entry re-derives scope two existing entries already measure (the
  section-sign purge entry, and the cross-doc-reference migration entry with its measured
  per-class counts), and that the three now disagree on whether `implementation-guide/**`
  is in scope. That entry's wording is the owner's; folding it into the existing entry is
  an owner decision. **Not acted on.**

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed — N/A, `bugfix` has no `b-`
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: N/A — nothing deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **This phase shipped five outcome lines with no assertions**, and they were pinned in
  `g-` instead. That is the bug this task exists to fix, repeated one layer up: new signals
  added with nothing to show they fire. The rule is to assert an outcome line in the phase
  that adds it.
- **The phase's own diagnostic caught the phase's own defect.** The first `f-` checkpoint
  printed `(inherited from f-)` because these five review sections were written as `###`
  nested under a parent, and `review_complete` reads top-level `##`. Nothing in the exec
  skill or the template states that heading depth is load-bearing.
- **A finding verified by execution outranks one asserted from reading.** The `File::Glob`
  word-splitting finding came with a reproduction; it was actionable immediately. The
  findings this phase rejected were rejected only after reading their arguments.
- **Reviewer scaffolding reached the project root again** (`t.pl`, `t2.pl`, `gt/`,
  `g test/`). Explicit-path staging kept it out of both commits, but
  `cwf-checkpoint-commit` commits the index with no pathspec — one `git add -A` would have
  swept in two executable scripts. Second occurrence of this pattern; filed `High`.
