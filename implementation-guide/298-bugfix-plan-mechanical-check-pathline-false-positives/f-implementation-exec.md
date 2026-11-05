# plan-mechanical-check path:line false positives - Implementation Execution
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.2
- **Review Anchor**: 29bffff7546bb8f68ec733f4e61fd8ee1d2c4e08
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (owner decisions recorded in `a0152518`)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Setup
- **Planned**: record the owner decisions; verify the hashed files before refreshing them.
- **Actual**:
  - The owner adopted FR5, narrowed FR4 and accepted the symlink risk. These were recorded
    in `a-`/`b-`/`c-` (`a0152518`). The symlink acceptance was later reversed; see
    "Symlink escape closed" below and NFR4.
  - Pre-refresh verification: `cwf-manage validate` was clean at the baseline, so the three
    manifest entries matched their files. The last commits touching each file are tagged
    task commits (282, 277, 275), and nothing unrefreshed sits between them.
- **Deviations**: none.

### AC2: Regressions shown failing before the fix
- **Run**: the new TCs were added first and run against the unmodified helpers.
- **Failing before the fix** (8 TCs):

  | TC | Requirement | Pre-fix behaviour |
  |---|---|---|
  | TC-298-10 | FR1 | 2 spurious advisories |
  | TC-298-12 | FR1 dedup | 2 findings instead of 1 |
  | TC-298-13 | FR2 | weak, not strong |
  | TC-298-14 | FR2 | strong, naming an arbitrary `SKILL.md` |
  | TC-298-15 | FR4 | silent: the probe followed `..` to a real outside file |
  | TC-298-16 | FR4 | silent on `a/../../b.md`, `x#/../../outside.md`, `a//b.md` |
  | TC-298-20 | FR3 | bare citation not checked |
  | TC-298-30 | FR5 | history missing for `src/a.pl:3` |

- **Passing before the fix**, as expected (they guard behaviour that must not change):
  TC-298-11, -17, -18, -21, -22, -23, -24.

### Step 2: `cited_path`
- **Actual**:
  - Added to `CWF::MarkdownParser` with an `@EXPORT_OK` entry, a comment giving the
    reasons, and a POD `=head2`.
  - The cut at `#` uses `index`/`substr`; the suffix strip is `:[0-9]+(?:-[0-9]+)?\z` with
    `/a`.
  - TC-298-1 to -3 pass: the edge-case table, Unicode digits, a trailing newline, `undef`,
    and the empty cited path.
- **Deviations**: none.

### Step 3: `basename_index` and the main pass
- **Actual**:
  - `basename_index` now returns basename → arrayref, or a bare `return` when
    `git ls-files` fails.
  - `path_check` order: empty skip, out-of-tree guard on both the cited path and the
    token, literal probe, cited probe, dedup on the cited path, then classification
    (`path-high` only for a basename with exactly one tracked file).
  - `out_of_tree` carries a comment saying it is deliberately narrower than
    `source_path_refusal`. It first also called symlinks an accepted risk; that was
    superseded by `escapes_via_symlink`.
- **Deviations**: the advisory text moved into `advisory_missing`, because the bare pass
  emits the same finding.

### Step 4: Bare pass
- **Actual**:
  - `$BARE_RE` is declared at file scope with a named `ext` capture.
  - The extension set comes from the index keys using `\A.+\.`, so dotfiles have no
    extension.
  - The pass walks spans with the extractor's pattern and is skipped when there is no
    index.
- **Deviations**: TC-298-21 also tracks a file at `n/a`, so that the literal stays silent
  in the main pass whatever the bare pass does. The test isolates the bare-pass
  behaviour; the plan listed only `.pm`/`.md` files.

### Step 5: `plan-round-resolve`
- **Actual**: `derive_source_history` uses `cited_path($tok)`. The empty skip, `%seen`,
  the cap and `source_path_refusal` are unchanged. TC-298-30 passes.
- **Deviations**: none.

### Step 6: Integrity and regression
- **Hashes**: refreshed for `CWF::MarkdownParser`, `plan-mechanical-check` and
  `plan-round-resolve`.
- **Modes**: the helpers are at `0500` and the `.pm` at `0600`.
- **Validate**: `cwf-manage validate` OK.
- **Tests**: `prove -r t/` is `Files=153, Tests=3148, Result: PASS`.
- **AC3 smoke**: `plan-mechanical-check --task-num=298` on the requirements, design and
  implementation plans. Every remaining finding is one of the plans' own deliberate
  example tokens (`x/y.md:12`, `nope/SKILL.md`, `../outside.md`, `src/a.pl:3`, …). No
  citation of an existing file is reported. `wrong/dir/TaskState.pm:99` is now
  `path-high`, naming `.cwf/lib/CWF/TaskState.pm`.
- **Deviations**: none.

### Review fixes (after the exec changeset review)
Applied in response to the findings below:
- `%seen` removed; the cited-path `%reported` set is the only dedup.
- The out-of-tree dedup is now `next if` before the push.
- `$EXT_RE` is shared by `$BARE_RE` and the extension set.
- `/a` dropped where `[0-9]` already makes it a no-op, and the comment corrected.
- `List::Util::any` is used for the `..` test.
- The task citation in the comment now reads `(Task 298, NFR4)`.
- The `cited_path` comment says literal-first probing is the gate's concern.
- NFR4 and the `out_of_tree` comment are corrected to "any symlink in the working tree,
  tracked or not".

Hashes were refreshed again. `prove -r t/` passes (`Files=153, Tests=3148`) and
`validate` is OK.

**Not applied:**
- A shared span iterator in `CWF::MarkdownParser`. It was rejected at design (D2) for two
  copies, which is below the Rule of Three; it is put to the owner as an open item.
- A literal-first probe in `plan-round-resolve`. Documented as the gate's concern instead:
  colon-suffixed filenames are rare, and the failure is graceful.

### Symlink escape closed (owner decision after the review)
- **Trigger**: the exec security review found the risk wider than the premise on which it
  was accepted. The probe follows any working-tree symlink, not only committed ones. The
  owner chose to close it.
- **Actual**:
  - `escapes_via_symlink` walks the cited path's prefixes with `lstat`. A symlink prefix
    that `path_contained` cannot place inside `$ROOT` (escaping or dangling) makes the
    citation out-of-tree, and it is reported without a probe. The walk stops at the first
    missing component.
  - TC-298-19 failed before the change and passes after it. It covers an untracked link out
    of the repo, a dangling outside link, and an inside link that stays an ordinary
    citation.
- **Gates**: hash refreshed. `prove -r t/` is `Files=153, Tests=3149, PASS`, and validate
  is OK.
- **Follow-up security review** (security-only, on the full updated changeset):
  - Security: `findings` (low).
  - The code was judged sound, including the existence oracle, which is now closed.
  - The finding was that `a-task-plan.md` and this file still described the symlink as an
    accepted risk. Fixed by annotating both with the reversal.
  - Report:
    `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/implementation-exec/29bffff7546b-1791195956/security.md`

## Review: implementation-exec

### Security Review

**State**: findings

Summary: the accepted symlink-escape risk is recorded as needing a committed symlink, but the existence probe follows any symlink in the working tree, tracked or not — correct the NFR4 and out_of_tree wording or re-put it to the owner

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/implementation-exec/29bffff7546b-1791194943/security.md`

### Best-Practice Review

**State**: findings

Summary: four low-severity Perl style divergences — a dedup check hidden as postfix unless on a multi-line push, the file-extension regex duplicated and kept in sync only by a comment, a comment crediting /a for ASCII-only digits that [0-9] already ensures, and grep used as a boolean where List::Util any fits

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/implementation-exec/29bffff7546b-1791194943/best-practice.md`

### Improvements Review

**State**: findings

Summary: plan-mechanical-check's old per-token %seen dedup is now redundant beside the new cited-path %reported set, which already covers every place a finding is reported; drop it (two lines)

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/implementation-exec/29bffff7546b-1791194943/improvements.md`

### Robustness Review

**State**: findings

Summary: plan-round-resolve strips a :N line suffix without the literal-first probe the gate applies, so a tracked file whose name really ends in :N silently loses its history while the gate is silent on it; otherwise errors and edge cases are handled fail-safe

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/implementation-exec/29bffff7546b-1791194943/robustness.md`

### Misalignment Review

**State**: findings

Summary: a shipped helper comment cites a task wf file by name (only such case under .cwf/; precedent is "Task N, FRx"), and the backtick-span walk is now duplicated outside CWF::MarkdownParser without an owner decision

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/implementation-exec/29bffff7546b-1791194943/misalignment.md`

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met. The BACKLOG retirement is at closure,
      per the d-plan.
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (n/a)

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR5 are implemented with 18 new TCs. The full suite passes and validate is clean.

## Lessons Learned
Exec review sections are `##` headings that the closure gate parses. Nesting them made the
gate read the round as evidence-free.
