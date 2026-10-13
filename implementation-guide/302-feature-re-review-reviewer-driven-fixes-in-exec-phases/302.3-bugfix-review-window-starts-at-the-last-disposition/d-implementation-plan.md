# Review window starts at the last disposition - Implementation Plan
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.1
- **Review Anchor**: 03d8f8f9e132daa86542fdf08e1427cf82d8c556
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement Review window starts at the last disposition following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Sources.** The window steps implement the parent's design (parent `c-` D-C, D-D, § Interface
Design; parent `d-` Step 3) and its tests (parent `e-` § 302.3, TC-3.1–3.12). The other steps
implement this subtask's `c-` D1–D5. Neither is redesigned here.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskState.pm`
  - `latest_end(\@records, task => …, phase => …, accept => 'mark'|'gate')` and the exported
    decline set `@DECLINE_REASONS` (parent D-C; NFR5 tokens).
  - The waiver window line's optional `reason <token>`, read into `code_review_disposition_get`'s
    hash as `reason` (validated against `@DECLINE_REASONS`).
  - The run-name walk is split out of `phase_round_records` as `_review_run_names` (D4).
  - `review_runs_unaccounted($task_dir)` (D4).
- `.cwf/scripts/command-helpers/security-review-changeset`
  - Step 0 before `resolve_anchor_recorded` (L409): gather records, probe each end, call
    `latest_end(mark)`.
  - On a credit, the start is the tip tree and `$anchor_step` is 0. On a decline, the reason is
    pushed onto `@anchor_note` and steps 1–3 run unchanged.
  - The context block gains one `# credited` line on every run, and its legend gains a row.
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`
  - D1: plain per-route stdout, exit 0.
  - D2: copies the `# credited none` reason into the waiver window line; refuses an artefact
    with no `# credited` record, with more than one, or with an unknown reason.
- `.cwf/lib/CWF/Common.pm`
  - `%CONTEXT_RECORD_TAIL` gains a `credited` entry without the window prefix (D2).
  - `status_records(\%capture_opts, \@git_prefix, $dir_rel)` (D3).
- `.cwf/scripts/command-helpers/task-workflow.d/delete` — the L368–372 status read calls
  `status_records` with its own context. No behaviour change.
- `.cwf/scripts/command-helpers/checkpoints-branch-manager` — `task_record_gaps($num)` in
  `create` and `verify` (D3), and the `review_runs_unaccounted` report (D4).

### Supporting Changes
- `.cwf/docs/skills/security-review.md`
  - Ladder caveat: step 0 is narrower than step 1, which retracts "each strictly wider".
  - Record legend gains `credited`.
  - Over-cap gotcha item 1 (L555) is rewritten for D1.
- `.cwf/docs/skills/retrospective-extras.md` § 10 — `create` refuses an uncommitted task
  directory and reports unaccounted review runs.
- `.cwf/docs/conventions/session-hygiene.md` — the claims-from-a-command rule (D5).
- `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`,
  `.claude/skills/cwf-retrospective/SKILL.md` — one-line link to the D5 rule.
- `.cwf/security/script-hashes.json` — each changed hash-recorded file, in the commit that
  changes it.
- Tests:
  - `t/task-state.t` — `latest_end`, the waiver reason, `review_runs_unaccounted`.
  - `t/security-review-changeset.t` — step 0, `# credited`.
  - `t/cwf-record-code-review-disposition.t` — D1 and D2. The exit-4 subtest and the
    non-narrowing assertion are replaced.
  - `t/checkpoints-branch-manager.t` (new) — D3 and D4.
  - The existing `delete` tests — unchanged and green.

- **Deletes**: successor_anchored, EX_NON_NARROWING

## Implementation Steps

**Applies to every step** (parent `d-`):
- Tests come first.
- Every commit compiles, `prove -rQ t/` is green, and `cwf-manage validate` is OK.
- Hashes refresh in the same commit.
- Skill text is session-cached, so the D5 links are followed by hand in this session.

### Step 1: `latest_end` and the decline set (parent D-C)
- [ ] Tests TC-3.2–3.8 and TC-3.11 over constructed records, pure (no git).
  - Accept sets: `mark` is a terminal round or a waiver with an end; `gate` additionally takes
    a PARTIAL round, on the current letter only.
  - The tip rule: the end that is no other candidate's start. If none or several are, the
    result is `end-ambiguous`.
  - The walk goes backwards from the current letter, reading one record per wf file.
  - A `<no end>` waiver is never a candidate.
  - TC-3.8 is the positive case, so a function that always declines cannot pass.
- [ ] Implement `latest_end` and export `@DECLINE_REASONS`.
  - It returns `(tip, kind, from_letter)` or `(undef, reason)`.
  - The record shapes are those `phase_round_records` and `code_review_disposition_get` already
    return. The probe results (tree present, start matches the mark) come in as data.

### Step 2: Producer step 0 (parent D-C, § Data Flow 1)
- [ ] Tests TC-3.1, TC-3.9, TC-3.10 and TC-3.12 against a scratch repo, the same way 302.1's
  window tests do.
  - TC-3.1: re-entering `f-` after a terminal round reviews only `[E1, now)`.
  - TC-3.9: excluded content re-enters in `g-`.
  - TC-3.10: `# credited <tree12> reviewed|waived …` on a credit, and `# credited none
    <reason>` on a decline.
  - TC-3.12: 276's shape 4.
  - TC-3.4 and TC-3.6 also get end-to-end cases: the waiver tip, and `g-` never credited into
    `f-`.
- [ ] Implement step 0. It collects, for each letter from the `--wf-step`'s letter back to `a`:
  - the exec rounds (`phase_round_records`, changeset family, f/g);
  - the waiver (`code_review_disposition_get`).

  It then probes each candidate end through the script's existing git wrappers (`git_check`,
  `capture_git_soft`), never a hand-rolled spawn. The end is already 40-hex, validated by
  `$REV_RE` in the record reader.
  - `git cat-file -e <end>` says whether the object exists. Absent ⇒ `tree-absent`.
  - `git cat-file -t <end>` gives its type. Not `tree` ⇒ `end-not-a-tree`.
  - Any other failure (spawn, an unexpected exit, no output) ⇒ `probe-failed`.
  - Pin the exit codes that tell "absent" from "error" with a test against a scratch repo
    first, before mapping them. Do not assume them.

  **The mark** a candidate's start is compared against comes from 276 `c-` D4, the tamper
  check, with endpoints normalised to trees:
  - for the earliest candidate, it is the steps 1–3 anchor as `<commit>^{tree}`;
  - for each later one, it is the previous candidate's end.

  A start that does not match ⇒ `start-not-the-mark`. Like the probe results, this comparison
  is computed here and passed to `latest_end` as data.

  Add end-to-end cases for `end-not-a-tree`, `tree-absent` and `start-not-the-mark` beside
  TC-3.10.

  On a credit:
  - the start is the tip tree;
  - `list_changed_files`, the end-tree build, the numstat and the `# breach`/`# window-record`
    window all take that tree (a 40-hex tree id, valid where a commit-ish was);
  - `withheld` is still measured against the baseline.

  On a decline, steps 1–3 run unchanged and the reason is the first `@anchor_note` entry.

  If Step 8's live exit shows `# credited none <reason>`, the reason is diagnosed and fixed
  inside this task. A wide window is not accepted as the result.
- [ ] Check that an untracked file already present in E1 and unchanged since adds no lines.
  The tree-to-tree numstat should give 0. If it does not, the window counts it again, and that
  is a defect to fix in this step.

### Step 3: Disposition message (D1)
- [ ] Tests:
  - every route, recorded before and after a checkpoint, exits 0 with its sentence;
  - no internal term ("narrowing", "anchor", "window") appears;
  - `--reason` text is never echoed;
  - a refused write still exits non-zero.
- [ ] Delete `successor_anchored`, the `cut` branch and `EX_NON_NARROWING`. Print D1's lines.
  Update the POD exit table (4 retired) and `security-review.md` item 1.

### Step 4: Waiver reason (D2)
- [ ] Tests:
  - `# credited none <member>` ⇒ the window line ends `reason <member>` and reads back as
    `reason`;
  - a narrowed `# credited` ⇒ no `reason`;
  - an absent record, a duplicate record, or an unknown reason ⇒ refused with the regenerate
    advice;
  - a `+# credited none …` line in the diff body is ignored;
  - a waiver without `reason` still parses;
  - `latest_end` gives the same result with and without a `reason`;
  - the missing-`# credited` refusal applies to `--waive` only: `--halt` and `--defer` with an
    artefact that has no `# credited` record still record and exit 0. The halt must never be
    blocked (`security-review.md` § "The halt may not be skipped").
- [ ] Implement the `credited` tail entry, the route's copy, and the `reason` read with its
  validation in `_disposition_state`.

### Step 5: Task-record completeness (D3)
- [ ] Extract `status_records`. `delete`'s tests must stay green with no edit.
  - `--literal-pathspecs` goes in its fixed argv, not in each caller's prefix (harmless when
    repeated).
  - Its own test: a staged rename yields one record carrying both paths, and the records after
    it still parse.
- [ ] Tests in `t/checkpoints-branch-manager.t`. They build the repository, the task and the
  subtask with `t/lib/CWFTest/Fixtures.pm` (`create_git_repo`, `create_task_dir`,
  `create_task_chain`, `isolate_git`, `run_cmd`), so the file has no setup code of its own.
  - an untracked file ⇒ `create` and `verify` refuse, naming it;
  - an untracked file in the subtask directory ⇒ refuse;
  - an uncommitted change ⇒ refuse;
  - a staged rename ⇒ refuse, naming both paths;
  - an untracked nested repository ⇒ refuse;
  - an unreadable subdirectory (mode 000) with an untracked file inside ⇒ refuse, naming the
    merged warning. git exits 0 here.
  - an ignored file (including one ignored by a `.gitignore` inside the task directory) ⇒
    reported, no refusal;
  - a device entry ⇒ nothing. The classifier takes the entry's file type, from `lstat`, as
    input, so this case is driven through that seam with a character-device mode. A test
    process cannot make a real device without privilege.
  - an untracked symlink to `/dev/null` ⇒ refuse (`lstat`: a symlink, not a device);
  - a symlinked task directory, or a symlinked level above it ⇒ refuse (`delete`'s
    same-path check, L236–245, reused);
  - a sibling task's file ⇒ nothing;
  - git cannot be read ⇒ refuse;
  - a task number with no directory ⇒ refuse;
  - a branch naming no task ⇒ passes;
  - a name containing a control character is escaped through `CWF::Common::printable`;
  - committing everything ⇒ success.
- [ ] Implement `task_record_gaps`, running from the worktree top level.

### Step 6: Review-run accounting (D4)
- [ ] Split `_review_run_names` out of `phase_round_records`. `phase_round_records`' tests must
  stay green.
  - The cut: `_review_run_names` takes the `CWF::Common::preserved_rel(family =>, phase =>)`
    path. `phase_round_records` keeps its `round_phase` lookup and passes the result in.
  - So `plan-reviews/requirements/` and `plan-reviews/design/`, which `round_phase` does not
    cover, are reachable.
- [ ] Tests over constructed task trees:
  - a run named by `Run key:`, by `Report:` or by a backticked prose mention ⇒ silent;
  - an earlier run ⇒ silent;
  - a later unnamed run ⇒ `later-unnamed`;
  - a key with no epoch ⇒ `unordered`;
  - a wf file naming no run ⇒ `skip`;
  - a malformed name or a non-directory entry ⇒ `malformed`;
  - a symlink at any level ⇒ `symlink`;
  - an unreadable level ⇒ `unreadable`;
  - a missing wf file ⇒ `review_wf_file`'s reason;
  - a `plan-reviews/design/` run is mapped, not `unmapped`;
  - a malformed run name containing an escape sequence ⇒ printed through `printable`;
  - 302.2's incident shape, as a constructed fixture: two later split-review runs named only
    in prose ⇒ silent, and the same runs not mentioned ⇒ two `later-unnamed`.

  The real 302.1 and 302.2 trees are **not** read from `t/`: committed records may be edited
  or pruned. They are checked once in `g-` (see Validation Criteria).
- [ ] Implement `review_runs_unaccounted`. Report it from `create` and `verify` through
  `printable`; the exit status does not change.

### Step 7: Docs and skills (D5, parent ladder caveat)
- [ ] `session-hygiene.md`, the three SKILL.md links, `retrospective-extras.md` § 10, and
  `security-review.md` (ladder caveat, `credited` legend).

### Step 8: Live exit (`b-` AC3, parent `d-` Step 3)
- [ ] This subtask's own `g-` changeset is narrowed to the end of its `f-` round and carries
  `# credited … reviewed`.
- [ ] At its retrospective, `create` runs clean over its own directory.

## Test Coverage
**See e-testing-plan.md for complete test plan.** Parent `e-` § 302.3 (TC-3.1–3.12) and this
subtask's `e-` (FR1–FR5).

## Validation Criteria
- `prove -rQ t/` is green.
- `cwf-manage validate` is OK, with no sha256 drift.
- The `Deletes` sweep is clean.
- Run once in `g-` and record the output there: `review_runs_unaccounted` over 302.1's
  committed tree gives only `skip` entries, and over 302.2's gives nothing (`b-` FR4).
- Step 8's live exit holds.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
- [ ] **Time**: no — about 5 hours of `f-`.
- [ ] **People**: no.
- [x] **Complexity**: borderline. The steps are ordered so each lands green on its own.
- [ ] **Risk**: no.
- [ ] **Independence**: Steps 3–6 are independent of Steps 1–2, but the owner kept them
      together (`a-`).

## Plan Review — implementation

Plan revision reviewed: `d4bf59ecace87c5599e95ace3c307c213f86f285`
Run key: `d4bf59ecace8-1791718522`

Mechanical check (0a): four findings, all expected. Two are new paths: the new test file, and
a `plan-reviews/design/` fragment that is not a path. The other two are the declared deletions,
whose remaining live references are only in the helper this task edits; the rest are Task 275
history.

### Security Review

**State**: findings

Summary: completeness guard leaves literal pathspecs to each caller and has no test for git's exit-0 unreadable-directory warning; device skip follows symlinks; symlinked task dir unguarded; malformed run names untested for escaping

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/implementation/d4bf59ecace8-1791718522/security.md`

### Best-Practice Review

**State**: no findings

Summary: implementation plan follows the Perl and Claude Code practices that apply — tests first with negative cases, sentinel returns only for expected declines, extractions justified by reuse, no new dependencies, skill text delegated to a convention doc

### Improvements Review

**State**: findings

Summary: run-accounting tests run against real committed task records, which ties the suite to records that may be edited or pruned, and one edited-copy case repeats a constructed one — run the real-tree checks once in testing-exec instead; the new guard test file should build its scratch repo with the existing test fixtures

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/implementation/d4bf59ecace8-1791718522/improvements.md`

### Robustness Review

**State**: findings

Summary: end probe does not say how a missing object is told from a probe failure, where a non-tree end maps, or how the start-matches-mark input is computed; untracked-file guard has no test for the unreadable-directory warning or rename pairing it was designed around, and its device case cannot be built unprivileged; new missing-credited refusal is not scoped to waive, risking the mandatory halt route

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/implementation/d4bf59ecace8-1791718522/robustness.md`

### Misalignment Review

**State**: findings

Summary: the extracted review-run walk must take the preserved_rel path, not phase_round_records' round_phase lookup, or plan-reviews/requirements and design are unreachable; one step's control-char escaping should name the existing printable; the tree probe should use the script's existing git wrapper

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/implementation/d4bf59ecace8-1791718522/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–7 done in f-; Step 8's live check passed in g- and its squash half at `j-`.

## Lessons Learned
Three of the four fix rounds tightened the step-0 rule; its full shape belonged here.
