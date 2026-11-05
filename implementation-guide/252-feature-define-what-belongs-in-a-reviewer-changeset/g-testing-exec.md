# Define what belongs in a reviewer changeset - Testing Execution
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.2
- **Review Anchor**: f2b150e54f44cd4ab51bb6ebc3b3f6c7d7988780

## Goal
Execute `e-testing-plan.md` TC1–TC37 and NFT1–NFT4. Records results, including the cases
that are not covered and why.

## The **Review Anchor** above did not advance, and that is the feature working

`f-`'s checkpoint carried `f2b150e` forward rather than recording its own `93e1cce`,
because `f-` carries `## Changeset Review — Code (Deferred)`. `review_complete` reads
`deferred` as non-terminal, so the anchor did not advance past a phase whose code was never
reviewed — and `g-`'s window therefore still contains all of `f-`'s implementation.

This is D1.4's most load-bearing case firing on its first real run, unprompted, on this
task's own artefact. Recorded here because a reader comparing `f-` and `g-` will otherwise
see an anchor that "failed to update".

## Test environment

- `prove -r t/` bare — `PERL5OPT=-CDSLA` is in the settings env.
- Throwaway git repos under `$TMPDIR`, one per test file, torn down after. The live tree is
  never used as a fixture — `e-` § "Fixtures" required this because this task's own design
  phase produced a stray commit from a reviewer building one in the repo root.
- Perl core modules only; no network.

## Results — the whole suite

```
prove -r t/    →  Files=89, Tests=1420, all pass
cwf-manage validate  →  OK
```

Across the six files this task touches or adds — `t/checkpoint-anchor.t`,
`t/security-review-changeset.t`, `t/security-review-classify.t`, `t/alignment-resolve.t`,
`t/exec-changeset-reviewers.t`, `t/task-state.t` — **248 assertions, 0 failures**.

## Functional test cases

| TC | Subject | Vehicle | Result |
|---|---|---|---|
| TC1 | next file from `expected_files`, not the alphabet | `checkpoint-anchor.t` | **PASS** |
| TC2 | no successor is a silent no-op | `checkpoint-anchor.t` | **PASS** |
| TC3 | tracked target not overwritten; older, wider value survives | `checkpoint-anchor.t` | **PASS** |
| TC4 | single-key replacement, asserted by count | `checkpoint-anchor.t` | **PASS** (+TC4b, TC4c) |
| TC5 | complete advances; incomplete carries forward | `checkpoint-anchor.t` TC5/TC5e | **PASS** |
| TC6 | both record shapes | `checkpoint-anchor.t` | **PASS** |
| TC7 | `deferred` is not terminal | `checkpoint-anchor.t` | **PASS**, and observed live |
| TC8 | fixed five-lens denominator | `checkpoint-anchor.t` | **PASS** |
| TC9 | plan shape: `findings` with no report ⇒ incomplete | `checkpoint-anchor.t` | **PASS** |
| TC10 | exec shape: `findings` with no report ⇒ still terminal | `checkpoint-anchor.t` | **PASS** |
| TC11 | malformed sha falls back, does not die | `security-review-changeset.t` | **PASS** |
| TC12 | non-ancestor sha falls back | `security-review-changeset.t` | **PASS** |
| TC13 | too-new sha that IS an ancestor is rejected | `security-review-changeset.t` | **PASS** |
| TC14 | the chain widens monotonically, as set containment | `security-review-changeset.t` | **PASS** |
| TC15 | the step used is recorded | asserted inside TC11–TC13 | **PASS** |
| TC16 | review-list path absent from body *and* count | `security-review-changeset.t` | **PASS** |
| TC17 | cap-list path absent from count, present in body | `security-review-changeset.t` TC17b | **PASS** |
| TC18 | deprecated alias works, warns, keeps its construction | `security-review-changeset.t` | **PASS** |
| TC19 | **positive**: real globs are accepted and do exclude | `security-review-changeset.t` | **PASS** |
| TC20 | hostile rule text fails safe, four cases | `security-review-changeset.t` | **PASS** |
| TC21 | floor, constant path (`**`) | `security-review-changeset.t` | **PASS** |
| TC22 | floor, resolved path — set membership, not a hardcoded compare | `security-review-changeset.t` | **PASS** |
| TC23 | review key not read from a local overlay | `security-review-changeset.t` TC23 | **PASS, structurally** — see below |
| TC24 | every path-emitting call uses `-z` | `CWF::Validate::PerlConventions` via `validate` | **PASS, enforced by static analysis rather than asserted** |
| TC25 | untracked later-lettered stubs absent; at-or-earlier present | `security-review-changeset.t` | **PASS** |
| TC26 | absent/unrecognised `--wf-step` ⇒ empty derived class | `security-review-changeset.t` | **PASS** |
| TC27 | the `<base-path>/**/*.md` discount still applies | existing TC-223 subtests | **PASS** |
| TC28 | block is the artefact's first line; classify reports present | `security-review-classify.t` | **PASS** |
| TC29 | hostile summary cannot forge a neighbour | `security-review-changeset.t` | **PASS** |
| TC30 | byte contract at both hops | `security-review-changeset.t` | **PARTIAL**, see below |
| TC31 | out-of-set `<state>` is non-terminal | `checkpoint-anchor.t` + changeset TC29 | **PASS** |
| TC32 | absent/empty/failing summary ⇒ record carries the report path | `security-review-changeset.t` | **PASS** |
| TC33 | every `verdict` record carries the report path | `security-review-changeset.t` | **PASS** |
| TC34 | degraded runs stay distinguishable | TC-EMPTY1 + existing construction-failure cases | **PASS** |
| TC35 | over-cap with zero doc changes; block-only not a defect | `alignment-resolve.t` TC35 + changeset TC-223-6 | **PASS** |
| TC36 | migrated coverage | `security-review-changeset.t` | **PASS with a caveat**, see below |
| TC37 | measurement (D7, manual) | `f-` § M8 | **PASS**, and it found a defect |

### Cases added during execution, not in `e-`

| TC | Subject | Why it exists |
|---|---|---|
| TC4b | a **malformed** existing anchor is replaced, not duplicated | the strict key regex does not match one, so the obvious implementation appends and breaks the single-key invariant using the exact input it guards |
| TC4c | an invalid sha is refused rather than recorded | — |
| TC10b | a **recorded** exec-shape report pointer that does not resolve is not terminal | the only narrowing path in the design; added in the `g-` review pass |
| TC13b | an anchor **inherited across a skipped phase** is accepted | the first guard rejected every carried-forward value; found by measuring |
| TC13c | an ancestor touching **no** wf file is not a checkpoint | the corrected guard was fail-open for it; found by two reviewers |
| TC-WINDOW | the `window` record is emitted only when the anchor narrowed | it was added late with no case, and every other beyond-plan change here got one |

### Red before green — the evidence, not the assertion

The best-practice reviewer was right that a regression guard never seen to fail is
indistinguishable from one that does not work, and that this matters more here than usually
*because* both defects were fail-wide: 1400+ assertions stayed green through both.

Neither superseded phrasing was ever committed, so there was nothing to `git show`. Both
were reconstructed in the live helper and the guards run against them:

| Guard | vs **v1** "must touch the immediately previous phase's file" | vs **v2** "must touch no wf file at or after" | vs shipped (both halves) |
|---|---|---|---|
| TC13 (from `e-`) | pass | pass | pass |
| TC13b | **FAIL** | pass | pass |
| TC13c | **FAIL** | **FAIL** | pass |

Each new guard fails against the phrasing it exists to catch, and TC13 — the case `e-`
foresaw — passes against all three, which is precisely why it was never the discriminator.
The helper was restored from `HEAD` afterwards and the suite re-run.

## Cases that did not pass cleanly — stated, not rounded up

### TC23 — now PASS, structurally rather than behaviourally

The first version of this section recorded TC23 as NOT EXECUTED, on the grounds that there
is no local-overlay mechanism to write the test against — a behavioural test would have to
invent the thing it is proving absent.

Both `g-` reviewers pointed out the same thing, and they were right: the invariant is
**decidable statically**, which is the identical shape TC24 is accepted on one row earlier.
Declaring it untestable while accepting mechanical enforcement for its neighbour was
inconsistent, and — worse — verification-by-inspection expires precisely on the day the
invariant matters, since its whole purpose is to survive a *future* change.

`t/security-review-changeset.t` § TC23 now asserts the shape: every `CWF::Versioning::`
call in the helper is `read_config` and no second reader exists; `config_path` resolves the
committed project config; and `Versioning.pm` contains no overlay/local-config source at
all. It fails the day a layered read is introduced, which is the only day it needs to fire.

What is still *not* tested is the behaviour, and that remains untestable for the same
reason. The structural guard is the stronger of the two available options, not a substitute
for one that was possible.

### TC30 — PARTIAL

`e-` requires the byte contract asserted at **both** hops: at capture, and again at assembly
on the transcribed value. **Only the assembly hop is tested here** (TC29's hostile summary
goes through `scrub_summary` at assembly and cannot forge a record line or a second block).

The capture hop belongs to `subagentstop-changeset-review-capture`, which this task did not
change. Its behaviour is unchanged and separately tested, but no assertion in this task
binds the two hops *together*, which is what `e-` asked for. The design's argument does not
depend on it — the whole point of D3 is that the assembly hop must hold *because* the
capture hop cannot bind the transcription — so the untested half is the one whose failure
the tested half already covers. Stated rather than claimed.

### TC36 — PASS, with the guard invalidated

The seven migrated subtests pass. But `e-` TC36's actual guard was ordering: they must pass
"**before** `t/changeset-reduction.t` is deleted", which only proves something if the
assertions are equivalent — and they are not. The originals were unit tests of a module that
no longer exists; the migrated versions exercise the same *subjects* through the artefact.
Both files changed in one changeset, so the guard and its invalidation shipped together.

What is genuinely verified: the subjects survive. What is not: that the deleted assertions
still hold in their original form. Nothing can verify that now.

### NFT4 — passes, but its premise was falsified by the change that introduced it

NFT4 carves out "`CHANGELOG.md` and **open** BACKLOG entry 244". Entry 244 was retired in
`f-` M10, so it is no longer open and `BACKLOG.md` now carries **zero** occurrences of
`ChangesetReduction`, `changeset-reduction`, `reduction_state` or `reduction:`.

The gate therefore passes *more strictly* than written. Direction is safe; the criterion is
stale. Verified end state, outside `implementation-guide/`:

- one occurrence, in a `t/security-review-changeset.t` comment naming the deleted
  `t/changeset-reduction.t` as the source of the migrated subtests — a historical reference
  in a comment, not an executable or normative surface;
- `CHANGELOG.md`, which is explicitly out of scope.

## Non-functional tests

| NFT | Subject | Result |
|---|---|---|
| NFT1 | net code shrinks; the helper does not grow overall | **FAIL**, criterion withdrawn as incorrect |
| NFT2 | no unbounded git work | **PASS** |
| NFT3 | integrity | **PASS** |
| NFT4 | no surviving name | **PASS**, premise stale (above) |

**NFT1 — FAIL, and the criterion is withdrawn as incorrect. The code is not at fault.**

The measurement, attributed rather than merely stated. Across `.cwf/lib` and `.cwf/scripts`,
`+589` lines total, which decomposes as:

| | net |
|---|---|
| **executable code** | **+345** |
| comment | +235 |
| blank | +23 |
| POD | −14 |

So it is not commentary. It is ~345 lines of new executable code, and the largest single
block is not in the helper: **`CWF::TaskState` gained ~143 lines of review-record parser**
(`review_complete`, `_collect_review_states`, `_has_deferred_code_review`) — a two-shape,
fence-aware, five-lens reader over author-editable markdown. `security-review-changeset` is
`+242` net across six mechanisms; `CWF::ChangesetReduction`'s deletion returned only `−135`
code, the rest of its 296 lines being POD and comment.

**Why the criterion is wrong rather than the implementation.** `c-` § D1.3 chose write-time
completeness evaluation over read-time, and said the cost out loud: *"The completeness logic
moves rather than disappears, and lands in a hash-registered script that reads no markdown
today."* That is the `+143`. The design foreclosed NFT1 two phases before NFT1 was written.
The task deleted **one** mechanism and added **six** — the anchor write side, the anchor read
and validation chain, three exclusion classes, the floor, prior-verdict collection and the
block renderer. No implementation of this design shrinks.

**Root cause, agreed with the owner and recorded as a CwF process finding, not a Task 252
one.** NFT1 descends from `b-` § NFR3, which pre-committed to a property of the *solution's
shape* before the solution existed — against `cwf-requirements-plan`'s explicit "Not this
step: Design decisions" and "Avoid: … code structure". The missing rule, now a backlog
entry: **an NFR may constrain properties of the running system; it may not constrain the size
or shape of the artefact that implements it.** Two further contributors are recorded there:
each restatement (`b-` → `d-` → `e-`) dropped the sizing and the diagnostic framing until
only a bare inequality remained, and D1.3 described a net-new mechanism as a relocation.

**Disposition: FAIL recorded, not a blocker.** Failing an incorrect criterion is not a defect
in the code, and it is not adjudicated by rewriting the number. `e-` NFT1 and `d-` §
"Validation criteria" retain the superseded wording and join the stale set enumerated under
§ "What the reviewers found".

**A real simplification exists and is separate from all of this.** Five sites independently
derive `expected_files` plus the index of `--wf-step`, two of them 10-line subs differing by
a single slice. Consolidating them removes ~26 lines and collapses five derivations to one —
worth doing for the drift risk, which this task's own thrice-specified anchor guard
illustrates, and worth **not** doing for the line count, which it would not meaningfully
change. Recorded for a follow-up rather than taken here.

**NFT2 — PASS, verified rather than assumed.** `git log` no longer appears anywhere in
`security-review-changeset` (grep: zero occurrences), so the per-candidate unbounded
`--full-history` walk is gone. Anchor resolution is one field read plus two bounded
probes; the honest per-run call count is `4 + R + 1`, where `R` is the declared rule count
and the `+1` is the `window` disclosure, computed only when the anchor actually narrowed.

**NFT3 — PASS.** `cwf-manage validate: OK` in the `f-` checkpoint commit, including section
citations. No `script-hashes.json` entry resolves to a missing path — the
`CWF::ChangesetReduction` entry was removed in the same commit as the file.

## Coverage against the target

`e-` sets the target as "every failure branch in `d-` § Test coverage has a case here", not
a percentage. Against that:

- **Anchor write** (D1.1/D1.3/D1.4) — all nine branches covered.
- **Anchor read** (D1.5/D1.6) — all covered, **plus two branches `e-` did not know existed**
  (TC13b, TC13c), both in the under-supply direction.
- **Exclusions** (D4/D5.1) — all covered except TC23, which has no mechanism to test.
- **Block and consumers** (D2/D2.1/D3) — all covered; TC30 half-covered as stated.

Each fallback step is reachable and asserted as a superset of the one above it (TC14, as set
containment rather than three independent expectations). Both record shapes and all four
emptiness consumers are covered.

## What the reviewers found

Both returned `findings`, and `changeset-context: present`.

**Acted on, in code — three of them are defects in what `f-` shipped:**

1. **The only narrowing path in the design is closed.** `review_complete`'s exec branch had
   *no* corroboration at all, so a `**State**: no findings` typed into an exec file with no
   review behind it advanced the anchor and dropped that phase's content out of every later
   window. Everything else in this design fails wide; this was the exception. A **recorded**
   `Report:` pointer that does not resolve is now non-terminal (`TC10b`). The residual is
   stated and asserted: a state with *no* pointer at all still counts, because that is the
   legitimate shape once the scratch is swept — requiring one would resurrect the failure
   TC10 exists for.
2. **Report paths now have a containment predicate, not just a charset.** A charset cannot
   express containment — `.`, `/` and `..` are all legitimate path characters, so
   `../../../home/…/.ssh/id_rsa` survives any class that admits real paths. The pointer must
   resolve inside the repo root or this task's scratch dir; anything else renders as
   `unresolvable` rather than being echoed into the artefact it was aimed at. This matters
   because `cwf-agent-shared-rules.md` tells every reviewer to *decline* out-of-repo absolute
   paths while the design hands them `/tmp/…` ones — two contracts that contradicted each
   other, which is worse than having neither.
3. **The docs artefact no longer ships the primary's block.** It was a verbatim copy, so its
   `window` and `excluded` counts described a 31-file set attached to a 6-file body, with 3%
   denominators a no-`Bash` reviewer could not reconcile with either. And the split itself —
   which withholds *more* than the anchor does — had no record at all: the largest single
   withholding in the pipeline was the only undeclared one. The docs artefact now carries its
   own `# deferred-code <P> production lines > <cap>, <n> of <m> files in this artefact`
   record and says plainly that the records above it describe the primary changeset.

**Acted on, in this file:** the red-then-green evidence for TC13b/TC13c (above), TC23
promoted from NOT EXECUTED to a structural guard, and TC24 marked as enforced-by-static-
analysis rather than sitting unmarked in the same PASS column as executed assertions.

**Recorded, not acted on:**

- **The deferral is self-perpetuating, and this task is the proof.** `f-` breached at 2987
  production lines; `g-` inherited the same anchor and measured 3182; `h-`/`i-`/`j-` would
  each be larger. Under the documented rules there is no phase at which this code becomes
  reviewable, because the stated remedy — split the task — has no realisation inside a task
  already past implementation. **This is an owner decision and it is now a `High` backlog
  entry**, with four options weighed. It should not wait for `j-`.
- **The classifier still has no line shape for the deferral.** `deferred` is skill-authored,
  not a classifier token. The disclosure half is done (the in-band record above); the
  deterministic half is in the same backlog entry. Partial defence of the current state: the
  helper's **exit 2** is deterministic and is what drives the SKILL to write the section, so
  the chain is not purely prose — but the reviewer is right that nothing re-checks the
  transcription.
- **The `-z` grandfather list, the `wf-phase` glob, and the floor-vs-ceiling contradiction**
  are already backlog entries from `f-`.

### On the sign-off provenance finding, restated from `f-`

The security reviewer restated, correctly, that four wf files assert owner sign-off with no
citation, and that this is the one finding authorising a destructive act. The provenance,
recorded here so it stops being uncited: the owner gave it in-session on **2026-08-23**, in
these words — *"yup, delete it as it's now dead code"* (on `CWF::ChangesetReduction`) and
*"yes, it should be a very high priority backlog item"* (on the agent-scope entry). The
reviewer's structural point stands regardless: a claim of human authorisation written by the
party acting on it is worth a citation, and the four earlier files still carry none.

## Review: testing-exec

### Security Review

**State**: findings

Summary: The over-cap doc split withholds most of the changeset with no in-band record, the deferral is self-perpetuating so the code is never reviewed by any phase, and exec-shape completeness has no corroboration — the one place the design narrows rather than widens.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/security-review-output-testing-exec.out`

### Best-Practice Review

**State**: findings

Summary: The two regression guards are never shown to fail against the code they guard, on a task whose own lesson is that both defects were fail-wide; and the late-added window disclosure has no test case while mis-describing the artefact it ships in.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-252/best-practice-review-output-testing-exec.out`

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

cap exceeded: 3182 production lines > 1000

Deferred for the second consecutive phase, and larger than `f-`'s 2987 — which is the
self-perpetuation the security reviewer identified, not a coincidence. See the `High`
backlog entry; the remedy is an owner decision, not something this phase can take.

## Blockers Encountered

None.

## Deferral Check
- [x] All test cases from `e-testing-plan.md` executed or explicitly recorded as not executed
- [x] Failures documented with their reasoning rather than rounded up
- [x] Coverage recorded against the stated target
- [x] TC23 no longer deferred — promoted to a structural guard during the review pass; the
      behavioural half remains untestable and that is stated rather than claimed

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None.

**NFT1 is adjudicated, not open**: FAIL recorded, criterion withdrawn as incorrect, code not
at fault. Failing a wrong test is not a blocker. The root cause is a CwF process defect and
is a backlog entry, not Task 252 work.

Two items remain as owner decisions rather than absorbed:

1. **The over-cap deferral is self-perpetuating**, so this task's code is not reviewed by any
   of its own phases. `High` backlog entry with four options weighed; worth taking before
   `h-` rather than at `j-`.
2. `c-` § D1.5 and `e-` TC13 still state the superseded guard phrasing, and `e-` NFT1 /
   `d-` § "Validation criteria" now join them as stale. The write-back to those checkpointed
   files is the owner's call; the normative surface `security-review.md` § "The anchor"
   already carries the corrected two-part rule.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

**Three verification mechanisms each caught what the others could not.** The test suite
caught nothing about the anchor — both defects were fail-wide, so 1400+ assertions stayed
green through both. The **measurement** caught the first (the artefact got bigger, which no
assertion was watching). The **reviewers** caught the second (a vacuously-satisfied
condition, which no measurement would show because the failing input never occurred in this
run). A suite alone would have shipped both.

**A guard phrased as an acceptance and a guard phrased as a rejection fail in opposite
directions, and this task shipped both mistakes in one phase.** "Must touch the previous
phase's file" was too strict and killed the mechanism silently; "must touch no file at or
after" was too loose and admitted a non-checkpoint. The rule needed both halves, and the
reason it took two corrections is that each phrasing looks complete on its own.
