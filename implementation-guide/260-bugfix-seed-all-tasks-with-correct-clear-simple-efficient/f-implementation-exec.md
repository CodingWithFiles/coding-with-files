# Seed all tasks with correct/clear/simple/efficient - Implementation Execution
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

All eleven steps executed in plan order. `prove -r t/` and `cwf-manage validate` were
run after each step that touched code; the three-red window opened and closed exactly
where the plan predicted.

## Actual Results

### Step 1: The convention doc and the glossary (D1)
- **Planned**: Write the contract to a scratch file; create
  `.cwf/docs/conventions/standing-requirements.md` with an Index Entry (no `Applies-to`
  glob) and the `## Standing Requirements` section; verify by extraction and `diff`,
  not by eye; `chmod 0444`; add the new manifest entry; add the glossary entry.
- **Actual**: Done. The extraction `diff` against the contract scratch file came back
  clean, so `R1`–`R4` are verbatim including the US spelling of "optimize". New
  manifest entry `alignment-convention-standing-requirements` recorded at `0444`;
  `alignment-resolve` now emits 18 entries with `defects: 0`, the new convention among
  them. Glossary gained a `## standing requirement` entry and its `## Index` line.
- **Deviations**: **One, on permissions.** The plan said `chmod 0444`, calling that
  "the recorded value" and claiming it "matches its five siblings". Those are two
  different things and the plan had conflated them: the six sibling conventions are
  recorded `0444` but sit at **`0400` on disk**. Recorded permissions are a ceiling,
  so `0444` would have been legal — and would have made this the only convention in
  the tree carrying group/other read. Recorded `0444` (matching siblings' manifest
  entries), written `0400` (matching siblings on disk). `actual & ~recorded == 0` holds.

### Step 2: The single resolution point (D7) — `CWF::Common`
- **Planned**: `standing_requirements_path($cwf_root)` and
  `md_section($path, $title)` returning `($errkind, $text, $first, $last)`, following
  `CWF::Validate::SectionRefs::_headings` and `CWF::SecurityReview`'s overridable
  package variable; five error kinds; `-n 2` duplicate probe.
- **Actual**: Both added and exported. `$MARKDOWN_READER` is
  `File::Basename::dirname(__FILE__) . '/../../scripts/command-helpers/cwf-markdown-reader'`.
  All five dispositions implemented with the `-x` guard, the `$pid` guard,
  `POSIX::WIFEXITED`/`WEXITSTATUS` and the `-n 2` probe. Ten new `t/common.t` subtests.
- **Deviations**: **Three, all found by running the code rather than reading it.**
  1. **The plan's line-prefix format was wrong.** It assumed a tab; the reader emits
     `sprintf("%5d  %s")` (`cwf-markdown-reader:598`) — a right-aligned number and
     exactly two spaces. The first parse silently produced no line numbers at all.
  2. **`--exact` trims the heading, not the needle.** The plan asserted that a trailing
     space after `## Standing Requirements` in either file is a `'nomatch'` that aborts
     all task creation, and asked for a test pinning that. It is false:
     `parse_headings` strips trailing whitespace from every captured title
     (`cwf-markdown-reader:222-224`), so the FILE side is safe and reflowing the
     convention cannot break task creation. Only the NEEDLE is untrimmed (`:470`,
     compared `eq` at `:484`), and both callsites pass a literal. The test now pins the
     behaviour that actually holds, and says which side the residual hazard is on.
  3. **Emptiness is a property of the body, not the section.** `$text` always carries
     the heading, so the plan's `$text =~ /\S/` test could never fire. Computed from
     the lines after the first instead — which is the case D5 exists for.
  Also added, not in the plan: **the probe's output is suppressed.** On an ordinary
  single-section file the reader emits `note: no section #2` — which is the probe's
  SUCCESS signal — and that would otherwise have printed on every task creation.
  **Revised at changeset review**: the first implementation redirected the
  process-global STDERR and restored it, which the security and robustness lenses both
  flagged as a failure path that destroys the ability to report failure. It now calls
  `CWF::Common::run_quiet`, which redirects in the child — ~17 lines deleted and the
  class removed rather than guarded. `run_quiet` gained a list-context raw-`$?` return
  so the probe keeps signal-death detection, which its scalar form cannot give.
  **Also revised**: `'empty'` now returns the located text and range rather than
  `undef`s, and a separate `'readfail'` covers the genuinely-unlocatable case that
  `'empty'` used to absorb. The old behaviour let an empty template anchor carry `undef`
  line numbers into the splice; see § Changeset Review. And the normalisation moved into
  a shared `md_normalise_section`, because the splice's copy of it made the comment
  claiming "stated in one place" false.

### Step 3: The anchor and the splice (D1, D7)
- **Planned**: Anchor section in the pool b-template above `## Functional Requirements`;
  pre-flight in `main()` between `discover_templates` and `copy_templates`; a no-op
  when the set has no b-template; five aborts, all before any write; splice after
  `substitute_variables` with the range re-verified; new test file.
- **Actual**: All as planned. `standing_requirements_preflight` and
  `splice_standing_requirements` added; the pre-flight runs before `copy_templates`, so
  every abort leaves no destination directory. The range re-verification compares the
  substituted lines byte-for-byte against the pre-flight anchor text and aborts on
  mismatch. New `t/template-copier-standing-requirements.t`, ten subtests, on the
  fork-and-`exec` pattern of `t/template-copier-baseline-default.t`.
- **Deviations**: The test fixtures needed `--baseline-commit`: a synthetic repo built
  by `git init` has no commit, so `resolve_head_sha` fails before the splice is
  reached. The baseline is irrelevant to what these tests assert, so one is supplied.
  Confirmed at `:25-28` of the b-template that `### Performance (NFR1)` and
  `### Maintainability (NFR3)` read as per-task measurable instances of `R4` and `R2`
  per D2c; not rewritten.

### Step 4: Every task type gets the phase (D2) — gate first, then symlinks
- **Planned**: Add the drift assertion to `t/task-type-inference-rubric.t` with the
  `use lib` the file lacks; observe it GREEN before the symlinks; add the three
  symlinks; expect red in exactly the predicted places.
- **Actual**: Assertion 3b added and **observed green before the symlinks landed** —
  the gate was seen gating, which is the whole point of the ordering. Three symlinks
  created; all five types now resolve to the same pool file.
- **Deviations**: **The plan's three-red prediction was right about the window but
  wrong about the timing.** It read as though three test files go red at Step 4. Only
  one does: `t/task-type-inference-rubric.t`, in six subtests (12-14, the canonical
  table; 17-19, the new drift assertion). `t/workflowfiles-v21.t` and
  `t/checkpoint-anchor.t` both derive from `%WORKFLOW_FILES`, which Step 4 does not
  touch, so they stay green until Steps 6 and 7 respectively. No fourth red appeared.

### Step 5: Restructure the inference rubric (D2b)
- **Planned**: Always-required set to `a,b,d,e,f,g,j`; signature to 3 bits `(c,h,i)`;
  delete the `### b —` question and give its slot to the retitled tiebreaker; table,
  algorithm, ambiguity example and add-a-type recipe follow; narrow the two tuple
  regexes in the test.
- **Actual**: All six rubric edits made. The `### b —` question is gone, replaced by
  *Is the correct end state known at the outset?*, which separates `bugfix` from
  `discovery` — they now share the `(1,0,0)` signature, so the algorithm gained an
  explicit clause saying both reach `d == 0` together and the tiebreaker decides
  silently rather than prompting. The old ambiguity example (`bugfix (distance 1) —
  differs in: b`) is impossible output now and was replaced with a live one. Assertion
  3 went green exactly here; the tuple regexes narrowed to `(c,h,i)` so assertion 4
  keeps guarding rather than becoming a regex that can never match.
- **Deviations**: One addition — the add-a-type recipe gained a fourth step naming
  `%WORKFLOW_FILES`. A recipe that lists the symlinks and the rubric table but not the
  hash is a recipe for the exact silent failure Step 4's assertion now catches.

### Step 6: The rest of the test suite
- **Planned**: Invert `t/workflowfiles-v21.t:40-45`; retarget `t/checkpoint-anchor.t`
  TC1 to `chore`; delete `%V21_FILES` from `t/lib/CWFTest/Fixtures.pm`; correct
  `t/plan-mechanical-check.t:248`.
- **Actual**: All four. The inverted subtest now asserts presence across all five types
  rather than just `bugfix`, since that is what the fact now is. `Fixtures.pm`
  delegates to `CWF::WorkflowFiles::V21::get_workflow_files` via a `use lib` derived
  from its own `__FILE__`, so it does not depend on the including test's `@INC`.
- **Deviations**: None to the plan, but **two further stale encodings surfaced and were
  fixed**, both recorded below under Step 7.

### Step 7: `%WORKFLOW_FILES` and the `SubtaskGate` carve-out (D2, D6)
- **Planned**: Add `b-requirements-plan.md` to the three lists; add the legacy-directory
  carve-out to `_blocking_phases`; confirm blast radius zero; add a `t/subtask-gate.t`
  case; fully green afterwards.
- **Actual**: Both landed together. Blast radius confirmed zero before relying on it —
  `git ls-files 'implementation-guide/*/*/a-task-plan.md'` returns nothing, so this
  repo has no subtasks at all and the exposure is entirely in installed projects.
  Two new subtask-gate cases: TC-26 (a finished legacy subtask with no `b-` does not
  block) and TC-27 (a `Backlog` `b-` in the same subtask still does). Suite fully green
  including the drift assertion, which is now the standing gate.
- **Deviations**: **Three.**
  1. **The carve-out condition is simpler than specified, and equivalent.** The plan
     said "non-blocking when the directory holds no `b-` at all AND every other
     expected file is terminal". The second clause is redundant: skipping the `b-`
     changes the outcome only when it was the sole blocker, because any other blocker
     blocks regardless. Implemented as the first clause alone.
  2. **`t/subtask-gate.t` held a fourth prose copy of the per-type sets** (`%FILES`,
     `:40-46`), legacy-shaped. Left alone, the new carve-out would have made every
     existing fixture in that file pass for the wrong reason, hiding TC-26 instead of
     isolating it. Delegated to `V21` like `Fixtures.pm`. TC-5 then needed its
     six-element status list generalised to one per expected file, or the seventh file
     would have been `Unknown` and the test would have been measuring parseability.
  3. **`t/checkpoint-anchor.t` TC18 needed retargeting too**, which the plan did not
     list. It used "a leftover `b-` file in a `bugfix` task dir" as its worked example
     of a reachable branch — the same example `d-` flagged in `cwf-checkpoint-commit`'s
     comments. Retargeted to `chore`/`c-`. The branch is still reachable; only the
     example ceased to exist.

### Step 8: The deterministic check (D5)
- **Planned**: One comparison at `plan_type == requirements`, on the existing
  `@findings`/`render` path, bounded by the heading's presence, six dispositions,
  quoting nothing.
- **Actual**: `standing_requirements_check` added, all dispositions implemented, and
  eleven new cases in `t/plan-mechanical-check.t` — including TC-R10, which asserts
  against an instruction-shaped fixture that no substantive word of the deviating body
  appears in the finding text. No echo, and therefore no normaliser: `normalise()` is
  script-local to `alignment-resolve` and unreachable, and the finding quotes nothing
  anyway. All seventeen new assertions passed first run.
- **Deviations**: **One defect found, by the check's first live run on this task's own
  b-file.** It emitted `Wide character in print at ArtefactHelpers.pm line 73` and
  wrote a mangled byte stream. Cause: `atomic_write_text` declares `binmode ':raw'`, so
  its contract is BYTES and the caller owns the encoding — and the em-dash in the new
  finding text was the first non-ASCII character ever to reach it from this script.
  Fixed here by encoding at the callsite. The same gap is latent in **eight** other
  callers that pass text to the same sub, several of which interpolate repo-derived
  paths or model-generated text; that is beyond this task's subject and is recorded as
  a Medium backlog entry rather than swept in silently.

### Step 9: The doc sweep
- **Planned**: Pointers for `workflow-overview.md` and `decomposition-guide.md`; delete
  the dead `cwf-project.json` templates block; D4 reconciliation in three homes; the
  requirements-phase doc and skill; the abstraction, `plan-review.md`,
  `cwf-checkpoint-commit`'s two comments, shared-rules and the two agent files.
- **Actual**: All fourteen edits made. **The plan's claim that four of five
  `workflow-overview.md` rows are wrong is confirmed, and each is recorded here so the
  change is not read as this task's regression**: `Bugfix: 7 steps (a, c, d, e, f, g,
  h)` had the right count but listed `h`, omitted `j`, and claimed bugfix "skips
  retrospective"; `Hotfix: 5 steps` was seven; `Chore: 4 steps` was six; `Discovery: 7
  steps` was eight and wrongly omitted `f`. Only `Feature` was correct.
  `decomposition-guide.md:76` was correct until Step 7 and would have become wrong.
  The `cwf-project.json` block was verified to have no reader, no schema reference and
  no shipped equivalent before deletion. `cwf-checkpoint-commit` took **comment changes
  only, no logic change** — but its *behaviour* for legacy directories changed anyway,
  because `expected_files` is keyed by task type alone; the comment now says so.
- **Deviations**: The two `.claude/agents/` files sit on a path the session sandbox
  mounts read-only, so both the `chmod` and the edit needed the sandbox override. Not a
  plan defect — an environment fact worth recording for the next task that edits them.

### Step 10: Task 260's own requirements phase (D6)
- **Planned**: Do **not** point the copier at the task directory; create into a scratch
  destination, copy only the b-file across, `diff` it against the contract, delete the
  literal scratch path, run `/cwf-requirements-plan 260`, expect status to drop.
- **Actual**: Followed exactly. `task-workflow create --destination=<scratch>/b-copy`,
  verified verbatim by `diff`, `b-requirements-plan.md` copied in alone — `a-`, `c-`,
  `d-` and `e-` are untouched in `git status`, which is what the prohibition protects.
  Literal scratch destination removed. Status dropped to 25% with a `Backlog` b-file,
  as predicted, and `workflow-manager status 260 --workflow` **lists** the b-file —
  the criterion that fails if `V21.pm` were not updated alongside the symlinks.
- **Deviations**: **The requirements phase found a real defect in its own file, via the
  check this task ships.** The first `plan-mechanical-check --plan-type=requirements`
  run reported the b-file's section as 29 lines against the convention's 21: an
  explanatory paragraph written between `## Standing Requirements` and
  `## Functional Requirements` had been absorbed into the block's section. Moved under
  `## Goal`; the check now reports clean. This is the mechanism catching exactly what
  it was built to catch, on its first live use, against its own author.

### Step 11: Verification
- **Planned**: Suite green; validate clean and modes as captured; five symlinks
  resolving to one file; status lists the b-file; a throwaway task of every type
  carries `R1`–`R4`; `/cwf-new-task` still resolves `bugfix` and `discovery` distinctly;
  the R1 grep; the four untouched files; no `**Template Version**` change.
- **Actual**: `prove -r t/` green (91 files, 1549 tests). `cwf-manage validate` OK, and
  every recorded file's on-disk mode equals what its step captured. All five
  `.cwf/templates/*/b-requirements-plan.md.template` resolve to the one pool file.
  A throwaway creation of **all five types** into scratch destinations carried `R1`–`R4`
  verbatim and in order, verified by `diff` per type. The R1 sentence appears in the
  convention, in this task's own b-file and plan docs, and in **no** template, skill,
  agent body or `cwf-agent-shared-rules.md`. `cwf-plan-reviewer-misalignment.md`,
  `alignment-resolve`, `.cwf/install-manifest.json` and `INSTALL.md` are all unmodified
  in `git status`, so their `sha256` values are unchanged. No `**Template Version**`
  value changed anywhere.

## Blockers Encountered

None. Three harness frictions worth recording, none of which blocked:

- `.claude/agents/` is read-only under the session sandbox; the two agent-file edits
  required the sandbox override for both `chmod` and write.
- Agent definitions are session-cached, so the three agent/shared-rules edits are not
  live in the session that made them. Their verification is **textual**, as `d-`'s
  Known Limits already states — this is not a behavioural test and `g-` should not read
  it as one.
- The synthetic-repo fixtures need `--baseline-commit`, since a freshly `git init`-ed
  tempdir has no HEAD to resolve.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed — all eleven
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed — `FR1`–`FR10` and
      `NFR1`–`NFR5`, written in the same phase and checked against what was built
- [x] All design guidance in c-design-plan.md followed — D1, D2, D2b, D2c, D3, D4, D5,
      D6, D7, with the three `d-` deviations and the further ones recorded above
- [x] No planned work deferred without user approval
- [x] If work deferred: n/a — nothing planned was deferred. One **new** finding
      discovered in flight (the `atomic_write_text` bytes-vs-text contract, latent in
      eight other callers) was fixed at this task's own callsite and the wider audit
      recorded as a Medium backlog entry, per "record findings immediately"

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Changeset Review

Five reviewers launched, five reports captured, five reconciled from disk
(`security-review-classify --phase implementation-exec --expect improvements,misalignment,robustness,security,best-practice`
— five `<reviewer>: findings` lines, no `missing:` line, `changeset-context: present`).
Reports preserved under `changeset-reviews/implementation-exec/`, each with the author
response at its head.

Changeset: 84 files, 6470 lines (995 production), anchor `c34cc20`, 40 excluded.

**Twenty-one findings raised; nineteen applied, two declined with reasons.** Four were
defects in code this phase had already written, and the review is the reason they are
not shipping.

### Security Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/implementation-exec/security.md`

Two real defects, both fixed and both now tested. **An empty template anchor carried
`undef` line numbers into a mid-copy splice**, aborting *inside* `copy_templates` after
the directory and `a-task-plan.md` had been written — breaching the abort-before-any-write
invariant the pre-flight ordering exists to uphold, and reachable by the ordinary edit of
trimming the anchor's placeholder comment. Fixed at the root: `md_section` now returns
the located text and range with `'empty'`, since the section *was* located and only its
body is empty. One part of finding 3 is refuted: the operand-not-direction marking does
travel with the payload — it is the block's own final clause.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/implementation-exec/best-practice.md`

**The most consequential finding of the review.** The copier read and wrote templates
with **no encoding layer**, while `md_section` returns a decoded character string
containing U+2014 — and the copier was the one script on this path that never called
`check_perl5opt()`. Without `PERL5OPT=-CDSLA` the write emits "Wide character in print"
and latin-1-upgrades any non-ASCII in `{{description}}` into mojibake, whereupon
`plan-mechanical-check` — which decodes both sides — reports a deviation on that task
**forever**. That is precisely the "a finding on every task that nobody wrote" failure
`md_section` exists to prevent, arriving through the back door. Both opens now declare
the encoding, `main()` calls `check_perl5opt()`, and TC-L pins the codepoint.

### Improvements Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/implementation-exec/improvements.md`

**The highest-value finding, because fixing it removed a hazard two other lenses had
only patched.** The duplicate-section probe hand-rolled a fork-and-silence loop that
redirected the **process-global** STDERR and restored it afterwards — putting the ability
to report any failure on a code path that could itself fail. `CWF::Common::run_quiet`,
in the same module and already exported, redirects in the *child*. The probe now uses
it: ~17 lines deleted and the failure class gone rather than guarded. `run_quiet` gained
a list-context raw-`$?` return so signal death stays distinguishable from exit 0, which
matters because here 0 means `multiple`.

### Robustness Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/implementation-exec/robustness.md`

**`find_git_root()` was unguarded in the copier**, where its sibling consumer guards it.
The reasoning is what makes this sharp: this script *deliberately* supports a non-git
tree — `find_templates_directory` carries three relative fallbacks for exactly that — so
the new half hard-aborted the case the old half exists to serve, with a message naming a
filesystem-root path. The `.cwf` root now derives from the already-resolved
`$templates_dir`, which fails safe and keeps both halves reading one tree.

### Misalignment Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/implementation-exec/misalignment.md`

**Three stale-doc misses this phase's own sweep should have caught**, plus a label
collision. The three new pointers used the retired unquoted `§` form — invisible to
`CWF::Validate::SectionRefs`, and they were the only three such citations in `.cwf/`. The
pointers this change created to make one table canonical were the ones nothing could
check. Also: `DESIGN.md` still said a chore skips requirements, `workflow-steps.md` still
taught skipping the phase this change makes universal, and the new findings used
`kind => 'high-signal'` — which the report's own legend defines as a *path* finding.

### Declined, with reasons

- **Widen the shared-rules pointer fix to the other eight agent definitions.** Correct
  that the fix is right centrally. **Not folded in here**, because
  `.claude/agents/cwf-plan-reviewer-misalignment.md` is on this task's explicit
  NOT-EDITED list with its `sha256` required unchanged — the guard against D5's
  enforcement drifting back into a review lens — so editing it would break an invariant
  Step 11 verifies. Recorded as a Medium backlog entry naming all eight files, the
  replacement wording, and that constraint as the reason it needs its own task.
- **Replace `standing_requirements_path()` with a constant.** It is D7's named
  resolution point, fixed by `c-` as a design decision; `b-`'s FR10 now attaches a
  security property to it. A constant gives the naming but is not a place to add
  resolution logic.

Two further items accepted rather than fixed, both recorded in the preserved reports:
`copy_templates`' sixth positional parameter (the sub was already over the threshold;
changing its signature is a different task), and `run_helper`'s second copy in the new
test file (Rule of Three — the third caller will make the move obvious).

## Open For The Owner
Carried forward from `d-` and not settled here, because neither is the exec phase's to
decide:

1. **D2's `hotfix` question is still OPEN in `c-`.** This phase implemented D2 as
   written: `hotfix` gets the phase like the other four. The recorded alternative —
   the file still lands, so `R1`–`R4` still reach every task, but
   `workflow-steps/requirements.md` states that a `hotfix` b-phase **may** default to
   `Skipped` — remains one paragraph, and nothing built here forecloses it.
2. **The `{{standingRequirements}}` token alternative**, rejected at `d-`'s review on
   the owner's stated preference for a self-documenting anchor rather than on the
   merits. Now that the splice is built, its cost is concrete and measurable: the
   second reader call, the range re-verification and the fenced-block boundary case —
   roughly half of `standing_requirements_preflight` and all of
   `splice_standing_requirements`. Still the owner's call, and still blocked only by
   that preference.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

- **The plan's empirical claims about the reader were the ones that broke.** Three of
  the five Step 2 deviations were plan assertions about `cwf-markdown-reader`'s
  behaviour that a three-line test disproved: the line-prefix format, which side of
  `--exact` is trimmed, and what "empty" means for a section that always carries its
  own heading. Each had been reasoned to rather than run. The plan itself had already
  learned this lesson once — its Known Limits withdraw a false "first invocation" claim
  on exactly these grounds — and it still shipped three more of the same shape.
- **The check found a real defect in its own author's file on its first live run.**
  Not a fixture, not a contrived case: a paragraph written between the block and
  `## Functional Requirements` was silently absorbed into the block's section. That is
  the strongest evidence available that the heading-bounded comparison is the right
  mechanism, and it arrived for free.
- **A stale duplicate hides in the fixture layer, not just the source.** The per-type
  step set had **four** encodings, not the two the design named: `%WORKFLOW_FILES`, the
  symlinks, `t/lib/CWFTest/Fixtures.pm` and `t/subtask-gate.t`. Both test copies were
  legacy-shaped, and the second would have made every fixture in its file pass for the
  wrong reason — a carve-out silently validating itself. Worth asking, on any
  de-duplication task, what the *tests* believe.
- **"No logic change" is not "no behaviour change."** `cwf-checkpoint-commit` took
  comment edits only, yet its behaviour for legacy directories changed, because
  `expected_files` is keyed by task type alone and the change is retroactive. The same
  retroactivity is what made the `SubtaskGate` carve-out necessary. A data edit reached
  further than the code edits did.
