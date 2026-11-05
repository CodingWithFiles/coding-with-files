# Review block write keeps the wf file's UTF-8 - Implementation Plan
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Review Anchor**: fe7239bfbb2df41e0e1b85895ca5c5ae2b45794c
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Deliver the c- design through three sub-subtasks (A10, owner decision), each a series of
green commits; this file plans the split, the order and the per-sub-subtask scope, and
each sub-subtask plans its own steps in its own d-.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
The per-site list is `site-inventory.md` (this directory, committed with c-); its section
numbers (§1–§11) are cited below rather than copied. Every hash-recorded file changed is
refreshed in the commit that changes it (§11, D15).

### Primary Changes
- `.cwf/lib/CWF/IO.pm` (new, registered in `.cwf/security/script-hashes.json`): D1–D10,
  A3, A5.
- `.cwf/lib/CWF/TaskState.pm`: `review_block_set` and the other `_read_lines` callers on
  `read_text`/`write_text` (AC1, A9).
- `.cwf/lib/CWF/**` and `.cwf/scripts/**`: the sites in §1–§7.
- `t/lib/CWFTest/Fixtures.pm` and `t/*.t`: §9 (D12). Fixtures keeps only its byte helpers
  (`write_file`/`read_file` on `write_bytes`/`read_bytes`, with their scalar-`undef`
  contract, §9d); tests that need text or JSON import those functions from `CWF::IO`
  directly, so Fixtures is not a second facade.
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: `io_boundary`, `no_shell_spawn`, ROW 7
  retired, `@SCAN_ROOTS` gains `t`, `%IO_BYTES_EXEMPT` (D11, A3, A4).

### Supporting Changes
- Docs in §10 (D13), `.cwf/docs/skills/alignment-review.md` (A6).
- `.claude/skills/cwf-init/SKILL.md`: owner edit (write-denied to the sandboxed shell).

- **Deletes**: check_perl5opt, _read_lines, _read_normalised_for_write, read_file_raw, read_json_file, atomic_write_json, atomic_write_text, _append_line, git_capture_interpolation, read_regular, _read_regular, _read_context_block, _read_bounded_text, _ledger_bytes, _read_bytes, _git_line, git_check

Left out on purpose because the name survives elsewhere and would grep as false
positives: `_slurp`, `read_file`, `capture_git`, and `capture_cmd`/`run_quiet`/
`read_context_block`, which move to `CWF::IO` under the same names.

## Implementation Steps
Created at f- as sub-subtasks of 303.1, all of type `chore` (a, b, d, e, f, g, j): the
design is settled here, so none gets a c-; each b- cites the 303.1 ACs it delivers rather
than restating them. Each runs its own reviews.

**Owner decision (d- round 2), superseding c- A10's split:** 303.1.1 is the reported
defect only, so the corruption stops as soon as possible; `CWF::IO` is built in 303.1.2,
under the helper rule below. 303.1.3 is unchanged.

**Rules for every step:**
- No original helper survives 303.1.2. The module lands first; within 303.1.2's
  area-grouped commits a helper and its `CWF::IO` replacement may coexist, and each
  original is deleted, with its tests ported (`t/common.t`, `t/artefacthelpers.t`,
  `t/atomic-write-fchmod.t` among them), in the commit that converts its last caller.
  No copy crosses a sub-subtask boundary.
- `read_regular` → `read_bytes` changes its failure reasons (a symlink now reports
  `symlink`, a FIFO or directory `not-regular`, where today both are `unreadable`): the
  three `t/common.t` assertions (`:905,920,924`) are updated, and every caller is checked
  to branch only on `absent` (`TaskStack.pm:89`, `CommittedStore.pm:42,84`,
  `TaskState.pm:1256`, `WorkflowFiles.pm:747`, `cwf-manage:263`, `ReviewCapture.pm:238`,
  `SecurityReview.pm:436`, `GitHooks.pm:382`, and the rest in §1), with
  `CommittedStore.pm:85`'s user-visible message reworded for the new reasons.
- A caller converted from a helper that dies today (`read_file_raw`, `read_json_file`)
  checks `defined` on the result and dies with `$why`/`$detail`, keeping today's
  fail-closed behaviour; each such caller in `cwf-apply-artefacts`
  (`:247,254,535,620,729,731,1220,1231,1264,1268`) gets a failure-path test.
- The tests that pin a converted site go in the same commit as the site.
- Until 303.1.1's fix lands, every review round's block write (in 303, 303.1 and
  303.1.1's own a–e) is followed by the scratch repair, which changes only
  double-encoded lines. The repair never changes bytes a seal or digest binds, and never
  recomputes a digest: if such bytes would need to change, the owner re-answers through
  the existing route. `validate` (which verifies sealed records) runs after each.

### Step 1: 303.1.1 — the reported defect only
- [ ] `review_block_set` reads through the module's existing strict reader
      (`_read_normalised_for_write`: `<:raw` plus `decode('UTF-8', FB_CROAK|LEAVE_SRC)`)
      instead of `_read_lines`, keeping its refusal of an empty file
      (`croak … unless @$lines`, tested). That reader also normalises CR/CRLF line ends,
      which is accepted here as for its other callers.
- [ ] `review-report-preserve` (`:396`) decodes each report strictly before
      `verdict_summary`, so the transcribed `Summary:` is characters like the rest of the
      file; a report that does not decode gets no summary (D5, AC4b). The inventory row
      for `:396` is updated so 303.1.2 keeps the decode. Hashes refreshed.
- [ ] Decoding lets format controls reach the file as characters, where today they arrive
      as mojibake, so the summary gate (`TaskState.pm:1907`) also refuses `\p{Cf}`
      (bidi overrides and isolates, U+200E/200F, zero-width): such a summary is dropped
      and the report path kept, as a line-breaking one is today. The inventory row
      records the rule so 303.1.2 keeps it.
- [ ] AC1 test: a v2.2 round over a phase file holding `—`, `–` and `§`, with a report
      whose summary holds `—`, leaves the file's existing text and the `Summary:` line
      byte-identical to their UTF-8 source.
- [ ] Failure-path tests in the same round: one lens's report holding invalid UTF-8, and
      another whose summary holds U+202E. The block is written; those two lenses keep
      `**State**` and `Report:` with no `Summary:`; the other lenses' summaries are
      present.
- [ ] Repair any phase file left double-encoded in 303, 303.1 and 303.1.1 (AC9; 303.1.1's
      b- states this wider scope), then check AC8 (sealed records and digests verify).
- [ ] The scratch repair stops.
- Estimate: 2 h.

### Step 2: 303.1.2 — `CWF::IO` and every call site (D16 steps 1, 3–5, 6a)
- [ ] `CWF::IO` with every function in c- Interface Design and A3/A5, registered, each
      with tests: scalar-context croak, strict `decode_text`/`encode_text`, `display`
      escape set, read reasons (`symlink`/`not-regular` never `absent`), replace mode with
      `fchmod` on the handle and `mode => 'preserve'`, append, `capture_cmd` env scrub
      and `stdin =>` SIGPIPE/EPIPE, `run_quiet` status, and `pod_usage` with POD holding
      `é` and `☺`, verified on the oldest `Pod::Text` that can be run, with any version
      that could not be recorded.
- [ ] Library sites (§1 step 3), JSON sites (§2), scalar `capture_*` callers (§4),
      `printable`/`display` (§5), `alignment-resolve` (A6); `review_block_set` and its
      five sibling `_read_lines` callers onto `read_text`/`write_text` (A9), AC1 still
      passing; each helper moved or deleted with its callers (rules above).
- [ ] Scripts and hooks (§1 step 4): `init_script` in all 61 scripts (§7), replacing each
      of the 17 `check_perl5opt()` calls in the same edit; the three gating hooks per
      D14/A2 (§6) with the AC6/A2 tests in the same commit; `pod_usage` for the 15
      `pod2usage` calls (A5).
- [ ] Spawn sites (§3): the six live shell paths (A1) to block form first, with the A1
      no-argument dispatcher tests in the same commit; then the rest.
- [ ] Writers carrying FR9 protections: the AC8 per-protection tests in the same commit.
- [ ] `t/` (§9): Fixtures on `read_bytes`/`write_bytes`; ~123 local helper subs replaced
      by Fixtures or `CWF::IO` imports; handle-returning `File::Temp` sites to
      `tempdir`+`write_bytes`.
- [ ] Commits grouped by area (module, lib, JSON, scripts, hooks, spawns, t/), each green.
- Estimate: 27 h.

### Step 3: 303.1.3 — the old rule out, the new rules in (D16 steps 6–7)
- [ ] Docs (§10, D13, A6); `perl.md` states the rule once.
- [ ] Delete the now-uncalled `check_perl5opt` (sub, export, POD, `t/common.t`'s subtests)
      and the settings-merge `env.PERL5OPT` install.
- [ ] `io_boundary` and `no_shell_spawn` rows with `%IO_BYTES_EXEMPT` (§1 exempt rows),
      ROW 7 retired in the same commit; seeded-bypass tests (AC7, A1, A4).
- [ ] Owner: the `cwf-init` skill edit (given as a short command line).
- Estimate: 5 h.

### Step 4: Validation (303.1)
- [ ] `prove -rQ t/` and `cwf-manage validate` pass on 303.1's branch after 303.1.3.
- [ ] 303.1's g- runs e-'s cases end to end, then 303's paused plans resume.

## Code Changes
### Before
```perl
my @lines = _read_lines($file_path);          # plain open: bytes inside a module
...
atomic_write_text($file_path, encode('UTF-8', join('', @$lines)), mode => 'preserve');
```

### After
```perl
my ($text, $why, undef, $detail) = read_text($file_path);   # decoded once, strict
croak "review_block_set: $file_path: $why" unless defined $text;
...
write_text($file_path, join('', @lines), mode => 'preserve'); # encoded once
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `e8c0cd550963-1792007423`

### Improvements Review

**State**: no findings

Summary: the rule that each old I/O helper is deleted with its last caller now fits the area-grouped commits; the urgent fix reuses the existing strict reader and adds only the report decode it needs to write a non-ASCII summary correctly, so nothing smaller is available

### Misalignment Review

**State**: no findings

Summary: round 3's fixes reuse what exists: the review-block fix keeps the module's strict UTF-8 reader and its empty-file refusal, the report decode follows the project's usual inline strict-decode pattern and its later replacement, and old helpers coexist with their replacements only inside the second sub-subtask

### Robustness Review

**State**: findings

Summary: the urgent fix's new branch, where a reviewer report that is not valid UTF-8 gets no summary but its review block is still written, has no planned test, so a decode that dies instead would refuse the whole review block unnoticed; last round's two findings (summary still raw bytes, empty-file refusal) are fixed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/implementation/e8c0cd550963-1792007423/robustness.md`

### Security Review

**State**: findings

Summary: decoding reviewer summaries before they are written into the wf file stops the corruption, but bidi-override and zero-width characters, mangled harmlessly today, would then reach the owner-read review block unrefused; the summary gate should refuse them as it already refuses line breaks

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/plan-reviews/implementation/e8c0cd550963-1792007423/security.md`

### Best-Practice Review

**State**: no findings

Summary: keeping the empty-file refusal, decoding reviewer reports strictly before transcribing their summary, a regression test that now fails before the fix, and helpers allowed to coexist only until their last caller converts all match the Perl I/O, error-handling and testing guidance

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–3 delivered as 303.1.1–303.1.3; the `t/` part of Step 2 moved to 303.1.4 at the
owner's request. Step 4 passed (f-, g-).

## Lessons Learned
Splitting the reported defect into its own first sub-subtask stopped the corruption
before the large refactor began.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived round 4: two small Step 1 additions (Cf summary gate, undecodable-report test) applied as the reviewers worded them

```text
round e8c0cd550963-1792007423 digest-of-round 631d10cce1f2
superseded re-review
digest 74201ebe2641
```
