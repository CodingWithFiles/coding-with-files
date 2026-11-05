# free text quoting and backlog manager roundtrip - Implementation Execution
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.2
- **Review Anchor**: 493d81457f0dfa819c27f57fc83f1e6f1bf7c8bb
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (owner approved OD1, OD2, the per-project scratch
      bound and the missing-key narrowing before exec)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: FR3 enumeration
- **Command**: the `git grep` in d- Step 1, over `.claude/skills .claude/agents
  .cwf/docs .cwf/templates INSTALL.md`. 29 hits before.
- **Fixed (free text)**: `cwf-backlog-manager/SKILL.md` (:20, :36–45, :49, :57–62,
  :73–78, :88); `cwf-new-task/SKILL.md:111,113`; `cwf-new-subtask/SKILL.md:91,93`;
  `shell-hygiene.md:62`; `checkpoint-commit.md:13,35,175`;
  `retrospective-extras.md:89,166`.
- **Kept, with reason**:
  - `cwf-init/SKILL.md:169`, `INSTALL.md:202,223`: fixed commit messages, no free text;
  - `retrospective-extras.md` Maintainer notes, `security-review.md:530–582`: Perl
    `system LIST` prose, not Bash-tool instructions;
  - `cwf-backlog-manager/SKILL.md:44`: the `add` synopsis names `--title=TITLE` as the
    inline form, which is kept by design.
- **After (TC-S1)**: 9 hits, all in the kept classes.

### Step 2: `CWF::Common`
- `$LINE_BREAKING` moved from the copier and exported.
- `read_free_text_file` added, with checks in the planned order. The level check is
  ownership plus no group/other write, with a `chmod go-w` hint.
- `tmp-paths.md:56` corrected.
- Tests: `t/common-read-free-text-file.t` (TC-R1–R14 plus the absent-scratch case).

### Step 3: `template-copier-v2.1`
- `--description-file`; exactly one of the two forms; one-shot unlink after
  `output_results`; header and usage updated.
- Tests: `t/template-copier-description-file.t` (TC-C1–C5).

### Step 4: `cwf-checkpoint-commit`
- `--message-file` in `GetOptions`; `@ARGV` must be 2 with it and 3 without.
- The message is read right after the attribution check, before any gate or side
  effect, and unlinked straight after `git commit`, not tied to validate.
- Tests: `t/checkpoint-commit-message-file.t` (TC-K1–K5, plus TC-G1 for the
  documented `git commit -F … && rm -f …` form).

### Step 5: `CWF::Backlog`
- Private `_first_line_diff`, the one locator. Values are quoted and escaped with
  `printable`, a missing terminator reads `(no final newline)`, and a side that has
  run out reads `end of file`.
- Added `canonical_diff` and `canonical_error` (the GLOBAL-003 builder), plus
  `entry_diff` (see Deviations).

### Step 6: `backlog-manager`
- `%FREE_TEXT_KEYS`, `--<key>-file` parsing, and `resolve_files` after `--help`, for
  the dispatched subcommand only. Files are unlinked after exit 0.
- `canonical_refusal` is called from `assert_structure` and `cmd_validate`.
- `cmd_add` builds the entry by parsing (`entry_from_text`).
- `_normalise_one` converts only legacy entries, counts per entry, reports the intro
  apart, gives sizes in encoded bytes, and lists each change in `--dry-run`.
- The `--body-file` branch and the allowlist import are removed; usage is updated.
- Tests: TC-B1–B20 in `t/backlog-manager.t`; the Task 140 subtests are rewritten as
  TC-B6.

### Step 7: `CWF::ArtefactHelpers`
- `validate_read_path_allowlist` and its export are deleted.
- The `t/artefacthelpers.t` block (`:294-328`) and its import are removed.
- `grep` finds no reference in `.cwf/` or `t/` (TC-A1).

### Step 8: shipped docs and skills
- All Supporting Changes sites are edited.
- Templates follow mkdir → Write fixed name → `--…-file`, or `git commit -F … && rm -f …`.
- `cwf-new-task` and `cwf-new-subtask` now create scratch before create. A failed
  mkdir there is a STOP, where it used to be non-fatal: without scratch there is no
  safe way to pass the description.
- `retrospective-extras.md` Step 8 now goes through `backlog-manager`.

### Step 9: integrity and validation
- `script-hashes.json` has 10 entries refreshed, each one a file this task edited
  (`sha256sum`, per `hash-updates.md`).
- `fix-security`: 0 repaired. Modes are at their recorded values.
- `cwf-manage validate`: OK.
- `prove -r t/`: 156 files, 3184 tests, PASS.
- Live `backlog-manager validate`: silent. `normalise --dry-run`: "already canonical"
  for both files. `git diff --stat BACKLOG.md CHANGELOG.md`: empty.
- The two `BACKLOG.md` mentions of `validate_read_path_allowlist`, re-read:
  - `:1333` (overridable allowlists) still names it as an existing split variant;
  - `:1392` (the Task 140 history) describes it as implemented.

  Both are now stale and are amended through `backlog-manager` in the
  retrospective, as planned.

## Deviations
1. **`entry_diff` is exported from `CWF::Backlog`.** The plan had the script call the
   private `_serialize_entry` fully qualified. The per-entry slice now lives beside
   `canonical_diff`, both share the one locator, and the script calls no private sub.
2. **"Normalisable" runs the validators on the legacy-converted tree**, not on the
   tree as parsed. As planned, a legacy file (no `### Key:` metadata) always fails
   BACKLOG-001, so it would have been told "edit line N" although `normalise` is
   exactly its repair. The converted-tree check matches when `normalise` succeeds.
3. **Messages quote with ASCII `'…'`, not `«…»`.** `printable` escapes every `'` and
   every non-ASCII character inside, so the quotes stay unambiguous and the message
   stays ASCII, like the rest of the helpers' refusals.
4. **Test fixtures made canonical.** Several existing "valid" fixtures in
   `t/backlog-manager.t`, `t/backlog-bootstrap-changelog.t` and
   `t/backlog-manager-argv-utf8.t` had doubled blank lines, or a blank line after a
   `### Retired Backlog Items` / `### Background` heading. The new rule (OD1, FR9)
   correctly refuses those, so the fixtures were made canonical. No assertion was
   weakened.
5. **Missing-file errors from `backlog-manager` exit 2** (`die_path`), the exit code
   the old `--body-file` errors used.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (acceptance re-checked in g-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] If work deferred: none; the BACKLOG amendments are planned for j-

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/implementation-exec/493d81457f0d-1791206155/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/implementation-exec/493d81457f0d-1791206155/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/implementation-exec/493d81457f0d-1791206155/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/implementation-exec/493d81457f0d-1791206155/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/implementation-exec/493d81457f0d-1791206155/misalignment.md`

### Disposition
The fixes are applied at the start of `/cwf-testing-exec`, so they fall inside g-'s
reviewed changeset rather than landing unreviewed in this checkpoint. Each report's
Author Response records the per-finding decision.
- **Applied in g-**:
  - security 1: reads are bound to a `task-<num>` leaf, and the leaf is level-checked;
  - security 2 / best-practice 4: `printable` in the unlink warnings;
  - best-practice 1: bare `return`;
  - best-practice 2 / robustness 3: subtask order, and the stale "`--description` raw"
    lines;
  - best-practice 3: the skill's `--exact-title` text;
  - misalignment 1 / improvements 1: one `split /^/` line producer;
  - misalignment 2 / robustness 4: exit codes;
  - robustness 1–2: retrospective §8.1 and §8.3;
  - improvements 2: shared probe and scratch leaf in `CWFTest::Fixtures`;
  - improvements 4b: skill Step 5 folded into Step 3;
  - improvements 5: stale comment.
- **Declined**:
  - improvements 3 (merge test files): the repo keeps one test file per concern;
  - improvements 4a: the backlog skill keeps its recipe, because it is in context
    whenever the skill runs;
  - robustness 5 (BOM): advisory, and the Write tool does not emit one.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Steps 1–9 executed. The full suite is green (156 files, 3184 tests), `cwf-manage
  validate` is OK, and the live BACKLOG/CHANGELOG are canonical and unchanged.
- Exec review: all five lenses returned findings. Fixes are scheduled for the start of
  g- (see Disposition).

## Lessons Learned
- Deferring f- review fixes to the start of g- put them in front of g-'s reviewers,
  which caught two further defects in them. The fixes made after g- had no such
  next phase and remain unreviewed (see j-).
