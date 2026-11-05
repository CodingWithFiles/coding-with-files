# Normalise copier phase filter, unique letters - Implementation Execution
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 0–7 as planned. All eight executed; no step skipped, no work deferred.

## Actual Results

### Step 0: Capture the AC-C baseline
- **Planned**: Create one task of each of the five supported types from the
  current `HEAD`, before any edit, and record the file lists and stderr.
- **Actual**: Captured to `<scratch>/task-263/ac-c-baseline/` via a small
  fixture script. All five types `rc=0`, no stderr; 7 files (chore), 8
  (bugfix/discovery/hotfix), 10 (feature).
- **Deviations**: None.

### Step 1: The shared predicate (FR6)
- **Planned**: `duplicate_phase_letters` immediately after `phase_entry_name`,
  exported, taking entry names only, returning a sorted list of pairs.
- **Actual**: Added as specified. Filters through `phase_entry_name`; the letter
  is `substr($phase, 0, 1)` on its return, not a fresh match. Returns
  `[ $letter, \@entries ]` pairs sorted by letter, inner lists sorted.
- **Deviations**: None.

### Step 1a: Rename the discovered-template name field
- **Planned**: Replace the hashref's `name` (raw entry name) with `wf_file` (the
  `.md` workflow filename); move all four readers.
- **Actual**: Done. The four readers are the sort (`cmp` on `wf_file`),
  `name_to_action`, the `standing_requirements_preflight` grep (now
  `eq 'b-requirements-plan.md'`, matching the comparison already downstream),
  and `copy_templates`. A grep for `->{name}` in the copier now returns nothing.
- **Deviations**: None. The raw entry name is absent from the hashref, as
  intended — both error paths use the `$file` / `$symlink_path` lexicals.

### Step 2: The enumerator (FR5)
- **Planned**: `carp` on a collision, return the full set unchanged, distinct
  `%_warned_dirs` key.
- **Actual**: `readdir` result kept before mapping; `duplicate_phase_letters`
  called on the raw entries; message built only from its return. Key is
  `"$key\0dup"`. No empty-return path added.
- **Deviations**: One, and it fixes a defect in the plan's own wording. The plan
  put the warned-set guard on the `carp` *inside* the per-letter loop. That
  would have reported the first colliding letter and silenced every other one,
  because the guard's `++` fires on the first iteration. The guard is now around
  the whole loop (`if (@dups && !$_warned_dirs{...}++)`), and the reason is
  recorded in a comment beside it. Pinned by the new
  `t/workflowfiles-v21.t` collision cases.

### Step 3: `cwf-manage validate` (FR4)
- **Planned**: Set-level check after the per-entry loop, one violation per
  colliding letter, `phase-letter` field, `$safe_type` in the path, escape per
  name then join, no `ln -sfn` in the fix.
- **Actual**: All as planned, fully qualified as
  `CWF::WorkflowFiles::duplicate_phase_letters`. Module header extended to name
  the two levels of check and say why the split exists (AC7.2).
- **Deviations**: None.

### Step 4: The copier's discovery loop (FR1, FR2, FR3)
- **Planned**: Two passes on `validate`'s idiom, no prefilter, collision check
  between them, message bounded to the predicate's return, `exit 2`.
- **Actual**: `my @names = sort grep { $_ ne '.' && $_ ne '..' } readdir($dh);`
  then the collision pass then the classification pass. `phase_entry_name` is
  assigned to a scalar before the hashref push, per the list-context hazard. The
  abort-vs-refuse comment at the broken-pool-file exit is reconciled: the rule is
  now stated as "a damaged SET aborts, a damaged entry does not", with the
  `template_phase_entries` reason recorded.
- **Deviations**: None.

### Step 5: Retire the downstream suffix regexes (FR1/AC1.1)
- **Planned**: `name_to_action` gets `s/\A[a-j]-(.*)\.md\z/$1/`, replacing both
  `s/^[a-z]-//` and `s/\.md\.template$//`; `copy_templates` drops
  `s/\.template$//`.
- **Actual**: Both done, with the AC1.1 distinction (this regex runs on
  `phase_entry_name`'s *output*, not a raw `readdir` name) recorded in a comment
  so the next reader does not delete it as a violation. A grep of the copier for
  `\.template$` and `->{name}` returns nothing but comments and one deliberate
  `$file eq 'b-requirements-plan.md.template'` in the refusal branch, which
  compares the raw refused entry and is correct there.
- **Deviations**: None.

### Step 6: Documentation and integrity
- **Planned**: Exit-status header,
  [Where it leaks](../../.cwf/docs/abstractions/central-template-pool.md#where-it-leaks),
  the `Validate::Templates` invariant note, four hashes re-recorded,
  permissions restored to recorded values.
- **Actual**: All four. The abstraction doc now records that the copier's second
  pattern is gone, that **one** reader still diverges (not two — v2.0 is a
  different format, not a divergence to close), and adds a new leak entry for
  the set-level property, including why the enumerator only warns. The invariant
  note records that `classify_entry`'s gate ordering is now the *only* thing
  bounding what reaches its `readlink`/`-e` probes. Four `sha256` entries
  refreshed by hand from `sha256sum` per
  `.cwf/docs/conventions/hash-updates.md`.
- **Deviations**: None, but one finding worth recording — see Blockers.

### Step 7: Validation
- **Planned**: `prove -r t/` green, `cwf-manage validate` clean, AC-C diff empty.
- **Actual**: All three.
  - `prove -r t/` — **Files=94, Tests=1647, Result: PASS.**
  - `cwf-manage validate` — `[CWF] validate: OK`.
  - AC-C — `diff -r` of the five-type creation against the Step 0 baseline is
    **empty** for the file set, the generated file *contents* and stderr. (The
    only difference is the destination path each run echoes on stdout, which is
    the probe directory's own name.) `**Next Action**` fields confirmed to read
    `/cwf-requirements-plan`, not `/cwf-requirements-plan.md`.
  - No `rmtree`/`remove_tree` anywhere in the three changed source files (AC3.4).

### Tests added
- New `t/workflowfiles-duplicate-phase-letters.t` — U-1..U-6 as planned, plus a
  **U-7** not in the plan: `undef` entries must not group together. The plan's
  predicate guards with `next unless defined $phase`, and nothing asserted the
  guard was reached.
- `t/template-copier-symlink-refusal.t` — TC-9 inverted, TC-4/TC-5 provisional
  comment removed, TC-13..TC-18 added, new `add_entry` and `error_lines`
  helpers. `plan tests` 42 → **68**.
- `t/validate-templates.t` — TC-V13 (collision reported), TC-V14 (mixed
  valid+invalid still a collision), TC-V15 (the real tree is clean).
- `t/workflowfiles-v21.t` — the enumerator returns the **full set** on a
  collision (the subtask-gate regression test), and the collision warning has
  its own warned-set key.
- Case numbering deviates from `e-testing-plan.md` in one respect: the
  `validate`-level cases went into `t/validate-templates.t` as TC-V13..TC-V15
  rather than into `t/validate-templates-classify-entry.t` as TC-19..TC-21. That
  file is scoped by its own header to the one property `validate` cannot
  observe; the collision is a `validate`-level property and belongs with
  TC-V1..TC-V12. The enumerator cases likewise went to `t/workflowfiles-v21.t`,
  beside the other `template_phase_entries` cases. Same coverage, correct homes.

## Blockers Encountered

None blocking. One finding, recorded rather than smoothed:

**A pre-existing permission violation was standing before this task started.**
`cwf-manage validate` against the unmodified tree reported
`.cwf/docs/abstractions/central-template-pool.md` at `0600` against a recorded
`0444` — excess `0200`. It is not drift this task caused; it was already there
at `HEAD`. Step 6 required editing that file and restoring its recorded mode, so
`chmod 0444` after the edit closed it as a side effect. Named here rather than
left implicit, because a violation that disappears without anyone deciding it
should is exactly how the next one gets missed.

Also worth recording for the next reader: the four `cwf-manage` test files
(`cwf-manage-fix-security.t`, `cwf-manage-update-end-to-end.t`,
`cwf-manage-update-migrate.t`, `version-records-commit-sha.t`) fail while a
hashed source file is edited but its `sha256` entry is not yet refreshed. They
resolve on the refresh — they are reporting the integrity gate correctly, not
flaking.

## Changeset Reviews

Five reviewers launched in parallel against the exec changeset (2664 lines, 318
production, anchor `0559af7`, includes uncommitted). All five returned
`findings`; `changeset-context: present`. Ten of the findings were applied in
this phase, two recorded to `BACKLOG.md`, one declined with reasons. The
re-verification after those fixes: `prove -r t/` **PASS** (Files=94,
Tests=1649), `cwf-manage validate` **OK**, AC-C diff still **empty**.

### Security Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/implementation-exec/security.md`

1. **`$type_dir` interpolated unescaped into the new collision message** while
   the sibling `validate` code in the same commit escapes `$type`, and my own
   comment above the line claimed a bound that covered only `$letter` and the
   entry names. NFR4 had named `$type` as untrusted; the copier half missed it.
   **Applied**, using the reviewer's smaller fix: `$type` is now bounded by
   *shape* in `validate_task_type` (`/\A[a-z][a-z0-9-]{0,31}\z/`, the
   `CWF::Backlog::_load_supported_types` precedent), which closes this sink and
   four pre-existing raw `$type_dir` sites at once. The comment now says where
   the bound lives.
2. **The new invariant note claimed a security backstop that never existed.**
   Correct, and I had it wrong: every name passing the entry-name gate ends in
   `.template`, so the removed prefilter excluded nothing the gate admits — the
   set reaching `readlink`/`-e` is byte-identical before and after. The comment
   as written would have led the next reader to restore the prefilter and with
   it Task 262's silent skip. **Applied**: rewritten to say the widening admits
   more names to the *escaped refusal path only*, and not to restore it.
3. **The predicate fails open on the wrong input shape** — derived `.md` names
   would all be filtered out and return "no collisions" to a caller whose job is
   to abort, and the mistake is one word away in `template_phase_entries`
   itself. **Applied** as the reviewer's stronger option: `croak` on an argument
   matching `\A[a-j]-[a-z-]+\.md\z`, pinned by new case U-8.

### Robustness Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/implementation-exec/robustness.md`

1. **The collision message pointed at a validator that cannot see the problem.**
   `validate` iterates the hardcoded `supported_types()`; the copier accepts any
   type in `cwf-project.json`. A project-defined type with a collision would get
   a hard abort and a `cwf-manage validate` that reports OK. The file's own
   empty-set floor comment states exactly this rule. **Applied**: the message
   now carries the remedy itself.
2. **The abort-vs-refuse rationale used a property the non-aborting case
   shares.** A single refused entry also leaves the task permanently unable to
   be judged complete — the diff's own abstraction update says so. **Applied**:
   the discriminator is now bounded-vs-unbounded damage (one named entry and one
   lost phase, versus two entries claiming one phase with no answer the operator
   can see), and the comment names the open backlog item rather than presenting
   half a known leak as settled.
3. **(Advisory)** The only user-visible breaking change — a tree with a
   duplicate letter today starts failing task creation on upgrade — has no
   rollout note, while `h-rollout.md` is untouched boilerplate. That is `h-`
   phase work, so it is **carried forward**, and this file's Deferral Check is
   amended below rather than left ticked as though it were done.
4. **(Advisory)** OD-7's "day-one noise is zero" basis holds for this repo, not
   the installed population: a `.DS_Store` warns on *every* task creation, with
   no `%_warned_dirs` equivalent (fresh process per run). **Recorded to
   `BACKLOG.md`** — reversing an owner decision is not exec-phase work.

### Improvements Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/implementation-exec/improvements.md`

1. **The copier hand-counted what the predicate returns** (`$collision++`),
   while the sibling call site in the same diff writes the short form.
   **Applied**: `my @dups = ...; ... exit 2 if @dups;`.
2. **The terminal `sort` on `@templates` became dead work** once discovery moved
   to sorted `readdir`-then-iterate. **Applied**: removed, with the reasoning
   (and why the surviving sort is the useful one — it makes refusal order
   deterministic, which a terminal sort cannot) recorded in its place.
3. **`add_entry` duplicated two of three `break_entry` arms.** **Applied**: the
   two are folded into one `plant_entry` with a `valid` arm added; `break_entry`
   already guarded its unlink, so it worked on absent names unchanged. Net ~17
   lines removed.
4. **(Below the Rule of Three)** `error_lines` vs `warn_lines` differ by one
   literal. Two is not three — **noted, not changed**.

### Misalignment Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/implementation-exec/misalignment.md`

1. **Four new `§ "Heading"` citations use the retired notation.** **Partly
   applied**: this file's occurrence is converted to the link form. The `b-` and
   `d-` occurrences are already committed and the convention's own caveat is not
   to convert existing citations opportunistically, so they stand.
2. **A line citation authored by this diff was stale within the same diff** —
   `Templates.pm` "the `use` at :30" moved to `:38` when the header grew.
   **Applied**, and converted to the non-numeric form the reviewer notes did not
   rot.
3. **The inverse derivation is written out at four sites** while the abstraction
   doc now reads as though the letter definition has one home. Does not breach
   AC1.1 and the four sites want four different outputs. **Recorded to
   `BACKLOG.md`.**

### Best-Practice Review

**State**: findings

Report: `implementation-guide/263-hotfix-normalise-copier-phase-filter-unique-letters/changeset-reviews/implementation-exec/best-practice.md`

1. **`duplicate_phase_letters` reads as an imperative verb.** **Declined**, and
   the reason is not disagreement about the naming rule: the symbol is named in
   the approved `b-requirements-plan.md` FR6, and renaming a symbol the
   requirements fix is an owner decision, not an exec-phase one. Recorded here
   so it is a live question at retrospective rather than a lost one.
   (`duplicated_phase_letters` is the reviewer's suggestion.)
2. **`$collision` as a count-worn-as-boolean**, and the `# NO PREFILTER`
   comment sitting above the collision loop while describing the classification
   loop twenty lines later. **Both applied** — the passes are now labelled
   `PASS ONE` / `PASS TWO` and each comment sits above the code it narrates.
3. **The scalar-context test did not use scalar context** — `my $n = () = ...`
   is the countof idiom, which imposes *list* context, so the documented
   contract was pinned nowhere. Correct. **Applied**: U-6 now calls in true
   scalar context.
4. **Hard-coded `tests => 12`** where the count asserts nothing, in the one new
   file that had a free choice, while the two files it extends both use
   `done_testing`. **Applied.**
5. **One rationale, four copies.** **Applied** to the two test-side copies,
   which are now pointers to the module header.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met — **all but one.** `a-`'s
      medium risk "fatal check breaks an existing installation" is mitigated by
      "note the upgrade behaviour in `h-rollout.md`", and `h-` is a later phase,
      so the mitigation is **outstanding, not deferred**. Flagged by the
      robustness reviewer; carried forward explicitly so it is not lost between
      phases. The only user-visible breaking change in this task currently has
      no rollout note anywhere.
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed — N/A, hotfix has no c-
- [x] No planned work deferred without user approval
- [x] If work deferred: none

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
