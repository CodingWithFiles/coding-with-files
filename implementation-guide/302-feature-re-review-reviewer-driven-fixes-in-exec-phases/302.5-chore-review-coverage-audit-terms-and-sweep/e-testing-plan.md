# Review coverage audit, terms and sweep - Testing Plan
**Task**: 302.5 (chore)

## Task Reference
- **Tracker ID**: internal-302.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.5-review-coverage-audit-terms-and-sweep
- **Template Version**: 2.2
- **Review Anchor**: f117eac968b1e74421691f0e49aa4dee2d5e1f4c

## Goal
Define test strategy and validation approach for Review coverage audit, terms and sweep.

## Test Strategy
### Test Levels
- **Unit (pure, constructed records)**:
  - `CWF::TaskPath::ref_in_task` (`t/taskpath.t`);
  - `round_shape`, `_flags_owed_round`, `phase_review_audit` (`t/task-state.t`);
  - the closure gate's order through the extraction (`t/closure-gate.t`).
- **Integration (throwaway repos through `t/lib/CWFTest/Fixtures.pm`)**:
  - the status walk on constructed tasks (`t/status-aggregator-walker.t`);
  - `checkpoints-branch-manager` `create`, `sweep`, `verify` with real refs, symrefs, linked
    worktrees and a `git` wrapper first on `PATH` for forced failures
    (`t/checkpoints-branch-manager.t`).
- **System (live)**:
  - this subtask's `d-` closed through FR14/FR15 (flags recorded, `control` followed, owner
    waiver at round 21);
  - its `g-` closes through FR15;
  - the glossary acceptance (TC-5.3) as recorded one-off greps in `g-`.

### Test Coverage Targets
- Every parent `e-` § 302.5 case maps to a named test below (302.4's lesson: a case cited
  "by reference" hid four untested ones).
- Every `d-` Step 1–4 bullet has a test; every refusal or decline has a passing twin, so
  "always declines" cannot pass (a `Finished` `j-` sweeps; a binding `Waived` clears).
- Regression: `t/latest-end.t` (fixture moves to `evidence-free`), `t/closure-gate.t`,
  `t/security-review-changeset.t`, `t/review-report-preserve.t` and the walker golden stay
  green.

## Test Cases
### Functional Test Cases
**Parent cases** (parent `e-` § 302.5), each mapped:

- **TC-5.1** (FR11; per-task line after the round-11 scope change) → TC-S3.
- **TC-5.2** (FR1/D-H; sweep in `create`, not the `j-` checkpoint, `d-` Decision 2) →
  TC-S4. Its `302.*`-only negative tests git's glob, which this code no longer uses; it stays
  the parent's `j-` exit check on the live repo.
- **TC-5.3** (FR12) → TC-S5, run in `g-`.
- **TC-5.4** (FR13) → TC-S5.

**This subtask's own** (`d-` Steps 1–5):

- **TC-S1 — `ref_in_task`** (Step 1)
  - **Given** task 302
  - **When** `ref_in_task` is asked about a ref
  - **Then**:
    - `refs/cwf/302/<key>`, `302.5/<key>`, `302.5.1/<key>` and the nested `302.5/a/b` are
      accepted;
    - `refs/cwf/3020/<key>`, `302.backup` and `302.x/k` are refused;
    - an empty task, `3x`, `302/x` and a reference each croak (through `validate`).

- **TC-S2 — Round shape and audit** (Step 2)
  - **Given** constructed round records, resolutions and dispositions
  - **When** `round_shape`, `_flags_owed_round` and `phase_review_audit` run
  - **Then**:
    - shapes terminal, partial and evidence-free; an empty lens set is `ROUND_EVIDENCE_FREE`;
    - the three switched sites' existing tests stay green;
    - flags with a backlog UID; absent `resolutions` is undef, not zero counts; an unreadable
      one gives `resolutions_why`;
    - a croak on a letter with no round family; `enumeration-failed` and `no-runs` keep the
      owner slot;
    - owner records against the gate's own answer (binds; rewritten round; a `Re-review`
      with no `round_digest`; a `Waived` over an unverified round); a tampered round line
      and an unreadable phase file get no judgement;
    - `flags_owed` true only on the latest `d-`/`g-` round with findings (for `g-`, terminal),
      not cleared by a binding `Waived`; still true under a non-binding `Waived` or an
      unverifiable disposition;
    - the gate's order: a latest round with no usable record under a disposition that does
      not verify gives `()`, not a die; "a Waived record clears round-not-terminal"
      (~1528) stays green.

- **TC-S3 — Status walk** (Step 3; parent TC-5.1)
  - **Given** constructed tasks under `--workflow`
  - **When** the walk renders
  - **Then**:
    - round lines for terminal, partial, waived and tampered rounds, with or without a
      disposition record;
    - `flags: absent` only on an owed round; none on an older round, a binding-waiver round,
      an `f-` round, a clean round or a `partial` latest `g-` round; `flags: unverified`
      on any round with an unreadable record; `flags: applied 1, …` on an owed round;
    - `round <key>` on owner records; `(does not bind)` only for a `Waived` whose round was
      rewritten; a superseded `Re-review` shows no marker; an unverifiable one keeps its
      `WAIVED (<digest mismatch>)` and the key only; `(unverified: no-runs)`;
    - `keepalive refs: none` for a `Finished` task with refs gone, `2 kept` with two
      standing, no count from `3020`; no line for a task with neither refs nor runs; an
      undetermined phase set with refs prints `N kept`, without refs prints nothing; one
      `for-each-ref` per walk;
    - a failed listing prints one walk-level `keepalive refs: not listed`, no per-task
      line, and the exit status is unchanged;
    - a symlinked `f-` beside a run directory: no round lines, no owner judgement, target
      never read; `review rounds: unverified (enumeration-failed)`.

- **TC-S4 — Sweep** (Step 4; parent TC-5.2)
  - **Given** a throwaway repo with keepalive refs for 302, 302.1, 302.5.1, a malformed key
    under `302/`, a nested `302.5/a/b`, and 3020
  - **When** `create` or `sweep` runs
  - **Then**:
    - all of 302's and its descendants' refs go, 3020's stay, and the walk's count before
      equals the number deleted;
    - with `j-` open, `Skipped`, unreadable, a symlink, absent, not in the phase set, or the
      phase set undetermined: nothing is deleted and the one fixed `retrospective not
      Finished` line is printed, matched exactly;
    - an open grandchild under a `Cancelled` child loses its refs (stated limit);
    - in a linked worktree: the worktree's own `j-` decides; an open child present only on
      the task branch blocks the subtask gate; a task only in the worktree passes every gate
      and `verify`;
    - a symref to `refs/heads/x` is removed and the branch stays; a symref to a sibling is
      deleted first, both go, and a later `sweep` lists none;
    - a forced listing failure (wrapper) deletes nothing, warns `none swept`; `create` still
      branches, exit 0;
    - a forced `update-ref` failure (held `<ref>.lock`) warns with the refs left, a non-ASCII
      ref through `printable`; `create` exits 0;
    - a re-run of `create` with the checkpoints branch present has still swept;
    - `sweep`: exit 0 only when it swept; non-zero on a `j-` decline, an open child, a
      listing failure, a delete failure, or a branch naming no task (which `create` skips
      silently);
    - after the task branch is deleted, `sweep` from `<branch>-checkpoints` passes every
      gate and sweeps.

- **TC-S5 — Docs, glossary, backlog** (Step 5; parent TC-5.3, TC-5.4)
  - **Given** the edited glossary, `security-review.md`, `retrospective-extras.md`,
    `session-hygiene.md` and `BACKLOG.md`
  - **When** `g-` runs the recorded greps and the anchor check (`SectionRefs::_slugs`)
  - **Then**:
    - no sentence claims the `manual` kind or attestation route as built; the notice is gone
      and its four inbound links resolve;
    - `cwfref`, `round record` and the `keepalive ref` alias are in the Index; the round
      record states it is unkeyed (NFR4); the sweep is stated as local, refs not objects;
    - `sweep` is in the usage strings and `session-hygiene.md`;
    - the three entries are retired under 302 (`backlog-manager` check);
    - every edited hash-recorded file's hash is refreshed in the same commit.

### Non-Functional Test Cases
- **Security (parent NFR4)**:
  - TC-S1: the scope test refuses `3020`, `302.backup` and a malformed task;
  - TC-S4: `--no-deref`, hooks off, the old-value guard, the subtask gate read from the
    worktree; the decline line carries no model-written text.
- **Reliability (parent NFR5)**:
  - TC-S2/S3: every unreadable record is reported with its reason, never dropped; a croak
    in one phase's audit leaves the walk running (guard untested: unreachable, stated in
    `d-`).
- **Performance (parent NFR1)**: one `for-each-ref` per walk and per sweep (TC-S3, TC-S4).
- **Usability (parent NFR2)**: every new line is plain and names what it affects (TC-S3,
  TC-S4).

## Test Environment
### Setup Requirements
- Throwaway repositories through `t/lib/CWFTest/Fixtures.pm`; no real task tree is read from
  `t/`.
- A `git` wrapper first on `PATH` that fails `for-each-ref`, and a held `<ref>.lock`, for the
  forced failures; linked worktrees made with raw `git worktree`, as existing tests do.

### Automation
- `prove -rQ t/`; tests in the existing files `t/taskpath.t`, `t/task-state.t`,
  `t/closure-gate.t`, `t/latest-end.t`, `t/status-aggregator-walker.t`,
  `t/checkpoints-branch-manager.t`. No new glossary test (TC-5.3 is this task's acceptance,
  run once in `g-`).

## Validation Criteria
- [ ] Parent TC-5.1–5.4 and TC-S1–S5 pass; `prove -rQ t/` green.
- [ ] `cwf-manage validate` OK; no sha256 drift.
- [ ] Live: `g-` closes through FR15.
- [ ] Not this subtask's: after the parent's `j-`, `for-each-ref refs/cwf/302/
      'refs/cwf/302.*/*'` is empty.

## Decomposition Check
No signals beyond `a-`'s; the cases follow `d-`'s steps one to one.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every case passed in `g-`; the audit-failed guard stayed untested, as planned.

## Lessons Learned
TC-5.3 as a one-off check needed a committed script to be reproducible.
