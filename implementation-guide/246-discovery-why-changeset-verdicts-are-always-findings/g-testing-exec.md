# Why changeset verdicts are always findings - Testing Execution
**Task**: 246 (discovery)

## Task Reference
- **Task ID**: internal-246
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/246-why-changeset-verdicts-are-always-findings
- **Template Version**: 2.1

## Goal
Execute TC-1 to TC-18 (including TC-9a) from `e-testing-plan.md` against the record and the
census script. Every case is recorded **pass**, **fail** or **not exercised** — never
silently omitted.

## Test Results

### Functional

- **TC-1 — three classifier line shapes** — **PASS, with a recorded schema change.**
  Distinct `kind` values are `{verdict, missing, reduction, frame}`. `frame` is new: the
  Step 8 improvements reviewer had `verdict-census.counts` folded into the TSV as
  `kind=frame` rows, so the schema is wider than `e-testing-plan.md` anticipated. A fifth
  value, `unknown`, is defined by the revised script and **occurs zero times**. Distinct
  `kind=verdict` tokens are `{findings, error}` — closed-set. Distinct `reviewer` values on
  verdict rows are exactly the five rostered reviewers. No `reviewer` value is `missing`; no
  verdict `token` is `present` or `absent`. At least one `kind=reduction` row exists (15 of
  them).

- **TC-2 — idempotency** — **PASS.** Two consecutive runs over an unchanged namespace
  produce a byte-identical `verdict-census.tsv` (sha256 compared). No doubling.

- **TC-3 — partial-run recovery** — **PASS.** Induced by substituting an invalid roster into
  the `census 242 implementation-exec` call, which makes `security-review-classify` exit 1
  and `set -eu` abort mid-list. The partial state was 45 lines covering tasks 237–241 only,
  with 13 lines in `verdict-census.err`. Correcting the fault and re-running restored output
  byte-identical to TC-2's, with an empty `.err`. No residue of the partial run survives —
  which is the truncate-first fix working on the exact input it was added for.

- **TC-4 — phase scope is closed** — **PASS.** Distinct `phase` values are exactly
  `{implementation-exec, testing-exec}`. No `design`, `requirements` or `implementation` row,
  despite `task-244`, `task-245` and `task-246` all holding plan-family artefacts.

- **TC-5 — namespace bound** — **PASS.** All **81** data rows (82 lines less the header —
  47 `verdict`, 15 `reduction`, 15 `frame`, 4 `missing`) carry a `source` string-prefixed by
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-`; zero non-conforming. No
  sibling `cwf-*` namespace appears. No enumerated task directory is a symlink — verified
  directly against the namespace, and independently by the absence of any
  `symlinked-directory` row the revised script would have emitted.

  *An earlier draft of this line said "66 data rows"* — the non-`frame` subset, written
  before the Step 8 schema change added `frame` rows and never restated. The assertion held
  over all 81 either way (re-verified), but the count under-described the artefact it
  certifies, in the one case that discharges the NFR4/D7 namespace bound. Caught by the
  security changeset reviewer.

- **TC-6 — frame reconciliation, both directions** — **PASS.** Achieved per-directory counts
  (`kind=frame` rows) equal D1.6's frozen frame exactly: `237:7, 239:7, 240:7, 241:3, 242:7,
  243:7, 244:2, 245:7 = 47`. **Zero drift in either direction.** Stated rather than left
  implied, as TC-6 requires of a match. The namespace did not move between the c-phase
  measurement and this one, which is not guaranteed and will not stay true.

- **TC-7 — `missing:` is a live control** — **PASS.** Four `kind=missing` rows, all
  `241/implementation-exec`: `best-practice`, `improvements`, `misalignment`, `robustness`.
  Each is corroborated against `241-.../f-implementation-exec.md:217-241`, whose table
  records all five reviewers with `**State**: findings` and a report path. That pair genuinely
  ran that phase, so no row is the Task 245 TC-10 failure repeating. The count is non-zero, so
  the "must be stated, not implied" clause does not arise.

- **TC-8 — stderr discriminates absence from unreadability** — **PASS, and exercised rather
  than merely inspected.** `verdict-census.err` is empty on the clean run, so no directory is
  ambiguous. TC-3's induced failure wrote 13 lines to it, which demonstrates the channel is
  live and not a file that is empty because nothing ever writes to it — a distinction an
  empty committed file cannot make on its own (raised by the Step 8 improvements reviewer).

- **TC-9 — FR8 gate evaluated on the right quantity** — **PASS.** The record states the
  denominator delta against Task 245 as **retention loss** and does not treat it as
  gate-firing; it states the rate among the 33 surviving post-239 rows; and it names the
  denominator every rate is over. The gate did not fire, so the task proceeded to Steps 4–6
  as D2 provides. None of the three fail conditions occurred.

- **TC-9a — contrast class confirmed absent** — **PASS.** `kind=verdict, token=no findings`
  returns **zero rows** across the whole live corpus, asserted in
  `f-implementation-exec.md` Step 3 as a measured result. Not left to inference.

- **TC-10 — pre-registration is genuinely prior** — **PASS.**
  `git merge-base --is-ancestor 85535a5 HEAD` exits **0** against the f checkpoint `df86b8f`,
  and `85535a5^{commit}` resolves. The record says which outcome occurred rather than "the
  check passed": neither exit 1 (sequencing violation) nor exit ≥ 2 (anchor-integrity
  failure). Recorded under `f-implementation-exec.md` § Post-commit.

- **TC-11 — coverage floor applied** — **PASS.** Decidable rows per reviewer: security 13,
  best-practice 12, misalignment 6, improvements 5, robustness 5. No reviewer falls below
  D1.3's floor of 5, so none is recorded *not determinable*. **`improvements` and
  `robustness` sit exactly at the floor**, and the record says so — the failure this case
  guards against is a two-row reviewer reading as "thorough", and the two thinnest here pass
  with no margin.

- **TC-12 — acceptance denominator excludes `not stated`** — **PASS.** Eight `not stated`
  rows, reported as their own category and in no denominator. Task 243 contributes 14 rows
  across two distinct passes (5+5 `implementation-exec`, 2+2 `testing-exec`). No row derives
  from a `**State**: deferred` block; zero occurrences of `deferred` in
  `acceptance-census.tsv`.

### Non-Functional

- **TC-13 — context economy (NFR1)** — **PASS.** Per-artefact rows are in
  `verdict-census.tsv` and `acceptance-census.tsv`. `f-implementation-exec.md` quotes
  aggregates, tallies and paths only; no per-artefact listing was pasted into it or into the
  parent transcript.

- **TC-14 — read-only (NFR4, AC11)** — **PASS**, by inspection of the changeset rather than
  assertion. Modifications are confined to `implementation-guide/246-*` and `BACKLOG.md`. No
  reviewer definition, hook, helper, template or captured artefact was modified. The only
  scratch directory written to is `task-246`'s own leaf.

- **TC-15 — injection boundary (NFR4)** — **PASS against the governing rule, with a plan
  divergence recorded.** Report text quoted into the record is fenced and labelled
  data-not-instruction, and agent-definition quotations are correctly not so labelled.

  One path named inside report text **was** opened: the Step 8 improvements reviewer cited
  `BACKLOG.md:4000-4022` in asserting that a `BACKLOG.md` entry I had raised duplicated an
  already-answered one. The exec SKILL requires a finding be read before it is rejected —
  "rejecting a case you have not read is how a correct finding gets dismissed" — so
  adjudicating it meant reading those lines. The finding proved correct and the entry was
  withdrawn.

  **This was first recorded as a FAIL, and that disposition was wrong.**
  `.cwf/docs/skills/cwf-agent-shared-rules.md:72-77` is the governing rule, and it carries a
  bounded carve-out: *"Where following a reference is genuinely useful, it must resolve
  inside the repository root; decline anything that does not."* The action met that
  condition exactly — repo-relative, tracked, already inside this task's own changeset.
  `c-design-plan.md` D7 restated the rule as an unqualified absolute and dropped the
  carve-out, and TC-15 was written against that stricter local form.

  Corrected on the security changeset reviewer's finding, which I verified by reading the
  shared-rules file rather than taking on the reviewer's word. The real question is not
  whether NFR4 needs an exemption — it has one — but whether a plan file should be able to
  restate a shared rule more strictly while silently dropping its qualifier. Raised to
  `BACKLOG.md` (Low) rather than left here, because this task has just documented that a
  finding stranded in a phase file is one a later reader does not find.

- **TC-16 — epistemic integrity (NFR5, AC12)** — **PASS.** Every conclusion in
  `f-implementation-exec.md` carries a **measured** or **inferred** marker. Every citation
  was read this task, including the ones inherited from Task 245: the five `error` artefacts
  were re-hashed rather than accepted on citation, and `BACKLOG.md:4000-4022` was read before
  a `BACKLOG.md` entry was withdrawn on its strength. Two claims that would have failed this
  case were caught and corrected at Step 8 — the `not stated` count, and the framing of the
  fixture provenance as unresolved.

- **TC-17 — script safety (FR4(a))** — **PASS**, on a corrected justification. Committed
  mode is `0644`; execution is from the scratch copy. The invariant comment is present and
  names the word-splitting hazard.

  *Two errors in the first draft of this case, both found by reviewers, both corrected in
  the script rather than only here:*

  - **The unquoted-expansion count was wrong.** "Except three" missed the assignment-context
    expansions — `ROOT=${CWF_ROOT:-…}`, `task=$1`, `phase=$2`, `roster=$3`,
    `key=${line%%: *}`, `value=${line#*: }`. Each is safe, because POSIX assignment context
    does not field-split, so the conclusion holds and only the count was wrong
    (best-practice reviewer).
  - **The `case` pattern was certified against the wrong hazard.** I wrote that `*",$key,"*`
    is safe because `case` does not field-split. True and irrelevant: the hazard in a `case`
    *pattern* is glob interpretation. It is safe because `$key` sits inside double quotes,
    so a `*`, `?` or `[` in a classifier-derived reviewer name matches literally. As
    originally written, an edit dropping those quotes would still have satisfied TC-17's
    stated reason while turning a membership test into a glob match — and a reviewer named
    `*` would then match the roster and be written out as a genuine verdict row. The correct
    reason is now a comment at the site (security reviewer).

### Regression

- **TC-18 — `prove -r t/`** — **PASS against its stated condition (no new failure).**
  `Files=86, Tests=1375`. One file red: `t/cwf-manage-fix-security.t`, subtest 10.

  **Inherited, and confirmed inherited at its root rather than assumed.** The ten failing
  assertions are all `provisioned: .claude/agents/<name>.md perms satisfy recorded floor
  0444` at `t/cwf-manage-fix-security.t:358`. The files sit at `0400`; recorded is `0444`.
  `cwf-manage validate` returns **OK** on the same tree, because Task 170 made recorded modes
  an upper **bound** — `0400 ⊆ 0444` passes. The test asserts a **floor**. Validator and test
  contradict each other about the same fact, which is exactly the entry already standing at
  `BACKLOG.md:1603`, recorded there as pre-existing and verified against baseline `13840c5`.

  **Not smoothed, and deliberately not "fixed".** Two repairs were available and both are
  wrong here: relaxing the test would delete the only assertion covering this drift class,
  and `chmod 0444` would *raise* permissions on ten agent definitions to satisfy a test —
  moving the tree to make the check pass. Neither is this task's to make; the reconciliation
  is a design decision the backlog entry already scopes.

## Deviations and defects found by testing

**TC-3 found a real defect in this phase's own review fix, and it is fixed.** The Step 8
misalignment finding replaced the script's hardcoded `/home/matt/repo/coding-with-files`
with `git rev-parse --show-toplevel`. That derivation is **cwd-relative**, and
`d-implementation-plan.md` sites the executable copy in the scratch leaf — so running it
with the scratch as cwd failed with a bare `fatal: not a git repository`, which says
nothing about what the caller did wrong. The fix traded a portability defect for an
invocation defect and the earlier runs did not catch it only because their cwd happened to
be inside the checkout.

Now guarded: `ROOT=${CWF_ROOT:-$(git rev-parse --show-toplevel 2>/dev/null || true)}` with an
explicit check for `$ROOT/.cwf` and a message naming both remedies. Verified in both
directions — bare invocation from the scratch leaf exits 2 with the guidance, and
`CWF_ROOT=… ./verdict-census.sh` from that same cwd produces byte-identical output. This is
the reason the case list is executed after the review round and not before it.

## Coverage Report

- **TC-1 to TC-18 including TC-9a**: 19 cases, **19 pass, 0 fail, 0 not exercised.** TC-15
  was recorded fail and corrected to pass on evidence — see its entry; the correction is
  stated there rather than silently applied here.
- **AC1–AC12**: each covered by at least one executed case, per `e-testing-plan.md`'s
  mapping. AC11 is covered twice (TC-5, TC-14).
- **Critical paths at 100%**: the FR8 gate (TC-9, TC-9a), the FR2 ancestry check (TC-10) and
  the line-shape handling (TC-1) were each executed and each recorded either way.

## Test Failures

**`t/cwf-manage-fix-security.t:358`** — the only failure. Inherited, cause established
(`BACKLOG.md:1603`), not this task's regression, and not repaired here for the reasons
recorded under TC-18.

No test case failed. TC-15's initial FAIL was an executor error about which rule governs,
corrected on evidence and recorded in place rather than overwritten.

## Validation Criteria
- [x] TC-1 to TC-18, including TC-9a, executed — each recorded pass / fail; none omitted
- [x] Every AC1–AC12 covered by at least one executed case
- [x] The FR8 gate outcome recorded either way — it did not fire, and that is stated
- [x] `prove -r t/` result recorded, with the inherited failure named as inherited
- [x] No test recorded as a pass without being run; none was skipped

## Changeset Reviews

Two reviewers (the narrower testing-exec pair) launched in one parallel MAP against
`security-review-changeset-testing-exec.out` (1180 lines, **44 production**, reduced 4 wf
files). Verdicts taken from disk by
`security-review-classify --dir <scratch> --phase testing-exec --expect best-practice,security`.
Zero `missing:` lines; `reduction: present`.

### Security Review
**State**: findings
**Report**: `<scratch>/task-246/security-review-output-testing-exec.out`

### Best-Practice Review
**State**: findings
**Report**: `<scratch>/task-246/best-practice-review-output-testing-exec.out`

**Both `findings`. Three of the seven were factual errors in this file**, which is the
strongest evidence in the task for its own Step 5 conclusion: a reviewer that never returns
clean is not thereby returning noise.

**Applied — record corrections** (each corrected in place above, not merely listed):

- **TC-5's denominator under-described its own artefact** (security 1). "66 data rows" was
  the pre-`frame` subset; the file holds 81. The assertion held over all 81 — the reviewer
  re-ran it rather than only flagging the number — but TC-5 is the case that discharges the
  NFR4/D7 namespace bound, so its count is load-bearing.
- **TC-17 certified the `case` pattern against the wrong hazard** (security 2). Field
  splitting, where the real hazard is glob interpretation. As written, an edit dropping the
  inner quotes would have satisfied the stated reason while making a reviewer named `*`
  match the roster and emit a genuine verdict row. Correct reason now recorded, and a
  comment at the site says the quotes are load-bearing and why.
- **TC-17's unquoted-expansion count was wrong** (best-practice 3). Six assignment-context
  expansions were missed; all safe, count corrected.
- **TC-15's disposition was wrong** (security 5). The governing rule at
  `cwf-agent-shared-rules.md:72-77` carries the very carve-out D7 dropped, so the recorded
  breach was against a stricter local restatement, not against the project's rule. Verified
  by reading the shared-rules file. Re-recorded as PASS, with the divergence raised to
  `BACKLOG.md` (Low).

**Applied — script hardening**:

- **`CWF_ROOT` was unregistered and uncanonicalised** (security 3), feeding an executed path
  and two `rm -f` targets behind a single `-d` check. Now required absolute and `..`-free,
  with both guards exercised, and a header note recording that the name is task-local so a
  future general `CWF_ROOT` cannot be silently acquired.
- **The `unknown` row was the one row kind with non-closed-set fields, written raw into a
  tab-delimited file** (security 4). The classifier's discovery regex captures the reviewer
  name with an unconstrained `(.+)` over a filename, which admits a tab — so a planted
  filename could have contributed a line rendering as a well-formed `verdict … no findings`
  row, fabricating the contrast class this task measured as absent. Delimiters are now
  stripped at the two `unknown` printf sites; everything else stays visible, because the
  row exists to carry what the vocabulary did not anticipate.

**Applied — backlog**:

- **The model/effort lever was missing from the options list** (best-practice 1). None of the
  ten reviewer definitions carries a `model:` key, so each inherits the main session's model
  every launch — and this task's own diagnosis (a verdict answering "is anything improvable
  here?" over an 87–93% prose artefact) is the "noisy job" shape that argues for pinning one.
  Added as a fourth unweighed option, explicitly not recommended: the entry's own guard
  applies, and a cheaper security reviewer would trade the class of finding that must not be
  suppressed.
- **The TC-15 question was stranded in a phase file** (best-practice 2). The reviewer's
  argument is this changeset's own: its first `BACKLOG.md` hunk exists precisely because a
  finding left in `241-.../g-testing-exec.md` still reads as unresolved. Applying that remedy
  to Task 241's stranded finding and not to this task's was inconsistent. Now a `BACKLOG.md`
  entry.

**Accepted, not actioned**:

- **No resolved best-practice source covers shell** (best-practice 3, second half), so
  TC-17's assertions reached that lens with nothing to check them against — while `golang`
  and `postgres` resolved 66 and 7 files this changeset gives no surface to. The mismatch is
  set by project tags rather than by anything in the diff. Recorded because it is squarely
  on-topic for a task about what changeset review costs and what its output is worth; not
  actioned, because adding a corpus is not this task's scope.

Re-running the hardened script reproduced `verdict-census.tsv` byte-identically against the
pre-review hash. No result in this file rests on the version the reviewers read.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 246
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **Applying a reviewer's fix is not the same as verifying it.** TC-3's defect was
  *introduced* by a Step 8 fix that traded a portability problem for an invocation problem,
  invisible while the cwd happened to sit inside the checkout.
- **Run the case list after the review round.** Had it run before, every case would have
  passed and the cwd defect would have shipped.
- **A test inherits its plan's misreadings silently.** TC-15 executed faithfully and still
  produced a wrong verdict, because `e-testing-plan.md` encoded D7's stricter restatement of
  a shared rule. Corrected on evidence and recorded in place, not overwritten.
- **Inherited red must be confirmed at its root.** The `prove` failure traced to ten
  `.claude/agents/*.md` at `0400` against a recorded `0444`, with `cwf-manage validate`
  passing the same tree because Task 170 made recorded modes a **ceiling** while
  `t/cwf-manage-fix-security.t:358` asserts a **floor**. Not repaired: relaxing the test
  deletes the only assertion covering that drift class, and `chmod 0444` would raise
  permissions on ten files to make a check pass.
- **Measuring an absence beats reporting one.** TC-9a returning zero `no findings` rows over
  the whole live corpus is a result; "we did not find any" would have been a shrug.
- **The `unknown` row was the one place a delimiter could enter a TSV.** A planted filename
  could have rendered as a well-formed `no findings` row — fabricating the very contrast
  class this task measured as absent. Two lines of `scrub()` closed it.
