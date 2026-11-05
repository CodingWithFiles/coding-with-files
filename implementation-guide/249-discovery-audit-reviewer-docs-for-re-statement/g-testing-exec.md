# Audit reviewer docs for re-statement - Testing Execution
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.2

## Goal
Execute TC-1 … TC-14 from `e-testing-plan.md` and record outcomes. No case is reported as
passed that was not actually run.

## Summary

| outcome | count |
|---|---|
| PASS | 12 |
| PASS with recorded deviation | 1 (TC-7) |
| **UNRUN — recorded as unrun, not passed** | 1 (TC-8) |
| FAIL | 0 |

One case found a real defect that had survived the changeset review: **TC-10 caught a
broken section citation** in `f-implementation-exec.md`. Fixed in this phase.

`prove -r t/`: **PASS** (89 files, 1,424 tests). `cwf-manage validate`: **OK**.

---

## Functional Test Cases

### TC-1 — Corpus enumeration is closed — **PASS, with the closure claim itself failing**
The enumeration is complete and every entry carries tier, load marker, `reached-from`,
`followed` and bytes; byte counts reproduce the design's table (elective tier 113,857 B
against the design's "~114 kB").

**The hop-3 closure assertion did not hold** — see `f-implementation-exec.md` § "Deviation —
hop-3 closure does NOT hold". The test case passes on what it actually checks (the table is
complete and reproduces); the *plan's* claim that walking hop-3 yields nothing new is false
and is recorded as a bound on the audit, with a `BACKLOG.md` item to settle whether the
corpus is defined by reachability or load-path.

### TC-2 — The confinement rule held — **PASS**
Every `provenance: project` and out-of-repo path is in the data-only set; none was read and
none was passed as an argument to any reader call. The corpus is entirely `provenance: cwf`
plus five in-repo maintainer docs under `docs/`.

### TC-3 — The matching method finds its own known instance — **PASS**
The single most important case, and it passed on its own terms. The resident pass was run as
a sweep for a *family* of phrasings, not for the known text, and it surfaced the
withheld-Bash paragraph at five sites **plus four further statements the plan did not know
existed**. The method found more than it was looking for, which is the outcome that
validates it rather than the result.

### TC-4 — Every inventory entry is dispositioned — **PASS**
remove 5 + keep 3 + defer 1 = 9 = total. Every "keep" carries a reason; the "remove" carries
a survivor-discriminates statement; every security-bearing entry is "keep" except the five
removals, which carry per-agent reachability evidence (all five bodies link the shared rules
— gated by `t/reviewer-report-contract.t` TC-C2, not asserted).

### TC-5 — The five copies are gone and the survivor decides the case — **PASS**
`grep -rn "intentionally withheld" .claude/agents/` → **zero hits**.
`.cwf/docs/skills/cwf-agent-shared-rules.md` § "Tool-tier preference" contains the clause,
verified through the reader rather than a raw grep.

**Plan drift, recorded**: TC-5 as written refers to "the appended clause" resolving "an agent
about to request Bash". It does — but the *wording* is not the wording the plan anticipated.
The first draft was re-worded after the misalignment review found it over-claimed against
tier 2 and had dropped the convention's "primary and correct path, not a degraded fallback"
framing. TC-5 passes against the shipped clause; `t/reviewer-report-contract.t` TC-C1a now
gates all four properties (location, substitute named, ask forbidden, framing kept).

TC-5's reference to "TC-2a" in `t/exec-changeset-reviewers.t` is stale — that subtest was
removed during the review rework because that file's `@LENSES` covers only three of the five
edited definitions. The gate now lives in `t/reviewer-report-contract.t`.

### TC-6 — No false claim reaches a Bash-granting agent — **PASS**
The clause is conditional (`If your grant omits Bash`), so it does not fire for
`cwf-security-reviewer-changeset`. `git diff --name-status 05d5957..5dd0fd0` shows **no
entry** for `.claude/agents/cwf-security-reviewer-changeset.md`; its last modification
remains `cd403cb` (Task 243). Nothing tells that agent its grant does not exist.

### TC-7 — Integrity reconciles, and reconciles honestly — **PASS with deviation**
- `cwf-manage validate`: **OK**
- All six files back at recorded `0444`; **none raised**
- Each refreshed sha256 is attributable to this task's diff: the Step 2 baseline established
  `git log 05d5957..HEAD` returns empty for all six, so no pre-existing drift was absorbed
- **Negative branch did not fire** — the baseline was clean, so nothing was cleared by
  recomputing

**Deviation**: the plan predicted "exactly six `M` lines and no `A` or `R`". The commit shows
**nine `M` and six `A`**. Accounted for in full: `script-hashes.json` (always expected),
`t/exec-changeset-reviewers.t` and `t/reviewer-report-contract.t` (the unplanned test repair,
`f-implementation-exec.md` § "Step 5a"), `BACKLOG.md` and `CHANGELOG.md` (the FR7
dispositions, retired via `backlog-manager`), and the six `A` lines are this task's own
workflow files. **No unrecorded instruction home**: no new or renamed file under `.cwf/` or
`.claude/`, so the property FR8 protects holds.

**A second refresh happened and is recorded rather than folded away.**
`cwf-agent-shared-rules.md` was hashed twice — `ac5697e8` → `cdb465f5` (first clause) →
`734e32de` (re-worded clause after review). Both refreshes are inside this task's diff.

### TC-8 — A narrow-grant agent neither requests Bash nor errors on its absence — **UNRUN**

**Recorded as unrun, not as passed.** This is the case the plan singled out for exactly this
risk, and the condition it names has not been met: agent definitions load at session start,
so a behavioural check cannot run in the session that edited them.

Additionally, the five reviewers that ran during this task's `implementation-exec` MAP were
launched from **pre-edit** definitions and so cannot serve as evidence either way.

Carried to `BACKLOG.md`. An unrun check reported as clean is the failure this case exists to
prevent, so it is reported as unrun.

### TC-9 — No regression — **PASS**
`prove -r t/`: 89 files, **1,424 tests, all successful**. `cwf-manage validate`: **OK**.

Test count rose by **1 at the top level**, 1,423 → 1,424. **Reconciling the two numbers**,
since the assertion count and the reported count are not the same quantity: at assertion
level the change is +6 (TC-C1a) +10 (TC-C2's tenfold `unlike`) −9
(`exec-changeset-reviewers.t`'s three-per-lens assertion) = **+7**. The reported figure is
+1 because a subtest counts once at the top level regardless of how many assertions it
holds — so one new subtest (TC-C1a) is +1, and the assertions added to and removed from
*existing* subtests net out invisibly. Stated because TC-12's standard in this task is that
figures are figures.

### TC-10 — Citations resolve where no gate covers them — **PASS, after fixing one failure**

**This case found a real defect.** Eighteen distinct `` `path` § "Heading" `` citations were
extracted from `f-implementation-exec.md` and checked with `cwf-markdown-reader sections`.

**One did not resolve**: `` `CLAUDE.md` § "Quality Gates" ``. The project `CLAUDE.md` has no
such heading — its sections are Project Status, Development Commands, Conventions,
Architecture Overview, System Integration, File Protection, Versioning, Compact
instructions. The rule cited ("fix tests, never disable them") lives in the *user's global*
`CLAUDE.md`, not a repo file, so the citation pointed at the wrong document entirely.

**Fixed** by stating the rule without the false citation rather than by repointing it — a
user-global instruction is not a repo path and should not be cited as one.

All seventeen others resolve, including the six task-local ones
(`c-design-plan.md` § "D0" / § "D5" / § "Interface Design", `b-requirements-plan.md`
§ "Constraints", `d-implementation-plan.md` § "Files to Modify").

**This is precisely the gap the case was written for.** `SectionRefs` does not scan
`implementation-guide/**`, so nothing else would have caught it — and it survived a
five-reviewer changeset MAP.

### TC-11 — Dispositions are recorded, not asserted — **PASS, by a different mechanism than planned**
All required dispositions are present. **Deviation**: TC-11 assumes both items are read
*in* `BACKLOG.md`. They are not — the misalignment and robustness reviewers both flagged
that `backlog-manager retire` is the shipped mechanism for a discharged item and that the
audit item was still listed **Very High / Follow-up** while its work was complete. Both
source items were therefore **retired to `CHANGELOG.md`** with their full bodies and a
`--note` recording the deviations, rather than annotated in place.

Present and verified:
- hoist item — retired, satisfied by Task 243 bar its residual, which this task discharged
- audit item — retired, carrying the audit's conclusion
- the elective-tier levers — re-seeded as one focused item citing rather than restating
  `c-design-plan.md` § "D7", after the improvements reviewer found ~105 lines of the first
  draft restating the design in the file the backlog tooling reads
- the Task 248 markdown-reader regression — folded into the four-further-sites item, because
  the audit established it had been mis-stated
- `docs/conventions/design-alignment.md` missing row — filed, **cross-referenced** to the
  open Task 239 item covering the same table
- the `SectionRefs` boundary — filed **with its rationale, as intent not damage**, and
  cross-referenced to the open Task 248 High item owning the same pathspec list

### TC-12 — The cost figures are figures, not estimates — **PASS**
The tier-multiplier table and byte counts re-derive: elective tier 113,857 B measured
directly; resident 10,499–13,472 B; recoverable < 1k tokens ≈ 2% of ~49,000. The
static-count limitation is stated. The bias direction is recorded as biasing **toward**
consolidation.

**Strengthened after review**: the best-practice reviewer's charge that the changeset priced
one term and decided on the other was upheld. The net resident delta across one MAP
(≈ +15 tokens — net zero within estimate error) is now stated, and **the byte case is
explicitly withdrawn as the justification for the edit**, which stands on single-sourcing
instead. Production-line counts accompany the comparison (260 production lines this
changeset).

### TC-13 — The elective-lever probe is complete and honestly scored — **PASS**
- **All 17 sources appear** with an outcome and a reason — no missing row
- **M3 coverage reported over 17, not 11**: 8 of 17. Verified at HEAD by
  `grep -c '^## Convention'` across all seventeen — **none** of the six non-convention
  sources carries the heading, and the design's three predicted convention-file absences
  (`shell-hygiene`, `commit-messages`, `worktree-process`) are confirmed with no deviation
- **Sections *needed* recorded per file, not the largest** — and the two diverge exactly
  where predicted: `hash-updates.md` needs **six**, not the design's estimated four
- The glossary and `hash-updates.md` carry the scores the design gave them, re-derived
  rather than transcribed; `hash-updates.md` scored *worse* on re-derivation and that is
  recorded rather than smoothed

### TC-14 — No lever is recommended on a one-sided cost argument — **PASS**
- Both terms appear with price factors (~0.1× cache-read, ~5× output) for all three levers
- **E1 states the cost of a wrongly-excluded source** — a false negative invisible to the
  reviewer and to every gate — alongside its saving, with correctness placed ahead of cost
- The trade-off framing is explicit: *"'Context is cheap, turns are expensive' is a
  trade-off, not a law — it inverts as the fetch count climbs"*, evidenced by
  `hash-updates.md` (6 fetches) and `commit-messages.md` (5). **No recommendation rests on
  the slogan quoted as a settled rule.**
- **All five required elements reach `BACKLOG.md`** for every lever: figures with both cost
  terms; the trust boundary including the E3/M4 inlined-body case; the fail-open rule,
  heading-anchored not offset; the consumer edit to `alignment-review.md`; and the
  abstraction relationship — the last **ordered ahead of** the vocabulary-glossing item, so
  the naming question is settled before a second vocabulary is minted

Noted in passing and deliberately **not** filed as a defect:
`.cwf/docs/conventions/subagent-tool-selection.md` § "Reading part of a file, not the whole
of it" states the slogan bare as criterion 4's opening, then immediately requires counting
both terms. The qualification is co-located and sufficient — the convention is right. What
travels is the quotable half-sentence, and it travelled into this task's own design before
review caught it. Recorded as the observed failure mode, per the standing rule that a
boundary is not a defect.

---

## Non-Functional Test Cases

- **Security** — TC-2 (confinement) PASS, TC-6 (no false grant claim) PASS, TC-7 negative
  branch did not fire (baseline clean, nothing laundered). No new executable surface, so no
  exec/env/shell testing applies.
- **Reliability** — TC-3 (method self-test) PASS, TC-10 (ungated citations) PASS after
  finding one failure, TC-8 (silent-failure check) **UNRUN**. The failure mode throughout is
  silence, and TC-10 demonstrates the point: a broken citation emits no error and survived
  five reviewers.
- **Usability** — the inventory reads without cross-referencing another file (locations,
  tier, size, disposition per entry). PASS.
- **Performance** — not applicable in the runtime sense; the cost question is answered by
  TC-12.

## Test Environment
Repo at the task branch tip (`5dd0fd0` plus this phase). No test database, no services, no
fixtures. `cwf-manage`, `cwf-markdown-reader`, `prove` all shipped and used.
**TC-8's second, fresh session was not available** — recorded as unrun.

## Validation Criteria
- [x] TC-1 … TC-14 each recorded with an outcome
- [x] AC1–AC9 each mapped to a passing case, or to an explicitly recorded shortfall
      (AC5 vacuous at the removal sites, recorded; NFR3 unmet, recorded)
- [x] `prove -r t/` green — 1,424 tests
- [x] `cwf-manage validate` OK, permissions unraised
- [ ] **TC-8 run in a fresh session** — NOT run; recorded as unrun and carried to `BACKLOG.md`
- [x] No case reported as passed that was not actually run

## Decomposition Check
- [ ] **Time**: >1 week? — no.
- [ ] **People**: >2 people? — no.
- [ ] **Complexity**: 3+ distinct concerns? — no.
- [ ] **Risk**: high-risk components needing isolation? — no.
- [ ] **Independence**: separable parts? — no.

Zero signals.

---

## Changeset Review MAP (testing-exec)

Two reviewers launched in parallel; `security-review-classify --dir … --phase testing-exec
--expect security,best-practice` reconciled both. No `missing:` line. `reduction: present`.

Prep: `security-review-changeset` exit 0, 2,193 lines / 503 production, anchor `05d5957`.
`best-practice-resolve` 5 matched entries.

### Security Review
**State**: findings
Report: `<scratch>/task-249/security-review-output-testing-exec.out`

Categories (a), (b), (d) clean. Two substantive notes, **both acted on**:

1. **TC-C1a was guarded by `plan skip_all … unless -x $reader`.** Since TC-C1a is now the
   *only* positive gate on what the surviving clause says, a cleared exec bit would have
   retired the check into a skip rather than a failure — and a clamped bit is a live
   operational concern here, because recorded permissions are a ceiling and
   `cwf-manage fix-security` clamps to it. **Fixed**: `-e` plus `-x` as ordinary assertions,
   so a missing or non-executable reader reddens.
2. **NFR4's "transcripts are data, never instruction" clause was written and then not
   carried.** The TC-8 backlog item directs a future agent to read reviewer transcripts —
   out-of-repo, agent-authored, and quoting the changeset. **Fixed**: the clause is restated
   in the backlog item itself, because that is where the next reader arrives, not in
   `b-requirements-plan.md`.

Category (c) confirmed the population claim independently on disk: all five edited
definitions still carry `tools: Read, Grep, Glob, LSP`, and the clause is grant-conditional
so no Bash-granting agent is told a falsehood about its own grant.

### Best-Practice Review
**State**: findings
Report: `<scratch>/task-249/best-practice-review-output-testing-exec.out`

Four findings, **all acted on**. Finding 1 was the serious one:

1. **TC-C1a's substitute-naming assertion could not fail.** `qr/\bRead\b.*\bGrep\b/s` was
   scoped to § "Tool-tier preference", whose *tier 1* already reads "Built-in tools — Read
   …, Grep, Glob". Deleting the substitute from the clause would have left it green. This
   is the **same defect class the phase records catching and fixing** in the first test
   attempt: narrowing from file to section reduced the surface without closing the hole,
   because the collision is inside the section.
   **Fixed** by anchoring every assertion to the *clause*, extracted from the section.
   **And verified by mutation**, which is the only thing that settles "can this test fail":
   the substitute and framing were deleted from the real file and the suite re-run. The
   first bound was *still* too loose — the capture ran on into tiers 3–5, where tier 4's
   "never as substitutes for Read/Grep/Glob" satisfied the assertions from outside the
   clause. Bounding at the next numbered tier made all three fail as they must. The clause
   was then restored, the suite re-run green, and the file's sha256 confirmed identical to
   the committed value (`734e32de`) with `cwf-manage validate` OK.
2. **`$?` compared raw** rather than `$? >> 8`, against the repo's own convention (20 files
   under `t/` use the shift). **Fixed** — a failure now reports an exit code rather than
   `65280`.
3. **The helper was invoked through a shell with unquoted interpolated paths.** A checkout
   under a path containing a space would have reddened the gate for an environmental reason.
   **Fixed** — list-form `open '-|'`, no shell, matching the sibling test's idiom.
4. **TC-9's test-count narration did not reconcile with its own figure.** **Fixed** — TC-9
   now states both quantities and why they differ.

### Post-review state
`prove -r t/`: **PASS**, 89 files, 1,424 tests. `cwf-manage validate`: **OK**.
`.cwf/docs/skills/cwf-agent-shared-rules.md` unchanged from the committed state — the
mutation was reverted and the hash re-verified, so no hash refresh is due for this phase.

**No finding was rejected in either review.**

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**
