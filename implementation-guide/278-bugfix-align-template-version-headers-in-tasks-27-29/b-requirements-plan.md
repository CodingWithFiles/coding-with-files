# Align template-version headers in tasks 27-29 - Requirements
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Align template-version headers in tasks 27-29.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Inventory — the measured facts this phase rests on

Read before the requirements. All figures from `grep -rn "Template Version"` over the
three directories on `3baff304`, independently reproduced by two reviewers.

| Task | Files present | Carry `2.0` | Carry `2.1` |
|------|---------------|-------------|-------------|
| 27 | a, c, d, e, f, g, j | a, c, d, e, j | f, g |
| 28 | a, b, c, d, e, f, g, h, i, j | a, b, c, d, e, h, i, j | f, g |
| 29 | a, c, d, e, f, g, j | a, c, d, e, j | f, g |

**Correction 1 — the changeset is 18 lines, not 13.** The task was opened on
"the `a-`–`e-` files of those three directories (13 lines)". That count omits
`j-retrospective.md` in all three, and `h-rollout.md` and `i-maintenance.md` in
task 28. **This is a scope widening within the owner's stated intent (one consistent
version per directory), not a change of intent — but it is a widening, and it is
recorded here rather than absorbed silently.**

The reason for the wider set is internal consistency, and **only** that. An earlier
draft of this paragraph justified it by claiming a smaller edit would leave the
warning's cause in place; that is mechanically false and is corrected here rather
than quietly dropped. `.cwf/lib/CWF/TaskPath.pm:620-625` iterates `list_md_files` in
sorted order and stops at the first header it finds (`last if $header_version`), which
for all three directories is `a-task-plan.md`. Editing three `a-` files would silence
the warning completely. The other fifteen lines are in scope because a directory whose
records disagree with each other is the defect, not because the warning would survive
them.

**Correction 2 — the directories are structurally v2.1 already.** `detect_format`
classifies a directory as 2.1 on the presence of `e-testing-plan.md` **or**
`f-implementation-exec.md` (`.cwf/lib/CWF/TaskPath.pm:629-630`), and all three have
both. The 2.0 branch beneath it (`.cwf/lib/CWF/TaskPath.pm:631-632`) tests
`a-plan.md` / `d-implementation.md`, which none of them has.

An earlier draft cited the v2.1 *filename set* (`a-task-plan.md`, `c-design-plan.md`,
`d-implementation-plan.md`) as what the detector tests. It is not — those three names
appear in neither branch. The conclusion is unchanged and the corrected predicate is
what any fixture must be built from: a fixture built from the earlier description
would not reproduce the mismatch at all.

So 2.1 is not a target chosen to silence a warning — it is what these directories
already are, and the `2.0` headers are the stale half. The header being authoritative
(`.cwf/lib/CWF/TaskPath.pm:654`) is what lets three stale lines outvote the layout.

**Correction 3 — three shipped consumers read this header, not one.** The complete
list, each verified by running it:

1. `.cwf/lib/CWF/TaskPath.pm:613` `detect_format` — the warning this task removes,
   and the routing input below.
2. `.cwf/lib/CWF/VersionRouter.pm:27` — returns `"v$result->{format}"`, so the header
   decides which backend an explicitly-named task routes to. Today
   `workflow-manager status 27` routes to the deprecated `status-aggregator-v2.0`;
   after the change it routes to `status-aggregator-v2.1`. Task 265 changed the
   *no-argument* default to v2.1 for reasons that apply here verbatim: the v2.1 helpers
   resolve each directory's own format through `CWF::TaskLayout`, the v2.0 helpers have
   no format awareness at all and apply the v2.0 name set to every directory they walk,
   and the v2.0 helpers are deprecated, slated for removal, and deliberately were not
   given the undef-handling the v2.1 ones received
   (`.cwf/lib/CWF/VersionRouter.pm:30-52`). These three tasks are the last directories
   still routing into the unguarded deprecated helper by name.
3. **The two `2.0`-pinned helpers**, which a reviewer found and which an earlier draft
   of this file missed entirely:
   - `.cwf/scripts/command-helpers/context-manager.d/version:30-31` hardcodes
     `EXPECTED_TEMPLATE_VERSION = "2.0"`, prints a `Warning: Version Discrepancies`
     block and exits 3 for any `2.1` header.
   - `.cwf/scripts/validate-migration.sh:46` requires a `Template Version.*2\.0` match
     somewhere in the task directory and exits 2 otherwise.

**What that means, measured rather than inferred.** Both were run against task 277, an
ordinary v2.1 task: `context-manager version` prints the discrepancy block and advises
"Consider upgrading to version 2.1 → 2.0"; `validate-migration.sh` prints "Template
Version 2.0 not found in any file". **Both already behave this way for every v2.1 task
in the tree.** Tasks 27–29 are currently the anomaly that passes them, and after this
change all 278 tasks behave alike.

So this is not a regression introduced here — it is an existing defect in two helpers
pinned to a version the project left behind, and this change merely stops three
directories from concealing it. Those helpers are **out of scope** by the owner's
"quick bugfix" framing; the defect is recorded as a backlog entry instead (see
Constraints). FR2 below is scoped accordingly rather than asserting something the
changeset cannot deliver.

## Functional Requirements
### Core Features
- **FR1**: Every `**Template Version**:` **metadata header** inside tasks 27, 28 and 29
  reads `2.1`. The target is the `## Task Reference` header line, not every occurrence
  of the string: task 30's `d-implementation-plan.md:275-292` carries the field as
  *quoted template examples in the document body*, and a blanket substitution is the
  class of edit FR3 exists to forbid. Within the eighteen, one file carries a second,
  non-header occurrence —
  `implementation-guide/27-bugfix-standardise-script-naming/j-retrospective.md:156`,
  prose reading "based on Template Version detection". It carries no `2.0`, so it does
  not match this requirement's acceptance regex and AC1 is unaffected; it is recorded
  because it is the only one of the eighteen files in which `Template Version` is not
  unique, which is what FR4(e)'s one-match bound turns on.
  - *Acceptance*: no `Template Version.*2\.0` match remains under those three
    directories, and each changed line is the file's own `## Task Reference` entry.
- **FR2**: `detect_format`'s version-mismatch warning is no longer emitted for tasks
  27–29 by the helpers that route through it — `task-context-inference`,
  `workflow-manager`, `context-manager hierarchy`, `best-practice-resolve`.
  - *Acceptance*: a whole-tree enumeration and a per-task call for each of 27, 28 and 29
    complete with no `Version mismatch` on stderr. Measured baseline:
    `task-context-inference` today emits exactly three, for 27, 28 and 29 and nothing
    else, so the criterion is not hostage to an out-of-scope directory.
  - *Positive control — the absence must be an absence of warnings, not of output*: each
    helper's **stdout** must still be produced, still be well-formed, and differ from its
    baseline capture **only** in the version digit on the `Format:` line. A bare "no
    `Version mismatch` on stderr" passes equally if the helper dies early, produces
    nothing, or is never reached, and exit status cannot stand in for liveness here
    because `task-context-inference` already exits **1** at baseline (see FR5).
  - *Not "matches the baseline"* — that phrasing, in this file until the design round
    caught it, is unsatisfiable: the baseline `hierarchy-27.stdout` reads `Format: v2.0`
    and a correct change makes it read `Format: v2.1`, so byte-identity and correctness
    could not both hold for the one capture the criterion turns on. See `c-` D4.
  - *Knowingly excluded*: the two `2.0`-pinned helpers in Correction 3. Their output for
    tasks 27–29 will change from silent to complaining, matching what they already do
    for every other task. That is expected, is not a failure of this task, and must not
    be "fixed" here by reverting a header.
- **FR3**: Nothing anywhere changes except that header and FR6's test edit.
  - *Acceptance* — **one tree-wide diff, not a per-path one**: `git diff --numstat -z`
    against the baseline commit over the whole tree, excluding this task's own directory
    and `BACKLOG.md`, lists **exactly** the 18 header files at `1 1` each plus
    `t/task-reference-template-version.t`, and every changed line in the corresponding
    `git diff` matches `^[-+]- \*\*Template Version\*\*:` outside that test file. The
    exclusions are load-bearing, not tidying: an unexcluded whole-tree diff over this
    range carries the task's own nine wf files, its `plan-reviews/` tree and
    `BACKLOG.md`, so the naive form fails on the task's own artefacts.
  - *Why tree-wide rather than the three paths*: scoped to the three directories, an
    accidental edit to any **other** tracked file — another helper, another task
    directory, a doc — is asserted by nothing. This form subsumes FR4's separate
    `detect_format` check, which becomes the consequence that `.cwf/lib/CWF/TaskPath.pm`
    must not appear in the list.
  - *Why against the baseline commit, **not** a bare `git diff`*: a bare diff is empty
    after the checkpoint commit and would pass trivially at exactly the point it should
    be guarding NFR5's failure mode.
  - *`-z`, not the human-readable form*: `docs/conventions/git-path-output.md` binds any
    invocation whose path output is parsed downstream, and this criterion is parsed
    per-file. All eighteen paths are plain ASCII today, so nothing breaks either way —
    the convention is the tree-wide one and this check is being authored now.
  - *Acceptance*: `git status --porcelain=v1 -z -uall` shows no file added anywhere in
    the working tree beyond this task's own artefacts.
- **FR4**: The mismatch detection remains armed and unmodified.
  - *Acceptance*: `detect_format` is not in the changeset — discharged by FR3's tree-wide
    diff, in which `.cwf/lib/CWF/TaskPath.pm` must simply not appear. A separate
    `git diff` over that one path is deleted rather than kept: it asserted a subset of
    what FR3 now covers, and in its bare form it was the one check in the task that could
    not fail.
  - *Acceptance*: the warning is demonstrated to still fire for a genuinely mismatched
    directory, **and to stay silent for a matched one**.
  - *The demonstration is FR6's amended S7 subtest* — **amended 2026-09-20, owner
    decision, on a design-round finding**. The earlier text here required a standalone
    `CWF::TaskPath::detect_format($tmpdir)` call against a temp directory outside the
    repository. S7 does exactly that, permanently: its fixtures are
    `File::Temp::tempdir(CLEANUP => 1)` directories outside the repository, three of
    which genuinely mismatch, and `prove -r t/` runs them on every future change. A
    standalone call would pay twice for one assertion and leave nothing behind.
  - *The fixture constraints that drove the earlier text still bind S7, and are kept
    because they are prohibitions*: the fixture is **not** a directory under
    `implementation-guide/` — `CWF::TaskPath::resolve` only finds directories there, so a
    fixture in the task tree would itself emit a fourth `Version mismatch`, falsify FR2
    until deleted, and if left behind become a permanent warning-emitting stray. It is
    not under `.cwf/` either, where `cwf-manage validate` is allowlist-driven and would
    never notice it.
  - *The other half of this requirement is not redundant and is retained*: that
    `detect_format` is unmodified must be asserted, not assumed. Nothing else in the task
    establishes it.
  - *Security note*: FR4(a–e) elsewhere in CwF are the security threat categories
    ([Threat categories](../../.cwf/docs/skills/security-review.md#threat-categories)),
    addressed under NFR4 below. This FR4 is this task's fourth functional requirement.
    The collision is the numbering convention's.
- **FR5**: The backend switch the header change causes is characterised, not merely
  noticed.
  - *Expected direction, stated so an implementer does not read it as a regression and
    revert*: `status-aggregator-v2.0` has no format awareness and applies the v2.0 name
    set to every directory it walks (`.cwf/lib/CWF/VersionRouter.pm:37-43`; the behaviour
    and the owner's decision not to guard it are recorded at
    [Where it leaks](../../.cwf/docs/abstractions/central-template-pool.md#where-it-leaks),
    which is also what tells an executor that a malformed *baseline* capture for these
    three tasks is expected rather than a stop condition); tasks 27–29
    have no v2.0-named files, so today's per-task numbers are already suspect and the
    post-change ones are the corrected values. A difference is the expected outcome.
  - *Acceptance*: full stdout and exit status of `workflow-manager status <n>` and
    `workflow-manager status <n> --workflow` captured for each of 27, 28 and 29 before
    and after, and every difference explained in `g-testing-exec.md`.
  - *Stop condition* — the criterion must be able to fail: output that is empty or
    malformed, a non-zero exit where the before-capture exited zero, or a phase reported
    absent that exists on disk **blocks the change** rather than being explained.
  - *The response when it trips* — **added 2026-09-20, owner decision, on a design-round
    finding that this degradation path was undefined.** Revert the three task
    directories to the baseline commit, **preserve** the pre-edit baseline captures and
    the failing output for diagnosis, and **escalate to the owner**. Do not retry, do not
    adjust the criterion, and do not proceed to the next check. This is the reversible
    branch and it loses nothing: the baselines are the only irreplaceable artefact and
    they are explicitly kept.
  - *Baseline note*: `task-context-inference` exits **1** at baseline, and the
    `--workflow` form produces byte-identical output to the plain form for all three
    tasks. Both are pre-existing and neither is a stop condition; they are recorded
    because the "non-zero exit where the before-capture exited zero" test needs the
    before-state to be known rather than assumed.
- **FR6**: The mismatch warning gains a permanent assertion.
  - *Why this is here at all*: after FR1, tasks 27–29 stop being the warning's last live
    triggers in the tree, and `t/task-reference-template-version.t:95` deliberately
    discards the diagnostic (`local $SIG{__WARN__} = sub { };`) while asserting only the
    return value. So without this the detector would have zero live firings and zero
    coverage — which inverts this task's own second user story.
  - *Acceptance*: `t/task-reference-template-version.t`'s S7 subtest captures warnings
    rather than swallowing them, and asserts a `/Version mismatch/` warning for **each**
    case whose header and layout disagree **and none for each case where they agree**.
    `prove -r t/` green.
  - *Both halves, because one half is not a test*: S7's seven cases split three
    mismatching (a `2.1` header is read from `## Task Reference` while the fixture holds
    only `a-plan.md`, a v2.0 layout) and four where no header is read and no warning may
    fire. A detector that warned **unconditionally** — the exact inverse of the false
    firing this task removes — would satisfy a positive-only criterion unchanged. The
    negative half costs nothing: the cases are already in `@CASES`.
  - *The mismatch precondition must be asserted, not inherited from a filename*: S7
    mismatches only because its fixture writes `a-plan.md`, which is the v2.0 branch at
    `.cwf/lib/CWF/TaskPath.pm:631`. Renaming it to `a-task-plan.md` (matching neither
    branch → `1.0`) or adding `e-testing-plan.md` (→ `2.1`, no mismatch at all) would
    silently evaporate the detector's last assertion while leaving S7 green on its
    original return-value claim. S7 must assert that the file-derived version differs
    from the header for the three mismatching cases, rather than leaving it a side effect
    of a filename chosen for another purpose.
  - *One call per fixture directory — an invariant, not an implementation note*:
    `detect_format` carries a warn-once memo (`state %warned_mismatch`,
    `.cwf/lib/CWF/TaskPath.pm:618`, gated at `:645-646`) keyed on the directory path and
    process-global across subtests. The expected counts hold only because S7 builds a
    fresh `$tmp/s7-N` directory per case and calls `detect_format` once on it. An
    implementation that called it twice on one fixture — once for the return value, once
    inside a warning-capturing wrapper — would collect zero warnings on the second call
    and fail in a way that reads as a detector bug. The warning must be captured from the
    same call whose return value is asserted.
  - *Five warnings per mismatch, not one*: `detect_format` emits five `warn` calls per
    firing (`.cwf/lib/CWF/TaskPath.pm:647-651`), of which only the first matches
    `/Version mismatch/`. A filtered count would pass with four fifths of the diagnostic
    deleted.
  - **This is the one requirement that touches a file outside the three task
    directories**, and it is a widening of the owner's "18 lines of task records"
    framing. Two independent lenses (best-practice, improvements) recommended it; the
    edit is ~3 lines in a fixture that already constructs the mismatched case. **The
    owner has taken it** — FR4's and AC4's demonstration now route through S7 and nothing
    else, so the earlier "if declined, NFR3 records the residual risk" branch is struck
    rather than left standing: it would take FR4's only verification down with it, and a
    requirement whose acceptance route hangs on an unresolved decision elsewhere in the
    same document is not verified at all.

### User Stories
- **As a maintainer** I want helper output to start with its actual output
  **so that** I can read a status or inference result without scrolling past a
  warning that has been false for months.
- **As a maintainer** I want the mismatch warning to mean something when it fires
  **so that** a genuinely half-migrated task is noticed rather than assumed to be
  the usual three.

## Non-Functional Requirements
### Performance (NFR1)
- No requirement. The change removes work (three fewer warn blocks per
  enumeration); nothing here is performance-sensitive and no budget is set.

### Usability (NFR2)
- The absence of the warning is the whole usability outcome: helper output for a
  clean tree carries no diagnostic noise.
- No new user-facing surface, flag, or instruction is introduced. A maintainer
  needs to learn nothing.

### Maintainability (NFR3)
- The changeset is reviewable in one screen and mechanically checkable: one field,
  one value, eighteen lines, plus FR6's amendment to the existing S7 subtest.
- **No permanent test surface is added for the three directories themselves** — they are
  frozen historical records and a guard over them would protect against an edit nobody
  will make. That argument covers the directories and **not** `detect_format`, which is
  live code; FR6 is where the detector's coverage is dealt with. An earlier draft merged
  the two subjects under one exemption, which is why FR6 exists.

### Security (NFR4)
Against the canonical
[Threat categories](../../.cwf/docs/skills/security-review.md#threat-categories), using
their names rather than a relabelled set — an earlier draft substituted its own list and
thereby never reached (c) or (d).

- **FR4(a) bash injection / unsafe command construction**: none. No command is built
  from any value the changeset introduces.
- **FR4(b) Perl helpers consuming git or user output without `-z`**: none. No helper is
  written or modified; FR6 edits a test that reads no git output.
- **FR4(c) prompt injection via user-supplied strings**: none. The only text added to
  files that reach an LLM context is the digit `1` replacing `0` in a metadata field.
- **FR4(d) unsafe environment-variable handling**: none — **restated 2026-09-20, owner
  decision, on a design-round security finding that the earlier wording had become
  false.** No environment variable influences any path this task *writes*. This task's
  own scratch artefacts (the baseline captures) follow
  `.cwf/docs/conventions/tmp-paths.md` — effective-UID-derived, never `$TMPDIR`. FR6's
  test fixtures deliberately do **not**: they use `File::Temp::tempdir(CLEANUP => 1)`,
  which honours `$TMPDIR` by design, is a safe-create with bounded cleanup, and is the
  idiom the target test file and `t/taskpath.t` already use. The earlier text claimed the
  fixture never touched `$TMPDIR`, which the design then contradicted — a security claim
  must not be left asserting the opposite of what is built.
- **FR4(e) pattern-based risks**: the one that applies. FR1's edit targets one line in
  each of 18 files, and a careless *pattern* would rewrite quoted template examples in
  document bodies. Two things bound it: the **closed file list**, and the `Edit` tool's
  exactly-one-match precondition.
  - **Regex anchoring is not among the bounds.** The mechanism matches literal text, and
    `^`/`$` would not exclude a flush-left occurrence inside a fence in any case. See
    `c-design-plan.md` D2, and the already-damaged record it cites.
  - **The one-match precondition is load-bearing only if `old_string` is the complete
    metadata line** — `- **Template Version**: 2.0`, verified unique in all eighteen
    files. A shorter search string is not a weaker version of the same control, it is the
    absence of it: in
    `implementation-guide/27-bugfix-standardise-script-naming/j-retrospective.md` the
    bare string `Template Version` occurs twice (`:8` and `:156`, the latter prose), so
    a short `old_string` there matches two places and the bound is gone. This is the
    prohibition FR1's inventory note exists to support.
- **Integrity controls**: none of the three directories is in `script-hashes.json`
  (verified: zero `implementation-guide` matches), so no recorded hash or permission is
  touched. The FR6 test file is likewise unhashed.
- **The security-relevant question for this task is the one FR4 guards**: the detection
  must not be weakened. A changeset that silenced the warning by touching
  `detect_format` would be smoothing a signal rather than removing a false firing, and
  is out of scope by constraint.

### Reliability (NFR5)
- The three directories are finished, merged records. The failure mode that
  matters is silent corruption of a historical record, and FR3 is the control on
  it: the diff must be header-only, measured against the baseline commit.
- Rollback is `git checkout` of three paths; no state is migrated, nothing is
  deleted, and no operation is irreversible.

## Constraints
- **Header-only.** Only the `**Template Version**:` metadata line may change in
  tasks 27–29.
- **No detector change.** Suppressing, gating or downgrading the mismatch warning
  was put to the owner and rejected. `detect_format` is not in this changeset.
- **No migrator.** A general 2.0→2.1 migration tool was put to the owner and
  rejected as disproportionate to three directories that will never grow. Reuse check:
  no existing utility does a header-only rewrite —
  `.cwf/scripts/migrations/migrate-v2.1-file-order` renames files and only *reads* the
  header, and `.cwf/scripts/migrate-v1-to-v2.sh` writes `2.0` during a v1→v2 conversion.
  So the constraint discards nothing that exists.
- **Scope is exactly these three directories, plus FR6's test file.** The two
  `2.0`-pinned helpers in Correction 3 are out of scope and get a backlog entry; the
  **five** `WORKFLOW` reports `cwf-manage validate` already prints (tasks 1-bugfix,
  1-chore, 24-chore, 5-chore and 7-bugfix) are a different, separately-reported condition
  ("reported, not a violation") and are not in scope either. **Corrected 2026-09-20 from
  "two … for tasks 5 and 7"**, which was written from a partial reading; the captured
  baseline holds five.
- **The no-direct-edit rule is knowingly exempted here, by the owner's instruction.**
  `.claude/rules/cwf-workflow-files.md:11` — "Do not edit a CWF workflow step file
  directly. Use the corresponding skill" — binds all 18 files this task edits. Re-running
  `/cwf-task-plan 27` to correct a metadata header is plainly not what that rule is for,
  and the skills would rewrite far more than the header, violating the first constraint
  above. The exemption is recorded rather than left silent so the next phase does not
  rediscover the rule and re-litigate it.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — no, hours
- [ ] **People**: Does this need >2 people working on different parts? — no
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — no, one field
- [ ] **Risk**: Are there high-risk components that need isolation? — no
- [ ] **Independence**: Can parts be worked on separately? — separable, no reason to

**Result**: 0 of 5 signals triggered. No decomposition.

## Acceptance Criteria
- [ ] AC1: No `Template Version.*2\.0` remains under tasks 27, 28 and 29, and every
      changed line is a `## Task Reference` metadata header (FR1)
- [ ] AC2: A whole-tree enumeration and a per-task call for each of 27, 28, 29 emit no
      `Version mismatch` **while still producing well-formed stdout differing from
      baseline only in the `Format:` version digit**; the two
      `2.0`-pinned helpers are excluded by name (FR2)
- [ ] AC3: One tree-wide `git diff --numstat -z` against `3baff304`, excluding this
      task's own directory and `BACKLOG.md`, lists exactly the 18 header files at `1 1`
      each plus `t/task-reference-template-version.t` — `.cwf/lib/CWF/TaskPath.pm` among
      the files that must **not** appear — every header change matching
      `^[-+]- \*\*Template Version\*\*:`, and `git status --porcelain=v1 -z -uall` shows
      no other added file (FR3, FR4)
- [ ] AC4: The warning demonstrated still firing for a mismatched directory **and silent
      for a matched one** — by AC7's S7 assertion, whose fixtures are temp directories
      outside the repository. `detect_format` being unmodified is AC3's business now, not
      a second command here (FR4)
- [ ] AC5: Full stdout, stderr and exit status for both status forms captured before and
      after for each of 27, 28, 29; differences explained; stop condition not met, and if
      it is met, the recorded response followed — revert, preserve, escalate (FR5)
- [ ] AC6: `cwf-manage validate`'s full output is byte-identical before and after.
      Captured before the change at
      `<scratch>/task-278/baseline/validate.stdout`. **Not** "reports OK": validate
      already prints **five** `WORKFLOW` reports, so "OK" and the real output cannot both
      hold, and leaving the executor to decide at run time which counts is how integrity
      output gets waved through.
- [ ] AC7: `prove -r t/` green, with S7 asserting the warning for the three mismatching
      cases and its absence for the four agreeing ones — and S7 observed failing once
      under an inverted expectation **before** the eighteen edits land, since its
      fixtures are independent of tasks 27–29 and it would otherwise pass identically
      either side of the change. The inverted run's output is captured alongside the
      baselines under `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/baseline/`.
      **A pass under inversion blocks the change** — it means the assertion is vacuous —
      and takes FR5's recorded response: revert, preserve, escalate. It is not a result
      to explain (FR6)

## Plan Review — requirements

Plan revision reviewed: `84b20df4fd85dfc52e0f073744a41446a17d953c`
Run key: `84b20df4fd85-1789910728`

**Round-level note — second round on this file, and the first with a complete record.**
The 2026-09-20 round under run key `578f696d7825-1789906121` lost three of five reports
to the capture defect and is superseded by this one; its run directory is retained as
evidence and its findings were adjudicated then, so none is re-raised here.

This round lost the same three lenses to the same defect — the hook stored the reviewer's
trailing acknowledgement ("Report delivered.", 17 bytes) in place of the report for
improvements, misalignment and security, while robustness and best-practice were saved by
the upgrade guard (`already holds 'findings', incoming 'error' is not an upgrade`). The
three bodies were **restored from each lens's own agent transcript for this run**, on the
owner's decision of 2026-09-20: the helper-written header, its run attribution and the run
key were not touched, and each restored file carries a capture note recording what
happened to it. `security-review-classify` still reads the scratch `.out` files and so
still reports those three as `error`; the States below are recorded against the preserved
reports, which is the artefact the round is judged on and which now carries every
reviewer's own verdict block. This is the recurrence of a known defect (BACKLOG: "the
review capture hook stores a reviewer's post-hand-back acknowledgement instead of its
report", Very High), recorded rather than smoothed.

### Improvements Review

**State**: findings

Summary: one acceptance criterion checks an integrity tool that provably cannot read the field being changed, two others split a scope assertion that one pathspec would cover more completely, and a quarter of the document is superseded-draft history already held in git and the preserved reviews

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/requirements/84b20df4fd85-1789910728/improvements.md`

### Misalignment Review

**State**: findings

Summary: two newly authored citations use the retired section-sign form instead of markdown links, and the header-only diff check invokes path-emitting git subcommands without NUL separation; reuse and consumer-inventory claims all verified sound

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/requirements/84b20df4fd85-1789910728/misalignment.md`

### Robustness Review

**State**: findings

Summary: the permanent detector assertion can pass vacuously — it asserts only that a warning fires, never that one does not, and depends on an unpinned fixture filename plus a warn-once memo that makes a second call silent; two absence-only criteria have no positive control and the mutation check no failure response

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/requirements/84b20df4fd85-1789910728/robustness.md`

### Security Review

**State**: findings

Summary: the header field is not unique in one of the eighteen files, so the "exactly one match" safety bound on the edit holds only if the full metadata line is used as the search text — record that occurrence and say so

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/requirements/84b20df4fd85-1789910728/security.md`

### Best-Practice Review

**State**: findings

Summary: the detector demonstration now rests entirely on a test requirement the plan still describes as an open owner decision, so declining it would leave that requirement with no verification route at all

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/plan-reviews/requirements/84b20df4fd85-1789910728/best-practice.md`

### Mechanical check

`plan-mechanical-check` reported 13 `path-advisory` findings this round, every one of them
a citation carrying a `:line` or `:range` suffix the probe does not strip. All six distinct
base paths were checked and all six resolve, so all 13 are adjudicated false positives.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every acceptance criterion was met and each was verified by a named test case in `g-`.
AC3's "exactly 19 tree-wide entries" proved the most load-bearing: it turned "the edit
touches nothing else" into a check, and it is also what decided the `warnings_from`
question in `f-` — lifting the helper to a shared module makes the diff 20 entries, and
an exec phase does not move its own acceptance criterion. AC7's "S7 must be seen to
fail" produced TC-6b and caught an assertion that had shipped untested.

This file was amended once mid-task (`feb0578e`) and re-reviewed (`f6729767`), taking
three corrections the design round surfaced rather than carrying them as design-side
carve-outs.

## Lessons Learned
Writing an acceptance criterion as a count made it mechanical and therefore actually
checked. The criteria that asked for a demonstration rather than an assertion — AC7 in
particular — are the ones that caught defects; the ones phrased as properties were
satisfied without effort.

Amending requirements from design findings, rather than recording an exception in the
design, kept a single account of what the task required. The cost was a second review
round on this file, which was the right trade.
