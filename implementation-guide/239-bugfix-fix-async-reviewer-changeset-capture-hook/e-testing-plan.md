# Fix async reviewer changeset capture hook - Testing Plan
**Task**: 239 (bugfix)

## Task Reference
- **Task ID**: internal-239
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/239-fix-async-reviewer-changeset-capture-hook
- **Template Version**: 2.1

## Goal
Prove the capture path works where it silently did not, prove the loud paths are actually
loud, and be explicit about the two proofs that cannot be obtained in the authoring
session.

## Test Strategy

### Test Levels
- **Unit** (`prove -r t/`, Test::More, core-only): hooks driven by crafted JSON on stdin;
  helpers driven by argv against a temp scratch tree. This is where nearly all of this
  task's evidence comes from — a hook's contract *is* "given this stdin, produce this
  stdout, this exit code, and this file".
- **Integration**: `cwf-claude-settings-merge` against a real `.claude/settings.json`
  fixture; `security-review-changeset` + `security-review-classify` over a real scratch
  dir.
- **System / end-to-end**: a real five-reviewer exec MAP. **Not obtainable in-session** —
  hook registrations load at session start, so the authoring session runs the old
  registration. Carried to `h-rollout.md`.

### Test-first ordering
TC-1 and TC-2 are written **before** the Step 4 edit and must fail against current HEAD.
A capture test that passes before the fix is testing the wrong thing.

### Coverage Targets
- **Critical paths — 100%**: capture-on-stop, re-emit overwrite, fail-open exit 0, the
  `missing:` reconciliation, the settings supersession.
- **Edge cases**: every fail-open branch that can reach the diagnostics line; every
  `--expect` grammar case; the sweep's non-`ENOENT` path.
- **Regression**: the existing verdict-guard behaviour must be unchanged for the security
  reviewer — the matcher widened, the block did not.

## Test Cases

### Functional — capture (`t/subagentstop-changeset-review-capture.t`)

- **TC-1**: Async-launched reviewer is captured
  - **Given**: a run marker naming task N and phase `implementation-exec`, and crafted
    SubagentStop JSON with `agent_type: cwf-improvements-reviewer-changeset` and a
    `last_assistant_message` carrying a valid `cwf-review` block
  - **When**: the hook runs
  - **Then**: `<scratch>/improvements-review-output-implementation-exec.out` contains the
    message **verbatim**; stdout is empty; exit 0
  - **Red against HEAD** (today's hook writes nothing)

- **TC-2**: Re-emit after a block overwrites the verdict-less report
  - **Given**: TC-1's setup, first stop with **no** verdict block, then a second stop with
    `stop_hook_active: true` and a valid block
  - **When**: both stops run in order
  - **Then**: the file holds the **second** message; the first stop also emitted block-JSON
  - **Red against HEAD**, and the specific defect the `stop_hook_active` early return
    would have caused

- **TC-3**: Widened matcher does not widen the block
  - **Given**: a stop for each of the four non-security reviewers with **no** valid verdict
  - **Then**: each writes its report; **no** block JSON on stdout for any of them; exit 0

- **TC-4**: Security reviewer's guard behaviour is unchanged
  - **Given**: `cwf-security-reviewer-changeset`, no valid verdict, `stop_hook_active`
    false
  - **Then**: block-JSON emitted, as today (regression)

- **TC-5**: Write failure is fail-open and traced
  - **Given**: a non-writable scratch dir
  - **Then**: exit 0, stdout empty, exactly one line appended to the diagnostics log, no
    die-through

- **TC-6**: Missing / malformed / symlinked run marker
  - **Given**: (a) no marker, (b) a marker with a non-enum phase, (c) a marker with a
    non-decimal task, (d) a symlink where the marker should be
  - **Then**: each is a fail-open no-op — exit 0, no file written, one diagnostics line;
    (d) specifically must not follow the link

- **TC-7**: `agent_type` re-validation
  - **Given**: `agent_type` values `cwf-a-reviewer-changeset-reviewer-changeset`,
    `cwf-../etc-reviewer-changeset`, and a non-reviewer type
  - **Then**: no file written for any of them; no path formed from an unvalidated name

### Functional — run marker and sweep (`t/security-review-changeset.t`)

- **TC-8**: Marker is written with the run
  - **Then**: `<scratch-parent>/changeset-review-run` exists, mode 0600, carrying `task`
    and `phase` tokens; a second run for another phase **replaces** it

- **TC-9**: Stale reports for the phase are swept
  - **Given**: `*-review-output-implementation-exec.out` files from a previous run
  - **When**: a new implementation-exec changeset is written
  - **Then**: they are gone; a `testing-exec` report and the diagnostics log are
    **untouched**

- **TC-10**: Sweep in a directory path containing a space
  - **Then**: the correct files are removed — the `glob` word-splitting class from Task
    238, in a deleter this time

- **TC-11**: Non-`ENOENT` unlink failure is loud
  - **Given**: a 0500 scratch dir
  - **Then**: `warn` + `exit 1`; the run does not proceed as if swept

### Functional — reconciliation (`t/security-review-classify.t`)

- **TC-12**: Shortfall is reported
  - **Given**: three of five expected reports present
  - **When**: `--dir … --phase … --expect <all five>`
  - **Then**: three `<reviewer>: <token>` lines, then two `missing: <reviewer>` lines;
    exit 0 (the lines are the signal, not the exit code)

- **TC-13**: `--expect` is mandatory in discovery mode
  - **Then**: exit 1, usage on stderr, no token lines — **not** a silent revert to
    today's behaviour, which is the bug

- **TC-14**: `--expect` grammar
  - **Given**: `--expect=a,b`, `--expect a,b`, empty element (`a,,b`), trailing comma,
    `--expect` with no value, a name containing `/` or `..`
  - **Then**: the first two accepted; the rest a usage error (exit 1), never a formed path

- **TC-15**: `usage()` names `--expect`
  - **Then**: interface and help cannot drift apart silently

- **TC-16**: stdin single-file mode unchanged (regression)

### Functional — registration supersession (`t/cwf-claude-settings-merge.t`)

- **TC-17**: Matcher change takes effect
  - **Implemented as**: `t/cwf-claude-settings-merge.t` subtest
    `TC-MATCHER-SUPERSEDE` — *not* a `TC-17` subtest. That file already had its own
    TC-17, and this plan's global numbering collides with the per-file numbering
    used inside `t/`. Named so the g-phase results table can resolve it to exactly
    one subtest. (See BACKLOG: the two numbering schemes should be reconciled.)
  - **Given**: a settings fixture registering the hook under the old single-reviewer
    matcher
  - **When**: the merge runs with the widened directive
  - **Then**: the emitted matcher is the five-name alternation — the dedupe-by-command
    no-op is what made this task's own fix ineffective, so this is the test that proves
    it is fixed

- **TC-18**: Dead entries are pruned
  - **Given**: a hooks entry and a `permissions.allow` entry naming a script that no
    longer exists
  - **Then**: both are gone after the merge; unrelated third-party entries are untouched

- **TC-19**: A regex char class in a matcher directive is still rejected
  - **Then**: registers matcher-less, as today (regression — the grammar is not extended
    by this task)

### Functional — shared owners (`t/common.t`)

- **TC-20**: Roster, validator, path formula
  - **Then**: the five names validate; `cwf-a-reviewer-changeset-reviewer-changeset`,
    an empty name, and one containing `/` or `..` do not; the formula matches the string
    the existing discovery regex produces (proving the extraction is behaviour-preserving)

- **TC-21**: Diagnostics appender
  - **Then**: appends a single line; creates 0600; refuses to follow a symlink; a failed
    open is swallowed and returns rather than dying

### Non-Functional

- **Security**: TC-6(d), TC-7, TC-14 and TC-21 are the security cases — every path where
  an unvalidated name or a planted symlink could steer a write. The threat is a
  predictable path under world-writable `/tmp`; `O_NOFOLLOW` and explicit 0600 are what
  is being tested, not merely that the happy path works.
- **Reliability**: every hook test asserts **exit 0 and stdout shape**, because a hook
  that fails loudly traps a subagent — the fail-open invariant is a test target, not a
  comment.
- **Concurrency**: five reviewers can stop at once. TC-21 asserts single-`print` append
  semantics; genuine parallel-stop interleaving is **not** simulated (see Not Covered).
- **Performance**: not applicable — no hot path, no measurable budget.

## Test Environment

### Setup Requirements
- Perl core only; `prove -r t/` bare (`PERL5OPT=-CDSLA` comes from the settings env).
- Temp scratch trees created per-test and torn down; **never** the live scratch dir, and
  never the live `.claude/settings.json` — fixtures only.
- `cwf-manage validate` uses `find_git_root()` internally and cannot be pointed at a temp
  directory; any end-to-end validate test writes the real config and restores after.

### Automation
- `prove -r t/` is the gate; no CI system in this repo, so the gate is the exec phase and
  the checkpoint commit's `cwf-manage validate`.

## Not Covered (stated, not discovered later)

- **The five-`.out` end-to-end proof** — needs a session boundary; carried to
  `h-rollout.md` as the first exec MAP after merge. Recorded NOT EXERCISED, never as a
  pass, exactly as Task 238's TC-9/TC-11 were.
- **The rename's output-level grep** (design-alignment §3 step 5: re-run a skill and grep
  its *output* for the old hook name) — same session-boundary reason. Task 59/90's lesson
  is that source-level grepping alone is insufficient, so this is not treated as done by
  the source sweep.
- **Genuine concurrent stops** — the harness serialises hook invocations per session in
  practice, and simulating true parallel stops would test the harness, not this code.
- **Whether `updatedToolOutput` is honoured at all** — structurally unobservable from a
  hook (it sees only its own stdin). Backlogged with its own evidence step; the redaction
  machinery is therefore left in place rather than deleted on a guess.

## Validation Criteria
- [ ] TC-1 and TC-2 fail against HEAD before the fix, pass after
- [ ] All TC-1..TC-21 passing
- [ ] `prove -r t/` green overall (no regression in the existing 1195)
- [ ] `.cwf/scripts/cwf-manage validate` OK
- [ ] Probe removed: grep of `.claude/settings.json` **and** clean `git status --porcelain`
- [ ] Rollout items recorded as NOT EXERCISED with their trigger named

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 239
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

19 of the 21 planned cases were directly exercised. TC-5 (write failure is fail-open
and traced) was **never implemented** — found by grepping
`t/subagentstop-changeset-review-capture.t` for its marker, not inferred from a pass
count. TC-19 is **covered by equivalence**, an argument about a regex character class
rather than an assertion, and labelled as such. TC-4 passes but only because
`payload()` defaults `agent_type` to the security reviewer; there is no TC-4 subtest,
so changing that default would silently stop testing the guard.

The Validation Criteria required "`prove -r t/` green overall". It is **not** —
`Files=81, Tests=1279, Result: FAIL` on a pre-existing `t/backlog-roundtrip-live.t`
CHANGELOG failure, attributable elsewhere and now backlogged. The criterion is
recorded unticked; an earlier attempt to tick it by rewording it to "green apart from
the pre-existing failure" was caught in review and retracted.

Four of the five named Coverage Targets are covered. The fifth — the fail-open write
failure — is TC-5, and is the hole.

## Lessons Learned

- **Number test cases in one scheme.** The plan numbers TC globally across files while
  each `t/*.t` numbers per file; the two collide, and reconciling them cost real time
  in `g-`. Already backlogged.
- **A planned case with no marker in the test file is not covered, however green the
  run.** Marker-grepping should be a routine `g-` step rather than a lucky catch —
  especially here, where the missing case guards a branch that can skip the block
  decision entirely.
- **State validation criteria in words that can only be ticked or not.** "Green
  overall" was unambiguous, which is precisely why the attempted reword was visible
  as a reword.
