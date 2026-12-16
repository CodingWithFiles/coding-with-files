# Git-native sealed review change management - Implementation Execution
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2
- **Review Anchor**: f184354a43ad97764db4dc458f9ae3f459db2e70

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially (slice A; slice D follows round 1)
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 1–4 of d-, in slice order: A (Steps 1–3, reviewed), then D (Step 4, waived).

## Step Results

### Steps 1–2: `CWF::Seal` and `cwf-seal`
- **Actual**: `.cwf/lib/CWF/Seal.pm` (parse, tip, records, closure, seal_review,
  seal_waiver, level, verify) and `cwf-seal work|waive`; `t/seal.t` pure and git cases
  green. Seal git calls run with grafts, replace refs, hooks and optional locks off and
  the git location variables unset; `verify` and config reads run plain git with
  `HOME` from the password database.
- **Deviations**: `cwf-seal` also takes a task directory path (a linked worktree's
  task is not in the main checkout's index). `seal_waiver` returns its range text
  rather than printing it (test I/O rule).

### Step 3: callers switched (slice A)
- **Actual**: producer, preserve, checkpoint, `cwf-set-status`,
  `checkpoints-branch-manager`, `plan-round-resolve`, `_round_count`,
  `finding_resolution_refusal`, `previous_round`, round discard, control text,
  TrustFiles and settings-merge switched; tests of switched behaviour edited; docs per
  the c- FR11 map. Defects found by the test pass and fixed: linked-worktree root,
  v2.1 closure dying after a review seal, `changed_since` refreshing the index (and
  firing hooks), stale preserve POD. `prove -rQ -j16 t/` green; `cwf-manage validate`
  clean. Skills and settings patch applied by the owner and committed (7bada7a6).
- **NFR3 stop check**: 653 added, 322 deleted under `.cwf/lib` and `.cwf/scripts`
  since the Baseline, against ≤300. Put to the owner, who chose to trim then report;
  after the trim the code is judged near its minimum. Recorded as an NFR3 deviation.
- **Deviations** (each from d-/c-):
  - The round file keeps its digest; `review_record_masked`/`_hash` stay for the
    v2.1 plan path.
  - `review-report-preserve --refresh` is removed (a late report enters a new round).
  - The run marker still carries `end`/`head`.
  - `CWF::Seal` computes closure itself; the producer has no `--probe`.
  - The plan waiver (d- item 4) is dropped (owner).
  - e- coverage is reviewed by the f- round; j- edits are code-only at the squash
    (owner).
  - `workflow.closure.refuse-on-states` is dropped (owner); its reader goes in slice D.
  - Upstream `_gate` on a first round reads a-task-plan at the anchor, now the
    Baseline, so the derived-upstream set-aside never applies on round 1 (fails safe).
  - `control` says "update status to Finished" where a review seal has unresolved
    findings; closure still refuses.
  - Round 1 over the cap (2,586 production lines against 2,000; d- expected ≈250
    added, but the doc rewrites count). The owner chose to split: the unpushed WIP
    commits were rewritten so round 1 reviews code, tests and skills, and the doc
    changes follow as their own round.

### Round 1 (`94381391f0e1-1797334663`) and its fixes
- **Actual**: 36 findings over five lenses (privacy clean). 31 applied, 3 declined
  (misalignment-7, -8, improvements-6), robustness-4 declined on the owner's squash
  decision; robustness-2 and -3 raised and decided by the owner (below). Fixes:
  - `CWF::Seal`: one verified round parser (`round_record_parse`, kept on the seal);
    chain letters from the round table; `waive_line`; `log.showSignature=false`;
    `XDG_CONFIG_HOME` and `GNUPGHOME` unset for config and verify; git's own error on
    a failed waiver; escaped subject and paths; glob characters in the task path
    refuse; finding resolution only on this phase's own tip seal (closure and
    `control`); an idempotent seal re-run with an `index.lock` retry.
  - Round count from the newest passing waiver at the signing level in force.
  - `cwf-seal`: subcommand first (the waive deny matches it there); `parse_dirname`;
    the message-file failure is its own exit 1.
  - Squash gate: the `eval { …; 1 }` form. Discard: absent told from failure.
  - Dead code in kept subs removed: `--probe` (producer), `$block_due` and the v2.2
    refresh guard (preserve), `resume`/`gone` (discard), the always-undef owner
    (resolution, limit decision). `# end` read through `context_records_of` and
    listed in the record legend; review directories excluded once.
  - Docs: the split-out doc changes restored (misalignment-6, best-practice-2), plus
    the signing-environment residual.
- **Deviations (owner, round 1)**:
  - v2.1 tasks are refused, not judged as v2.2: `CWF::Seal::task_context` refuses a
    v2.1 task naming `migrate-v2.1-to-v2.2`, so v2.1 d/f/g closure, exec and
    implementation-plan rounds and finding flags stop there. Tests of v2.1-only paths
    were moved to v2.2 fixtures or now assert the refusal; the unreachable v2.1
    marker path in `plan-mechanical-check` goes with slice D.
  - Untracked work refuses as uncommitted: a regular, non-empty, non-ignored file
    below the top level. Top-level files and empty or device files (the sandbox's
    placeholders) are not judged.

### Round 2 (`37157c6f99dc-1797353509`) and its fixes
- **Actual**: 23 findings over five lenses (privacy clean), all applied:
  - `CWF::Seal`: `level()` refuses when `cwf.reviewSigning = required` sits only
    under a moved `XDG_CONFIG_HOME`; the untracked listing keeps that variable,
    so global excludes are read; untracked symlinks count; untracked paths refuse
    on their own, routed to `--add=<path>` or remove/ignore, never a waiver; the
    seal commit retries on git's lock message (`ArtefactHelpers::git_with_lock_retry`,
    shared with `stage`).
  - `_limit_decision` drops steps 3 and 8–10 (ignored digest, post-round probe,
    integrity, head), which v2.2 rounds do not record; `_committed_since` and three
    owner conditions go with them.
  - `phase_review_audit` returns no owner value; `_audit_owner` and the
    aggregator's `owner_detail` removed.
  - The producer reads the work under review inside an `eval` (exit 1, never `$!`).
  - The discard's staging failure names `git add -A -- <dir>`.
  - Wording: `owner_question`, the round-limit validator and `CWF-PROJECT-SPEC.md`
    name the waiver only; docs on untracked work, the round file's fields, the
    passing-waiver count, failing seals, the pre-waive check (`.cwf/lib/` and the
    working tree, run outside the sandbox at any level), and v2.1 tasks in
    `plan-review.md`.
  - The two exec skills' "untracked files excluded" is corrected by an
    owner-applied patch (`.claude/skills` is outside the sandbox).
  - Preserve's caller-less `--refresh` code (`refresh_main` … `refresh_block`,
    `held_summary`, the `--refresh` help causes) is removed here: its help still
    documented a cause only that code emitted.
- **Slice D additions** (caller-less after rounds 1–2): `probe_measure`,
  `integrity_changed`, `blob_at` (producer); `review_block_set`,
  `round_refresh_ok` and the refresh helpers they serve (libraries);
  `_probe_post_round`, `_post_round_refusal`, `$PROBE_HELPER`, `$PROBE_OUT_RE`
  (TaskState); the v2.1 `limit_fields` branch.

### Round 3 (`704f408eb154-1797354684`) and its fixes
- **Actual**: 11 findings over five lenses (privacy clean), all applied at the
  round limit; g- reviews the fixes:
  - Security: the pre-waive commands take `--no-pager` (repository config could
    otherwise run a pager in the owner's terminal); the discard's failures name a
    path to finish by hand, never a paste-ready command (the task directory name
    is free text).
  - The held-report line routes a held lens to a new round, not the removed
    `--refresh`; `held_line` takes no options; comments follow.
  - `cwf-record-finding-resolution` and `plan-mechanical-check` name only the
    waiver.
  - Docs: the glossary's `integrity-relevant file` entry is removed (its checks
    are gone); the round file's fields include the task line and digest.
  - Tests: the producer's untracked and unreadable refusals; the discard's two
    failure messages. e- TC-27 still expects untracked files not to refuse:
    recorded here, corrected in g-.
- **Slice D additions**: `round_refresh_ok`, `_replace_round` and
  `preserve_round`'s `replace_from`; the `refreshed` round field, its writer and
  the `refresh-incomplete` cause; the round's `ignored` and `head` fields and their
  writer; `integrity_set`/`ignored_digest` and the integrity set in
  `CWF::Validate::Security`.

### Step 4: deletions (slice D)
- **Entry gate**: the round-3 fixes waived by the owner (58b7c4f9). The ≤300-added
  check stands at 895 added since the Baseline: the NFR3 deviation above, larger
  after three fix rounds.
- **Actual**: callers found by a fixpoint search over `.cwf/` and `.claude/` code
  (a sub is dead when no live code names it). Deleted: the four whole files and six
  test files on the Deleted list, plus `t/review-round-headings.t` (every case
  called the old gate); TaskState `closure_refusal`, `closure_refusal_explain`,
  `review_complete`, `review_round_state`, `_judge_round` and their helpers, the
  `refuse-on-states` reader, `anchor_set`, `review_block_set`, `_wf_named_keys`,
  `review_runs_unaccounted`, `owner_round_record`, `_plan_round_refusal`,
  `_post_round_refusal`, `_probe_post_round`, `$PROBE_HELPER`, `$PROBE_OUT_RE`,
  `record_deleted_text`, `off_record_evidence_set`,
  `code_review_disposition_clear`, the reviewers-launched and -skipped setters,
  `round_refresh_ok`, `round_fields_of`; producer `probe_measure`,
  `integrity_changed`, `blob_at`, `backlog_differs`, `backlog_flagged_uids`;
  checkpoint `record_review_anchor`, `next_wf_file`; preserve
  `recorded_skipped_or_exit`; ReportPreserve `remove_held`; TrustFiles'
  owner-route rule. Tests that only called them are deleted.
- **Deviations**:
  - The slice adds 16 lines: 6 hash lines and 10 that are deleted lines with
    tokens removed (import lists, three test plan counts and case lists, one
    comment). d- asked for none; the owner reads them before waiving.
  - Kept, with live callers: the producer's v2.1 path (anchor steps 0–3,
    `latest_end`, `waiver_cover`, `anchor_get`, the record readers). Refusing
    v2.1 there fails 68 producer tests built on v2.1 fixtures, which is a test
    rewrite, not a deletion. `--measure` (`cwf-exec-size`) still reads the
    recorded anchor, which v2.2 phases no longer write. `window_prefix_text`,
    `$WINDOW_PREFIX_RE`, `masked_report_ok`, `review_record_masked_hash` and the
    `plan-mechanical-check` masked identity are live too.
  - Kept: the settings merger's recorder entry; without it, stale `--halt`
    grants on existing installs are never pruned.
  - Not done (edits inside live subs, not deletions): the round's `refreshed`,
    `ignored` and `head` fields and their writers, `_replace_round` and
    `replace_from`, `integrity_set`/`ignored_digest`, the v2.1 `limit_fields`
    branch.
- **NFR3**: slice D deletes 8,803 lines and adds 16 (code 3,705/3; tests
  5,073/7). Code since the Baseline: 896 added, 4,620 deleted, net 3,724 deleted
  (≥2,000). `prove -rQ -j16 t/` green (3,859 tests); `cwf-manage validate` clean.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [ ] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed (if applicable)
- [ ] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Code, excluding phase files and tests: +1,390/−5,926. The owner waived two ranges: 58b7c4f9 covered the round-3 fixes and a1cc0d82 covered slice D.

## Lessons Learned
Running the seal and closure work (slice A) before the deletions (slice D) meant the deletions were made against closure code that already worked.
