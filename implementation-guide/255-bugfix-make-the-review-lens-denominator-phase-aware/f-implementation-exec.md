# Make the review-lens denominator phase-aware - Implementation Execution
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Template Version**: 2.2
- **Review Anchor**: b4df9298e6a7d23504d591e67e28ada56e8540d2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 1: Patterns first
- **Planned**: re-read `review_complete` and `_collect_review_states`; add
  `use Carp qw(carp croak)`; note the recorded mode of every `.cwf` file to be edited.
- **Actual**: done. Both names imported by request, matching every other `use` in the
  module. The three doc files are recorded `0444`; the two scripts `0700` / `0500`;
  `TaskState.pm` carries no `permissions` key, as `.pm` siblings do not.
- **Deviations**: none.

### Step 2: Tests first
- **Planned**: add the anti-widening, fix-itself, roster, writer and contract cases; name
  the phase letter deliberately at every existing call site; no fixture change.
- **Actual**: `t/checkpoint-anchor.t` goes from 34 subtests to 38 (three of the four added
  after the changeset review — see that section). The phase letter is now
  passed at every one of the ~20 unit-layer call sites, chosen per fixture rather than
  derived from the filename. TC8 is retitled *"the denominator is the phase's declared lens
  set, not the sections present"* and pinned to `'f'`; under `'g'` its four-lens record
  would have satisfied the two-lens set and the assertion would have inverted into a pass.
  The one fixture change was additive: `wf_file` gained a `roster =>` option.
- **Deviations**: two, both discovered by running the tests.
  1. **TC7 needed its plan count raised** (2 → 3) — the deferred-outranks-everything case
     was extended with a `g-` file carrying a valid roster, which is the case that proves no
     denominator can outvote "the code was not reviewed".
  2. **TC-E3 was written as `[sort changeset_reviewers()]`**, which Perl parses as
     `sort SUBNAME LIST` — the sub becomes the comparator and the list is empty. The
     assertion passed vacuously in one direction and failed in the other, which is how it
     was caught. A temporary array is now used, with a comment saying why it is not style.
  3. **TC-A6 needed `%PHASE_LENS_OVERRIDE` promoted to `our`.** The empty-set guard cannot
     be asserted without injecting an empty entry, and a file lexical cannot be `local`ised
     from a test. Same argument as `@REVIEW_LENSES`, and recorded in the same comment shape.

### Step 3: Minimal implementation
- **Planned**: `%PHASE_LENS_OVERRIDE`; required `$phase_letter` with a croak; `//` not
  `||`; `return 0 unless @$expected`; the union as one loop; pass `$letter` at the one call
  site.
- **Actual**: all done as written. `review_complete` now selects
  `$PHASE_LENS_OVERRIDE{$phase_letter} // \@REVIEW_LENSES`, guards the empty set, and runs
  the **unchanged** per-lens body over `sort keys %want`. The croak carries the
  caller-contract comment naming `cwf-checkpoint-commit`'s "never an exit" rule.
- **Deviations**: none.

### Step 3b: D8 — the recorded roster
- **Planned**: hoist `%lens_of`; promote `@REVIEW_LENSES`; extract `_task_reference_set`;
  add `reviewers_launched_get` / `reviewers_launched_set`; three-way union; diagnostics by
  `carp`; `cwf-record-reviewers`; emit without spaces.
- **Actual**: all done **except the hoist, which landed as a copy** — corrected after the
  changeset review; see § "Changeset review — what changed after it", finding B.
  `_task_reference_set($file, $key, $strict_re, $loose_re, $value)`
  carries the three-branch rule and the write; `anchor_set` is now a six-line wrapper
  keeping its 40-hex validation and its 1/0 return, and `t/checkpoint-anchor.t`'s existing
  TC4 covers the refactor. The **Rule-of-Three comment above `anchor_set` is answered
  rather than left standing**: two writers of the *same* line shape now share one, and
  `status_set` is recorded as not a third instance of the same thing — different line shape,
  different validation.
- **Deviations**: one, and it is a signature change rather than a design change.
  `_task_reference_set` takes the **loose** regex as a parameter too. The extracted body
  needs both — the strict match `find_field_line` uses inside the section, and the
  key-only rescan that catches a malformed line and replaces it rather than appending
  beside it. Building the loose pattern from `$key` inside the sub was the alternative and
  was rejected: it would make the anti-duplicate rule depend on a `\Q…\E` interpolation
  the callers cannot see.

### Step 4: Contract documents
- **Planned**: POD arity and both five-lens sentences; `security-review.md` § "The anchor"
  plus the roster contract; `glossary.md`; `plan-review.md` D6 + the section-block
  counterpart + the D8 record step; both exec SKILLs; the five-lens sweep; the
  `design-alignment.md` new-helper audit and the allowlist entry.
- **Actual**: all done.
  - **`TaskState.pm` POD**: the `=head2` arity, both five-lens claims, the croak, the union
    rule and the roster's absent/invalid split. The sentence the design said to preserve —
    *a lens that died before its section was written must read as a missing state, not as
    an absent lens* — survives verbatim in meaning, now attached to the first two union
    terms that are what preserve it.
  - **`security-review.md`**: § "The anchor" corrected, and a new
    `#### The `**Reviewers launched**` roster` subsection carrying the whole D8 contract —
    field name, vocabulary, no-spaces emission, one-line-only, absent vs invalid, **the
    verbatim wording of all three diagnostics**, and the write-ordering prohibition.
  - **`glossary.md`**: `review anchor` corrected, `reviewers launched` added as a term with
    its index-list entry.
  - **`plan-review.md`**: both 0a skip branches now record `### Best-Practice Review` with
    the bare token on the `**State**:` line and the reason beneath, plus the explicit
    prohibition on "fixing" a qualified token by loosening the match; the section block
    gains the not-launched counterpart bullet and the sentence reconciling a five-section
    block with a four-name `--expect`; § "The fixed lens set" gains a paragraph saying
    "fixed" means the *vocabulary*, not the count; and the MAP gains the D8 record step.
  - **`cwf-testing-exec/SKILL.md`**: a new `## Gotchas` as the first `##`, matching the
    sibling planning skills, whose first entry is the denominator pointer and the standing
    refusal to "fix" a stalled `g-` phase with three typed-in `no findings` sections.
  - **`cwf-implementation-exec/SKILL.md`**: the D8 record step. Its "**all five**" on the
    on-main branch is a **true** statement about `f` and deliberately survives the sweep.
- **Deviations**: two.
  1. **`podchecker` was already failing** before this task — `TaskState.pm` has no
     `=encoding` line and its POD has carried non-ASCII em-dashes for some time. Added
     `=encoding utf8`. In scope: the plan makes `podchecker` clean a validation criterion,
     and this phase adds more non-ASCII POD.
  2. **`design-alignment.md` is not edited.** Re-reading it, its "new helper" content is an
     *audit to perform*, not a register to append to: canonical location (§1),
     `cwf-` prefix and kebab-case with no version suffix (§2). `cwf-record-reviewers`
     satisfies all three, so the audit is recorded here and the convention file is
     unchanged. Editing it would have added a seventh registered file for no content.

### Step 5: Integrity and validation
- **Planned**: sha256 for six registered files plus one new entry; restore recorded
  permissions; `podchecker`; `cwf-manage validate`; `prove -r t/`.
- **Actual**: five existing digests refreshed and one new entry added
  (`cwf-record-reviewers`, `0500`, matching every sibling command-helper). The three
  `0444` docs were `chmod u+w` before editing and clamped back to `0400` after — recorded
  permissions are a **ceiling**, and this repo's `umask 0077` makes `0400` the correct
  restore, not `0444`.
  - `podchecker .cwf/lib/CWF/TaskState.pm` → **pod syntax OK**
  - `.cwf/scripts/cwf-manage validate` → **OK**
  - `prove -r t/` → **90 files, 1485 tests, all successful** (re-run after the review fixes)
- **Deviations**: none.

## Files Changed

| File | Registered | Change |
|------|-----------|--------|
| `.cwf/lib/CWF/TaskState.pm` | yes | the fix, D8, the POD |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | yes | one argument at one call site |
| `.cwf/scripts/command-helpers/cwf-record-reviewers` | **new** | the D8 entry point |
| `.cwf/docs/skills/security-review.md` | yes | § "The anchor" + the roster contract |
| `.cwf/docs/skills/plan-review.md` | yes | D6, the section block, the D8 record step |
| `.cwf/docs/glossary.md` | yes | two terms |
| `.cwf/security/script-hashes.json` | — | 5 refreshed, 1 added |
| `.claude/skills/cwf-testing-exec/SKILL.md` | no | `## Gotchas` + the D8 record step |
| `.claude/skills/cwf-implementation-exec/SKILL.md` | no | the D8 record step |
| `.claude/settings.json` | no | the `Bash(...)` allowlist entry |
| `t/checkpoint-anchor.t` | no | Groups A–E |

## Blockers Encountered

None. Three test failures during development, all named under Step 2, all fixed.

## Verification that the tests test something

`TC8`'s new `g` case and `TC-C3` are the two that would fail against the previous
implementation and against the rejected override design respectively. `TC-B2` is the
end-to-end proof: a two-lens `g-` phase now advances the anchor to its **own** checkpoint,
asserted on the provenance string `this phase's checkpoint` rather than on the sha, because
the sha alone passes on a stale inherit whenever the inherited value happens to be `HEAD`.

## Changeset review — what changed after it

Five reviewers ran in parallel over a 27-file / 2349-line (544 production) changeset. All
five returned `findings`, and three of the findings were the **same defect** found
independently by four lenses. Everything below was applied before the checkpoint commit.

**A. The two loose rescans were fence-blind** (security 1, robustness 1, improvements 1,
misalignment 2 — four lenses, converging). `find_field_line` and every other markdown
scanner in the module toggle on ` ``` ` and skip fenced lines. Neither of the two scans I
added did. The reachable consequence: a wf file that **quotes** this field in a fenced
example — which is exactly what `security-review.md` now prints for agents to copy, and
exactly what a task documenting the field will write — had that quoted line silently
rewritten by the writer, got nothing in `## Task Reference`, and then read
`<outside Task Reference>` on every subsequent run. **A permanent stall, on the files the
field was built for, with no repair path** — the precise symptom this task exists to
remove, newly reachable by documenting the feature.

Fixed by replacing both hand-rolled walks with one fence-aware
`_task_reference_key_scan`, which returns *both* positions its callers need. Two
consequences beyond the fence toggle, and both are improvements:
- **The writer's fallback is now section-scoped.** It replaces a malformed line *inside*
  `## Task Reference` — which is what that branch is for — and never touches a line
  outside it. Relocating out-of-section text was never the writer's job.
- `reviewers_launched_get` no longer re-implements `find_field_line` at all.

`_task_reference_insert_point` got the same toggle. New case TC-C11 pins it: the fenced
example survives byte-identical, the real field lands in the section, the phase completes.
The reviewers noted the gap that let this through green — TC-C8 tested the *reader*
against a stray line, nothing tested the *writer* against a file already carrying one.

**B. `%lens_of` was copied, not hoisted** (improvements 2, robustness 2, misalignment 1 —
three lenses). `_collect_review_states` still declared its own identical `my %lens_of`,
which lexically shadowed the new file-scope one. Perl warns about neither. So section
recognition was served by a *second* derivation and the comment claiming all three jobs
share one table was false — and the plan's own words were "hoist **out of**". Today the two
expressions are identical, so nothing misbehaved; the moment they diverge the section
recogniser and the roster canonicaliser disagree and every rostered file reads permanently
incomplete. Deleted, and the execution record above corrected — it had claimed this done.

**C. An all-comma roster degraded silently to the map alone** (robustness 3).
`split /,/` drops trailing empty fields, so `,,,` yields no fields, the validation loop
never runs, and the sub returned the *absent* shape. That is the one documented prohibition
with a hole in it: malforming the line was the way to defeat it. `return ([], '<empty>')
unless @canon;` closes it, pinned by TC-D4. The fail direction stayed safe throughout —
the map floor still applied — which is why it ranked below A and B.

**D. `cwf-record-reviewers` branched on `$@`** (robustness 4, best-practice 2). `$@` can be
cleared by a destructor during unwinding. Now `eval { …; 1 } or do { … }`, with
`$@ || 'unknown error'`. The same changeset had the safe idiom in its tests and the unsafe
one in production. Also: the helper now prints on the idempotent path too — "already
recorded" and "nothing happened" looking identical is the same indistinguishability that
kept this mechanism dead for a whole task.

**E. `_task_reference_set` checked neither `print` nor `close`** (robustness 5). Inherited
from `anchor_set`, but the diff promotes it to a shared writer with a second caller firing
at every MAP launch. `open '>'` truncates immediately, so on ENOSPC the sub returned 1 over
a truncated wf file. It is the one path in this mechanism where failure **destroys** the
artefact rather than widening the window; everything else fails wide. Both checked now.

**F. Three caller-misuse `die`s in a module that had just imported `croak`**
(best-practice 3). Converted. `anchor_set`'s own sha `die` is left alone — pre-existing, and
converting it opportunistically is the churn the cross-doc convention warns against.

**G. Four new `§ "Heading"` citations against a convention retired two commits ago**
(misalignment 3). `docs/conventions/cross-doc-references.md` (Task 253): *author new
references in the link form*. These were new text, not conversions. All four are now
markdown links. The counter-consideration the reviewer itself raised — that every
neighbouring citation still uses `§`, so converting four makes the local file *less*
consistent — is real, and the convention is explicit and dated. Convention wins; the
wholesale conversion remains a tracked backlog pass.

**H. One instruction paragraph restated across four files** (improvements 3/4/5,
best-practice 7, misalignment 5 — three lenses). The canonical statement is in
`security-review.md`; both exec SKILLs and `plan-review.md` each carried a near-verbatim
copy **and** a pointer to the canonical text. The drift had already begun — one copy said
"after the classify", another "after the reduce". Each is now the command, the two
prohibitions in one sentence, and the link. `cwf-testing-exec`'s Gotcha #2 restated its own
file's MAP block and is deleted; Gotcha #1 carries content the file does not otherwise
have and stays.

**I. The write-ordering prohibition was billed as the live control** (security 3). Under
the three-way union `keys %$states` is already a term, so a recomputed roster adds nothing
and shrinks nothing — the ordering rule is **defence in depth**, and the claim that
recomputing "would make the denominator the set of sections present" was true of the
*rejected override design* and got carried forward. Restated as defence in depth, naming
`%want` in `review_complete` as the actual control and saying explicitly that the
prohibition becomes load-bearing only if the union is ever weakened.

**J. Two more, both applied**: `$ROSTER_KEY_RE` used `$` where the reader twenty lines
below used `\z` for the same field (best-practice 6 — the internal inconsistency is the
finding, not the security difference, since both consumers chomp); and
`cwf-record-reviewers` had user documentation in the comment channel (best-practice 4) —
it now carries POD. `podchecker` clean on both files.

**K. A POD gate, not a POD criterion** (best-practice 5). `podchecker` as a manual step is
precisely how `TaskState.pm` carried non-ASCII POD with no `=encoding` line undetected. The
criterion is now TC-D5, a five-line subtest over core `Pod::Checker`.

### Recorded, not changed

- **`cwf-record-reviewers --file` is unconfined and now allowlisted unprompted**
  (security 2). The reviewer's own analysis is that the reachable blast radius is one
  markdown list line in a file already shaped like a wf file, because the written value is
  a **closed five-name vocabulary** and the target must already carry `## Task Reference`.
  The grant matches the existing `cwf-set-status` one. Recorded because the finding's real
  payload is forward-looking: **the confinement doing the work here is the vocabulary, not
  the path handling, and that will not transfer to the next `--file=` helper.**
- **A `--repair` mode** for a mis-sited roster line (robustness, advisory). Now much less
  pressing — fix A removes the way to *create* the state by accident. Not built.

### Verdicts

| Lens | State |
|------|-------|
| Security | findings — all three applied |
| Best-Practice | findings — 6 of 7 applied; #1 (`Getopt::Long`) recorded below |
| Improvements | findings — 5 of 6 applied; #6 recorded below |
| Robustness | findings — all five applied |
| Misalignment | findings — all five applied |

Two findings are recorded rather than applied, and they **contradict each other**, which is
why neither was: best-practice 1 says `cwf-record-reviewers` should use `Getopt::Long` per
the house command-line convention; improvements 6 says it should shed its parser entirely
and follow `cwf-set-status`'s 21-line positional shape. Both are reasonable and they point
opposite ways. The helper as it stands takes exactly the two `--key=value` arguments the
skills pass it, refuses everything else, and is covered by the vocabulary guard downstream.
Left as is; the choice between the two conventions is a wider question than this helper.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed — N/A, bugfix has no `b`
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: N/A

## Review: implementation-exec

### Security Review

**State**: findings

Summary: the two new loose whole-file rescans backing the `**Reviewers launched**` field
omit the code-fence skip `find_field_line` implements, so a wf file quoting the field in a
fenced block has that quote silently rewritten and then reads `<outside Task Reference>`
forever, stalling the anchor it was built to advance; `cwf-record-reviewers` takes an
unconfined `--file` and is now allowlisted unprompted (safe only because the written value
is a closed vocabulary); and the write-ordering prohibition is documented as the live
control when the three-way union is what actually forbids narrowing.


### Best-Practice Review

**State**: findings

Summary: `cwf-record-reviewers` hand-rolls `@ARGV` where the house exemplar uses
`Getopt::Long`; `eval { … }; if ($@)` is the idiom `error-handling.md` singles out as most
dated; three new caller-misuse `die`s in a module that now imports `croak`; a new
user-invoked helper with no POD; ~80 lines of new POD with no test gating it; and the
densest new regex anchors with `$` where the reader for the same field uses `\z`.


### Improvements Review

**State**: findings

Summary: the new roster reader omits the fenced-code-block guard its four sibling scanners
carry, a hoisted lens lookup table is shadowed by the duplicate it was meant to replace,
and one instruction paragraph is restated across four files.


### Robustness Review

**State**: findings

Summary: the shared Task-Reference writer replaces any column-0 key line anywhere in the
file including inside code fences, so first-recording a roster onto a wf file that quotes
the field overwrites the quote and pins that phase permanently incomplete with no repair
path; `%lens_of` was copied rather than hoisted; an all-comma roster degrades silently to
the map alone; the helper branches on `$@`; and the shared writer checks neither `print`
nor `close` after truncating.


### Misalignment Review

**State**: findings

Summary: `%lens_of` left duplicated in `_collect_review_states` after the hoist;
`reviewers_launched_get` re-implements `find_field_line` without its code-fence guard; four
new `§` citations against the Task-253 retirement in `cross-doc-references.md`; and a
POD-documented but unexported `_get` with a signature unlike its siblings.


**Changeset context**: `present` — the changeset declared its anchor and exclusions in-band
(anchor `b4df929`, step 1, 27 files, 12 excluded).

**Exec reports are scratch files and are not preserved** — the pointers above are recorded
for this run and will not resolve once the scratch is swept. That is the documented exec
shape; only plan-phase reports are preserved.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
Four of five lenses independently found the fence-blindness. That convergence is what made
it unarguable, and it is the strongest evidence in this task that the parallel MAP earns its
cost — a single reviewer's version of that finding would have read as style.

The two findings left unapplied contradicted each other (`Getopt::Long` per house convention
vs `cwf-set-status`'s positional shape). Recording both and applying neither was correct:
they identified an unstated convention gap, not a defect in this helper.

Reviewing one's own new code against its siblings catches the idiom and misses the question.
The scans were made fence-aware; the reason six fence scans already existed went unasked
until the owner asked it.
