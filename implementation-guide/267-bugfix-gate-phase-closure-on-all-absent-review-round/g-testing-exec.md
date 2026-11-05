# Gate phase closure on an all-absent review round - Testing Execution
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.2
- **Review Anchor**: 350b8476edb2c47b0a2ff1e4742c91a31e1fa9d4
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

`prove -r t/` — **102 files, 1815 tests, all successful.**

Perl core only, as `e-` requires: `Test::More`, `File::Temp`, `File::Path`, `FindBin`,
`Digest::SHA`. No non-core module is used by any new case.

### Functional Tests

`t/closure-gate.t` (new) — 29 subtests, all PASS:

| Test ID | Test Case | Status |
|---|---|---|
| TC-16/TC-17 | marker round-trip; single-key replacement | PASS |
| TC-18 | **a reason cannot forge a second Task Reference line** | PASS |
| TC-19 | the rest of the write guard croaks rather than repairing (8 sub-cases) | PASS |
| TC-20/TC-22 | read-side classes name a class, never the text; absent binds both to `undef` | PASS |
| TC-21 | a fenced example of the marker is documentation, not data | PASS |
| TC-23/TC-25 | a marker validates on the file it was recorded against; the digest excludes itself | PASS |
| TC-24 | any later edit invalidates the marker | PASS |
| TC-26 | a marker recorded for one phase does not carry to another | PASS |
| TC-27 | every one of the **five** refusal classes yields a distinct, non-empty message | PASS |
| TC-28/TC-33/TC-34 | `cwf-set-status` gates terminal transitions; all three pass-throughs | PASS |
| TC-29/TC-30/TC-31 | a marked round closes, **the anchor does not advance**, no reason is echoed | PASS |
| TC-32 | a thrown `closure_refusal` is a refusal, not an escape | PASS |
| TC-35 | `cwf-set-status` adds no subprocess of its own | PASS |
| TC-36 | the marker helper refuses on `complete`, `partial` and `none`, naming the state | PASS |
| TC-37/TC-38 | both outcomes distinct; three usage errors refused | PASS |
| TC-39 | `phase_letter_of` — 24 assertions | PASS |
| TC-40b | **one bad entry costs that entry, not the whole policy** | PASS |
| TC-40 | the default and every malformed value degrade to the floor, and the floor still refuses | PASS |
| TC-41 | an unparseable `cwf-project.json` warns and holds the floor | PASS |
| TC-42/TC-43/TC-44 | the match rule is the corpus, not a colon split (6 separators) | PASS |
| TC-45 | `capture-absent` is configurable | PASS |
| TC-46 | `deferred` matches the heading, which is where it lives | PASS |
| TC-47 | **the domain is the denominator, not the roster** | PASS |
| TC-48/TC-49 | the diagnostic's content; a marker does not clear a configured-state refusal | PASS |
| TC-50 | `%REVIEW_TERMINAL` is untouched by the single extraction | PASS |
| TC-51 | the knob is read once per closure, not once per lens | PASS |
| TC-52 | `closure_refusal`'s two contexts agree on the class | PASS |
| TC-53 | **the knob is read from the process cwd, not from the wf file's repo** (added this phase) | PASS |
| — | **the no-false-refusal matrix**: all 8 rows close without refusal | PASS |

`t/checkpoint-anchor.t` — 43 subtests, all PASS. This task's four:

| Test ID | Test Case | Status |
|---|---|---|
| TC-2…TC-11 | the round taxonomy — `complete`, `evidence-free` ×4, `partial` ×3, `none` ×2, each also asserting `review_complete` is unchanged | PASS |
| TC-12…TC-14 | `undecidable` gates rather than passes — fence, roster ×2, and empty/absent/unreadable | PASS |
| TC-15 | an empty declared lens set is `undecidable`, never `complete` | PASS |
| **TC-1 / TC-267-1** | **the regression case**: a round in which every reviewer is `capture-absent` refuses closure | PASS |

The other 39 subtests in that file are pre-existing and were not modified; they are the
non-regression evidence for `review_complete`, whose signature and behaviour are unchanged.

### Non-Functional Tests

- **Security** — TC-18 (the forged `- **Review Anchor**:` line, the case no read-side check
  can catch), TC-19 (the rest of the write guard), TC-31 (nothing echoes an operator's
  reason), TC-20 (`$why` names a class, never the offending text), and TC-48 (the refusal
  names the token and its key but never the lens's recorded qualifier). All PASS. Threat
  categories (a) and (b) were recorded not-applicable in `b-` NFR4 and re-checked here.
  **Category (d) was superseded rather than never-applicable** — D9 introduced an
  ambient-input dependency (cwd → config) that NFR4 predates — and **TC-53** characterises
  it. See `e-`, Non-Functional Test Cases.
- **Reliability** — TC-14 (unreadable input gates), TC-28 (no partial state on refusal: the
  wf file is asserted byte-identical), TC-32 (a thrown error refuses), TC-37 (idempotent
  re-marking). All PASS.
- **Usability** — TC-27 asserts every class produces a non-empty, distinct message; the
  evidence-free message names the capture log to read and the command to run, and TC-40b
  asserts the degrade diagnostic names the entry's index so a mistyped list is fixable
  rather than needing to be bisected.
- **Performance** — no timing assertion, per `b-` NFR1's restatement as a structural bound.
  TC-35 is the case: `cwf-set-status` adds no subprocess.

## Test Failures

None.

**One pre-existing failure, measured and resolved.** At `HEAD` before any change,
`t/cwf-manage-fix-security.t` failed 2 of 13 (tests 1 and 9). Cause: working-tree
permission drift on `cwf-set-status` (0700 against a recorded ceiling of 0500). Clamped on
sight with `cwf-manage fix-security` during `f-`; both now pass. Recorded as evidence
rather than as a claim — the failure was measured before the work, the cause identified,
and the suite is green after. `e-`'s bar ("any pre-existing failure attributed by evidence,
not by rewording the bar") is met by attribution, not by exclusion.

## Coverage Report

Against `e-`'s stated targets:

- **Every `ROUND_*` value reached**: `complete` (TC-2), `evidence-free` (TC-3…TC-6),
  `partial` (TC-7…TC-9), `none` (TC-10, TC-11), `undecidable` (TC-12…TC-15). ✓
- **Every `REFUSAL_*` value reached**: `evidence-free` (TC-23), `undecidable-fence` and
  `undecidable-roster` (TC-27 via the message table; the rounds themselves at TC-12/TC-13),
  `marker-unusable` (TC-24), `configured-state` (TC-42…TC-49). ✓
- **Every row of the no-false-refusal matrix closes without refusal.** ✓ The over-cap row
  was settled from source rather than assumed — see `f-`.
- **`prove -r t/` green overall.** ✓
- **No existing case weakened, disabled or deleted.** ✓ `t/checkpoint-anchor.t`'s 39
  pre-existing subtests are untouched; the file gained four and changed none.
- **`cwf-manage validate` OK, permission drift clamped on sight.** ✓ Four clamps during
  `f-` (`cwf-set-status`, `checkpoint-commit.md`, `glossary.md`,
  `cwf-mark-off-record-evidence`), each on a file this task had just written.

**Not measured**: line or branch coverage. This repo has no coverage harness and `e-`
specified case-level targets rather than a percentage, so a number here would be invented.

**The gate's own first live use.** `f-`'s checkpoint ran through the code this task added:
the round was judged `partial` (five `findings` plus a deferred-code section), closure was
permitted, and the review anchor **inherited** rather than advanced — which is what keeps
the deferred code inside this phase's changeset window. That is the mechanism working
end-to-end on a real phase, not a fixture.

## Changeset Reviews

Over the cap again (1481 production > 1000), so both reviewers ran on the **1487-line docs
portion** and the code review is deferred. `changeset-context: present`. Both returned
`findings`; both were acted on.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/changeset-reviews/testing-exec/best-practice.md`

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

cap exceeded: 1481 production lines > 1000

## What this round changed

**The cwd surface was wider than the previous round's correction said, and is now measured.**
`f-` corrected the root-independence overclaim to "the floor only" and named the residual as
*"a root that resolves to a **different repository**"*. The security lens showed that is
still too narrow: `_config_search_paths` ends in three **cwd-relative** names pushed
**unconditionally**, no git root required — so the strictness list comes from whatever
directory the process is standing in, which need not be a repository at all. The reachable
caller is `cwf-set-status`, precisely because of the property TC-35 asserts: it spawns no
git, so given an absolute path it anchors itself nowhere.

I built the case rather than taking the claim: **TC-53** now measures it in both directions —
a stray directory's `cwf-project.json` refuses a round the wf file's own repo would have
closed, and the wf file's own repo config is **not** consulted from another cwd, with no
diagnostic either way. Both assertions pass, so the reviewer was right and the record is now
evidence instead of argument. Wording corrected in `closure_refusal`'s POD and in `c-` D9.

**`b-` NFR4's category (d) was reported as never-applicable when it had been superseded.**
NFR4 recorded "no new environment input" — true when written, and untrue after D9, which
introduced exactly that: an ambient-process-input dependency (cwd → config) on a security
gate's configuration. `e-` had inherited the clause verbatim, so nothing tested it. Corrected
to say category (d) was re-examined after D9 and is accepted unguarded with the residual
named, and TC-53 is the characterisation. The (a) and (b) halves were re-checked and remain
correct — nothing here constructs a shell command or parses git porcelain.

**A scalar-context trap, closed.** `off_record_evidence_get` was documented "list context
only", which is a prohibition where the guideline asks for a designed return: a bare
`return ($value, $why)` yields the **last** element in scalar context, so
`my $m = off_record_evidence_get(…)` read a healthy marker (`$why` undef) as absent and a
malformed one as present. A comment does not bind a caller; `wantarray` does. Scalar context
now returns the value, via a `_marker` helper matching `_refusal`'s existing shape.

**The `where` field was echoed by a message the echo rule never mentioned.** The
`configured-state` diagnostic prints an attribution — the lens, or the deferred-code heading
— and the enumeration in `c-`/`d-` named only the token and the key. It is safe today for
the same closed-set reason (`_collect_review_states` maps headings through `%lens_of` and
drops anything outside the five; the other call site passes a literal), but the enumeration's
*silence* would read as permission to a contributor widening the attribution. The clause is
now stated.

**The handoff to the config-tiering backlog entry existed only in a task artefact.** That
entry's "waiting first consumer" paragraph still described the knob as it was *proposed*
mid-design — `security.review.closure-refuse-on`, with the floor as a default member of the
vocabulary. Both were rejected before implementation. Rewritten to the shipped key and
vocabulary, with the stronger invariant recorded (the floor is outside the vocabulary
entirely, so no configured value can turn the gate off), and both D9 residuals folded in with
their remedies — key the cache by resolved root, and capture the parse error `load_config`
currently discards. This is the "findings evaporate" failure mode the reviewer named, and
`g-` is the last phase that re-reads `c-`.

**One new backlog entry**: the marker helper — the single command that converts a refused
closure into an allowed one — is auto-derived into the Bash **allow** tier by
`partition_manifest`, which deletes the permission prompt. `f-` recorded that as benign
("affects whether the helper prompts, not whether the gate works"); that is true of the gate
and misses the point of the marker. For an owner-only action whose self-certification gap the
design names twice, **the prompt is the enforcement**. The gate itself is unaffected — a
marker still fails closed, is single-use, and does not advance the anchor — so this is filed
as a decision to make rather than a defect to fix here.

**Two findings recorded and not acted on**, both with reasons:

- **D9 is ~265 lines under one heading**, and this repo's own partial-read mechanism keys on
  headings — so D9's sub-decisions are not addressable by `cwf-markdown-reader section`. The
  finding is right and the remedy is cheap, but restructuring the design document's headings
  during `g-` would rewrite the artefact the two reviewers just read. Noted for the
  retrospective; the reviewer explicitly checked and rejected the opposite reading, that the
  correction-layering should be compressed — audit text should not be optimised for tokens.
- **`Test::More` vs `Test2::V0` for a new test file.** The choice is right (102 existing
  files use `Test::More`, and mixing frameworks inside one suite costs more than it buys),
  but `e-` justified it with a core-availability argument rather than the one that actually
  holds — "remains correct for existing suites". A wording matter in a closed plan file, not
  a change to the suite.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**Build the case rather than taking the claim.** The security lens asserted the cwd surface
was wider than `f-`'s correction said. TC-53 now measures it in both directions; the reviewer
was right, and the record is evidence instead of argument. The same discipline refuted a
different claim in `f-`. Neither deference nor defence is the rule — measurement is.

**A documented prohibition does not bind a caller; `wantarray` does.**
`off_record_evidence_get` was documented "list context only", which meant a bare
`return ($value, $why)` read a healthy marker as absent and a malformed one as present under
`my $m = …`. A constraint the code does not enforce is a defect wearing a doc's clothes.

**A finding correctly declined still has to land somewhere durable.** Two findings were
recorded-and-not-acted-on here with reasons (D9's unaddressable heading span; the
`Test::More` justification wording). Phase files are not re-read after the task, so both were
carried into the retrospective rather than left to evaporate.

**The gate's first two live exercises were this task's own checkpoints.** Both `f-` and `g-`
judged `partial`, closed, and inherited rather than advanced the anchor. Dog-fooding supplied
the live confirmation the plan's Risk 4 had budgeted a fresh session for.
