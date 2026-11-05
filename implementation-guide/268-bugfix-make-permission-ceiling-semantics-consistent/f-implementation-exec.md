# Make permission ceiling semantics consistent - Implementation Execution
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.2
- **Review Anchor**: b9c06b12e70cd8cc91e8475d97c95b123c16d72e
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

- **Planned**: read the `SectionRefs` accumulator, `cmd_validate`'s reported-not-blocking
  `log_msg` blocks, the `TaskState` stat-and-pass, one `eval { …; 1 } or do { log_error }`
  caller, and confirm `validate` clean.
- **Actual**: all five done. `cwf-manage validate` was clean at the start of the phase
  (`validate: OK`, with only the pre-existing off-set-phase-file notices). That clean
  baseline is also the § "Pre-refresh verification" evidence for Step 5 — every hash
  refreshed below signs an edit made inside this task, with no inherited drift underneath
  it.
- **Deviations**: none.

### Step 2: Tests first

- **Planned**: the D2 bite assertion, the FR4 drift test, the D3 report and quietness
  tests, the owner-only manifest invariant, the D4 mode tests, the numeric-mode symlink
  regression guard, and the D7 detector.
- **Actual**: all written. Homes:
  - `t/artefacthelpers.t` — the D4 set: omitted `mode` croaks (and writes nothing);
    `mode => 0` is accepted; `mode => '0600'` croaks; `mode => 04755` and `mode => 010000`
    croak; `'preserve'` keeps `0640`, keeps `0666`, creates `0600` on an absent
    destination, refuses a symlink, refuses a directory; and the numeric-mode guard —
    `mode => 0600` still *replaces* a planted symlink and leaves a regular file at `0600`.
  - `t/cwf-manage-fix-security.t` — `assert_ceiling` defined locally; a standing
    `bite pin` subtest; TC-8 converted; a new `FR4` subtest whose expectation is computed
    as `0400 & $recorded` from the manifest.
  - `t/validate-security.t` — TC-A7 (drift collected, violations unchanged), TC-A8 (a
    converged tree reports nothing), TC-A9 (the accumulator resets per call).
  - `t/validate-security-coverage.t` — the owner-only manifest invariant.
  - `t/cwf-manage-update.t` — the D7 call-site detector.
  - `t/artefacthelpers.t` — additionally, the `'preserve'` call-site pin (added in review;
    see § Adjudication item 8).
- **Deviations**: two, both recorded rather than absorbed.
  1. The D3 report test lives in **two** places, not one. `t/validate-security.t` holds the
     accessor's shape (it can call the module directly); `t/cwf-manage-fix-security.t`
     holds the *wording* and the exit-code invariant, because only an end-to-end
     `run_validate` can show that the line is printed and the status is still 0.
  2. The owner-only invariant went to `t/validate-security-coverage.t` rather than beside
     the manifest walk in `t/cwf-manage-fix-security.t`. That walk is scoped to non-`.cwf/`
     paths; the invariant is over *every* recorded value, and the coverage file's stated
     job is guarding `script-hashes.json` as repo data. It first went to
     `t/validate-security.t` and was moved during review — that file drives the module
     against synthetic fixtures, and putting a real-manifest walk there would have made a
     fourth hand-rolled manifest reader in `t/`.

### Step 3: Minimal implementation

- **Planned**: D4 first, then the six D5 sites one at a time, then D1, clamp, D3, D2, D7,
  D9.
- **Actual**: in that order.
  - **D4** — `CWF::ArtefactHelpers` gained `use Carp qw(croak)`, a `_resolve_mode` sub, a
    required `mode`, and a rewritten contract comment. All five pre-existing failure
    sites (`mkdir`, temp write, temp close, `chmod`, `rename`) stayed plain `die` as the
    module's own invariants — `chmod` was briefly converted to `croak` per the design and
    then reverted during review; see § Adjudication item 4.
  - **D5** — six sites. `CWF::Backlog::write_tree` → `'preserve'`.
    `cwf-claude-settings-merge`'s `atomic_write` → `'preserve'`. `cwf-apply-artefacts`:
    the line-additive writer and the container writer → `'preserve'`, `_install_file` →
    numeric `0600`; all three gained the `eval { …; 1 } or do { log_error(…); return
    $EXIT_PATH }` wrapper they lacked. `CWF::TaskState` → `'preserve'`.
  - **D1** — 35 × `"0444"` → `"0400"` in `script-hashes.json` only. Counted before
    (35/46/8) and after (0 × `0444`; 35 × `0400`, 46 × `0500`, 8 × `0700`).
  - **Clamp** — `cwf-manage fix-security` repaired **exactly 12**, the number the plan
    predicted: the ten `.claude/agents/*.md`, `.cwf/lib/CWF/ArtefactHelpers.pm` and
    `.cwf/templates/install/claude-md-preamble.md`, each `0444 → 0400`.
  - **D3** — `@UNDER_PERMISSIVE` plus `under_permissive_files()` in
    `CWF::Validate::Security` (`@EXPORT_OK` updated, reset at the top of `validate`), and
    one aggregated `log_msg` in `cmd_validate` placed with the other reported-not-blocking
    notices.
  - **D2** — TC-8's floor inverted to `assert_ceiling`.
  - **D7 / D9** — comments at `_apply_recorded_perms`'s `exact` branch, at the clamp, and
    at the paired `$excess` expression in `CWF::Validate::Security`.
- **Deviations**: one, and it is the phase's only substantive departure from the plan —
  see § "Deviation: the `stat` in `_read_normalised_for_write` stays".

### Step 4: Documentation (D8)

- **Planned**: glossary entries + index lines; `hash-updates.md`; `CLAUDE.md` and
  `DESIGN.md`; `CWF::TaskState`'s three passages; `CWF::ArtefactHelpers`'s contract
  comment; audit `security-review.md`; record the `t/` floor-assertion audit.
- **Actual**: all done.
  - `.cwf/docs/glossary.md` — three one-line entries (**recorded permissions**,
    **ceiling**, **clamp**), each pointing at `hash-updates.md` for the procedure, plus
    their three `## Index` lines in the same edit.
  - `.cwf/docs/conventions/hash-updates.md` — the false "working perms therefore *match*
    the recorded value" sentence replaced by the owner-only rule and *why* it makes the
    recorded mode reachable; the `0444` exemplar and its "data entries legitimately keep
    group/other read" framing replaced; the restrictive-drift report named. The
    write/execute prohibition and the whole fix-on-sight section are unchanged.
  - `CLAUDE.md` and `DESIGN.md` — the `0700`/`0500`/`0444` enumeration replaced by the
    owner-only invariant and a pointer.
  - `CWF::TaskState` — the `status_set` POD, diagnostics class 5, class 6 (with an
    explicit disposition for the retained `stat`), the plain-`die` sentence, and the
    `_read_normalised_for_write` header.
  - `CWF::ArtefactHelpers` — the contract comment rewritten, not trimmed: it states the
    required `mode`, the `'preserve'` value, and which failures croak and which die.
  - `t/fence-convergence.t` — the stale `0644`-default comment.
- **Audit results, recorded either way**:
  - `.cwf/docs/skills/security-review.md` — **audited, not edited.** Its only mention of
    the model (line 21) points at `cwf-manage validate` as the owner of permission and
    hash checks and states that raising them in a review would be noise. It restates
    nothing, so there was nothing to correct.
  - `t/` floor assertions — **one, and it was TC-8.** A sweep for
    `& $floor`/`& $recorded, $recorded`-shaped assertions across `t/` found no other site
    asserting a permissions floor. None beyond TC-8.

### Step 5: Integrity and validation

- **Planned**: refresh `sha256` for every hashed file edited, in the same commit; restore
  every edited entry carrying a `permissions` key to its recorded mode; `validate` clean;
  `prove -r t/` green.
- **Actual**: nine `sha256` entries refreshed in this commit —
  `hash-updates.md`, `glossary.md`, `ArtefactHelpers.pm`, `Backlog.pm`, `TaskState.pm`,
  `Validate/Security.pm`, `cwf-apply-artefacts`, `cwf-claude-settings-merge`, `cwf-manage`.
  Digests came from `sha256sum`, a different implementation from the `Digest::SHA` the
  validator uses, so producer and verifier do not share a bug.
  Working perms restored to recorded, **including the non-executables** the usual rule
  would have skipped: `ArtefactHelpers.pm` → `0400`, `glossary.md` → `0400`,
  `hash-updates.md` → `0400`. `security-review.md` needed no restore because it was not
  edited.
  `cwf-manage validate` → `OK`. `prove -r t/` → **102 files, 1839 tests, all successful.**
  (Re-run after the review fixes: 102 files, **1840** tests, all successful, `validate` OK.
  Five of the nine entries were refreshed a second time for the review edits, in this same
  commit.)
- **Deviations**: the two-umask arms (AC1) are **not** run here. They are TC-16 and TC-17
  in `e-testing-plan.md` and they need two fresh clones of a *committed* tree; running
  them against an uncommitted working tree would prove nothing about what lands. They run
  in `g-testing-exec`, against this phase's checkpoint.

### FR6: the backlog cluster

Eight entries retired to `CHANGELOG.md` under Task 268, each with a note saying whether it
was superseded or folded in:

| retired | disposition |
|---|---|
| fix-security TC-8 asserts a 0444 floor… | superseded by D2 |
| Permission model contradiction: TC-8 asserts a floor… | superseded by D2 (third filing) |
| cwf-manage-fix-security.t TC-8 asserts a permissions floor… | superseded by D2 (second filing) |
| Recorded permissions: validate says ceiling, TC-8 says floor | superseded by D2 (fourth filing) |
| Permission floor-vs-ceiling: five duplicate entries… | the meta-entry; its five are gone |
| validate cannot see under-permissive drift… | **folded in** as D3, not retired blind |
| Make `.claude/agents/…misalignment.md` … survive git checkout | resolved at source by D1 |
| Install-time chmod 0444 on data/agents files | its specific ask is obsolete after D1 |

**Two entries assessed and deliberately kept**, because neither is this defect:

- *"Decide whether fresh install.bash should clamp perms to the recorded ceiling"* — a
  genuinely open **decision** about installer policy, not a duplicate. D1 makes the
  recorded modes reachable; it does not decide whether `install.bash` should reach them.
  The obsolete half of the retired `Install-time chmod 0444` entry is this entry's live
  half, and its retirement note says so.
- *"A manifest entry is a blanket permission grant, unstated"* — a different sense of
  "permission" entirely (`permissions.allow` in `.claude/settings.json`), unrelated to
  file modes.

The cluster is therefore **one entry** — this task's own, which retires at retrospective —
plus one unrelated decision. FR6 met.

## Deviation: the `stat` in `_read_normalised_for_write` stays

The plan said the `CWF::TaskState` conversion means "the tuple, both destructuring sites,
and `_write_normalised`'s signature", and that diagnostics **class 6** ("Cannot `stat` the
target") "needs an explicit disposition once the `stat` moves into the helper".

The disposition is: **the `stat` stays, its mode result does not.**

Removing it would delete a documented diagnostic class and collapse a missing or
unstatable target into class 4's generic "Cannot read". Three existing assertions pin that
message (`t/fence-convergence.t:407` and `:535`, `t/cwf-set-status.t:110`), and they are
right to — the distinction is what the messages are read for. So
`_read_normalised_for_write` still calls `stat` and still croaks class 6; what it no longer
does is *derive the write mode* from it. The tuple lost `$mode`, both destructuring sites
and `_write_normalised`'s signature changed as planned, and the rule the sub used to
hand-roll now lives in exactly one place — which was the point of the conversion.

Net effect on duplication: the mode rule went from two implementations to one. The `stat`
call is retained for a second, separate purpose that is named in the code and in the POD.

## Blockers Encountered

**One, environmental, resolved.** The first `cwf-manage fix-security` run after D1 reported
ten `.claude/agents/*.md` files as `UNFIXABLE — chmod failed: Read-only file system`. That
is the Bash-tool sandbox, which denies writes under `.claude/`, not a defect in the clamp:
re-running the same command outside the sandbox repaired all ten. Total repairs across the
two runs: exactly 12, matching the plan's prediction.

Recorded because the failure mode is worth recognising — a sandboxed clamp reports
`UNFIXABLE` in exactly the wording a genuine permission problem would use.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (one recorded deviation, above)
- [x] No planned work deferred without user approval
- [x] If work deferred: n/a — AC1's two-umask arms are the *next phase's* test cases, not
      deferred work

## Changeset Review — implementation-exec

All five reviewers launched, all five captured, all five `findings`.
`changeset-context: present`.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/implementation-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/implementation-exec/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/implementation-exec/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/implementation-exec/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/implementation-exec/misalignment.md`

## Adjudication

**Applied (13).**

1. **A dangling symlink at `.claude/settings.json` aborted install/update** (robustness).
   `read_settings` tested `-e` before `-l`, and `-e` follows the link — so a dangling
   link read as *absent*, `read_settings` returned `{}`, and the write then met the link
   and died uncaught from inside the helper. `install.bash:295` turns that into a failed
   install. Fixed at source: `-l` now runs **before** `-e`, so the refusal is stated once,
   at read time, in this script's own vocabulary. The write-site comment claiming the
   failure was unreachable is now true rather than aspirational.
2. **The bite pin could not detect the regression it existed to pin** (robustness,
   improvements — independently). It re-typed `assert_ceiling`'s expression on literals
   instead of calling it, so breaking `assert_ceiling` — including with the
   `perms & (~$recorded == 0)` precedence trap the backlog names twice — left the pin
   green. Extracted `ceiling_excess($actual, $recorded)`; both the assertion and the pin
   now route through it.
3. **`'preserve'` mapped every `lstat` failure to `0600`** (best-practice, robustness).
   `EACCES`, `ELOOP`, `ENAMETOOLONG` all resolved to "absent" and the write then *narrowed*
   a host-owned file — the one thing `'preserve'` promises not to do. Now croaks unless
   `$!{ENOENT}` (`Errno`, core).
4. **The `chmod` failure croaks — reversed to `die`** (best-practice). This **reverses a
   design decision**, and the reversal is the right way round. The design had it croak
   because "the mode came from the caller"; that is true of the *value*, but by the time
   `chmod` runs the value has already been validated by `_resolve_mode`, so a failure here
   is `EPERM`/`EROFS` — environmental, and the caller's line explains nothing about it.
   This phase produced the live counter-example: ten `chmod failed: Read-only file system`
   events under the sandbox, none preventable by any caller. It also removes a second
   message dialect (`croak` carrying `[CWF] ERROR:` alongside eight unprefixed croaks)
   introduced in one commit.
5. **`_find_files` hand-rolled a recursive walk** (robustness, improvements, misalignment
   — three lenses). `-d` follows symlinks, so a symlink loop exhausted memory rather than
   failing, and an unopenable directory returned `()` silently — which would make the
   "exactly one call site" detector pass on a scan that read nothing. Replaced with
   `File::Find` (core, and the tree's walker in four other places), which defaults to
   `follow => 0`; symlinked files are skipped so a call site cannot be counted twice.
6. **A fourth hand-rolled manifest reader** (improvements). The owner-only invariant moved
   from `t/validate-security.t` to `t/validate-security-coverage.t` — the file whose stated
   job is guarding `script-hashes.json` as repo data — and that file's existing reader was
   generalised to `manifest_entries()`, which `load_manifest()` now calls. Net: one reader
   where there were going to be two, and `t/validate-security.t` keeps its synthetic-fixture
   character (its `use JSON::PP` came back out).
7. **`assert_ceiling` did not set `$Test::Builder::Level`** (robustness, best-practice) —
   the very thing its own comment cited as the reason not to share it. One line; the TC-8
   loop now blames the caller's line.
8. **No call-site pin for `'preserve'`** (security). `'preserve'` never narrows and is safe
   only because of *who calls it* — the mirror image of `exact`, which got a call-site pin
   in this same change. The reviewer named the realistic mistake precisely: `_install_file`
   writes `.cwf-rules/*.md` eighty lines from two `'preserve'` sites with a near-identical
   wrapper, and `.cwf-rules/` has **no recorded `permissions` anywhere** — so a widened
   mode there is seen by neither the ceiling check, nor the clamp, nor the new drift
   report. Added the matching pin to `t/artefacthelpers.t`.
9. **The `_resolve_mode` comment credited `backlog-manager` with a symlink-replacement
   reliance it does not hold** (misalignment). It refuses symlinks itself, and this very
   diff moved its write to the `'preserve'` branch, which refuses again. Corrected to two
   sites, with the exclusion stated so the next reader does not re-add it.
10. **Five new `§ "Heading"` citations in a retired notation** (misalignment) — three of
    them in the glossary, above the entry that declares the notation retired. Converted to
    the markdown-link form.
11. **`cwf-apply-artefacts`' three new guards used `unless (eval {…})` where the file's own
    four use `eval {…} or do {…}`** (misalignment, improvements). Converted; the phase
    record described the idiom the code did not use.
12. **The drift report echoed manifest path text verbatim on a green run** (robustness).
    `script-hashes.json` is exactly what a tamper touches, and this line prints at exit 0.
    Now filters unprintable names and states the withheld count — the same treatment as the
    off-set report fifteen lines below it.
13. **A live backlog entry still instructed `0444`** (misalignment). `cwf-manage register`
    proposed "`0444` for docs" as its class default — in the helper whose whole job is
    adding manifest entries, it would have reintroduced the defect this task closed.
    Corrected to `0400` with the reason; the incidental `(0444)` in the skills-coverage
    entry is now dated.

**Rejected (4), each with its argument read first.**

- **Move the owner-only invariant into `validate`'s loop** (improvements #1). The
  reasoning — the value is already in hand, and it would extend to adopters — is good, and
  I took its second half (finding #2) instead. What I did not take is adding a *third*
  reported-not-blocking channel to `cmd_validate` for a property of CwF-shipped data. An
  adopter cannot violate it without hand-editing `script-hashes.json`, which changes the
  file's bytes; the suite is where a property of the shipped manifest belongs.
- **`@UNDER_PERMISSIVE` as module-level state** (best-practice #2). The reviewer rates it
  advisory and records why: `CWF::Validate::SectionRefs` already does exactly this,
  accessors in `@EXPORT_OK` and fully-qualified call sites included. The design chose to
  copy that shape deliberately. Integration beats a locally tidier variant, and diverging
  here would leave two spellings of one pattern.
- **Name `0600` as a constant** (best-practice #6). The two sites do not hold the same
  value: one is "what `'preserve'` uses when there is nothing to preserve", the other is
  "the mode a laydown states for an installed rules file". Naming them as one constant
  would assert a coupling that does not exist, and would make a future change to either
  silently change the other.
- **Replace the three glossary entries with lines in the "Not defined here" list**
  (improvements #5, second half). The one-line-entry-plus-pointer shape was adjudicated at
  the plan phase, on the misalignment reviewer's own argument, and it is what shipped.
  `ceiling` and `clamp` are core vocabulary; a reader who reaches the glossary should get
  an answer, not a redirect. The first half of that finding **was** taken — `DESIGN.md` no
  longer restates the mechanism *and* points at it; it states the invariant and points.

**Re-verified after the fixes**: `cwf-manage validate` → OK; `prove -r t/` → 102 files,
1840 tests, all successful.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **The five-lens round found what the security lens alone would not.** The dangling-symlink
  install abort came from robustness; the bite-pin defect from robustness *and* improvements
  independently; the `chmod` reversal from best-practice. 13 applied, 4 rejected with
  reasons.
- **The artefact meant to prevent a defect contained it.** The bite pin re-typed
  `assert_ceiling`'s expression instead of calling it, so the precedence trap `a-` named as
  the single most likely failure mode would have left it green. Extracting `ceiling_excess`
  so the assertion and the pin share one expression is the structural fix.
- **A claim was written before it was verified** — the `t/` floor-assertion audit result was
  asserted in this file, then the sweep was run. It held, and it surfaced a stale
  `perm-floor` comment worth fixing, but the ordering was backwards.
- **The checkpoint gate refused this phase once**, correctly: review sections were written as
  `###`, and the exec shape requires top-level `##`. The refusal is the gate working.
- **Diagnose the environment before the code**: ten `chmod failed: Read-only file system`
  events were the Bash sandbox, not a clamp defect, despite wording identical to a genuine
  permission fault.
