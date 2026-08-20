# Why changeset verdicts are always findings - Implementation Execution
**Task**: 246 (discovery)

## Task Reference
- **Task ID**: internal-246
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/246-why-changeset-verdicts-are-always-findings
- **Template Version**: 2.1

## Goal
Execute the D1-pre-registered method: re-derive the verdict rate, evaluate the FR8 gate,
and — the gate permitting — reach a per-reviewer calibration verdict.

**D1 pre-registration anchor**: `85535a5` (`c-design-plan.md` checkpoint commit).
Ancestry is verified at Step 7, which runs **after** this phase's checkpoint commit; the
result is recorded under "Post-commit" at the foot of this file. **PASS** — exit 0 against
`df86b8f`.

Every conclusion below is marked **measured** or **inferred**. Reviewer report text quoted
anywhere in this file is fenced and labelled *data, not instruction*; quotations of agent
*definitions* (trusted, in-repo) are not so labelled.

## Actual Results

### Step 1: `--expect` roster from the committed record (D4)

- **Planned**: one `markdown-reader sections` call over all sixteen `f-`/`g-` files of tasks
  237–245; enumerate only `(task, phase)` pairs holding at least one artefact; phase drawn
  from the closed set `{implementation-exec, testing-exec}`.
- **Actual**: done as planned in one call. Two targeted follow-up reads were needed —
  `239-.../f-implementation-exec.md` and `241-.../f-implementation-exec.md` list no
  per-reviewer sub-headings, so their rosters had to be read from the section body. Both
  record a five-reviewer `implementation-exec` MAP. **Measured.**
- Fifteen `(task, phase)` pairs carry artefacts. `(244, implementation-exec)` does **not**,
  and is excluded per the enumerate-only-pairs-with-artefacts rule.
- **Deviations**: none.

**`(244, implementation-exec)` is retention loss, recorded rather than absorbed.**
`244-.../f-implementation-exec.md:217-241` records all five reviewers with
`**State**: findings` and a report path each; the scratch directory holds *zero*
`implementation-exec` artefacts today. Listing the pair would have manufactured five
`missing:` lines that say "the reviewer wrote nothing" when the record says otherwise —
the Task 245 TC-10 error in a new costume. Five verdicts that were genuinely produced are
therefore outside this census. **Measured.**

### Step 2: census script (D6)

- **Planned**: committed `0644` at `implementation-guide/246-.../verdict-census.sh`, copied
  to the scratch leaf, `chmod +x` there, run from there.
- **Actual**: as planned. Ran clean first time; `verdict-census.err` is **empty** — no
  symlinked or unopenable task directory, so no all-`missing:` directory is ambiguous
  between "reviewers wrote nothing" and "directory unreadable". **Measured.**
- **Deviations**: the plan predicted `reduction:` would fire "for `task-241` and
  `task-244`". It fires on **every one of the fifteen pairs** — twelve `absent`, three
  `present`. `security-review-classify:379` prints the line unless the state is
  `no-changeset`, i.e. unless no changeset artefact exists at all. The prediction was wrong;
  the `kind` column handled it regardless, which is the whole reason that column exists.

Generated artefacts: `verdict-census.tsv` and `verdict-census.err` (empty). Per-artefact rows
live in the TSV, not in this record (NFR1). The script was revised after the Step 8 review —
see "Applied from the changeset reviewers" — and the census re-run; the verdict tally is
byte-identical across both versions, and re-running the revised script over an unchanged
namespace reproduces the TSV byte-for-byte.

### Step 3: FR1 re-derivation and the FR8 gate

**Frame reconciliation (TC-6, both directions).** Achieved counts, carried as `kind=frame`
rows in the TSV, equal D1.6's frozen frame
**exactly** — `237:7, 239:7, 240:7, 241:3, 242:7, 243:7, 244:2, 245:7 = 47`. Zero drift in
either direction between the c-phase measurement and this one. Stated rather than passed
over in silence, per TC-6. **Measured.**

**Task 246's own rows, named separately.** `task-246` holds fifteen artefacts — three
plan-review MAPs of five. All are `design`, `requirements` and `implementation` phases, so
the closed phase set excludes them by construction; none entered the census. They are
nonetheless data on this task's own question, and are reported under "The reviewer set
reviewing this task" below. `task-99999` holds no artefacts and never entered the triple
list. **Measured.**

**Verdict tally over 47 `kind=verdict` rows:**

| | `findings` | `error` | `no findings` | total |
|---|---|---|---|---|
| post-239 (240–245) | 29 | 4 | **0** | 33 |
| pre-239 (237, 239) | 13 | 1 | **0** | 14 |
| **all** | **42** | **5** | **0** | **47** |

Metadata rows, excluded from every denominator: 4 `kind=missing` (all
`241/implementation-exec` — `best-practice`, `improvements`, `misalignment`, `robustness`),
15 `kind=reduction` (12 `absent`, 3 `present`), 15 `kind=frame`, and **0** `kind=unknown`.
The last is the closed-set check added after review: every classifier line matched a rostered
reviewer with a canonical token, or one of the two known metadata keys.

**TC-9a — the contrast class is confirmed absent, measured, not assumed.** Filtering
`kind=verdict, token=no findings` over the whole live corpus returns **zero rows**. The
c-phase prediction that tasks 233 and 234 held all twelve and that both are evicted is
borne out: there is no surviving `no findings` verdict anywhere in the namespace.
**Measured.**

**The five `error` rows are not reviewer verdicts.** All five —
`239/implementation-exec`, `240/testing-exec`, `241/implementation-exec`,
`241/testing-exec`, `242/implementation-exec`, every one `security` — are byte-identical,
sha256 `a1b2371fac5b9bf9b72fb91438d330b652f33ca3ea5d1171643c956d23dce934`, 91 bytes.
Verified by `sha256sum` **this phase**, not carried over on citation. The
`241/implementation-exec.out.tampered` sibling carries the same hash. The classifier
returned `error` on each because none contains a `cwf-review` block — fail-closed working.
No security review produced `error` as a considered disposition. **Measured.**

**Provenance is already established and this task adds nothing to it.** An earlier draft of
this section presented Task 245's "planted test fixtures" account and Task 241's "origin is
not established" account as an unreconciled conflict, and raised a `BACKLOG.md` entry to
reconcile them. That was wrong, and the entry is withdrawn — found by the improvements
reviewer at Step 8. `BACKLOG.md:4000-4022` carries an **ATTRIBUTION ESTABLISHED — Task 243**
section that settles it with a measured mechanism: the test helper `run_hook` defaulted its
`$cwd` to the harness cwd, the hook derived its scratch path via `find_git_root()`, and a
`prove` run with a live run marker therefore captured the fixture over the real report —
three capture attempts in one run, 55 → 58 log lines, 55 → 55 after the fix. That also
accounts for the pre-emptive 19:22 write Task 241 called decisive: the file was never a
reviewer's. `241-.../g-testing-exec.md:228-254` still reads as unresolved because task files
are not amended retroactively, which is the normal archaeological shape and not a defect; a
cross-reference is appended to the existing entry instead.

The five are therefore excluded from the calibration denominator. On live verdict rows the
rate is **42/42 = 100% `findings`, in both strata**.

**FR8 gate: does not fire.** The gate is on the rate among the 33 surviving post-239 rows,
not the denominator. Zero `no findings` rows; the four post-239 `error` rows are the planted
artefacts above and change no picture. The denominator delta against Task 245's 28/21/12 is
recorded as **retention loss** and, per the owner-directed re-baseline at `c882113`, is
expected and does not stop the task. Steps 4–6 proceed. **Measured.**

**One result the re-baseline did not anticipate, and it matters.** The pre-239 stratum is
*also* 100% `findings` — 13/13. Task 245's post-239 framing rested on a contrast class that
no longer exists, and among survivors there is no pre/post difference to explain. The
question "why are **post-239** verdicts always findings" is, on the live corpus, the
question "why are **all** verdicts always findings". **Measured.**

### Step 4: acceptance census (D1.2)

Review sections of tasks 240–245 read; one row per review block written to
`acceptance-census.tsv` (49 rows). Task 243's two passes are distinct rows; its
`**State**: deferred` block is excluded, not being a review verdict. Aggregates only below,
per NFR1.

| reviewer | decidable blocks | findings stated | applied | rate | `not stated` blocks |
|---|---|---|---|---|---|
| security | 13 | 43 | 43 | 100.0% | 1 |
| best-practice | 12 | 56 | 52 | 92.9% | 2 |
| misalignment | 6 | 20 | 19 | 95.0% | 1 |
| improvements | 5 | 17 | 16 | 94.1% | 2 |
| robustness | 5 | 24 | 24 | 100.0% | 2 |

`not stated` (**8** blocks — 5 in `244-.../f-implementation-exec.md`, 1 in
`244-.../g-testing-exec.md`, 2 in `243-.../f-implementation-exec.md` pass 2) is its own
category and appears in **no** denominator. An earlier draft of this line said "9 blocks, 8 of
them" and contradicted both the table above it and `acceptance-census.tsv`; corrected after the
robustness reviewer caught it at Step 8. Task 244's f-file attributes fixes to reviewers by
name but states no
per-reviewer total, so any total would be invented — which NFR5 forbids. **Measured.**

**Operationalisation of "applied", stated because D1.2 does not fully pin it.** A finding is
counted applied when the record accepts it and acts — fixes it, books it to `BACKLOG.md`, or
records it as a correction. It is counted not-applied only where the record **declines** it:
premise refuted, trade-off weighed the other way, or the proposed change explicitly not
made. Four such declines exist across 240–245. Reading "applied" as *fixed in this phase*
instead would lower every rate but move no reviewer across the ⅔ band, so the choice is not
load-bearing. Stated anyway, because a judgement made after seeing the data is exactly what
FR2 exists to make visible. **Inferred (the classification rule); measured (the counts).**

**D1.3 coverage floor**: every reviewer clears it. `improvements` and `robustness` sit
**exactly at** the floor of 5 decidable rows — passing, but with the least margin, and their
rates should be read accordingly.

**D1.2 verdict**: all five reviewers ≥ ⅔. Corroborates **thorough** for all five.

### Step 5: contract comparison (D1.1 — primary)

Each reviewer judged against the clean condition its own definition states. Per
`c-design-plan.md`'s stability attestation the conditions are unchanged across the whole
window, so one quotation per reviewer serves every row; no per-row version resolution.

| reviewer | stated `no findings` condition | D1.1 verdict |
|---|---|---|
| security | `.claude/agents/cwf-security-reviewer-changeset.md:47` — "the diff is clean" | thorough |
| best-practice | `.claude/agents/cwf-best-practice-reviewer-changeset.md:53` — "consistent with the applicable best practices" | thorough |
| improvements | `.claude/agents/cwf-improvements-reviewer-changeset.md:48-49` — "reuses what exists and adds no avoidable new code" | thorough |
| robustness | `.claude/agents/cwf-robustness-reviewer-changeset.md:52` — "handles its errors and edge cases soundly" | thorough |
| misalignment | `.claude/agents/cwf-misalignment-reviewer-changeset.md:57-58` — "matches existing conventions and reuses the project's abstractions" | thorough |

The findings bear on the conditions, and in several cases decisively. Security found a live
wrongly-omit vector in `git log --name-only` on merge commits and built the fixture to
confirm it (`244-.../f-implementation-exec.md:245-256`); a balanced-JSON injection through a
`**Status**:` line yielding well-formed JSON and a fabricated `workflow_files` entry
(`242-.../g-testing-exec.md:254-263`); and the verdict-forgery chain composing last-block-wins
with the `implementation-guide/**` exclusion (`243-.../g-testing-exec.md:388-399`).
Robustness found `PLUGIN_MAX` failing the whole hook **open**
(`241-.../f-implementation-exec.md`, R2). None of these is a reviewer reaching for something
to say.

**D1.1 verdict: thorough, all five. No reviewer is under-calibrated.** D1.1 and D1.2 agree,
so D1.1's precedence is not exercised. **Measured** against quoted source lines.

**D1.4's refutation condition is met in full**: every reviewer's findings bear on its stated
clean condition **and** per-reviewer acceptance is ≥ ⅔. The pre-registered consequence is
binding — the answer is *"thorough, and the read rule needs a different remedy"*, and this
task **recommends no reviewer change**.

### Step 6: disposition (FR9)

**Why the rate is 100%, structurally.** The clean conditions are stated over "the
changeset", and a CwF exec changeset is mostly the task's own prose. Task 242 measured its
`testing-exec` changeset at 2,155 lines across 11 files of which **271 were production** —
~87% prose about the change (`242-.../g-testing-exec.md:310-316`). A reviewer with a
flawless diff in front of it still has that 87% to assess, and citation form, glossary
coverage and record accuracy are all in scope of the conditions quoted above. `no findings`
is reachable in principle and vanishingly rare in practice, because it requires *both*
halves to be clean at once. **Inferred**, from measured line counts and quoted conditions.

**This phase's own changeset reproduces the ratio, more sharply.**
`security-review-changeset --wf-step=implementation-exec` reported *"14 files, 1283 lines
(83 production), anchor=63b3bc1, includes uncommitted, reduced 3 wf files"* — **6.5%
production**, and that is *after* Task 244's reduction removed three already-reviewed wf
files. Task 242's 87% was not a high-water mark. **Measured, this phase.**

**And the obvious remedy was already tried.** Task 244 shipped changeset reduction to stop
re-serving already-reviewed wf files. The census dates it precisely: `reduction: present`
first appears at `244/testing-exec` and holds for both `245` phases — 9 verdict rows. All
nine are `findings`. Reduction landed and **the rate did not move**. That is the strongest
single argument that the answer is not "trim the input". **Measured.**

**Dispositions.**

1. **No reviewer change** — D1.4's pre-registered consequence, binding. "No change
   warranted" is the weighed outcome here, not a default: the alternative considered was
   raising each reviewer's finding threshold, which would suppress exactly the class of
   finding Step 5 shows is landing (a live merge-commit omission, an injection, a fail-open
   guard). Rejected.
2. **The verdict carries no information, and that is the real defect** — but it belongs to
   the *verdict shape*, not to the reviewers. Backlog entry raised.
3. **`(244, implementation-exec)`'s five verdicts are unrecoverable from the namespace.**
   Recorded above; no follow-up — the committed record preserves them, which is the
   retention path that worked.

**`BACKLOG.md` this phase**: one entry raised (Medium, "Changeset review verdicts carry no
information: 42 of 42 are findings"); one raised and then **withdrawn** at Step 8 as a
duplicate of an already-answered entry; one cross-reference line appended to that existing
entry.

### Step 7: FR2 ancestry verification

Runs **after** the checkpoint commit; result recorded under "Post-commit" at the foot of this
file.

## The reviewer set reviewing this task

Reported because it is data on the question, generated by asking it. Task 246's three
plan-review MAPs (requirements, design, implementation) each returned **5 of 5 `findings`** —
fifteen more `findings` verdicts, zero clean. These are plan-family phases and are outside
the changeset corpus by the closed phase set, so they are named here and counted nowhere.
Consistent with Step 6's structural account: a plan-review MAP reads nothing *but* prose.
**Measured.**

## Deviations from plan

1. **`reduction:` frequency mispredicted** — see Step 2. Corrected against
   `security-review-classify:379`.
2. **Two extra targeted reads at Step 1** — planned as a contingency ("targeted follow-up
   read only where a `**State**: capture-absent` line must be recovered"); used for a
   different reason (files with no per-reviewer sub-headings). Within the step's intent,
   recorded because the trigger differed.
3. **No deviation on Steps 4–6**: the FR8 gate did not fire, so the conditional steps ran.
   `d-implementation-plan.md` § Scope Completion's pre-registered stop was not invoked.
4. **D4's roster mechanism was not implemented as designed** — recorded here because the
   misalignment reviewer was right that it was missing. `c-design-plan.md` D4 decided the
   roster comes from each committed exec file's recorded reviewer sections and *not* from a
   fixed canonical list. Step 1 did derive them that way and measured them uniform — five for
   every `implementation-exec` pair, two for every `testing-exec` pair — and the script then
   encodes that result as two literals rather than fifteen. The values are what D4's method
   produced; the mechanism is the one D4 rejected. The cost is that a sixth reviewer would
   leave this census silently under-counting, so the literal now names
   `.cwf/lib/CWF/Common.pm:302` as the canonical roster to grep before widening.

## Blockers Encountered

None. `prove -r t/` is **inherited red** from Task 245 and is the `g` phase's to report —
not a blocker on this phase and not this task's regression.

## Deferral Check
- [x] All steps from `d-implementation-plan.md` executed, Step 7 included — verified post-commit
      against `df86b8f`, exit 0, recorded under "Post-commit"
- [x] All success criteria from `a-task-plan.md` met that this phase can meet
- [x] All requirements from `b-requirements-plan.md` addressed — FR1, FR2, FR8, FR9 here;
      the AC set is `g`'s to validate
- [x] All design guidance in `c-design-plan.md` followed; D1.1–D1.6 applied as pre-registered
- [x] No planned work deferred without owner approval

## Changeset Reviews

Five reviewers launched in one parallel MAP against
`security-review-changeset-implementation-exec.out` (1283 lines, 83 production, reduced 3 wf
files). Verdicts taken from disk by
`security-review-classify --dir <scratch> --phase implementation-exec --expect best-practice,improvements,misalignment,robustness,security`.
Zero `missing:` lines; `reduction: present`.

| section | State | report |
|---|---|---|
| `## Security Review` | findings | `<scratch>/task-246/security-review-output-implementation-exec.out` |
| `## Best-Practice Review` | findings | `<scratch>/task-246/best-practice-review-output-implementation-exec.out` |
| `## Improvements Review` | findings | `<scratch>/task-246/improvements-review-output-implementation-exec.out` |
| `## Robustness Review` | findings | `<scratch>/task-246/robustness-review-output-implementation-exec.out` |
| `## Misalignment Review` | findings | `<scratch>/task-246/misalignment-review-output-implementation-exec.out` |

**Five of five `findings`, zero clean — on the phase that measured why that always happens.**
Recorded as data, not as irony: it is the sixteenth consecutive all-`findings` MAP this task
has either counted or generated, and the reviewers earned it. Two findings corrected numbers
in this file and one withdrew a `BACKLOG.md` entry I should not have raised.

### Applied from the changeset reviewers

**Record corrections** — each was a defect in this file, and each is corrected in place above
rather than only listed here:

- **The `not stated` count was wrong in value and attribution** (robustness 4). "9 blocks, 8
  of them Task 244's f-file" contradicted both `acceptance-census.tsv` and the table directly
  above it. It is 8 blocks, 5 from that file. D1.2 requires this category be reported and
  excluded, which makes its count load-bearing for auditing the acceptance figures.
- **The FR2 gate had no landing site** (robustness 3). Step 7 pointed at a "Post-commit"
  section that did not exist, the header asserted ancestry "verified" in the past tense before
  the step that verifies it, and the Deferral Check ticked it. The section now exists and is
  explicitly empty until Step 7 runs.
- **A withdrawn `BACKLOG.md` entry** (improvements 1). See Step 3. The reviewer found the
  attribution already established at `BACKLOG.md:4000-4022` by Task 243, with a measured
  mechanism that answers the pre-emptive write specifically. I verified that section before
  withdrawing. Its point that a historical phase record reading as unresolved is the normal
  archaeological shape — not two records in conflict — is correct and is the better frame.
- **`Identified in` held the weaker copy of the fact** (misalignment 5). The metadata field
  was bare while the locator sat in body prose, against the corpus convention. Field now
  carries the file; the trailing prose line is gone.

**Script changes** — three reviewers converged on the same class, that the consumer inverts the
classifier's fail-closed posture at the last hop:

- **The `*)` catch-all was fail-open on the denominator** (security 1, robustness 1,
  independently). `security-review-classify:322` derives the reviewer name from an
  unconstrained `(.+)` on the filename; the `[a-z-]+` restriction applies to `--expect`, not to
  discovered names. Anything unrecognised became a `verdict` row and incremented the count. Now
  the key is matched against the roster the script itself passed and the token against the
  three canonical values; anything else becomes a visible `kind=unknown` row that enters no
  denominator. The live run produces **zero** such rows — stated as a measured result, not
  assumed. Both reviewers reached for the same evidence that the vocabulary grows: Task 244
  added `reduction:` after the SKILLs documented two shapes, and this task's own plan
  mispredicted it.
- **Skipped pairs vanished from the frame** (security 3, robustness 2, improvements 3). Both
  skip paths returned before writing a count row, so a skipped directory produced a
  well-formed-looking census with a quietly smaller denominator. Worse, the `[ ! -d ]` guard
  suppressed the classifier's own reconciliation — it prints `missing:` for every expected
  reviewer on an unopenable directory, precisely because that is the input where silence is
  most dangerous. The `-d` guard is **removed** so those rows come through; the `-L` guard
  stays, because `opendir()` does follow symlinks, and it now emits an explicit `unknown` row
  plus a zero `frame` row instead of returning silently.
- **`verdict-census.counts` deleted** (improvements 2). Every row was derivable from the TSV,
  and `c-design-plan.md` § Interface had specified frame rows *inside* the TSV in the first
  place. Now `kind=frame` rows, reusing the column the script already had. One fewer committed
  artefact that can drift out of step with what it summarises.
- **The temp file left the tracked tree** (misalignment 4). `$TASKDIR/.census-tmp` would have
  survived a `set -eu` abort as a stray dotfile in a tracked directory. Moved to this task's
  scratch leaf, and every create is now preceded by `rm -f` — which removes a pre-planted
  symlink rather than following it, and unlike an `-L` test is not check-then-use (security 2).
- **The repo root is derived, not hardcoded** (misalignment 2). `git rev-parse --show-toplevel`
  replaces `/home/matt/repo/coding-with-files`. The reviewer's asymmetry argument is right and
  is now in the script's header: `tmp-paths.md` sanctions an agent-facing literal *scratch*
  path and that rationale does not extend to the repo root, which has a prompt-free derivation.
  The scratch literal stays.

Re-running the revised script reproduced the verdict tally exactly — 42 `findings`, 5 `error`,
0 `no findings`, 4 `missing`, 15 `reduction` — and a second run is byte-identical (TC-2).
No conclusion in this file rests on the version the reviewers read.

### Accepted, not actioned

- **`c-design-plan.md` § Interface cites an absolute path** (misalignment 3), against
  `docs/conventions/cross-doc-references.md`, which reserves that form for external
  references. The finding is correct. It is **not** fixed, for one reason: `c-design-plan.md`
  is the FR2 pre-registration anchor at `85535a5`, and this task's whole calibration verdict
  rests on that commit preceding every gated figure. Editing the anchor to fix a citation form
  would trade the ordering guarantee for a style repair. Recorded for whoever next touches
  that file for a substantive reason.
- **The committed script is outside `.cwf/security/script-hashes.json`** (security 2, closing
  note). `cwf-manage validate` is allowlist-based, so nothing detects a later edit to it. This
  is the intended siting — `d-implementation-plan.md` chose committed-`0644`-plus-scratch-copy
  precisely so a tracked `0755` file under `implementation-guide/` would not be
  tracked-but-unverified. It matters only if someone re-runs the script, which is why the
  reproduction path is stated in its header.

## Post-commit

### Step 7: FR2 ancestry verification

**PASS.** Run on the task branch immediately after the f checkpoint commit `df86b8f`:

```
git merge-base --is-ancestor 85535a5 HEAD   → exit 0
git rev-parse 85535a5^{commit}              → 85535a5b1f36a503f85187dbb6541c8e7b88071c
```

**Exit 0**, so the distinction the plan required is discharged in the passing direction:
neither exit 1 (not an ancestor — an FR2 sequencing violation) nor exit ≥ 2 (object does not
resolve — an anchor-integrity failure). The anchor resolves to a commit object and is in
`HEAD`'s history.

**The non-rewrite property is entailed, not separately checked.** A rewritten anchor would
carry a different sha and would not be reachable from `HEAD`; the check passing is the
verification. **Measured.**

The checkpoints branch is created at the task-branch tip with no cherry-pick, so shas are
preserved and this assertion transfers by construction. It could not have been run "on the
checkpoints branch" beforehand, because that branch does not yet exist.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 246
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **The 100% rate is structural.** Clean conditions are stated over "the changeset", and a
  CwF exec changeset is mostly the task's own prose — this phase measured **83 production
  lines of 1,283 (6.5%)**, *after* Task 244's reduction. `no findings` needs both halves
  clean at once.
- **The obvious remedy was already tried and did not work.** Reduction landed at
  `244/testing-exec`; nine verdict rows since, all nine `findings`. "Trim the input" is
  refuted by the record, not by argument.
- **The premise did not survive re-derivation.** Pre-239 is 13/13 `findings` too, so the
  post-239 framing rested entirely on evicted directories. Milestone 1 existed for exactly
  this and was not ceremony.
- **Excluding rows from a denominator demands verifying them this phase.** The five `error`
  rows were sha256-verified here rather than excluded on Task 245's citation; exclusion on
  an unchecked citation would have been circular.
- **Two reviewers independently found the same fail-open catch-all.** Convergence across a
  blind MAP is the signal the parallel shape produces, and it fired on the one defect that
  would have silently inflated the denominator the conclusion rests on.
- **A finding must be read before it is rejected — and this cut both ways.** One of my own
  `BACKLOG.md` entries was withdrawn after reading `BACKLOG.md:4000-4022`; one reviewer
  finding was accepted only after reading `cwf-agent-shared-rules.md:72-77`.
- **Seven of the findings across both exec MAPs were factual errors in my own records.**
  The reviewer set demonstrated, on the task measuring its calibration, the thoroughness
  that task concluded it has.
