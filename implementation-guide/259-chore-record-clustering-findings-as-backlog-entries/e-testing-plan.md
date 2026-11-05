# Record clustering findings as backlog entries - Testing Plan
**Task**: 259 (chore)

## Task Reference
- **Task ID**: internal-259
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/259-record-clustering-findings-as-backlog-entries
- **Template Version**: 2.2
- **Review Anchor**: 48315f0a52d0b0de08f3bd7aed148d7eb54272a1

## Goal
Define how this task is verified, given that it **adds no executable code**. There is
nothing to unit-test, so the testing question is not "does the new code work" but "did the
edits land as intended, is the accounting complete, and did nothing else break".

Two properties carry most of the risk and drive most of what follows:

1. **`BACKLOG.md` is a live, shared, contract-checked file.** Every write must leave it
   valid, and one existing test (`t/backlog-roundtrip-live.t`) reads it directly — so the
   suite's result depends on the artefact under edit.
2. **The failures here are silent, not loud.** A shell-mangled title, a cluster recorded in
   two entries, or a consolidation that conserves entry *count* while losing entry
   *content* all produce a file that validates cleanly and reads plausibly. Counting is not
   sufficient; the tests below are built to catch the classes counting misses.

## Test Strategy
### Test Levels
- **Unit Tests**: **None added.** No executable code changes (`d-implementation-plan.md`,
  "Code Changes"). Adding a unit test here would mean testing `backlog-manager`, which this
  task does not touch (decision 3).
- **Integration Tests**: `backlog-manager validate --all --strict` after **each** write —
  the format contract for `BACKLOG.md` and `CHANGELOG.md`. This is the gate, not a
  formality: Step 6 hand-edits entry bodies, deliberately crossing the
  `cwf-backlog-manager` skill boundary, and this check is the guard that substitutes for
  the boundary.
- **System Tests**: `prove -r t/` compared against the Step 0 baseline. The comparison is
  against a **pre-edit** baseline rather than a green expectation, because
  `t/backlog-roundtrip-live.t` has a known open failure mode and reads the live file — see
  TC-13.
- **Acceptance Tests**: the four `a-task-plan.md` success criteria, each restated below as
  a checkable test (TC-11, TC-6, TC-9, TC-14 and the criteria list).

### Test Coverage Targets
Percentage-of-lines is meaningless for this task. The targets are accounting coverage:

- **Cluster accounting**: 100%. Every cluster inside the stated scope boundary has a
  classification and a disposition in `evidence/inventory.md`; the count excluded by the
  boundary is stated explicitly, not left as a silent truncation.
- **Title fidelity**: 100% of added entries byte-checked after the write.
- **Format contract**: 100% of writes followed by `validate --all --strict`.
- **Symbol citations**: 100% of cited subs confirmed present, or classified `stale` and the
  entry rescoped — never dropped.
- **Regression**: whole suite, compared to baseline. No net-new failures.
- **Edge cases**: the ones that actually exist here are shell metacharacters in titles,
  a missing `### Identified in:` field, and a mid-sequence abort. All three have a case.

## Test Cases
### Functional Test Cases
- **TC-1**: Baselines exist before the first mutation
  - **Given**: `BACKLOG.md` unmodified at the baseline commit
  - **When**: Step 0 runs `prove t/backlog-roundtrip-live.t`,
    `backlog-manager validate --all --strict`, and `backlog-manager list --all-items`
  - **Then**: all three results are recorded in `f-implementation-exec.md` **before** any
    write. Captured now because afterwards, establishing the pre-edit state would require
    stashing the very file under edit.

- **TC-2**: The reference diff applies cleanly
  - **Given**: `0d4db064`'s `BACKLOG.md` diff, and `BACKLOG.md` at the baseline commit
  - **When**: `git show 0d4db064 -- BACKLOG.md | git apply`
  - **Then**: exit 0, no `.rej`, and `validate --all --strict` exits 0. A conflict means
    `BACKLOG.md` moved on `main` since that branch point — **stop and re-derive**, do not
    force. This is the trigger for abandoning decision 5's reuse route.

- **TC-3**: Every cited symbol is verified, and a missing one is rescoped not dropped
  - **Given**: the applied entry text, citing subs measured on a Task-258-era tree
  - **When**: each cited sub is looked up in the current tree
  - **Then**: present symbols keep their citation with a **current** line number (line
    numbers from `report.md` are unit-start lines including a leading comment block, so
    they differ from the `sub` line — `capture_git_z` 386→391, `capture_git_soft` 750→760
    are already-observed instances). A symbol that has gone is classified `stale` in the
    inventory **and the entry is rescoped**. Deleting the inconvenient citation would
    satisfy "every symbol verified" while destroying the finding; that path is a failure,
    not a pass.

- **TC-4**: Titles containing shell metacharacters land literally *(highest-value case)*
  - **Given**: entries whose titles legitimately contain backticks (C3, C4, C6, U4, and the
    live title at `BACKLOG.md:726`), passed to `backlog-manager` through the Bash tool's
    shell — where no list form exists
  - **When**: each added entry's title is re-read from `BACKLOG.md` after the write
  - **Then**: it byte-matches the intended string. A mismatch means command substitution
    spliced shell output into the title: the entry is mangled, `validate` still passes, and
    the Step 7 ledger still balances because it counts entries, not titles. **This test is
    the only thing standing between that failure and an apparently-clean result.**
  - *No throwaway probe entry is added to pre-test the quoting.* It would mutate the live
    file mid-task and perturb the conservation ledger for no information the real
    byte-check does not already give. Considered and rejected, not overlooked.

- **TC-5**: Add-before-delete ordering holds under failure
  - **Given**: T1 (the consolidating entry) not yet added
  - **When**: the Step 5 sequence runs
  - **Then**: neither delete executes unless T1 exists **and** validates. If the add failed
    and the deletes ran, two recorded findings would be destroyed with nothing carrying
    them — an unrecoverable loss, not a retryable one.

- **TC-6**: Consolidation conserves content, not merely count
  - **Given**: the two originals at `:726` and `:5368`, and drafted T1
  - **When**: T1's body is checked against each original **before** the deletes run
  - **Then**: T1 carries each original's distinguishing detail — for
    `Promote the temp-git-repo fixture builder into CWFTest::Fixtures`: the
    `t/validate-template-refs.t:27-41` and `t/validate-section-refs.t` citations, that
    `create_git_repo` already exists in `t/lib/CWFTest/Fixtures.pm`, and the "three
    builders, Task 248's is a superset" analysis including the planted-executable property.
    A count-conserving merge that drops these passes the ledger and still loses the work.

- **TC-7**: Deletion targets the intended entry
  - **Given**: two originals with **asymmetric** titles — `:726` has backticks, `:5368` does
    not
  - **When**: each is resolved via `backlog-manager list` to its slug and deleted by
    `--id=SLUG`, with both slugs recorded in `f-implementation-exec.md`
  - **Then**: exactly those two entries are removed. `--id` carries no backticks, which
    sidesteps TC-4's hazard on the delete path, and removes the risk that a near-miss prose
    title silently matches a *different* entry. An earlier plan draft quoted `:726` without
    its backticks and would have died mid-sequence, after T1 was already added.

- **TC-8**: Provenance is recorded, including where the field does not exist
  - **Given**: `:5368` has **no `### Identified in:` field at all** — only Task-Type and
    Priority
  - **When**: T1's `--identified-in` is composed
  - **Then**: it records Task 132 (the first original's recorded provenance), Task 248
    (**derived from the second's body text**, and marked as derived rather than presented
    as a recorded field), and Task 258 for the measurement. "Carries both originals'
    provenance" is not literally satisfiable; the test is that the gap is stated, not
    papered over.

- **TC-9**: The U1 retitle leaves no dangling reference
  - **Given**: U1 changes the title of `BACKLOG.md:7708`, which changes its derived slug
  - **When**: the repo is searched for the **verbatim** before-title and its slug
  - **Then**: no other entry or wf file cites the old form; any that does is updated in the
    same change. A later `modify --id=` against the old slug would fail silently otherwise.

- **TC-10**: No cluster is recorded twice
  - **Given**: `evidence/inventory.md`'s per-cluster disposition column
  - **When**: dispositions are tallied per cluster
  - **Then**: each cluster maps to exactly one entry (or to a recorded not-a-defect
    verdict). Specifically, the `:raw` `_slurp` cluster belongs to **C7 only** and must not
    also be claimed by T1 — double-counting inflates the backlog and invites two people to
    fix halves of one thing (`a-task-plan.md` Risk 3).

- **TC-11**: The completeness claim is auditable from the repository alone
  - **Given**: `evidence/inventory.md`, committed
  - **When**: a reader with no access to conversation state or to the uncommitted task-258
    scratch artefacts reads it
  - **Then**: every cluster in scope has a classification and disposition; the scope
    boundary is stated (union of `report.md`'s two top-12 lists, the Perl top-20
    re-ranking, and the `pure`/`mixed` top-10 re-rankings, against **143 live Perl
    clusters**); and the number excluded is explicit. Metrics appear **only** for rows
    `report.md` does not already carry — the uncommitted-scratch-derived figures — because
    re-copying committed numbers creates the second copy that drifts.

- **TC-12**: The rendered entry matches the drafted body
  - **Given**: `--body-file` drafts containing tables and fenced blocks
  - **When**: each new entry is re-read **as rendered in `BACKLOG.md`**, not as drafted
  - **Then**: no table or fence is mangled by the helper's insertion. Reading back the
    draft file instead of the destination would test nothing.

- **TC-13**: No net-new test failures
  - **Given**: the Step 0 `prove` results
  - **When**: `prove -r t/` runs after the final write
  - **Then**: the failure set is a subset of the baseline's. `t/backlog-roundtrip-live.t`
    is the one to watch: it reads the **live** `BACKLOG.md`, and there is an open entry
    "`t/backlog-roundtrip-live.t` CHANGELOG round-trip fails". If it failed at baseline it
    may still fail; **if it passed at baseline and fails now, that is ours** and blocks.

- **TC-14**: Blast radius is bounded
  - **Given**: `git status --untracked-files=all` and the diff against the baseline commit
  - **When**: inspected before the commit
  - **Then**: only `BACKLOG.md` and files under
    `implementation-guide/259-.../` are modified or added. Nothing under `.cwf/`, `t/` or
    `scripts/`. `evidence/inventory.md` is **staged** — `a-task-plan.md` names it a
    deliverable, and an untracked deliverable is a lost one.

### Non-Functional Test Cases
- **Security Tests**: TC-4 **is** the security test — argument injection through
  `backlog-manager`'s only channel, a single shell string. Same-uid and self-inflicted, so
  the impact is data corruption rather than escalation; the point is that it is silent.
  Note the recursion worth stating plainly: entry **C8** exists to record this hazard
  against the repository, so this task must not commit the very defect it is filing.
- **Reliability Tests**: the abort path. Any failed step stops the sequence; recovery is
  revert-and-replay from the retained `--body-file` drafts. Verify the drafts still exist
  at the point recovery would need them — `git checkout -- BACKLOG.md` discards every
  earlier successful write, so the drafts are the only replay source, which is why they are
  retained for the task's duration rather than cleaned up per step.
- **Usability Tests**: read three finished entries cold, without opening Task 258's
  evidence, and confirm each answers: what duplicates what, how far it spreads, what bounds
  the fix. This is `a-task-plan.md`'s second success criterion, and it is a judgement test —
  no tooling substitutes for reading it.
- **Performance Tests**: **not applicable.** Nothing executable changes and the file is
  small. Recording "N/A" rather than inventing a benchmark.

## Test Environment
### Setup Requirements
- Repo root `/home/matt/repo/coding-with-files`, on branch
  `chore/259-record-clustering-findings-as-backlog-entries`, clean before Step 0.
- `.cwf/scripts/command-helpers/backlog-manager` and `.cwf/scripts/cwf-manage`.
- Task scratch leaf `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/` for
  `--body-file` drafts, per `.cwf/docs/conventions/tmp-paths.md`.
- **No database, no network, no external service.** The one shared-state caveat is that
  `t/backlog-roundtrip-live.t` reads the live `BACKLOG.md` — it does not write it, so
  running the suite is safe mid-task, but its result is a function of the artefact under
  edit and must be read that way.
- **Not required**: the task-258 scratch artefacts (`labels.json`, `units.jsonl`). If the
  reaper has taken them, Step 1 must draw those figures from this session's recorded
  re-rankings; if neither survives, that is a blocker to declare, not to work around.

### Automation
- `backlog-manager validate --all --strict` and `prove -r t/` are the automated gates.
- `prove -r t/` runs bare — `PERL5OPT=-CDSLA` is already in the settings env.
- TC-4, TC-6, TC-10 and TC-11 are **inspection tests with mechanical inputs**: the
  comparison is exact (byte equality, set membership, arithmetic), but the reading is
  manual. Stated so, rather than dressed up as automated coverage.
- No CI integration exists for this repo; the gates run locally and their output is
  recorded in `g-testing-exec.md`.

## Validation Criteria
- [ ] Step 0 baselines recorded before the first write (TC-1)
- [ ] Reference diff applied cleanly, or the reuse route abandoned and re-derived (TC-2)
- [ ] Every cited symbol verified; every missing one classified `stale` and rescoped, none
      dropped (TC-3)
- [ ] Every added entry's title byte-matches its intended string on re-read (TC-4)
- [ ] T1 added and validated before either delete ran (TC-5)
- [ ] T1 carries both originals' distinguishing detail, checked before the deletes (TC-6)
- [ ] Both deletes done by `--id=SLUG`, with both slugs recorded (TC-7)
- [ ] T1's provenance records Task 132, Task 248 (marked derived) and Task 258 (TC-8)
- [ ] No dangling reference to U1's pre-retitle title or slug (TC-9)
- [ ] No cluster recorded in two entries; `:raw` `_slurp` in C7 only (TC-10)
- [ ] `evidence/inventory.md` accounts for every cluster in the boundary and states the
      excluded count (TC-11)
- [ ] Every new entry re-read as rendered, no mangled table or fence (TC-12)
- [ ] `prove -r t/` failure set is a subset of the Step 0 baseline (TC-13)
- [ ] Only `BACKLOG.md` and this task's directory modified; `inventory.md` staged (TC-14)
- [ ] `backlog-manager validate --all --strict` exits 0 after **every** write
- [ ] Conservation ledger balances, arithmetic shown, recorded in `f-implementation-exec.md`
- [ ] The Step 6 skill-boundary crossing is named as a deviation in `f-implementation-exec.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 14 functional test cases executed. 12 PASS, 2 FAIL → PASS (TC-10, TC-11), 0 open
failures. Non-functional tests executed. Full regression green: 90 files, 1504 tests.
Results in `g-testing-exec.md`.

## Lessons Learned
**TC-3 passed and should have failed.** It was specified to check that every cited symbol
still exists, which it did — 154 of 154. The property that mattered was whether the cited
*set* was complete, and no test in this plan asked it. Four sets were wrong. A green check
on the wrong question is worse than no check, because it produces confidence.

**TC-10 and TC-11 were not independent.** The same author wrote the artefact and the check
that examined it; they agreed with each other while both were wrong, and both were found by
review rather than by execution. Where that authorship overlap exists, the test case should
say so — it is not disqualifying, but it changes what a PASS is worth.

**TC-4's input set was inherited, not chosen.** It tested the titles this task happened to
file rather than the titles where the metacharacter hazard lives, and omitted the
apostrophe case that this task's own probe proves defeats the mitigation. Pick a test's
inputs from where the hazard is.

**Coverage here was accounting, not execution**, and one figure is deliberately absent:
the proportion of claims verified for completeness rather than presence. It is not 100%
and no defensible number exists for it. Recording the absence beats inventing a figure.
