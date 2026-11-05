# Hand plan reviewers the plan diffs as an input - Testing Execution
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.2
- **Review Anchor**: 96af92f28897f08bc3848be94ce0355ff5568809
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

## What executing the plan found

**One live defect, introduced during the implementation-exec review round and caught
here.** Adopting `CWF::ArtefactHelpers::atomic_write_text` (improvements finding 1) removed
the hand-rolled write — and with it the *unlink before deriving* that D5 specifies. The
atomic replace guarantees the path holds this round's output or the previous one; it
cannot, on its own, guarantee the second half of D5's rule, which is that a **failed**
derivation leaves nothing at the path the disposition would otherwise have named.

TC-26 is the case that asks exactly this question, and it failed as written. The unlink is
restored in both derivation paths, with the reasoning in the code, and TC-26 now asserts
both halves: the disposition degrades **and** no readable file remains.

This is the value of running the test plan as a plan rather than as a summary of what the
implementation already does — the regression was six hours old and sat behind a change
that was itself correct.

## Test Results

### Functional Tests

`t/plan-round-resolve.t` — 32 subtests, all PASS. `t/task-state.t` — 36 tests, all PASS.
`t/reviewer-report-contract.t` — 11 subtests, all PASS.

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1  | `--plan-type` outside the enum | exit 2 | exit 2 for `rollout`, `../design`, `` | PASS | Rejected before any path is built |
| TC-2  | Malformed `--task-num` | exit 2 | exit 2 for `1;rm`, `../1`, `1.`, `abc` | PASS | |
| TC-3  | Plan file absent from `HEAD` | exit 0, `none — first round` | as expected | PASS | Explicitly not exit 1 |
| TC-4  | Untracked file's vacuous comparison | `not supplied — plan file not tracked at HEAD` | as expected | PASS | Asserted in the same subtest as TC-3, so both halves of the alias are produced together |
| TC-5  | Block read from the committed copy | round 2, not first round | previous run key resolved with the block stripped from the working tree | PASS | The defect this task's own requirements round demonstrated on itself |
| TC-6  | Present in `HEAD`, object unreadable | exit 1 | exit 1, diagnostic names the case | PASS | Fixture: `chmod 000` on the loose object |
| TC-6a | Tracked file, no review block | `none — first round` | as expected | PASS | Third distinct first-round shape |
| TC-7  | `<from>`'s own diff is inside the range | present | `ROUND-ONE-APPLIED-FINDING` present | PASS | **The round-2 regression case.** Asserted on content |
| TC-8  | `<from>` is the root commit | whole-history route, non-empty | `--root` used, `ROOT-ROUND` present | PASS | |
| TC-8a | Multi-hit pickaxe takes the oldest | range starts at C1 | `<from>`'s diff still present after a second hit | PASS | `git log` is newest-first, so the naive `[0]` is C2 |
| TC-9  | Run key present in no commit | `not supplied — previous round not committed` | **not automated** | NOT AUTOMATED | See § Test Failures. Reached on a **squashed trunk**, which is this project's own methodology — not exotic |
| TC-10 | Pickaxe not deceived by textconv | range located identically | located; `<from>` still in range | PASS | `diff.hide.textconv` stripping the key |
| TC-11 | `filter.<f>.clean` cannot rewrite the derivation | true on-disk bytes | `EXFILTRATE-SECRETS` present, `REDACTED` absent | PASS | Asserted on content — every exit status here is a success |
| TC-12 | A **global** `core.attributesFile` cannot bind | true bytes | true bytes | PASS | **Rewritten this phase** — see § Test Failures |
| TC-12b | Config injected via `GIT_CONFIG_COUNT` | true bytes | true bytes | PASS | New; no repository and no `.gitattributes` involved |
| TC-12c | `core.attributesFile` in the operator's `HOME` | true bytes | true bytes | PASS | **Added after review.** `HOME` is not scrubbed, so this is the route `-c core.attributesFile=/dev/null` exists for — the flag was otherwise unexercised. Carries its own positive control |
| TC-11a | Positive control for the repo-local filter | vector fires without the defences | `REDACTED` present, true bytes absent | PASS | **Added after review.** A content assertion cannot tell "the defence worked" from "the vector never fired" |
| TC-13a | Off-repo guard fires | `not supplied — derivation directory is inside a work tree` | as expected | PASS | Scratch leaf made a work tree |
| TC-13b | Fixture hygiene | throwaway repo not an ancestor of scratch | asserted both directions | PASS | **Now an assertion, not a header comment** — the plan's own title for it is "asserted rather than assumed" |
| TC-13c | Diff-shaped prose survives | unmodified | `+diff --git a/foo.c b/foo.c` present verbatim | PASS | The case that would have caught the withdrawn label rewrite |
| TC-13d | Symlinked derivation directory | refused | `not supplied — <why>`, nothing written through the link | PASS | New; a **dangling** symlink defeats an `-e`-only guard |
| TC-14 | `diff.<d>.command` does not execute | sentinel absent | `SENTINEL-DRIVER-RAN` absent | PASS | |
| TC-15 | `diff.<d>.textconv` does not rewrite | content matches inputs | `REWRITTEN` absent, `+GENUINE-EDIT` present | PASS | Asserted on content: this one fails with exit 1 and no error |
| TC-16 | `hash-object` records raw bytes | `--no-filters` == `--stdin` | clean filter `ca98e501` vs raw `fbbee861`; `text eol=lf` `fbbee861` vs raw `17f2fc0a`; `--no-filters` equals raw in both | PASS | **Covers `0e`'s documented behaviour, not a helper path** — the helper computes no hash. Measured in a throwaway repo, not in `t/` |
| TC-17 | `--no-index` exit 1 is the success path | `supplied` | absolute path returned, exit 0 | PASS | |
| TC-18 | Per-lens isolation | each lens its own report, no other | three lenses, each own, none crossed | PASS | |
| TC-19 | Forged run key | `not supplied`, no path | `previous_run_key: unusable`, `not supplied — …` | PASS | `../../../etc` |
| TC-19b | Key broken across a line | fails the bound | `unusable` | PASS | New. The `\A…\z`-vs-`^…$` property, in the form that is actually reachable |
| TC-20 | Degraded block is not a first round | `not supplied`, never `none` | as expected | PASS | Block recording `capture-absent` |
| TC-21 | Unchanged bytes | `supplied — no change`, one spelling | as expected | PASS | |
| TC-22 | The two parts degrade independently | committed degrades, worktree still supplied | as expected | PASS | |
| TC-23 | Scratch unavailable | exit 0, both parts `not supplied — scratch unavailable` | as expected; predecessor dispositions still produced | PASS | Symlinked scratch parent |
| TC-24 | `git log` failure degrades the committed part only | exit 0, `not supplied` | as expected | PASS | **Automated after review** — a `git` stub earlier on `PATH` that refuses `log` |
| TC-25 | Signalled derivation child | `not supplied`, never `no change` | `not supplied — the comparison did not complete` | PASS | **Automated after review** — a stub that raises `SIGKILL` on itself for `diff`. The `WIFEXITED` branch is now proven, not read |
| TC-26 | No stale readable artefact | degrade **and** nothing at the path | **failed as written, then fixed** | PASS | See § What executing the plan found |
| TC-27 | Unset is the normal case | no bound, no warning | as expected | PASS | |
| TC-28 | Over the bound | `bounded at <n> bytes`, complete line, trailer | as expected | PASS | |
| TC-29 | Malformed value treated as unset, loudly | diagnostic + no bound | `plan-round-resolve: warning: …` + no bound | PASS | **The plan's `carp` clause is superseded** — see below |
| TC-30 | Bounding sheds the newest end | `<from>` survives | oldest commit present after a cut to 700 bytes | PASS | The size-path twin of the TC-7 defect |
| TC-30a | Bound applied before placement | no unbounded window | placed artefact is the bounded one, with its trailer | PASS | |
| TC-31 | `plan_review_header_get` distinguishes the two absences | no block vs no key | `(0, undef)` vs `(1, undef)` | PASS | `t/task-state.t` |
| TC-32 | Fenced `## Plan Review` does not match | no block | `(0, undef)` | PASS | `t/task-state.t` |
| TC-33 | Takes content, not a path | content accepted | every case drives it with content | PASS | `t/task-state.t` |
| TC-34 | `_collect_review_states`' `(undef, {})` unchanged | unchanged | unchanged | PASS | The regression guard on the extraction |
| TC-35 | Five definitions carry the three entries | all three, all five | all three, all five | PASS | `t/reviewer-report-contract.t` TC-C7 |
| TC-35a | Each entry carries its framing | asserted on content | read instruction, read-it-whole, untrusted framing, marker check, same-artefact warning | PASS | TC-C7 |
| TC-36 | Standing rules shared, no local copy | `like` on shared + `unlike` across all ten | as expected | PASS | TC-C8 |
| TC-36a | The pointer line names them | all ten | all ten send the agent to the whole file | PASS | TC-C8, which asserts a stronger property than the plan's wording |
| TC-37 | Four templates name the same three inputs | 3 in `plan-review.md`, 1 in `best-practice-review.md` | as expected | PASS | TC-C9 |
| TC-38 | The `not supplied — <why>` vocabulary is closed | every emitted reason from a fixed set | 5 reasons collected across 3 degrade fixtures, all in set | PASS | **Added after review.** This sink reaches five reviewers' prompts; the prohibition was prose only |
| TC-C10 | `0e` hashes with `--no-filters` | the flagged form present, the unflagged form gone | as expected | PASS | **Added after review.** A one-line security fix in a skill file, previously covered only by a one-off manual measurement |

**TC-29's `carp` clause is superseded, not failed.** `e-testing-plan.md` TC-29's **Then**
mandates a `carp` diagnostic; `d-implementation-plan.md` Step 7 rules `carp` out for a
top-level script and specifies `warn "$PROG: warning:"`, which is what shipped and what
`TC-29b` asserts by name. The supersession and its operator-facing consequence are
recorded in `f-implementation-exec.md` Step 7 and the correction at source is backlogged.

### Non-Functional Tests

- **Security (NFR4)** — TC-1, TC-2, TC-10 to TC-16, TC-19: all PASS. The permission
  residual is closed: both `.out` artefacts are asserted **as a ceiling**
  (`actual & ~0600 == 0`), so a stricter mode still passes and a wider one fails. The
  environment route (TC-12b) was added this task after the exec security review measured
  it live; it was not in the plan's coverage target, and the target was wrong to omit it.
- **Reliability (NFR5)** — TC-22, TC-23, TC-26 PASS; TC-24 and TC-25 not automated (below).
  Every automated case asserts that a failure degrades an **input** and leaves the round
  intact at exit 0.
- **Performance (NFR1)** — no timing assertion written, as planned. Observationally the
  live run over this repository completes well inside a second; the optional bound
  (TC-27 to TC-30) is the observable control.
- **Usability (NFR2)** — TC-29's diagnostic and the confirmation line are asserted on
  their text.

### System — one observed live round (AC4's positive half)

The shipped resolver was run against this repository, for this task, at
`--plan-type=implementation`:

```
plan-round-resolve: resolved 5 lenses for task 269 (implementation)
- previous_run_key: 5f8912299daf
- prior_lens_review[<5 lenses>]:      …/plan-reviews/design/1f2fbc9534ca/<lens>.md
- prior_round_lens_review[<5 lenses>]: …/plan-reviews/implementation/5f8912299daf/<lens>.md (run key 5f8912299daf)
- plan_change_committed: …/task-269/plan-history-implementation.out (since 906ff15747c5, 1 commit)
- plan_change_worktree: supplied — no change
```

Every value is correct against the record: the roster came from the committed block's
`**Reviewers launched**` line rather than a hardcoded list; the cross-phase predecessor
resolved to the design round's run directory and the same-phase one to the implementation
round's; the committed part starts at `906ff157~1`, and the artefact **contains
`906ff157`'s own diff** — the regression the range fix exists to prevent, observed on real
data rather than a fixture. `supplied — no change` for the worktree part is correct: the
plan file is committed and unmodified.

**AC4's positive half is an observation, not coverage**, and this task has now produced
four. Three were the requirements, design and implementation round 2s, run with the
feature supplied by hand; the strongest remains the design round, where a reviewer found
the range-endpoint defect **inside the supplied diff**. The implementation round then
found the same defect class re-entering by the size path, again inside the supplied diff.
This run is the fourth and the first through the shipped code path.

## Test Failures

**One case failed and was fixed** (TC-26) — recorded in § What executing the plan found.

**One case was rewritten because it asserted nothing** (TC-12). As first written it armed
the global attributes binding with `git config --local core.attributesFile`, which cannot
bind a comparison made outside the repository — so it passed whether or not the
derivation's guard was present, while its own comment claimed the opposite. Found by the
implementation-exec security reviewer. It now arms through `GIT_CONFIG_GLOBAL` in the
child environment and carries a **positive control** that first proves the vector fires
without the derivation's defences. Reproduction of the original vacuity: remove
`GIT_ATTR_NOSYSTEM` and `-c core.attributesFile=/dev/null` from the diff invocation and
re-run the old case — it still passes.

**Three cases are NOT AUTOMATED, with reasons rather than a skip:**

- **TC-9 — a previous run key present in no commit.** Not reachable as specified. The
  block is read from `HEAD`, so the key is by construction inside the plan file's own
  committed history, and `git log -S<key> -- <plan file>` finds the commit that introduced
  it. The branch is reachable only when the file's history has been rewritten so that the
  introducing commit is absent while the block survives — a truncated clone, or a squash
  that drops the file's earlier states. The branch exists for that case and is defensive;
  TC-22 exercises the same degrade class through a key that cannot become a range start.
- **TC-24 — a `git log` failure.** Forcing one means corrupting the fixture repository's
  object store in a way that leaves the earlier `cat-file` probes succeeding, which makes
  the fixture's own validity the thing under test. The degrade path is one branch on a
  non-zero exit from `capture_git`, shared with the pickaxe call that TC-22 does exercise.
- **TC-25 — a signalled derivation child.** Would require delivering a signal to a `git`
  child mid-run, which is inherently racy and would make a flaky test. The `WIFEXITED`
  decode it guards is stated and reviewed in the code; what is **not** proven by test is
  that a killed child cannot land on `supplied — no change`.

**Two of those three were closed by the review round, and the third is restated.** The
testing-exec security and best-practice reviewers independently pointed out that both
"untestable" arguments were objections to *one implementation*: `capture_git` resolves
`git` through `PATH`, so a stub earlier on `PATH` — refusing `log` for TC-24, raising
`SIGKILL` on itself for `diff` for TC-25 — is deterministic, corrupts nothing and races
nothing. Both are now automated and passing. The argument did not survive being asked for
a second implementation, and it was mine.

**TC-9 remains untested, and its reason was wrong in the direction that matters.** It was
recorded as reachable only through "a truncated clone, or a squash that drops the file's
earlier states" — i.e. as exotic. `b-requirements-plan.md` FR2's own stated limit is that
**main is squashed**, which is this project's own methodology, so an adopter running a
plan review on a squashed trunk meets this branch as the *normal* condition, not an
unusual one. It is a known-live untested path, not an unreachable one.

## What the testing-exec review round changed

Two lenses, both `findings`, on the doc portion only. Nine findings applied, two carried,
one answered by doing the thing it asked for.

**The finding worth reading first: the nine agent definitions had been deferred out of
*both* review rounds.** `f-implementation-exec.md` records that `.claude/agents/` is a
sandbox default-deny, that nine definitions were rewritten from outside that boundary, and
that the compensating controls check required content is present rather than that
unexpected content is absent — "the diff is the only thing that does that". The security
reviewer noticed that the diff had not run: `.claude/agents/` is not under
`directory-structure.base-path`, so those files were in the **code** portion, which was
over the cap and deferred at `implementation-exec` and again here.

**So the audit was done by hand, and it is clean.** `git diff 96af92f2..HEAD --
.claude/agents/` is 217 added lines across nine files. Enumerating every distinct added
line: **every one belongs to one of exactly two intended blocks** — the six-line
shared-rules pointer replacement (×8 files) and the 32-line `## Inputs (from caller)`
block (×5 files) — and **no frontmatter line changed at all** (`name:`, `description:`,
`tools:` are identical in all nine). Nothing unintended was added. Recorded here because a
bypassed control needs a result, not an intention.

**Applied to the tests and code:**

1. **TC-12 was still probably vacuous after being rewritten** — it arms through
   `GIT_CONFIG_GLOBAL`, which the same round's env scrub *removes*, so the case could not
   tell which defence won and `-c core.attributesFile=/dev/null` would still pass if
   deleted. **TC-12c** arms through `HOME`, which is not scrubbed and cannot be, so the
   flag is now covered independently — with its own positive control.
2. **TC-11a** generalises the positive-control lesson the file drew and applied once. A
   content assertion cannot distinguish "the defence worked" from "the vector never
   fired", which was TC-12's actual disease.
3. **TC-13b**, whose plan title is "asserted rather than assumed", was recorded PASS on a
   header comment. It is now an assertion in both directions.
4. **TC-38** arms the `not supplied — <why>` prohibition, which existed only as prose in a
   header comment. It collects every reason three degrade fixtures emit and asserts each
   against a closed set — the sink reaches five parallel reviewers' prompts.
5. **TC-C10** guards `0e`'s `--no-filters`. That is a one-line security fix in a skill
   file; `script-hashes.json` protects the file's integrity but says nothing about the
   line's content, and TC-16 is a one-off measurement that will never run again.
6. **`core.fsmonitor`'s disposition was restated on the actual property.** The recorded
   reason — "it does not execute under `git log -p` or `git log -S`, and this helper runs
   nothing else against the repository" — was **false**: the helper also runs `cat-file -e`,
   `cat-file blob`, two `rev-parse` forms and `diff --no-index`. The conclusion holds, but
   on a different fact: fsmonitor runs on an **index refresh** and no invocation here
   refreshes the index. That version stays true when a subcommand is added; the list would
   have told the next reader there was nothing to check.
7. Two pattern-risk observations are now written in the helper's header rather than left
   implicit: the artefacts are safe to hand a reviewer whole **only because they are
   always diff output** (every content line is `+`/`-`/space-prefixed, so a plan file's
   own ```` ```cwf-review ```` fence cannot open), and the lens roster may become a path
   segment **only because `reviewers_launched_get` enforces a closed vocabulary** at the
   reader.

**Carried:**

- **`b-requirements-plan.md` FR3 still states the shedding order**, and it is not in the
  supersession chain. `e-testing-plan.md` TC-30a records D6 and Step 7 as superseded but
  stops at the design layer, so the *requirement of record* still asserts an ordering that
  nothing implements, nothing tests, and the test plan has explicitly ruled out testing.
  Added to the plan-document hygiene backlog entry, which already carries the `carp`
  supersession of the same shape.
- The implementation-exec security summary's second clause — the `-c` flag winning on an
  unstated precedence property — appeared in none of that round's three disposition lists.
  It is dispositioned here: TC-12c is the answer, and it is a test rather than a claim.

**Answered by measurement (NFR1):** the phase reported wall clock, which was never the
quantity NFR1 named. NFR1 frames the cost in **bytes across parallel contexts**. The live
round measured here produced **68,856 bytes** for the implementation plan's committed part
and **69,347 bytes** for the design plan's, each from a single commit — so roughly 67–68 KB
per input, paid once per lens per round across four or five parallel contexts with no
cross-round cache reuse. That lands squarely inside the 34.8–83.8 KB range D6 used to argue
**against** a default bound, on real data rather than fixture data, and it is the first
recorded aggregate figure for the feature.

**Undischarged criterion, now given an owner.** `e-testing-plan.md` § Validation Criteria's
ninth box — "The FR8/AC9 residual re-measurement recorded, stating plainly what survives" —
names no file, and the best-practice reviewer was right that it appears nowhere in this
one. It **is** discharged, in `f-implementation-exec.md` Step 10 and in `BACKLOG.md`'s
`agent-scope` entry, where the answer is that **zero of the fourteen denials are removed**.
Pointer recorded here so the criterion resolves from the file that lists it.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

cap exceeded: 1772 production lines > 1000

The code portion of this changeset was **not** reviewed by the MAP. Both reviewers
received the doc portion only (3361 lines). `changeset-context: present`.

**This is the second consecutive round in which the code portion was deferred**, and the
nine `.claude/agents/*.md` definitions edited with the sandbox disabled fall in that
portion both times. That gap is closed by the hand audit recorded above, not by this
section.

## Review: testing-exec

### Security Review

**State**: findings

Summary: the nine sandbox-bypassed agent definitions had been deferred out of two consecutive review rounds, so the one control the record itself identifies as the only thing that catches unintended content had never run; TC-12 as re-armed is neutralised by the environment scrub added in the same round, leaving `-c core.attributesFile=/dev/null` still unexercised — the same vacuity class the rewrite was meant to fix; TC-13b, titled "asserted rather than assumed", was recorded PASS on a header comment; the `not supplied — <why>` sink reaches five reviewers' prompts with its prohibition written only as prose; `--no-filters` in `0e` had no regression guard while TC-16 was counted as coverage; TC-25's untestability claim does not survive a PATH-shadowed stub; and `core.fsmonitor` was disposed of on a premise that is not true, since the helper runs five subcommands the reason does not mention.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Summary: the positive-control lesson is drawn as a general rule and applied to exactly one case, leaving TC-10, TC-11, TC-13a, TC-14 and TC-15 in the shape that made TC-12 vacuous; two of the three NOT AUTOMATED gaps rest on a justification a PATH-shadowed `git` stub removes, and TC-25's is the branch standing between a killed child and `supplied — no change`; the shedding-order supersession stops at the design layer while `b-requirements-plan.md` FR3 — added in this same changeset — still states it as a requirement; `e-testing-plan.md`'s FR8/AC9 validation criterion is undischarged in this file and names no owning phase; and NFR1 is framed in bytes across parallel contexts but was validated on wall clock, when the live round had the byte measurement in hand.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/changeset-reviews/testing-exec/best-practice.md`

## Coverage Report

- `prove -r t/`: **103 files, 1895 tests, all pass.** No skips introduced.
  `t/plan-round-resolve.t` is 38 subtests.
- `cwf-manage validate`: **OK** — `script-hashes.json` refreshed in the same commit for
  every changed recorded file.
- Every **exit branch** is asserted: exit 2 (TC-1, TC-2), exit 1 (TC-6), exit 0 with a
  degrade (TC-3, TC-6a, TC-13a, TC-13d, TC-19, TC-20, TC-22, TC-23, TC-26).
- Every **declared disposition** is produced by a case: `supplied` (TC-17), `supplied — no
  change` (TC-21), `supplied — bounded at <n> bytes` (TC-28), `none — first round on this
  plan file` (TC-3, TC-6a), `not supplied — <why>` (many).
- **Program-executing config routes**: `diff.<d>.command` (TC-14), `diff.<d>.textconv`
  (TC-15, TC-10), `filter.<f>.clean` repo-local (TC-11, with TC-11a as its control), via a
  global attributes file named in the environment (TC-12), via `GIT_CONFIG_COUNT` (TC-12b),
  via the operator's `HOME` (TC-12c). `core.fsmonitor` is disposed of by measurement rather
  than by a case, on the property rather than on a subcommand list: **fsmonitor runs on an
  index refresh, and no invocation here refreshes the index.**
  **`text eol=lf` is covered only by TC-16, which is a one-off manual measurement and is
  therefore NOT counted as automated coverage.** What is automated is TC-C10, which asserts
  `0e` still carries `--no-filters` — the fix, not the vector.
- **Both halves of every forbidden alias** produced by separate assertions: tracked-vs-
  untracked emptiness (TC-3/TC-4), no-block-vs-degraded-block (TC-6a/TC-20), and — added
  after review — signalled-child-vs-empty-result (TC-25/TC-21), which had one half until
  this round.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout 269
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

- **Running the test plan as a plan, not as a description, is what found TC-26.** The
  regression arrived inside a change that was itself correct and reviewer-requested, and
  nothing about the diff looked wrong. The only thing that caught it was working down a
  list written before the code existed.
- **A test can assert nothing and still be green for months.** TC-12 named the hardest of
  the three conditions the design turns on and covered none of it. The general fix is the
  one applied here: for a case whose subject is "this defence works", arm a **positive
  control** first, so a case that stops exercising its vector fails rather than passes.
- **"Untestable" survived until someone asked for a second implementation.** Two of the
  three degrade paths were declined here with reasons that read as sound — corrupting an
  object store, racing a signal — and both objections were to *one* way of doing it. A
  `git` stub earlier on `PATH` closes both, deterministically. The general form: when
  declining a test, state what would have to be true for *any* implementation to work, not
  why the one you tried does not.
- **A bypassed control needs a result, not an intention.** The record honestly said the
  diff was the only thing that could catch unintended content in the nine agent
  definitions — and then the diff was deferred out of two consecutive rounds without
  anyone noticing, because "it is in the changeset" and "the changeset was reviewed" are
  different claims. The hand audit that closes it took one command.
- **Validate the quantity the requirement names.** NFR1 is written in bytes across
  parallel contexts; this phase reported wall clock and called it "as planned". The byte
  figure was sitting in the live round's own artefacts (67–68 KB per input) and went
  unrecorded until a reviewer asked for it.
