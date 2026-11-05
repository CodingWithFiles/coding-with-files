# Subagent cache-write TTL and prefix sharing - Testing Plan
**Task**: 240 (discovery)

## Task Reference
- **Task ID**: internal-240
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/240-subagent-cache-write-ttl-and-prefix-sharing
- **Template Version**: 2.2

## Goal
Define what must be true before any figure is believed and any verdict is written.

**What is under test here is not product code — it is the instrument and the record.** A
discovery task's characteristic failure is not a crash; it is a confident number produced by
a dead instrument, or a negative verdict resting on evidence that never addressed the
question. The cases below target those two failure modes specifically.

## Test Strategy
### Test Levels
- **Instrument tests** (replaces unit): the capture and aggregation scripts behave on
  well-formed, malformed, empty and non-ASCII input.
- **Control tests** (replaces integration): paired positive/negative controls prove the
  instrument is *alive* and *discriminating* — neither alone is sufficient.
- **Record tests** (replaces system): every verdict block satisfies its tier rule and field
  completeness.
- **Acceptance tests**: AC1–AC7 from `b-requirements-plan.md`.

### Test Coverage Targets
- **Both controls (TC-1, TC-2) must pass before any figure is recorded.** This is the one
  hard gate; everything else can be reported as a limitation.
- **Every negative verdict** is checked against its tier — 100%, no sampling.
- **Every `unresolved` verdict** is checked for a next step — 100%.
- Edge cases: empty corpus, malformed line, reaped directory, non-ASCII payload.
- Regression: none applicable — the task ships no code into the repo. `cwf-manage validate`
  clean is the standing check that this remains true.

## Test Cases
### Functional Test Cases

- **TC-1**: Positive control — the instrument is alive
  - **Given**: the captured corpus, and one session whose true values are independently
    knowable
  - **When**: `ttl-mix` is run against a predicate known to be present (a real
    `attributionAgent` value), and the main-loop record count is compared to that
    transcript's line count
  - **Then**: both yield non-zero, and the record count matches the independent line count.
    A mismatch means the instrument is misreading the corpus, and every figure is void.
  - **Why this exists**: this is the case that catches the `agent_type` / `attributionAgent`
    error class (I-C). Under it, a wrong field name matches nothing while looking healthy.

- **TC-2**: Negative control — the instrument discriminates
  - **Given**: the same corpus
  - **When**: `ttl-mix` is run with a deliberately non-existent `attributionAgent`
  - **Then**: exactly zero, not a plausible-looking number
  - **Note**: TC-1 and TC-2 are a *pair*. TC-2 alone passes trivially on a dead instrument,
    because a dead instrument returns zero for everything. 236's `09-negative-control.sql`
    covered TC-2 only; this task adds TC-1 to close that gap.

- **TC-3**: Corpus path is pinned to this project
  - **Given**: `/tmp/claude-1000/` containing fourteen sibling project directories
  - **When**: `capture-subagent-usage` resolves its input paths
  - **Then**: only paths under `-home-matt-repo-coding-with-files` are accepted; a path
    resolving outside it is rejected after `rel2abs`, not merely unmatched by the glob.
    No sibling project's attribution values or session ids appear in any output.

- **TC-4**: No message content reaches any artefact
  - **Given**: a corpus whose records contain arbitrary prior-session prose
  - **When**: capture completes
  - **Then**: grepping every scratch and store artefact for a distinctive string known to
    be in the corpus's `content` finds nothing. Only allowlisted structural fields are
    present.

- **TC-5**: Malformed and truncated input
  - **Given**: a corpus file whose final line is truncated (normal for live-appended files)
  - **When**: capture runs
  - **Then**: the run completes, the bad line is skipped, and the skip count is reported
    beside the coverage count. Neither a die nor a silent skip.

- **TC-6**: Empty or reaped corpus
  - **Given**: the corpus path resolving to zero files
  - **When**: capture runs
  - **Then**: it reports zero explicitly and Step 4 does not proceed. A zero-record run is
    never reported as a successful observation — this is the same shape as a failed `open`
    on a reaped directory, which is why every `open`/`close` is checked.

- **TC-7**: Non-ASCII survives the round trip
  - **Given**: a record containing non-ASCII bytes in an allowlisted field
  - **When**: capture reads it through the explicit `'<:encoding(UTF-8)'` layer
  - **Then**: the value is preserved exactly, with no mojibake and no wide-character
    warning. Guards the `PERL5OPT=-CDSLA`-does-not-cover-`open`-by-path trap.

- **TC-8**: Confound filter is applied and its effect is visible
  - **Given**: a corpus containing resumed sessions, compact boundaries, model/effort
    changes and long idle gaps
  - **When**: `ttl-mix` produces its figures
  - **Then**: the excluded count and the idle-gap count are both reported. A filter whose
    effect is unreported cannot be told from one that never ran.

- **TC-9**: No negative verdict rests on T3
  - **Given**: the four written verdict blocks
  - **When**: each verdict of *not settable* / *not controlled* / *divergent* /
    *not shared* / *not shareable* is read
  - **Then**: its `Evidence` field carries T1 or T2. Any negative on T3 fails and is
    downgraded to *unresolved*.

- **TC-10**: Silence is not recorded as a negative
  - **Given**: a Step 6 source that is relevant but does not mention subagent cache
    behaviour
  - **When**: the verdict is written
  - **Then**: it is *unresolved*, and the outcome is recorded as `found` / `not found` /
    `unreachable` — three values, so a blocked fetch is distinguishable from a silent page.

- **TC-11**: Every `unresolved` carries a next step
  - **Given**: the written verdict blocks
  - **When**: each *unresolved* verdict is read
  - **Then**: its `next admissible step` field names a concrete action and why it was not
    taken. `n/a` is written explicitly where inapplicable, so an omission is visible rather
    than ambiguous.

- **TC-12**: Probe leaves no orphan report
  - **Given**: the set of report files present in the task scratch dir before Step 7
  - **When**: the probe completes
  - **Then**: the set is unchanged, or any additional file is deleted by name. No glob
    sweep runs. `security-review-classify --dir` for this task's own f-phase sees only
    genuine reports.

- **TC-13**: Backlog reconciliation is transactional and non-racing
  - **Given**: `BACKLOG.md:2109`, `:1622`, `:142`
  - **When**: Step 9 runs
  - **Then**: `backlog-manager retire` (or `modify`) is used, never `delete` and never a
    hand edit; `backlog-manager validate` passes; and any replacement entry explicitly
    folds into, cross-references, or distinguishes itself from `:1622` and `:142`.

- **TC-14**: Repo diff surface (AC7)
  - **Given**: the branch at completion
  - **When**: `git diff -z --name-only $(git merge-base main HEAD)..HEAD` is split on NUL
  - **Then**: only `implementation-guide/240-*` and `BACKLOG.md` appear, and
    `cwf-manage validate` is clean. Uses a merge-base, not a hardcoded SHA, so a rebase
    cannot silently invalidate the gate.

### Non-Functional Test Cases
- **Security**: TC-3 (path confinement), TC-4 (no content leakage). Additionally: the probe
  agent's grants match the `cwf-plan-reviewer-*` shape — no `Write`, no `Edit` — and
  `attributionAgent` is verified to appear only as a grouping key, never in a path,
  filename or spawn argument.
- **Reliability**: TC-5, TC-6, TC-7. The governing principle is that every degraded path
  reports its degradation; broken must never read as clean.
- **Performance**: the one-day bound is held by the S3 budget pre-registered in Step 1 and
  by Step 6's clock bound. Overrun is recorded as *unresolved*, never absorbed by extending
  the cap.
- **Usability**: a maintainer who has not read Task 236 can read a verdict block and get
  question, verdict, evidence and date without following a citation.

## Test Environment
### Setup Requirements
- The instrument store `~/.cwf-analysis/240/` at mode `0700`, outside any working tree, so
  the recorded instrument is the one that ran.
- The task scratch leaf `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240`
  at mode `0700` for transient captures.
- A non-empty subagent corpus under
  `/tmp/claude-1000/-home-matt-repo-coding-with-files/<session>/tasks/`. **This is
  perishable** — if reaped, this phase's own plan-review MAP regenerates it, and capture
  must run immediately after rather than at analysis time.
- `~/.cwf-analysis/236/` if it survives, for the reuse audit and optional cross-check.
- Read access to `/home/matt/.claude/projects/-home-matt-repo-coding-with-files/*.jsonl`.

### Test Data
Prefer 236's `xcheck-fixture/` over an ad-hoc fixture if it survives — a real fixture with
known values is what makes TC-1's independent comparison possible. TC-5 and TC-7 need small
purpose-built fixtures (a truncated line, a non-ASCII payload); these are synthetic and
carry no real session content, which keeps TC-4 trivially true for them.

### Automation
No CI integration: the instruments are out-of-tree and single-use. The controls are run by
hand and their output is pasted into `g-testing-exec.md` — that record is the only durable
evidence they ran, which is why TC-1 and TC-2 report numbers rather than a bare pass/fail.

## Validation Criteria
- [ ] TC-1 and TC-2 both pass **before** any figure is recorded
- [ ] TC-3 through TC-8 pass, or their failure is recorded as a stated limitation on the
      affected verdicts
- [ ] TC-9, TC-10, TC-11 pass with no exceptions — these are the evidence-integrity gates
- [ ] TC-12, TC-13, TC-14 pass
- [ ] AC1–AC7 from `b-requirements-plan.md` each mapped to a passing case above
- [ ] `cwf-manage validate` clean

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ concerns? No.
- [ ] **Risk**: isolation needed? No.
- [ ] **Independence**: separable? No.

**Result**: 0 signals — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All fourteen planned cases executed; three more (TC-15/16/17) added during `g` as regressions
for defects this task actually hit. 17 of 17 pass.

The plan's most valuable element was the TC-1/TC-2 control pair. TC-1 failed on first
execution — twice, both times from defects in the control rather than the instrument — and
then caught the real bug (the confound filter reading present-to-absent as a cache-key
change). TC-2 passed throughout, which is why the pair exists.

TC-14 failed as specified: its allowlist gate omitted `CHANGELOG.md`, which
`backlog-manager retire` writes by design. Restated as a denylist and executed clean.
TC-3's recorded expectation named `rel2abs` and was corrected in `g` (see
`d-implementation-plan.md` Lessons Learned).

## Lessons Learned
The case set was frozen at TC-1..TC-14 while six defects were found and fixed, and no
regression was written for any of them until the best-practice reviewer raised PBP 234. Three
were then added and all pass. Under investigative pressure the fix-and-move-on instinct beat
the write-the-failing-test-first rule six times running — this is the task's most repeatable
process failure.

Notably, **zero of the six defects were found by the fourteen planned cases.** Four came from
the controls and the reviewer MAP, two from execution discipline. A test plan written before
the instrument exists tests what was imagined, not what was built; the controls are what
tested what was built.

Boundary and pathological inputs (PBP 233) were under-covered: TC-17's missing-argument class
was omitted from the plan entirely and only added once the confound defect exposed it.
