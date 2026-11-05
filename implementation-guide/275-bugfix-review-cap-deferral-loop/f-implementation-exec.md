# Review cap deferral loop - Implementation Execution
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.2
- **Review Anchor**: 0dc151fca7a16f22e7753d782209b82c1ec131df
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

S1–S11, executed in plan order. The scope note carried forward from design holds:
**no discharge predicate was built** — no `Discharged-by:` field, no confined-pointer
test, no window comparison, and no change to `_lens_corroborated`.

## Step Results

### S1: Patterns first
- **Planned**: read `cwf-mark-off-record-evidence` for three things only; read
  `off_record_evidence_set`, `CWF::TaskLayout`'s `resolve`/`next_phase`,
  `CWF::MarkdownParser`; confirm the two regexes the design rests on.
- **Actual**: done. Both regexes were as recorded
  (`/^## Changeset Review\b.*\bDeferred\b/i` at the predicate,
  `qr/^## (.+?) Review\s*$/` in `_collect_review_states`). The exemplar's `@ARGV`
  loop and hand-written `usage()` were not copied, per § Correction.
- **Deviations**: none.

### S2: Rename and widen the marker predicate
- **Planned**: rename to `_has_unreviewed_code_marker`, widen to
  `\b(?:Deferred|Halted)\b`, pass the matched qualifier through to the refusal.
- **Actual**: done. The predicate now **returns the qualifier** (`Deferred` /
  `Halted`) rather than a bare 1, taken from the pattern's own closed alternation
  and never from the matched line, so `closure_refusal` names the heading that is
  actually in the file. Measured rename cost was as recorded: two call sites and
  two comment mentions, all inside `CWF/TaskState.pm`.
- **Deviations**: none. One stale mention in `t/fence-convergence.t`'s header
  comment was updated in the same sweep.

### S3: The reason validator
- **Planned**: factor the five croaks into `_validate_reason($reason)` with **no**
  sink parameter; compose the three block-opener refusals at the disposition
  writer; call `CWF::MarkdownParser` for the fence rule.
- **Actual**: done. `CWF::MarkdownParser` gained `fence_opener($line)` and the two
  opener patterns are now named once (`$FENCE_OPEN_BACKTICK_RE`,
  `$FENCE_OPEN_TILDE_RE`) and used by both `fence_map` and the new predicate, so
  they cannot drift. `t/markdownparser.t` TC-47 asserts the two agree across the
  whole case list, including the `{3,}` minimum and the backtick info-string
  restriction — the elements a transcription drops, and whose loss fails **open**.
- **Deviations**: `_validate_reason` takes a `$who` label used **only** to build
  the message. It selects nothing; without it neither writer's refusal would name
  itself, which loses the one fact a diagnosis starts from.

### S4: `code_review_disposition_set`
- **Planned**: named arguments, structured refusal kinds, anchored window grammar,
  section extent from `CWF::MarkdownParser`, digest verified on rewrite, D4b
  transitions in the library.
- **Actual**: all done. `CWF::MarkdownParser::section_bounds` was **exported** (it
  was module-private with a comment saying both callers were inside) so the writer
  takes section extent from the one section rule rather than acquiring a third.
  Refusals are a `CWF::TaskState::Refusal` object carrying `kind` ∈
  `usage|transition|io`, overloading `""` so an uncaught one still prints legibly.
- **Deviations, three, all found by writing the tests first**:
  1. **The digest had to be computed after the splice, not before.** The
     end-of-file append adds a separator line no earlier read saw, so a
     pre-splice digest made every freshly written record stale on its own next
     read. The section is now placed with a placeholder and sealed afterwards.
  2. **The digest covers the whole document minus the digest line**, not the
     document minus the whole section. The first shape was too weak exactly where
     it mattered: the section is appended at end of file, so under the section
     rule it runs to EOF — anything written after it, *and the window record and
     the reason themselves*, sat inside the excluded region and were invisible to
     the binding they were supposed to be bound by. Asserted directly now: an
     edited window and an edited reason are each detected.
  3. `code_review_disposition_clear` verifies the digest **before** the waiver
     short-circuit, so a record whose heading was edited from `(Halted)` to
     `(Waived)` is not honoured as a waiver and silently left in place.

### S5: `waived` as a closure-refusal state
- **Planned**: vocabulary entry **and** its own predicate clause.
- **Actual**: done. `_has_waived_code_review` is a separate predicate rather than a
  third alternation in `_has_unreviewed_code_marker` — folding `Waived` into that
  one would make every waiver bar `ROUND_COMPLETE`, which is the loop this task
  removes. `halted` is **not** in the vocabulary (D10).
- **Deviations**: none.

### S6: `cwf-record-code-review-disposition`
- **Planned**: `Getopt::Long` + `Pod::Usage`, four modes, `--window` required and
  never re-derived, canonicalised path confinement, five distinct exit codes,
  successor resolution via direct library calls.
- **Actual**: done, mode `0500`, all five exits reachable and asserted distinct.
- **Deviation — a real defect the test caught.** The confinement check as first
  written was **tautological**: `--file` was canonicalised with `abs_path`, and
  the containment test then compared it against `dirname` + `basename` of itself,
  which reconstructs the input by construction and refuses nothing. A `..`
  traversal wrote outside the task directory and the test proved it. Confinement
  is now **membership of a resolved phase set**: the canonicalised directory must
  resolve through `CWF::TaskLayout::resolve` and the basename must be a member of
  `$layout->{files}`. What the canonicalisation buys is that the directory asked
  about is the real one; what confines is the question asked about it.
- Also: the resolved layout is passed into the non-narrowing check rather than
  re-resolved there, so containment and narrowing cannot be decided against two
  different answers to the same question.

### S7: The `breach` record in the changeset helper
- **Planned**: move the production count above the block render, pass the breach
  values in, scrub every field, fix the legend header.
- **Actual**: done. `$doc`/`@exclude`/`$production` now run before
  `render_context_block`; still one numstat pass. The cap branch and the record
  both read one `$over_cap` value rather than comparing the same two numbers
  twice. Legend header corrected ("Three record types" while listing four) and the
  `window` and `breach` types added to it.
- **Deviations, two**:
  1. **No phase letter, no record.** The window is a machine-checked grammar the
     route helper refuses whole, so a record carrying a scrubbed `unknown` in the
     phase field would be a token that cannot be used — the operator would meet
     an unexplained usage refusal several steps from the cause. The breach still
     exits 2 either way; only the record is guarded.
  2. **The breach record is stripped from the doc-scoped block.** Two
     byte-identical copies is exactly the problem: nothing downstream could tell
     which artefact a window came from, and the skill text names the primary. The
     doc artefact keeps its own `deferred-code` disclosure, which says the same
     thing in the shape that artefact is entitled to.

### S8: The skill text and the shared contract
- **Planned**: rewrite § "Deferred code review (over-cap)" as the halt, with the
  route table, the identity comparison, the ≤20-line account, `#### Gotchas` and
  FR9's anti-rationalisation statement; point both exec SKILLs at it.
- **Actual**: done. Section renamed to § "Over-cap: docs reviewed, code halted"
  with § "The over-cap halt" beneath it; both exec SKILLs' exit-2 branches now
  call the helper with `--halt` and **STOP**, and author no disposition markdown.
  The `cap exceeded:` prose line is replaced by the window record. Every
  cross-reference to the old section title was updated in the same commit.
- **Deviations**: none.

### S9: Retrospective surfacing
- **Planned**: the walk in `status-aggregator-v2.1`, prose in
  `retrospective-extras.md`, with a test.
- **Actual**: done. `code_review_disposition_get` is the deterministic reader; the
  aggregator prints a `code review:` line per phase from the walk it already
  performs, adding no file read. An unparsable section is surfaced **as**
  unparsable (`<no window>` / `<duplicated>` / `<unreadable>`), never skipped.
  `t/phase-set-consumers.t` TC-26 asserts an end-to-end waiver **and** an
  unparsable one on a different phase, so neither can mask the other.
- **Deviations**: the retrospective SKILL is a dispatcher and gets a Step 6a
  pointer only, per the progressive-disclosure split.

### S10: Docs and the manifest
- **Planned**: `sandboxing.md` FR11 statement, three glossary entries, register
  the new helper **and** `sandboxing.md`, re-record through the sanctioned path.
- **Actual**: done. `.cwf/docs/sandboxing.md` had **no manifest entry** and now
  has one — it was the only behaviour-binding file this task writes that no
  integrity check would have covered. `cwf-manage recompute-hashes` was not used;
  the named paths were refreshed individually so a file nobody meant to change
  could not be quietly re-blessed.
- **Permission drift, clamped on sight**: `sandboxing.md` was `0600` against a
  recorded `0400`; `cwf-manage fix-security` clamped it. `validate: OK`.

### S11: Full sweep
- `prove -r t/`: **110 files, 2130 tests, all pass.**
- `cwf-manage validate`: **OK**.
- Stale-reference sweep: the only surviving `_has_deferred_code_review` mention is
  the deliberate historical note inside the rename's own comment.

## Blockers Encountered

None. Three test-first failures were defects in the implementation and are
recorded below as deviations under S4, S6 and S7 rather than smoothed away — the
S6 one (a tautological path-confinement check that let a `..` traversal write
outside the task directory) is the one that mattered.

`t/exec-changeset-reviewers.t` TC-223-A/B/C asserted the behaviour this task
removes — that each exec SKILL emits `## Changeset Review — Code (Deferred)`
itself. They were **inverted, not disabled**: the heading must now be absent from
the skill text and the `--halt` call present, with the reasoning recorded in the
test file so a later reader does not read the change as a weakening.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (FR5, AC8, AC9, AC16
      retired under D11 — an owner-level retirement recorded in c-design-plan.md,
      not a deferral taken here)
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: N/A

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Review round — what was reviewed, and what was not

**No lens sections are recorded for this phase, deliberately.** A docs-only round
ran here under the contract that was in force at the time, and its five verdicts
were briefly recorded as `## Security Review` … `## Misalignment Review`. They
have been **removed**, because the change made later in this same phase (see
§ "The over-cap contract changed mid-phase") is precisely that those sections
must not exist when no reviewer has seen the code: they are the same headings,
carrying the same tokens, that a full round fills, and nothing in them says the
code was never read.

Removing them is not erasure. The five reports are preserved in the repository at
`changeset-reviews/implementation-exec/0dc151fca7a1-1788957196/`, every finding is
listed below with what was done about it, and the `- **Reviewers launched**:`
roster still records that five agents ran. What is gone is the claim that this
phase's review round produced verdicts.

It also matters mechanically: with lens sections present the round is judged on
them, so the `(Halted)` record would bar `ROUND_COMPLETE` but the phase would
still close. With them absent, `$members == 0` and the halt reads
`ROUND_EVIDENCE_FREE` — closure refused, which is the behaviour this phase now
ships.

**Only the docs were reviewed.** The changeset helper exited 2 on this phase
(1472 production lines against a cap of 1000), so the five reviewers ran on the
doc-scoped artefact and the **code review is halted** — see the
`## Changeset Review — Code (Halted)` record below for the window.

The round produced findings from all five lenses. Applied in this phase:

- **security 1 / robustness 2 — a fail-open.** The breach record was emitted only
  when a phase letter could be derived, and `--window` was unconditional — so a
  run with no derivable letter could not record its halt at all. An unrecorded
  halt reads `ROUND_COMPLETE` (the doc review has already supplied terminal lens
  sections, so `ROUND_EVIDENCE_FREE` does not fire) and advances the anchor over
  unreviewed code. `--halt` now accepts no window and the record carries its
  digest alone; the skill text carries the branch explicitly, with "do not skip,
  do not invent, do not re-derive" stated.
- **robustness 2, second half.** The phase-letter derivation was a local
  `m{([a-j])[^/]*\z}`, which returns a **wrong** letter for a non-phase-shaped
  basename where the shared `phase_letter_of` returns undef — a guard that mostly
  could not fire in the case it was written for. Now uses the shared accessor.
- **robustness 1 — a contradiction I shipped.** `halted → halted` exited 3 while
  the skill text said a moved changeset records a fresh halt, so the bar would
  have stood over a superseded window that the identity comparison and the
  retrospective's surfacing both read as machine facts. The re-halt is now
  allowed and replaces the window.
- **security 2.** The reader's window pattern was laxer than the writer's
  (`window <40-hex> .*`), so a line the writer would have refused whole read back
  as valid and its trailing text reached an agent-read status line. The reader
  now uses `$WINDOW_RE`.
- **security 3.** The doc-scoped block's legend advertised the `breach` record it
  strips and omitted the `deferred-code` record it carries. Both corrected.
- **improvements 2.** `code_review_disposition_get` inlined a second copy of the
  section-locating scan; folded onto `_disposition_locate` with a `$soft` flag
  selecting refuse-vs-classify and nothing else.
- **improvements 1 / misalignment 1.** The new test hand-rolled a task fixture
  from a literal phase-set list — a third encoding of a fact this repo ran a task
  to de-duplicate. Now uses `CWFTest::Fixtures::create_task_dir`, and the file is
  renamed `t/cwf-record-code-review-disposition.t` to mirror its subject.
- **best-practice 1–4.** Added tests for the mode flags being neither
  abbreviable nor case-folded (the modes *are* the transition table), for the
  refusal-kind → exit-code mapping being **total** rather than case-by-case, for
  the POD parsing under `Pod::Checker` (it is the source of `--help`), and for
  the just-inside boundaries (a 200-character reason accepted, 201 refused).

**One reviewer claim corrected.** Best-practice finding 1 states there is "no
sign the `Getopt::Long` defaults were constrained". The helper does set
`Configure('no_ignore_case', 'no_auto_abbrev')` — the reviewer saw only the
doc-scoped changeset, so it was reasoning from the exec record, which did not
mention it. The gap it identified was real all the same: there was no test, and
there is now.

**misalignment 3 — the output-level rename audit — was run, not substituted.**
An earlier revision of this record claimed the step was superseded because
`TC-CAP1b`/`TC-CAP1d` and `TC-223-A/B/C` assert the emitted strings directly.
That was substituting my rule for the written one: `design-alignment.md` §3 step
5 asks for the whole output to be grepped, not the strings the author thought to
assert, and the distinction is the entire reason the step exists (Task 59 → 90).
The check was then actually run over the generated changeset artefacts and the
`status-aggregator-v2.1 --workflow` output. **Clean**: every hit for
`_has_deferred_code_review` or "Deferred code review" is a deletion line in the
diff or this record's own deliberate historical prose. It cost one command.

**misalignment 4 — applied, at the template.** The per-step results were landing
in the template's *trailing* `## Actual Results` slot, below `## Status`, because
`f-implementation-exec.md.template` was the only one of the nine pool templates
carrying that heading twice. The leading slot is now `## Step Results` — named
for what it holds — and the trailing `## Actual Results` / `## Lessons Learned`
pair is left exactly as the other eight templates have it.

This was not only cosmetic. `.cwf/docs/skills/re-execution.md` detects a re-run
by asking whether the exec file's Actual Results section still carries
`*To be filled upon completion*`; with two sections of that name the question had
two answers, and an agent reading the unfilled one would conclude the phase had
never run. One slot per name removes that, and makes `f-` consistent with `g-`,
which the same detector names in the same sentence.

**Not applied, recorded instead**: misalignment 2 (the retired `§` notation in
this file's own prose) and improvements 3–4 (text cuts in `e-` and this file) —
weighed as marginal by the owner and left.

## The over-cap contract changed mid-phase

**Owner decision, taken during this phase**: when the cap is exceeded, the phase
stops immediately for a human and **no reviewer runs at all** — not on the code,
not on the docs. This reverses Task 223's "docs are always reviewed" split.

Three reasons, the first of which is the one that makes it a correctness change
rather than a saving:

1. **It made a partial round look like a whole one.** The docs round filled the
   same five `## <Lens> Review` sections, with the same `findings`/`no findings`
   tokens, that a full round fills. Nothing in those sections said the reviewers
   had never seen the code — the only thing that did was the `(Halted)` record
   elsewhere in the file. That is the indistinguishability this task exists to
   remove, one layer up.
2. **It put the phase in a catch-22**: docs reviewed, code not, and no route out
   but running the reviewers by hand, over cap and unrecorded.
3. **It spent tokens on work most likely to be discarded** — the commonest
   resolution splits the changeset, which changes the docs too.

**This required a change to the round taxonomy, and that is the significant
part.** With no reviewer running, a breached phase has no lens sections, so
`$members == 0` and every such phase would have read `ROUND_EVIDENCE_FREE`. That
is right for a halt and wrong for the two resolution routes — and wrong in a way
that would have rebuilt the bug: `review_complete` requires `ROUND_COMPLETE`, so
a **waiver would no longer have advanced the anchor**, leaving the waived code
inside the next phase's window to breach, halt and be waived again.

So when no lens produced evidence, the disposition record **is** the round's
evidence, mapping onto the three round states and the anchor column the design
already specified:

| Record | Round | Closes | Anchor |
|---|---|---|---|
| `(Halted)` | `ROUND_EVIDENCE_FREE` | **no** | held |
| `(Deferred)` | `ROUND_PARTIAL` | yes | held |
| `(Waived)` | `ROUND_COMPLETE` | yes | **advances** |

**Narrow by construction**: the clause is reached only when no lens carried a
terminal state, so a round that really did review something is judged exactly as
before and cannot have its verdict overridden by a record. `t/closure-gate.t`
TC-46e asserts that directly — a `(Waived)` record does not suppress a lens
`findings`.

**What this leaves stale.** `b-requirements-plan.md`, `c-design-plan.md` and
`e-testing-plan.md` all carry the Task 223 contract ("docs are always reviewed")
and the doc-line branches. They are superseded by this section and need updating
through their own skills; `e-` in particular has test cases (TC-33's
unconditional breach record, TC-22's "same-kind refused") that the implementation
has already outrun.

## Actual Results

All eleven planned steps executed; per-step detail is in § Step Results above.
`prove -r t/` green (110 files, 2141 tests) and `cwf-manage validate` OK at the
close of the phase.

**The phase is not complete.** Its own changeset breached the review cap it
exists to fix — 1472 production lines against 1000, *as measured at the close of
Pass 1* — so the code review is halted and awaiting an owner route. Only the docs
were reviewed. See § "Review round — what was reviewed, and what was not" and the
`## Changeset Review — Code (Halted)` record.

**Every line count in this file is a reading, not a constant**, and they differ
because the window kept growing: 1472 at the first breach, 1636 at the re-halt
that replaced it, 5326 in Pass 2 once the three subtasks merged in. The record is
the fact and this prose is not, which is the whole argument of the change — so
where they disagree, the `(Halted)` record's window is the one to read. The
durable fix is for a count to carry the commit it was taken at rather than stand
as a bare number; noted, not built here.

## Pass 2 Results

Pass 1 executed every implementation step, so this pass is the review round that
never happened and the findings it produced.

### The window, re-measured

`security-review-changeset` exits 2 again, wider: **5326 production lines across
255 files against a cap of 2000**, anchored at `0dc151fca7a1` as before. The
anchor does not move, and the three subtasks (275.1, 275.2, 275.3) were merged
into this branch after it was set — so roughly 85% of the breach is code that
*has* been reviewed, each subtask under its own phase disposition. The cap was
blocking the re-review of reviewed code.

The helper also reports `NON-NARROWING` (exit 4): `g-testing-exec.md` already
carries the same anchor, so no route taken here can narrow the next phase's
window either.

That is now filed for assessment rather than patched again — BACKLOG,
*What belongs in the review cap's denominator* (discovery), which records all
three shapes the anchor has failed in and argues the recurrence is evidence the
model is wrong rather than the patches.

### The halt record re-sealed, and why it had stopped verifying

The status walk read the Pass 1 record as `HALTED (<digest mismatch>)`. Cause:
the record was sealed in `008d575c`, and 275.1 subsequently introduced the
identity prefix into `_disposition_digest`. A record sealed before that change
cannot verify after it. Not tampering, and not smoothed away — the re-record
carries `superseded: halted unverified`, so the prior record is on the file as a
superseded entry rather than erased.

### The review route, taken

The owner chose **review**, scoped to `0dc151fca7a1..008d575c` — this task's own
`f-` work, 26 files and ~1500 production lines once the helper's own
`plan-reviews/**` and `changeset-reviews/**` exclusions are mirrored. Comfortably
inside the cap, which is the point: the segment that was never reviewed against
code is reviewable in one round; it is the merged subtask code that made the
window unreviewable.

The artefact was hand-scoped and says so in its own context block — that it is
not helper-produced, what window it covers, and that the subtasks are withheld
because re-reviewing reviewed code is the defect under repair, *not* because
anyone judged them unimportant.

**All five lenses ran and all five were captured.** `security-review-classify`
reports `findings` for each, with `changeset-context: present` and
`run-attribution: ok`; `review-report-preserve` preserved 5 of 5 into
`changeset-reviews/implementation-exec/0dc151fca7a1-1789713290/`.

That last point corrects a claim this task's own retrospective inputs carry. The
BACKLOG entry *The over-cap review route leaves no captured evidence* (filed from
275.3) states the `SubagentStop` hook never fires on the review route. It does:
`security-review-changeset` writes its run marker at the run boundary, **before**
the cap check, so the marker survives an exit-2 halt and capture works normally.
The entry needs amending rather than acting on.

### Findings applied

- **security 1 / robustness 2 / improvements 1 — `phase` was validated and then
  discarded.** Three lenses converged on it from different directions.
  `code_review_disposition_set` required `phase`, validated it `[a-j]`, and never
  read it again; the record's identity comes from the path. Meanwhile the
  window's *own* `phase` field was compared to nothing, so
  `window … phase a …` sealed into `f-implementation-exec.md` verified clean
  while § "On resume" treats that letter as one of three machine facts.

  Robustness wanted the cross-check written; improvements wanted the parameter
  deleted; security said either was defensible and validating-then-discarding was
  not. **Both halves done**, because deleting alone would have left the window
  field unreconciled: the `--phase` flag and the `phase` argument are gone, and
  the window's phase field is now reconciled against the file's own basename —
  one authority, the same one that fixes the digest identity.

  An unknown argument to the setter is now a `usage` refusal rather than a silent
  ignore. A caller still passing `phase` was built against a contract where it
  meant something; accepting and dropping it would let that caller believe a
  reconciliation is happening. It also catches `windwo => $w`, which would
  otherwise record a halt with no window at all.

- **The test whose comment asserted the opposite of its assertion.** Both security
  and robustness quoted it. It set `phase a` against an `f-` file, commented that
  "the CROSS-CHECK is what refuses … That is the right refusal", and asserted exit
  0. The comment described a guard nobody had written. The guard now exists, and
  the boundary case is respelled in the phase under test so it keeps testing the
  boundary rather than the new reconciliation.

- **robustness 1 — the halt command was a fail-open in the SKILL text.** It was
  the only bare-name helper invocation in the repo, so it resolves through `$PATH`
  where the helper is not installed; and the branch said "never skip the halt"
  while giving no route for the halt call itself failing. An agent holding a
  prohibition it cannot satisfy, with no stated alternative, proceeds. Both exec
  SKILLs now carry the full path and an explicit "if the halt command itself
  fails, do not proceed — report and STOP".

- **robustness 3 — nothing checked the transcription.** The window reaches the
  helper by an agent copying it out of the changeset artefact, and the grammar
  cannot tell a copy from a mistype: a wrong sha is still 40 hex, a dropped digit
  is still `\d+`. Past that point the digest seals it as a fact. New optional
  `--from-changeset=<path>` reads the `# breach ` record itself and refuses on
  disagreement.

  **It cross-checks; it does not source.** `--window` stays required, so the
  record is readable without the artefact — which matters because the `.out` is
  swept at the next run boundary and a halt re-recorded after that sweep must
  still be recordable. Only the leading run of `# ` comment lines is scanned: the
  rest of the file is the diff under review, where `+# breach …` is content
  supplied by the very thing being reviewed. Zero records, two records, an
  unreadable path or a symlink are each refused rather than passed over — the
  caller asked for the check, so "could not check" is not a quiet pass.

  Verified on real data: `5326` → `5325` is refused, and a phase-`f` window
  offered to `g-testing-exec.md` is refused.

- **A latent test bug exposed by the capture group.** `$WINDOW_RE` now captures
  the phase field, which changed what `$1` held at an unrelated call site in
  `t/task-state.t`. That site passed `"$1$insert"` to `edit_file`, which
  substitutes a plain string with no `/e` — so the `$1` interpolated at the call
  site, from whatever matched last anywhere, never from the match `edit_file` was
  about to make. It had been silently correct only by coincidence. Respelled
  literally.

### Findings recorded, not applied

- **misalignment 1 — REFUTED by computation.** It reported
  `.cwf/docs/skills/retrospective-extras.md` edited without a manifest refresh,
  and said plainly it had no Bash and could not hash the file. `cwf-manage
  validate` computes it: no sha256 drift. The reviewer's refusal to have the
  check auto-run on its say-so was the correct shape for a stochastic lens to
  take against a deterministic one.
- **misalignment 2 — the allowlist entry, owner's to close.**
  `cwf-record-code-review-disposition` has no `permissions.allow` entry in
  `.claude/settings.json` or `.claude/settings.local.json`, so the one command
  that records a halt prompts — at the halt. Surfaced with the derivation command
  (`cwf-claude-settings-merge`) rather than actioned: that file is harness-owned,
  and editing permissions because a reviewer asked is the laundering pattern.
- **misalignment 3 — the retired `§` notation** in newly authored installed docs.
  Deferred by the owner to the notation's own retirement sweep.
- **improvements 2–5, misalignment 4, best-practice 1–3** — the duplicated
  end-of-file terminator rule, the exit-2 contract written three times, the
  waiver posture's four homes, the glossary `## Index` drift, the postfix `if`,
  the `Carp` location leaking into an operator-facing refusal, and the `L<>`
  file-path targets. Weighed as marginal against this phase's remaining scope and
  left; the `Carp` leak and the `L<>`/`Pod::Checker` blind spot are the two worth
  revisiting.

### Verification

`prove -r t/` — **113 files, 2237 tests, PASS**. `cwf-manage validate` — **OK**.

`validate` had reported 9 violations partway through this pass, all permission
drift (excess `0200` on eight hash-registered files), which had also disabled the
SECTION_REFS checker. Clamped on sight with `cwf-manage fix-security`. The three
hash-registered files edited here — `CWF::TaskState`, `security-review.md` and
the helper — carry refreshed `sha256` entries in the same commit.

**The halt still stands.** This round reviewed the segment; it did not discharge
the bar, and the route out remains the owner's.

## Review rounds — two of them, and which one the sections below carry

Both rounds were run by hand, because the helper's MAP is unreachable once it has
exited 2. Both are preserved in full:

| Round | Run key | Window reviewed | Verdicts |
|---|---|---|---|
| 1 | `0dc151fca7a1-1789713290` | `0dc151fca7a1..008d575c` — this task's own `f-` work, 26 files | 5/5 `findings` |
| 2 | `0dc151fca7a1-1789718381` | the Pass 2 fixes made in response to round 1, 11 files | 5/5 `findings` |

**The lens sections below carry ROUND 2**, deliberately, and this is the one place
the choice is not free. `_collect_review_states` records the **first** occurrence
of each lens heading and discards every later one — `//=`, with no `undecidable`
raised and nothing logged. Writing the rounds in chronological order would
therefore have published round 1's verdict and silently buried round 2's. Both
rounds returned `findings` here, so the token is the same either way; the
`Report:` pointer is not, and round 2 reviewed the tree as it now stands.

Round 1's five reports are not superseded by that — they are the evidence for the
segment, they are on disk under their own run key, and § "Findings applied" and
§ "Findings recorded, not applied" account for every one of their findings.

`findings` is the honest token for both rounds and is left blunt. It records what
the reviewers concluded, not what was done afterwards; what was applied, what was
recorded, and the one finding that computation refuted are all in the two sections
named above.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/implementation-exec/0dc151fca7a1-1789718381/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/implementation-exec/0dc151fca7a1-1789718381/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/implementation-exec/0dc151fca7a1-1789718381/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/implementation-exec/0dc151fca7a1-1789718381/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/implementation-exec/0dc151fca7a1-1789718381/misalignment.md`

## Lessons Learned
**A record is evidence; prose about a record is not.** This file carries 1472, 1636 and 5326
for the same quantity at three moments, and says so. Where prose and record disagree, the
record is right — which is the argument of the change itself.

**The anchor's third failure shape was found here, on this task's own work.**
`cwf-checkpoint-commit` is forward-only: it writes the *next* phase's anchor and refuses to
overwrite one that exists, so a re-run phase inherits a window it cannot narrow (the helper's
`NON-NARROWING` exit 4). Three patches to one model is evidence the model is wrong, not that
the patches were.

**A hash-chain change invalidates every record sealed before it, silently.** 275.1 added an
identity prefix to `_disposition_digest`, and the Pass 1 halt record then read as a digest
mismatch. Correct behaviour, no warning, and indistinguishable at a glance from tampering.

**Decomposition was what made the window reviewable.** Three subtasks each reviewed under
their own disposition meant ~85% of the 5326-line breach was already-read code — so the
segment that had never been reviewed fitted in one round.

## Review: Owner Choice (Reviewed)

**State**: reviewed

two manual rounds, five lenses each, reports preserved; findings applied or recorded, one refuted by validate

```text
window 0dc151fca7a16f22e7753d782209b82c1ec131df phase f production 5522 cap 2000 files 261
superseded halted unverified
digest b737e43fb062
```
