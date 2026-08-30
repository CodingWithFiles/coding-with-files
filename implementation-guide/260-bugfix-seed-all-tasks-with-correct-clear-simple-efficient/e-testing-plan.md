# Seed all tasks with correct/clear/simple/efficient - Testing Plan
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.1

## Goal
Verify that a task created after this change carries `R1`–`R4` verbatim and in order for
every task type; that the wording is defined in **exactly one** shipped file and reaches
the b-file by a deterministic splice; that the splice fails loudly rather than shipping an
empty, doubled or truncated block; that the deviation check fires on a difference and stays
silent in the pre-change window without ever reading a failure as clean; that the two
encodings of the per-type step set land together and that the new gate proves it; that no
file states a contradicting ordering, numbering or step set; and that the thirteen-file
hash refresh leaves the integrity manifest clean with no permission widened.

**This revision is written against `d-implementation-plan.md` revision `08ed12668760`.**
The previous revision targeted a design two revisions old — it asserted a second verbatim
copy of the four in `cwf-agent-shared-rules.md`, an eight-file manifest, and a check
bounded by `**Template Version**`. All three are gone, so TC-1, TC-6 and the Known Limits
are replaced, not amended.

## Test Strategy
### Test Levels
This task ships one new convention doc, one shared sub pair, two helper capabilities,
symlinks, tests and text. The levels that apply:
- **Content tests** — the shipped bytes are what the design fixed, and they exist in one
  place only (TC-1, TC-2)
- **Unit** — the shared `md_section` contract, including every failure mode (TC-11);
  the splice's abort paths (TC-12); the deviation check's dispositions (TC-13)
- **Integration** — the template pipeline delivers the block to a real copy (TC-3)
- **Regression** — `prove -r t/`, including the three tests this change inverts and the new
  drift assertion (TC-7, TC-8)
- **Corpus tests** — no other file contradicts the new ordering, numbering or step sets,
  and the four appear verbatim in exactly one shipped file (TC-4, TC-5, TC-9)
- **Integrity test** — manifest and permissions clean after the refresh (TC-6)
- **Fail-closed test** — the `SubtaskGate` carve-out (TC-14)
- **Self-application** — task 260's own b-file (TC-10)

Not applicable, and why: no performance tests — the splice adds two subprocess calls to
task creation, which is interactive and already runs several helpers, so there is no hot
path and no NFR to measure against; no database, so the test-database rule does not arise.

**TC-8 and TC-11 are the two cases this plan exists for.** TC-8 because the previous
revision had no test that could fail if the symlinks and `%WORKFLOW_FILES` diverged. TC-11
because four of five plan-review lenses independently found that the shared sub's specified
contract admitted **silent success** on three distinct failures — a signal-killed reader, a
fork failure, and a duplicate heading — each of which ships a wrong or partial block with
no abort and leaves the deviation check comparing like against like and reporting clean.
A test suite that does not force those three states is not testing the control.

### Test Coverage Targets
- **Every file the d-plan modifies** is asserted by at least one test case
- **Every task type** is covered for the block's presence — TC-3 directly for one, TC-3b
  structurally for the other four, and TC-8's assertion for all five at the enumeration
  level
- **Every error kind `md_section` can return** has a test that produces it (TC-11), and
  every one of the five splice aborts has a test that triggers it (TC-12)
- **Regression**: `prove -r t/` green at the end, with the red states in between recorded
  rather than skipped over

## Test Cases
### Functional Test Cases

- **TC-1**: The four are defined in exactly one shipped file, byte-identical to the contract
  - **Given**: `.cwf/docs/conventions/standing-requirements.md` created (d-plan Step 1), and
    the contract scratch file
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-260/standing-requirements.txt`
    holding the fenced source of truth from
    [The standing-requirements block (contract)](c-design-plan.md#the-standing-requirements-block-contract)
  - **When**: the convention's `## Standing Requirements` section is extracted and `diff`ed
    against that file
  - **Then**: `diff` reports no difference. A paraphrase of R2 or R3 — the failure an
    eyeball check misses — fails here
  - **And (the inverse, which is the point)**: `grep` the R1 sentence across the tree. It
    appears in that convention **and nowhere else** in a shipped file — not in
    `b-requirements-plan.md.template`, not in `cwf-agent-shared-rules.md`, not in any skill
    or agent body. **This replaces the previous revision's "two copies exist by design"
    assertion, which is now exactly backwards**: D1 gives the four one definitional home and
    D3 gives shared-rules a pointer, so a second verbatim copy is a failure, not a
    requirement
  - **And**: the b-template carries the **anchor** section (placeholder prose naming the
    source), and the anchor body does **not** contain R1–R4

- **TC-2**: The block preserves the user's wording, including US spelling
  - **Given**: the convention doc
  - **When**: `grep` for `optimize` and `optimization` in the block
  - **Then**: both present. The repo's British-spelling convention is deliberately not
    applied — the text is a quotation (`c-` Constraints). A "corrected" spelling is a
    failure, not a fix

- **TC-3**: The copier splices the block into a real bugfix task
  - **Given**: the convention, the anchor, the splice, the three new symlinks and the
    `V21.pm` edit, all landed
  - **When**: `task-workflow create --task-type=bugfix --task-num=<throwaway>
    --description=... --destination=<scratch>/tc3/` (absolute destination)
  - **Then**: `b-requirements-plan.md` is present, its `## Standing Requirements` section
    `diff`s clean against the contract scratch file, the **anchor's placeholder prose is
    absent** (it must never ship), the section sits immediately above
    `## Functional Requirements`, and no `{{...}}` placeholders remain anywhere in the file
  - **Guards**: the destination is a scratch path, so there is no branch, no task-stack push
    and nothing under `implementation-guide/` involved. Delete only the literal captured
    destination path — never a glob, never one re-derived from a task number.
    `task-workflow.d/create:19-20` is a pure `exec` into `template-copier-v2.1` and does no
    git work; the branch and stack come from the `/cwf-new-task` skill, which is not used here
  - **And (negative)**: `copy_templates` has no single-file mode and writes unconditionally
    (`:479` records `-f $dest_file` for reporting only, `:505` warns *after* the fact), so a
    `--destination` pointing at a real task directory would rewrite its existing phase files.
    This case must never be run against `implementation-guide/`

- **TC-3b**: All five task types resolve to the same source
  - **Given**: the five `.cwf/templates/<type>/b-requirements-plan.md.template` entries
  - **When**: `ls -l .cwf/templates/*/b-requirements-plan.md.template`
  - **Then**: five entries, all symlinks to `../pool/b-requirements-plan.md.template`. With
    TC-3 this covers all five types: the copier resolves the symlink and splices into the
    pool file's anchor, and none of the substituted variables appear in the block. Record
    the listing as the evidence
  - **And**: a throwaway create for each of the remaining four types carries R1–R4 verbatim
    — cheap, and it is the only thing that proves the splice is not type-conditional

- **TC-4**: `FR4` still means only the security threat categories
  - **Given**: the full changeset
  - **When**: `grep -rn 'FR4' .cwf .claude docs t`
  - **Then**: every hit is the `FR4(a–e)` threat model. Nothing this task adds gives `FR4` a
    second meaning, and `b-requirements-plan.md.template` still numbers task requirements
    from `FR1`

- **TC-5**: The design-priority ordering is subordinated, not duplicated
  - **Given**: the full changeset
  - **When**: `grep -rn 'Testability → Readability'` across the repo
  - **Then**: exactly three hits — `c-design-plan.md.template`, `workflow-steps/design.md`,
    `cwf-design-plan/SKILL.md` — each priority list intact. `design.md` carries the full
    reconciliation; the other two carry the one-line subordinating clause naming where the
    rationale lives. Per D4 this is deliberately **not** three copies of the same paragraph,
    so three identical long strings would be a failure here, not a pass

- **TC-6**: The integrity manifest is clean, and nothing was widened
  - **Given**: the **thirteen** hash-recorded files in the d-plan's table — twelve edited
    plus one added — their `sha256` entries refreshed in the same commit as their edits,
    modes restored to the values captured before `chmod u+w`
  - **When**: `cwf-manage validate`
  - **Then**: clean. **If it is not clean, stop and surface the violation** — never
    recompute hashes to silence it, never bump a permission above its recorded value
  - **And (the case that motivated this)**: `stat -c '%a'` on each matches its own pre-edit
    capture, and `actual & ~recorded == 0` holds for each. Specifically
    `cwf-agent-shared-rules.md`, `central-template-pool.md`, `plan-review.md` and
    **`glossary.md`** are `0400`, not `0444` — **four files, not the three the previous
    revision named**; `glossary.md` was absent from `c-`'s table and is the reason the count
    moved. Recorded permissions are a ceiling and `validate` passes either way, so this
    assertion is the only thing standing between a correct restore and a silent widening
  - **And**: `Common.pm`, `V21.pm` and `SubtaskGate.pm` have no `permissions` key, so only
    their `sha256` is asserted
  - **And**: exactly **one** new manifest entry
    (`.cwf/docs/conventions/standing-requirements.md`, `0444`), and **no** manifest entry is
    removed — `CWF::TemplateCopier::Core` stays recorded and unedited despite being unused
  - **And**: `cwf-plan-reviewer-misalignment.md`, `alignment-resolve`,
    `.cwf/install-manifest.json` and `INSTALL.md` are **unmodified** and their `sha256`
    values unchanged. If the misalignment agent was edited, enforcement has drifted back
    into a lens

- **TC-7**: The expected-red set is exactly three, and the suite ends green
  - **Given**: the change landed in the d-plan's step order
  - **When**: `prove -r t/` (bare — `PERL5OPT` is already in the settings env) after Step 4,
    and again after Step 7
  - **Then**: between Steps 4 and 7 exactly three tests fail —
    `t/task-type-inference-rubric.t`, `t/workflowfiles-v21.t`, `t/checkpoint-anchor.t` — and
    after Step 7 the suite is green. A **fourth** unexpected failure is a finding, not
    noise; so is any of the three passing when it should be red, since that means the edit
    did not land. No test is disabled or skipped to reach green
  - **And**: the six other tests that mention `b-requirements-plan.md` or a per-type template
    directory (`t/reviewer-report-contract.t`, `t/backlog-manager.t`,
    `t/security-review-changeset.t`, `t/stop-uncommitted-changes-warning.t`,
    `t/validate-templates.t`, `t/validate-workflow.t`) stay green throughout — they build
    synthetic fixtures, and if one goes red the change reached further than the plan says

- **TC-8**: The new drift gate actually fires
  - **Given**: the assertion added to `t/task-type-inference-rubric.t` comparing
    `CWF::WorkflowFiles::V21::get_workflow_files($type)` against `discover_steps($type)`
  - **When**: three observations, in this order —
    1. before any symlink lands, on today's tree
    2. after the symlinks land but before the `V21.pm` edit (the natural state between
       d-plan Steps 4 and 7 — no contrivance needed)
    3. after `V21.pm` lands
  - **Then**: green, **red**, green. Observation 1 matters because an assertion that was
    never green proves nothing when it later goes red; observation 2 is the half-landing
    this gate exists to catch, and it is reached for free by the planned step order
  - **And**: record all three in `g-`. This is the only test in the suite that fails if the
    per-type step set is landed in one encoding and not the other

- **TC-9**: No file states a per-type step set, phase count or "has no `b-`" claim that
  contradicts D2
  - **Given**: the full changeset
  - **When**: check each file the d-plan names as a restatement — `task-type-inference.md`,
    `central-template-pool.md:12`, `plan-review.md:89`, `cwf-checkpoint-commit:230-231` and
    `:263-264`, `t/plan-mechanical-check.t:248`, `t/lib/CWFTest/Fixtures.pm` — plus a `grep`
    for `has no b-`, `no b-`, and per-type file counts across `.cwf`, `.claude`, `docs` and `t`
  - **Then**: none contradicts the new step sets
  - **And (changed from the previous revision)**: `workflow-overview.md:46-50` and
    `decomposition-guide.md:76` now hold a **pointer** to `task-type-inference.md`
    § Canonical Step Sets, not corrected inline counts — so the assertion is that neither
    file states a step set at all, and the canonical table is correct and under test via
    assertion 3 of `t/task-type-inference-rubric.t`. The four pre-existing
    `workflow-overview.md` errors are recorded individually in `f-` so the change is not
    read as this task's regression
  - **And**: `implementation-guide/cwf-project.json` no longer has a `templates` key, and
    `cwf-manage validate` plus `t/validate-config.t` are unaffected by its removal
  - **And**: `/cwf-new-task` with `<type>` omitted still resolves `bugfix` and `discovery`
    distinctly via the D2b tiebreaker rather than prompting

- **TC-10**: Task 260's own requirements phase (D6)
  - **Given**: d-plan Step 10 complete
  - **When**: read
    `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/b-requirements-plan.md`
  - **Then**: it carries `R1`–`R4` **verbatim** (`diff` against the contract scratch file),
    not merely exists; no `{{...}}` placeholders remain; and the task's `a-`, `c-` and `d-`
    files are **unmodified** — `git status` shows the b-file as the only addition
  - **And**: `workflow-manager status 260 --workflow` **lists** the b-file. This is the
    assertion that fails if `V21.pm` was not updated alongside the symlinks; checking only
    that the file exists on disk passes under that bug
  - **And**: `workflow-manager status 260` reports a *lower* percentage than before. That is
    correct behaviour for a `Backlog` phase file, and `g-` must say so, or it will be read
    as a regression

- **TC-11**: `md_section` returns the right kind for every failure — none of them silently
  - **Given**: the shared sub in `CWF::Common` (d-plan Step 2), exercised by `t/common.t`
  - **When**: each state is produced deliberately
  - **Then**:
    | state produced | expected `$errkind` |
    |---|---|
    | section present at level 2 | `undef`, with text and a correct line range |
    | title matches only at level 3 | `'nomatch'` |
    | heading merely *contains* the needle | `'nomatch'` (the `--exact` bound) |
    | two exactly-duplicate level-2 headings | **`'multiple'`** |
    | heading with a trailing space | `'nomatch'` (`--exact` is untrimmed) |
    | unreadable file | `'readfail'` |
    | `$MARKDOWN_READER` `local`-pointed at a missing path | `'readfail'` |
    | heading present, body empty | `'empty'` |
  - **And (the three that motivated the case)**: the duplicate-heading row is the one an
    earlier plan revision had no way to detect — `-n 1` yields exit 0 and the first body
    with no stderr note, so both consumers silently agree on the wrong section. The
    `local`-pointed row is why the reader path is an overridable package variable rather
    than `$FindBin::Bin`. **Signal death**, if it can be produced portably, belongs here
    too; if it cannot, `g-` says so explicitly rather than leaving the row unmentioned —
    it is the case where `$? >> 8` is 0 and a truncated section reads as success
  - **And**: `$errkind` is the **first** returned value, so `my ($text) = md_section(...)`
    cannot compile to something that discards it — assert the position, not just the value
  - **And**: normalisation strips trailing whitespace per line and the final newline **and
    nothing else** — heading matching is explicitly not normalised

- **TC-12**: The splice aborts loudly, and leaves no task behind
  - **Given**: `t/template-copier-standing-requirements.t`, forking and `exec`ing the real
    `template-copier-v2.1` (the pattern of `t/template-copier-baseline-default.t:26-45`)
  - **When**: each of the five abort conditions is constructed
  - **Then**: each exits non-zero, names the resolved file in its message, and — the part
    that matters — **no task directory exists afterwards**. That is the pre-flight
    requirement: `copy_templates` `make_path`s then writes file-by-file in sorted order, and
    `b-` sorts after `a-`, so an error raised mid-loop would leave a directory holding a
    written `a-task-plan.md`
  - **And**: the happy path splices text byte-identical to the convention's section, with a
    fenced block inside a sibling section not breaking the range, and `{{`-shaped text in
    the convention surviving **unsubstituted** (proving the splice runs after
    `substitute_variables`)
  - **And**: a template set containing no b-template makes the whole pre-flight a no-op —
    task creation succeeds. Without this, a project that removed a symlink would have all
    task creation aborted by a check about a file it does not use

- **TC-13**: The deviation check fires on a difference and never on a failure it cannot see
  - **Given**: `t/plan-mechanical-check.t`, which already forks and `exec`s the real helper
    (`:24`, `:96`)
  - **When**: each disposition is constructed
  - **Then**: matching section ⇒ **no** finding; differing ⇒ finding; section absent from
    the b-file ⇒ **no** finding (the pre-change window); convention absent, empty or
    unreadable ⇒ **finding**, never silence; `'multiple'` on either side ⇒ finding;
    b-file heading present with an empty body ⇒ finding; `plan_type != requirements` ⇒ no
    comparison attempted at all
  - **And (the security assertion)**: with a fixture whose b-file section body is
    instruction-shaped prose, the finding text contains **no substring of that body**.
    Assert it directly against the fixture rather than asserting the absence of a quoting
    mechanism — this is what stops the check becoming the delivery path for the payload it
    detects
  - **And**: normalisation is trailing whitespace and the final newline and nothing else, so
    an editor touching either file cannot manufacture a finding

- **TC-14**: The `SubtaskGate` carve-out lets a finished legacy subtask stay terminal
  - **Given**: `t/subtask-gate.t` with a constructed fixture — this repo has **no** subtask
    directories (`git ls-files 'implementation-guide/*/*/a-task-plan.md'` returns nothing),
    so this is tested, not observed
  - **When**: a parent has a `bugfix` subtask holding **no** `b-` file at all, every other
    expected file terminal
  - **Then**: the parent may enter `f`–`j`
  - **And (the case the carve-out must not swallow)**: the same subtask holding a `b-` file
    with a non-terminal status **still blocks**. A carve-out that also excuses a partially
    written phase would defeat completeness condition 1 rather than narrow it
  - **Why it matters**: without the carve-out the `%WORKFLOW_FILES` edit is retroactive and
    permanently blocks parents of already-finished legacy subtasks with `exit 3`, no
    override, and the only remedy being the retrofit D6 forbids

### Non-Functional Test Cases
- **Security**: TC-6 and TC-13's "and" clause are the security tests.
  - **`FR4(c)` integrity** — the threat is the integrity of the file that defines what `R3`
    means. `0444` plus a manifest entry is the control; a widening restore would degrade it
    invisibly, which is why TC-6 asserts the *captured* mode rather than the recorded one.
    Read-only modes are an accident-guard on *casual* edits, not a freeze: twelve of the
    thirteen files are deliberately improved by this task through the hashed path.
  - **`FR4(a)` command construction** — TC-11 is where the bound is actually tested: the
    exec target resolved from `__FILE__` (not the caller's `$FindBin::Bin`, which TC-11's
    `local`-pointed row exercises), list form, and a `--` terminator so a leading-dash
    argument cannot be consumed as an option. The reader is itself hash-recorded, so a
    fixed target keeps the exec inside the hash boundary — a claim that only holds under
    `__FILE__` resolution, which is why the row testing it is not optional.
  - **Prompt-injection surface** — TC-13's no-substring assertion, and TC-3's check that the
    spliced block carries the operand-not-instruction line into every b-file.
- **Reliability**: TC-12's "no task directory afterwards" and TC-10's "a-/c-/d- unmodified"
  are the reliability cases. The destructive potential in this task is entirely in the
  copier's unconditional write, and both cases pin it.
- **Performance / Usability**: not applicable. Two subprocess calls added to an interactive
  path that already runs several helpers; no user-facing interaction changed beyond text an
  author reads and one extra phase per task type.

## Test Environment
### Setup Requirements
- The repo on `bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient`, working tree
  clean before TC-3 and TC-10
- The contract scratch file and TC-3's destination under
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-260/`, per
  `.cwf/docs/conventions/tmp-paths.md`; nothing written into the project tree
- No database is involved, so the test-database rule does not arise
- **Agent definitions are session-cached**, so the three agent/shared-rules edits are
  verified textually in this session; see Known Limits

### Automation
- TC-7 and TC-8 are `prove -r t/`, and TC-8's red observation comes free from the planned
  step order
- TC-11 through TC-14 are automated, in `t/common.t`, a **new**
  `t/template-copier-standing-requirements.t`, `t/plan-mechanical-check.t` and
  `t/subtask-gate.t`
- TC-1 through TC-6, TC-9 and TC-10 are deterministic single commands, run and recorded in
  `g-testing-exec.md`
- **One new test file and one new assertion.** The previous revision said "no new test
  file", which was right for a design whose only code change was a hash literal. This
  design adds a shared sub with eight failure states, a copier capability with five abort
  paths and a deterministic check with seven dispositions — leaving those to manual
  Validation bullets on hash-recorded scripts is what the plan review objected to. The new
  file tests the **script**, not `CWF::TemplateCopier::Core`, which `t/templatecopier.t`
  covers and which no production path uses (`d-` Deviation 1)

## Known Limits
- **The three agent/shared-rules edits cannot be behaviourally tested in the session that
  makes them.** Agent definitions load at session start, so TC-6 is an integrity test and
  the wording check is textual. A live check that a reviewer actually cites `R3` needs a
  later session — and `g-testing-exec.md` must say so rather than implying the behaviour
  was observed.
- **A close paraphrase is now caught, and this limit is narrower than the previous revision
  recorded.** That revision said "nothing tests that a paraphrased block is caught" because
  D5's control was a lens judging equivalence. D5 is now a byte comparison, so TC-13's
  "differing ⇒ finding" covers a paraphrase exactly. What remains uncaught is a b-file whose
  **entire** `## Standing Requirements` section is deleted: the heading bound cannot
  separate that from a pre-change file. That is deliberate, and the changeset diff is the
  remaining control — both deletions show as removed lines to the changeset reviewers.
- **No test covers the straddling window** (a b-file created before this change, authored
  after it). The check is bounded by the heading's presence so that case is explicitly not a
  finding; testing it would assert a behaviour the design declines to have. Note this bound
  is the **heading**, not `**Template Version**` — the previous revision of this file said
  the latter, and that bump is withdrawn entirely.
- **Nothing re-checks a b-file reworded *after* its requirements review.** The check is a
  plan-review resolver, so it runs when a requirements review runs. Closing this means a
  commit-time or `validate`-time check, which is a larger surface than this task takes.
- **TC-8 proves the gate fires on a half-landing, not that the two encodings are one
  thing.** Detection is not removal; the derivation refactor stays a backlog chore.
- **TC-14 is a constructed fixture, not an observation.** This repo has no subtasks, so the
  fail-closed behaviour that matters to installed projects is tested against a fixture the
  test itself builds. That is the strongest available evidence here and it is weaker than a
  real case.
- **Signal death may not be producible portably** in TC-11. If it is not, the row is
  recorded as untested in `g-` rather than quietly dropped — it is the failure mode that
  reads as success, so an unmentioned row would be the worst outcome.

## Validation Criteria
- [ ] TC-1 through TC-14 all pass, each with its command and output recorded in `g-`
- [ ] TC-6 clean, all thirteen recorded files matching their own pre-edit capture — `0400`
      where it was `0400`, never widened to the recorded `0444` — and `actual & ~recorded
      == 0` asserted per file
- [ ] Exactly one new manifest entry; none removed; the four not-edited files' `sha256`
      unchanged
- [ ] TC-7's red set is exactly three tests, and the suite ends green with none disabled
- [ ] TC-8's green→red→green sequence recorded in full; a missing red observation
      invalidates the gate
- [ ] TC-11 produces every error kind the sub can return, including `'multiple'` and the
      `local`-pointed `'readfail'`; any row that could not be produced is named in `g-`
- [ ] TC-12 leaves no task directory behind on any of the five aborts
- [ ] TC-13's no-substring assertion runs against an instruction-shaped fixture body
- [ ] TC-3 and TC-10 leave no throwaway artefact in the project tree, and the task's
      `a-`/`c-`/`d-` files are byte-unchanged
- [ ] No `**Template Version**` value changed anywhere
- [ ] Every file in the d-plan's Files to Modify is covered by at least one test case

## Decomposition Check
- [x] **Time**: No — fourteen cases; four are automated test files, the rest single commands
      plus one `prove` sequence
- [x] **People**: No
- [x] **Complexity**: No — one concern, verified from several angles
- [x] **Risk**: The copier's unconditional write is the only destructive surface, and TC-12's
      "no task directory afterwards" plus TC-10's unmodified-files assertion both pin it
- [x] **Independence**: No — TC-8's observations are interleaved with the d-plan's steps by
      design

**Verdict**: 0 of 5 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 260
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All 14 planned cases were executed and passed (TC-7 and TC-11 with recorded
corrections — the three-red *set* was right, its implied *timing* was not, and one
planned `md_section` case asserted behaviour that does not exist). Two further cases
were added at the `f-` changeset review (TC-K, TC-L) and two more at the `g-` review
(TC-M, TC-R12), giving 16 executed against 14 planned. Suite 1513 → 1556, all
successful.

This plan's one forward-looking demand was met: it asked for the signal-death row to be
either named or explicitly recorded as untestable. It is producible — by pointing the
overridable reader at a script that emits a plausible partial section and then kills
itself — so it is tested rather than merely decoded.

## Lessons Learned

- **A test plan cannot foresee the defects a review will find, and should not pretend
  to.** Four of the sixteen executed cases did not exist when this plan was written.
  Recording them in `g-` rather than retrofitting them here keeps the plan honest about
  what it actually foresaw.
- **The suite was green through four real defects.** Every one is a failure of the
  environment or the boundary — a missing encoding layer, a permitted-but-unexercised
  branch, an absent repo, a global handle — and fixtures normalise exactly those. That
  is a structural limit of this plan's approach, not an oversight in it.
- **Assert the property a partially-broken implementation would still fail.** TC-3's
  byte-identical `diff` passes on a *symmetrically* mangled pair, so it could not see
  the encoding defect; TC-L pins the codepoint after decoding, and TC-R12 asserts on
  stderr because the mangled write reads back correctly through a decoding layer.
- **An assertion never observed green proves nothing when it later goes red.** TC-8 was
  deliberately watched green before the symlinks landed and red the moment they led.
- **Count-based coverage tables cannot show an unreached branch.** The `f-` review found
  a branch the code went out of its way to permit and that no test exercised; no
  assertion count would have surfaced it.
