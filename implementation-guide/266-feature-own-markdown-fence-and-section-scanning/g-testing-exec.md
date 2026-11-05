# Own markdown fence and section scanning - Testing Execution
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -r t/` — **101 files, 1780 tests, all successful, 82 wallclock seconds.**
`.cwf/scripts/cwf-manage validate` — **OK.**

Baseline for the delta: the tree at the start of this task ran 96 files / 1727
tests. This phase and the exec phase together add **5 files and 53 tests**.

### Suite elapsed time

| | files | tests | wallclock |
|---|---|---|---|
| whole suite, after | 101 | 1780 | **82 s** |
| the five new files alone | 5 | 38 | **1 s** |

**The suite is over the one-minute guideline, and it already was.** 82 s is
above the "hurts the TDD feedback loop" threshold, and the five files this task
adds contribute **1 second of it** — so the change neither caused the problem
nor meaningfully worsened it. What this task *does* add to every one of the 101
files is the library cost measured in `evidence/nfr1.md`: `cwf-manage validate`
is 30% slower, and the tests that shell out to it or to
`workflow-manager` pay that per invocation.

**What this measurement cannot say**, stated rather than implied: there is no
clean pre-task suite time. The earliest full run in this session was already
after the library change had landed, and the baseline extraction pulled `.cwf`
only, not `t/`, so the old suite cannot be re-run against the old library
without a checkout. The 1-second figure for the new files is exact; the split
of the remaining 81 s between "always cost this" and "costs more now" is not
measured, and the honest place to read the per-invocation delta is `nfr1.md`.

### Functional Tests

| Test ID | Case | Where | Status | Notes |
|---|---|---|---|---|
| TC-1 | The decoy, on read | `t/markdownparser.t` | **PASS** | Observed **red** first — see below |
| TC-2 | The decoy, on write | `t/fence-convergence.t` | PASS | Decoy byte-identical; exactly one line changed |
| TC-3 | Conformance with the oracle | `t/markdownparser.t` | PASS | 11 fixtures; heading-shaped lines only, bound stated |
| TC-4 | Frontmatter divergence expected | `t/markdownparser.t` | PASS | Asserted as divergence, not tolerated |
| TC-4a | Lone-CR divergence expected | `t/markdownparser.t` | PASS | The file is one line to this module; `split /^/` does not close it |
| TC-4b | Both delimiters classify inside | `t/markdownparser.t` | PASS | Backtick **and** tilde, opener **and** closer |
| TC-5 | Input immutability | `t/markdownparser.t` | PASS | LF and CRLF, byte-identical after |
| TC-6 | Round-trip, terminators normalised | `t/fence-convergence.t` | PASS | LF, CRLF and lone CR |
| TC-7 | Read-modify-read in one process | `t/fence-convergence.t` | PASS | No path-keyed cache |
| TC-8 | List, scalar and **void** context | `t/markdownparser.t` | PASS | Empty input yields `([], 0)`, two elements |
| TC-9 | `fence_unclosed`'s three answers | `t/fence-convergence.t` | PASS | Includes the **directory** case and the list form |
| TC-10 | Six distinct failure classes | `t/fence-convergence.t` | PASS | Five reachable classes asserted distinct; no echo of any artefact line |
| TC-10 (read count) | Exactly ONE read on the failure path | `t/status-set-one-read.t` | **PASS** | Own file — see the deviation below |
| TC-11 | `has_section`'s unopenable contract | `t/markdownparser.t` | PASS | 0, not a die |
| TC-12 | Fenced headings ignored | `t/markdownparser.t` | PASS | |
| TC-13 | `SectionRefs` keeps line numbers | `t/fence-converged-sites.t` | PASS | One output line per input line |
| TC-14 | `SectionRefs` surfaces an unclosed fence | `t/validate-section-refs.t` | PASS | Existing coverage, re-run |
| TC-14a | The measured CRLF defect is fixed | `t/fence-converged-sites.t` | **PASS** | Observed **red** against the baseline — see below |
| TC-15 | `Backlog`'s two branches, same arity | `t/fence-converged-sites.t` | PASS | Both return two elements |
| TC-15a | `Backlog`'s rule width, both directions | `t/fence-converged-sites.t` | PASS | Tilde and indented openers, parse **and** re-serialise |
| TC-16 | `_collect_review_states` sub-range parity | `t/fence-converged-sites.t` | PASS | Ordinary **and** delimiter case |
| TC-17 | Task-reference write positions | `t/fence-converged-sites.t` | PASS | The moved index is pinned — see below |
| TC-18 | Byte and decoded input agree | `t/markdownparser.t` | PASS | Scoped to `fence_map`, per the plan |
| TC-19 | The lines-taking door | `t/markdownparser.t` | PASS | Three-argument form asserted |
| TC-20 | Mode preserved, not defaulted or hardcoded | `t/fence-convergence.t` | PASS | **Both** `0600` and `0640`; stat failure aborts |
| TC-21 | The transform is narrow | `t/fence-convergence.t` | PASS | U+0085, U+2028, U+000C unchanged; plus the `:raw` U+2045 case |
| TC-22 | Lone-CR content survives byte-for-byte | `t/fence-convergence.t` | PASS | Content, not merely terminators |
| TC-23 | Both idempotent returns normalise | `t/fence-convergence.t` | PASS | `status_set` **and** `anchor_set`, each still returning 0 |
| TC-24 | Symlink refused, before the `stat` | `t/fence-convergence.t` | PASS | Differing modes, so it is an ordering test |
| TC-25 | The write encodes | `t/fence-convergence.t` | **PASS** | Caught a real defect — see below |
| TC-26 | No final terminator is manufactured | `t/fence-convergence.t` | **PASS** | Caught a real defect — see below |
| TC-27 | A failed write leaves the target intact | `t/fence-convergence.t` | PASS | Unwritable containing directory; skipped as root |
| TC-28 | Trailing-phantom check, per site | recorded, not automated | **RECORDED** | Five sites, below |
| TC-29 | Sentinel and rejoin convert together | `t/fence-converged-sites.t` | PASS | The **glue case** fixture |
| TC-30 | `cwf-apply-artefacts` output byte-identical | differential axis `5-apply-artefacts` | PASS | 0 deltas across three fixtures |
| TC-31 | The deleted `map` was not a no-op | `t/backlog-manager.t` + axis `5-backlog-add` | PASS | See the honest limit below |
| TC-32 | The rewrite did not spread | `git grep`, Step 14 | PASS | Only the four exempt sites |
| TC-33 | The D13 row fires and passes | `t/validate-perl-conventions.t` + `validate` | PASS | Row present; tree clean |
| TC-34 | The CwF entry wins | `t/gitattributes-entry.t` | PASS | `git check-attr`, before **and** after |
| TC-35 | A rejected `base-path` writes NO entry | `t/gitattributes-entry.t` | PASS | Five rejection cases; never `/** …` |
| TC-36 | The STDERR split is preserved | `t/fence-converged-sites.t` | PASS | Silent vs one-line vs consequence clause |
| TC-37 | `doc_pathspec` behaviour-preserving | `t/fence-converged-sites.t` | PASS | Table-driven over 12 rejection cases |
| TC-38 | `validate` clean with the new artefact | `.cwf/scripts/cwf-manage validate` | PASS | Requires **both** allowlists |
| TC-39 | `CLAUDE.md`'s host terminators survive | differential axis `5-apply-artefacts` | PASS | Byte-identical digests across passes |
| TC-40 | `_has_deferred_code_review`'s verdict | `t/fence-convergence.t` | PASS | Fenced **heading** vs live heading |
| TC-41 | `review_complete` refuses an unclosed file | `t/fence-convergence.t` | PASS | |
| TC-42 | `alignment-resolve`'s three dispositions | `t/alignment-resolve.t` | PASS | All **three** asserted, and asserted not to be conflated |
| TC-43 | The POD contract | `t/markdownparser.t` | PASS | 8 assertions, because `Pod::Checker` sees none of them |
| TC-43b | `TaskState` documents **six** classes | `t/markdownparser.t` | PASS | Counted, not grepped for the word |
| TC-44 | `section_bounds` returns a list | `t/markdownparser.t` | PASS | Empty list on no match, and on a fenced-only match |
| TC-45 | `has_section` returns literal `1`/`0` | `t/markdownparser.t` | PASS | `is()` against literals, never `ok()` |
| TC-46 | The composition is behaviour-preserving | `t/markdownparser.t` | PASS | Fenced-first-then-live fixture, both callers |
| TC-47 | The INSERT path normalises | `t/fence-convergence.t` | **PASS** | Observed **red** against the baseline first |

### Non-Functional Tests

- **Performance (NFR1)** — `evidence/nfr1.md`. `cwf-manage validate` 0.798 s →
  1.036 s (**+30%**), against a run-to-run spread of 0.115 s before and 0.103 s
  after, so the delta is about 2× the noise and is real. **Over the 20% advisory
  budget, and argued rather than accepted silently**: the library-level number
  isolating it from process startup is 1.519 s → 2.276 s, the three costs are
  named, and the option left on the table (streaming `has_section`) is written
  down with what it would cost. NFR1 is advisory and R4 ranks last.
- **Security (NFR4)** — no shell, no `system`, no backticks in any changed path;
  the differential driver's guard triad (fresh `mkdir` must succeed, `lstat`,
  `! -l`, no group/other bits) runs **before** `use lib`; the extraction is
  list-form spawns; the committed capture holds derived values only. No recorded
  permission widened (`cwf-manage validate` OK; TC-20 is the workflow-file half).
  One permission drift **was** introduced mid-phase by a `git stash` recovery and
  clamped on sight with `cwf-manage fix-security`.
- **Reliability (NFR5)** — TC-9, TC-10, TC-11, TC-14, TC-24, TC-27, TC-42 all
  pass. Every failure is distinguishable from every other, and none returns a
  value that reads as a valid answer.
- **Usability (NFR2)** — TC-11, TC-42 pass.

## Test Failures

**Four tests failed on first run. Two were defects in the code and two were
defects in my expectations, and the distinction was made by checking rather than
by assuming.**

### TC-26 — a real defect: the writer manufactured a final terminator

- **Reproduce**: a workflow file whose last line is `**Status**: Backlog` with
  **no** trailing newline; call `status_set`.
- **Observed**: the file came back *with* a trailing newline.
- **Cause**: `$lines->[$idx] = "**Status**: $new\n"` hardcoded the terminator, so
  replacing an unterminated last line added one. The plan states the contract in
  terms — *"It does not add a missing final terminator. A file ending without one
  still ends without one. Fixture it."* — and the fixture is what caught it.
- **Fixed**: the replacement now carries a terminator **iff** the line it
  replaces did, in both writers.

### TC-25 — a real defect, found in the exec phase: the write path double-encoded

Recorded in full in `f-implementation-exec.md`. Summarised here because it is a
test result: the read was not decoding while the write encoded unconditionally,
so every non-ASCII character was written double-encoded, silently. It corrupted
`f-implementation-exec.md` itself. Fixed by pinning both ends (`<:raw` plus an
explicit `decode(… FB_CROAK)`), and TC-25 is the regression.

### TC-3 (CRLF case) and TC-44 (`$end`) — defects in my expectations

- TC-3 compared a `chomp`ed line against the oracle's output. `chomp` strips
  `\n` only, leaving the `\r` on a CRLF line — the half-correct behaviour the
  roster records for `CWF::TaskState`'s own chomps. The **test** was wrong; the
  code was right. Fixed by stripping the terminator rather than chomping it.
- TC-44 expected `$end` to be the line before the blank preceding the next
  heading. `$end` is the line before the next heading, so the blank belongs to
  the section. The **expectation** was wrong.

### TC-16 and TC-17 — two more expectation defects, one of them instructive

- TC-16 keyed `%states` by `security` where `%lens_of` maps `lc($_) => $_`, so
  the key is `Security`.
- **TC-17 expected the insert point at index 4 and got 10 — and 10 is correct.**
  The fixture puts a `## ` line inside a `~~~` block. Under the old `/^```/`
  rule that block was invisible, the `## ` line ended the section, and the
  splice landed *in the middle of the document*. Under the converged rule the
  block is fenced, the scan runs on, and the insert point follows the last real
  field line. I had written the expectation for the old behaviour. The case now
  carries that reasoning, because it is the behaviour change the case exists to
  pin.

## TC-1, TC-14a and TC-47: all three observed RED first

The plan makes this a blocking criterion for both, on the reasoning that a test
written after a fix cannot show the thing was ever broken.

- **TC-1** was observed red during the exec phase — and the first version of its
  fixture **passed against the unfixed code**, because the nested block had an
  even number of fence-shaped lines and the naive toggle's parity came out
  accidentally correct. Rebuilt with an odd count; `extract_field` then returned
  `Decoy` as required. Both states recorded.
- **TC-47** and **TC-14a** both had their fixes ship inside the Steps 1-8 commit,
  so the window for observing them in place had closed. Rather than amend the
  criterion, both red states were **observed against the extracted v1.1.265
  baseline** with `evidence/observe-red.pl`, which takes an arbitrary
  `.cwf/lib`:

  ```
  baseline (v1.1.265)                     working tree
    TC-1    FAIL  reads 'Decoy'             ok
    TC-14a  ok    LF fence closes           ok
    TC-14a  FAIL  CRLF fence closes         ok
    TC-14a  FAIL  identical maps            ok
    TC-47   FAIL  no CR survives            ok
    TC-47   ok    inserted line is LF       ok
    TC-47   FAIL  does not croak            ok
    TC-47   FAIL  does not die              ok
  6 assertion(s) FAILED (red)             all pass (green)
  ```

  **TC-14a was added to that harness on review.** The plan made red-first
  blocking for TC-1 and TC-47 only, and TC-14a has the same shape — it targets a
  defect the design says it *measured* ("given a CRLF source, `_blank_fenced_lines`
  returns `unclosed=1` and blanks every line from the opening fence to EOF"). The
  rule that a bug gets a failing test first does not care which cases the plan
  happened to mark blocking, and the harness already existed, so the cost was one
  fixture.

## TC-28 — the trailing-phantom check, per site

`split /\n/, -1` invents a trailing empty field for any string ending in a
newline; `split /^/` does not. Recorded per site, as the plan requires, rather
than asserted once:

| site | depended on the phantom? | reasoning |
|---|---|---|
| `SectionRefs.pm:226` | **No** | The sub does not rejoin; the caller iterates `@$lines` with a `$lineno` counter and no `$#` or count comparison. The phantom contributed one increment and no match. |
| `PerlConventions.pm:350` | **No** | `_strip_pod_and_comments` iterates `0 .. $#lines` and rejoins. The phantom produced a trailing empty element which `join "\n"` turned back into the final newline — the property now carried by the retained terminator instead. |
| `TemplateRefs.pm:74` | **No** | Scan-only with a `$lineno` counter. The phantom was one extra increment past the last real line, matching nothing. |
| `backlog-manager:334` | **Yes, and it is handled** | The `map { "$_\n" }` appended a terminator the final line may not have had. Restored explicitly rather than inherited from the split's old shape. |
| `cwf-apply-artefacts:600` | **Yes, and it is handled** | `join "\n"` over the phantom restored the file's final newline. `join ''` over terminator-carrying lines does the same by construction; the `$block` terminator is added explicitly for the unterminated-EOF case. |

## Coverage Report

Coverage is by test case rather than by line — the project has no coverage tool
and adding one is out of scope.

- **47 of 47 planned cases executed.** 45 as automated `prove` assertions, TC-28
  as the recorded per-site check the plan specifies, and TC-30/TC-39 through the
  differential axis that already measures exactly what they ask for.
- **New test files**: `t/fence-convergence.t` (15 subtests),
  `t/fence-converged-sites.t` (11), `t/gitattributes-entry.t` (7),
  `t/markdown-fences.t` (2), `t/status-set-one-read.t` (3). Plus one new subtest
  in `t/alignment-resolve.t` for TC-42's third disposition.
- **Existing suites re-run unchanged and green**: `t/statusaggregator.t`,
  `t/status-terminality.t`, `t/phase-set-consumers.t`, `t/backlog-tree-validate.t`,
  `t/backlog-roundtrip-live.t`, `t/cwf-markdown-reader.t`.
- **No test was disabled, skipped or weakened to reach green.** Two pins were
  changed deliberately and both are argued: `t/cwf-set-status.t`'s missing-file
  message (the pin asserted that an unopenable file is a file with no status
  field) and `t/security-review-changeset.t` TC23's symbol set (widened, and
  **strengthened** with a body-bounded assertion at the same time). One
  `skip_all` is conditional and correct: TC-27 cannot bite as root.

### Deviations from the plan's automation table

Both are placement, not coverage, and both are recorded rather than left to be
noticed:

1. **The write-path cases are in `t/fence-convergence.t`, not
   `t/cwf-set-status.t`.** They assert `CWF::TaskState`'s contract directly, and
   that file's helpers spawn the script through a config fixture — a process
   boundary between the assertion and the thing it is about.
2. **The converged-site cases are in one `t/fence-converged-sites.t`, not spread
   across six suites.** Each is a few assertions about a private sub, and
   scattering them would put the reasoning for one change in six places.
3. **TC-10's read-count half is its own file, `t/status-set-one-read.t`.** Not a
   preference: `*CORE::GLOBAL::open` must be installed **before**
   `CWF::TaskState` is compiled, because `open` is resolved at compile time. An
   override installed inside a subtest intercepts nothing and **counts zero** —
   measured, in the first version of this case, which is exactly the shape of
   false pass this task keeps finding. That file carries a self-check asserting
   the override actually intercepts, so a broken override fails rather than
   reads as clean.

### Why so many assertions bind to private surface

Raised on review, and the finding is the missing argument rather than the tests.
A good share of what this phase adds pins internals: `t/fence-converged-sites.t`
is nine cases about private subs, TC-17 asserts an internal splice **index**, and
`t/status-set-one-read.t` counts `open` calls. "Test the public API" would
normally rule most of that out.

**Kept, for a reason specific to this change.** This task is a
behaviour-preserving convergence: four implementations of one rule collapse into
one, and the *whole* claim is that nothing observable changes. Pinning internals
during exactly that kind of refactor is the recognised characterisation
technique, and the consumer-boundary measurement is already in hand and already
says the behaviour did not move — `evidence/README.md`, 24,561 rows across ten
axes, 0 deltas.

What the capture **cannot** do is localise. It says the corpus answers the same;
it cannot say *which* of the six converged loops broke when one does. TC-17 is
the sharpest example: it pins the splice index because a moved index does not
produce a wrong value, it produces a **wrong file**, and the capture's
`5-write-positions` axis would report the delta without saying why. The unit
assertions are the localiser; the capture is the coverage.

The coupling cost is real and accepted: these cases **will** break on a
refactor that changes those internals without changing behaviour. That is the
trade — and it is the right one only while the internals are this new. A later
task that reshapes `CWF::TaskState`'s scans should expect to rewrite them, and
should feel free to.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 1549 production lines > 1000`

**Second consecutive deferral, and the window grew rather than reset.** The `f-`
phase deferred at 1479 production lines; `review_complete` correctly treats
`deferred` as non-terminal, so the review anchor did not advance past it, and
this phase's changeset therefore starts from the same anchor and is larger. The
mechanism is already recorded in `BACKLOG.md` from Task 252; task 266 is now a
second worked example of it.

**What is new, and is named here rather than left as a number**: the deferred
half contains **all five committed `evidence/*.pl` scripts**, and they are the
only new executables in either changeset.

    implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/compare-run.pl
    implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/compare-capture.pl
    implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/observe-red.pl
    implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/repair-nested-fences.pl
    implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/nfr1-measure.pl

They live outside `.cwf/`, so `script-hashes.json` does not record them and
`cwf-manage validate` — which is allowlist-based and never scans for unrecorded
files — cannot see a change to any of them. One of them rewrites tracked
markdown in place. `evidence/README.md` tells a reader to run another from the
repository root.

**Prioritise these five in the deferred pass.** The paths are listed so the fact
survives into `h-` and `j-` as something addressable rather than as a cap figure.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/testing-exec/best-practice.md`

### What the review changed

`changeset-context: present`.

Both reviewers returned findings; **all eight were applied.**

| finding | disposition |
|---|---|
| security 1 — the evidence file table omits `repair-nested-fences.pl`, the one committed executable that rewrites tracked files in place | **APPLIED.** Added, with the `--apply`/read-the-diff requirement and the "got one of twelve wrong" caveat in the row itself. The tool's caveats lived only in its own header, so a reader consulting the directory's manifest would not have met them |
| security 2 — the run instruction carries no integrity statement | **APPLIED.** A paragraph beside "Reproduce": these five are outside the manifest, `validate` is allowlist-based and structurally cannot see them, read the diff first |
| security 3 — `CWF_UPGRADE_RESOLVE=new` documented without its qualifier | **APPLIED.** "Safe here because the apply runs against a throwaway `File::Temp` git root and the variable is `local`-scoped" — the idiom lifted into a real upgrade would silently overwrite host-authored agent instructions |
| security 4 — the deferral's paths are not named | **APPLIED.** The deferred section above lists all five explicitly, so it survives into `h-`/`j-` as something addressable |
| best-practice 1 — red-first applied to two defect cases and not the third | **APPLIED.** TC-14a added to the harness and observed red. The reviewer is right that the plan's choice of which cases to mark blocking does not bound the rule |
| best-practice 2 — the private-surface coupling is never argued | **APPLIED.** The section above. The reviewer's own framing — that this is the defensible end of the anti-pattern and the finding is the missing argument — is the one worth keeping |
| best-practice 3 — the one timing number the anti-pattern is stated in was not taken | **APPLIED.** 82 s total, 1 s for the new files, with what the measurement cannot say stated |
| best-practice 4 — the committed row counts are not reproducible by the committed driver | **APPLIED.** The corpus is the live `git ls-files`, fixed across the two passes of one run and drifting across time. `README.md` now pins the counts to the tree they ran on and says the delta count is the durable result |

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
