# Route all file and process IO through CWF::IO - Implementation Execution
**Task**: 303.1.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.2-route-all-file-and-process-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: cd9221f591b27818ac44b4744421cf59fcc5e038
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 0–6 of `d-implementation-plan.md`, committed as area-grouped commits
(`410cddd1` … `3c82e29c`) per the owner's one-task decision.

## Step Results

### Step 0: Baselines
- **Planned**: NFR1 medians and a baseline export for the fail-first runs.
- **Actual**: medians (five runs): workflow-manager 4 ms, context-manager 4 ms,
  `cwf-manage validate` 6965 ms. Baseline export of `410cddd1`, git-initialised, used for
  every fail-first run below.
- **Deviations**: none.

### Step 1: `CWF::IO`
- **Planned**: the one module for reading, writing, decoding and spawning.
- **Actual**: `410cddd1`. `t/io.t` covers it.
- **Deviations**: File::Temp, JSON::PP, POSIX and File::Basename load lazily (NFR1).
  `read_json` strips JSON::PP's ` at FILE line N.` tail from its detail. Scalar
  `capture_cmd` dies on a signal-killed child as well as a spawn failure; `run_quiet`
  returns -2 for one (e- TC-C).

### Step 2: Library
- **Planned**: §1b, §2 lib rows, §4, §5 lib rows.
- **Actual**: `f796ef84`, `5bc86619`, `a3e76912`.
- **Deviations**:
  - `alignment-resolve` converted here, not in Step 3: MarkdownParser's reads went
    strict, which its Index Entry read depends on. It reads bytes once and decodes per
    field (A6).
  - TaskState `_read_lines` became `_lines_or_none` (every caller already maps an empty
    list to unreadable). `_read_normalised_for_write` is kept, only its I/O moved: it
    carries the CRLF normalisation for six callers.
  - Versioning's bump writes `cwf-project.json` with mode `'preserve'`, as does
    cwf-manage's `.cwf/version` write; the `t/artefacthelpers.t` preserve pin is 9.
  - `Validate::Security::_sha256` reads with `follow => 1`: an install lays recorded
    files down as symlinks. Every `follow => 1` site is in site-inventory §1d for
    303.1.3's exemption set.

### Step 3: Scripts and hooks
- **Planned**: §1c, §2 script rows, §6, §7.
- **Actual**: `439f161e` (`init_script` everywhere, hooks, markdown-reader), `303b8c4b`
  (reads, writes, `pod_usage`), `898c2fd4` (FR5 summaries, FR6 D10), `7b9fa937`
  (installers, JSON outputs).
- **Deviations**:
  - `json_text` added to `CWF::Common` for JSON outputs carrying on-disk names.
  - `read_stdin_line` returns U+FFFD for an undecodable answer.
  - `cwf-detect-merges` now loads the library, so a broken lib can fail it at compile
    time; cwf-manage ignores its exit code, as before.
  - cwf-markdown-reader's pinned module set gains CWF::IO, Errno, PerlIO and
    PerlIO::encoding; its reference doc § "Help text" names `pod_usage`.
  - `Pod::Text` rendering was run on perl 5.38 only, not 5.20–5.36.

### Step 4: Spawns
- **Planned**: §3, the A1 shell paths.
- **Actual**: `a5457b67`. §3 ticked off: every `system`, `exec` and pipe `open` in
  `.cwf/lib` and `.cwf/scripts` is a block form, a list form led by a one-word literal,
  or a `CWF::IO` call. The AC8 grep finds no backtick, `qx` or `readpipe` outside the
  rule table's regex literals.
- **Deviations**: none.

### Step 5: `t/`
- **Planned**: §9.
- **Actual**: `2b467702` (old helpers deleted, `read_context_block` moved to CWF::IO),
  `d45cddc5` (test I/O onto Fixtures/CWF::IO), `3c82e29c` (hook tests).
- **Deviations**:
  - `t/apply-artefacts-read-failures.t` added (failure-path test).
  - tool-check-seed EXIT_ALREADY is covered by its existing re-seed test (exit 3).
  - `t/common.t`'s GIT_CONFIG_PARAMETERS control moved to Fixtures `run_cmd`:
    `run_quiet` now scrubs, so it is no longer an unscrubbed control.
  - status-aggregator-walker TC-14: the unsafe status fixture is now valid UTF-8; a file
    that does not decode reads as unreadable.
  - status-set-one-read.t: the open override also counts `sysopen`.

### Step 6: Validation
- **Actual**:
  - NFR1 medians after: workflow-manager 13 ms (+9), context-manager 14 ms (+10),
    validate 6745 ms (−220). All under +50 ms.
  - AC5: no definition or call of a deleted helper; `Common.pm` defines no
    `capture_cmd`, `run_quiet` or `read_context_block` (imported from CWF::IO).
  - AC8 grep clean.
  - `prove -j8 t/`: 167 files, 3488 tests, PASS. `cwf-manage validate`: OK.
- **Baseline-first (AC10)** — FAIL on `410cddd1`, PASS after: VersionRouter
  metacharacter-path shell path; security-review-module TC-H and the undecodable-report
  classify; alignment-resolve TC-8 and TC-G A6; shell-paths.t ×5; security-review-changeset
  TC-A (6 cases); the D10 ×3; planning-write guard D14 (undecodable config ×2) and D3
  (non-ASCII root without `-CDSLA`, ×2). The capture hook's and Bash tool check's
  undecodable-stdin cases pass on the baseline too: they pin preserved behaviour.

### Fix round 1
- **Actual**: `4ad66c35`. Every round-1 finding recorded `applied`; the owner chose
  streaming (`each_line`) and a `head => N` read for the three whole-file reads.
  Fail-first on `410cddd1`: the install-manifest violation and Stop-hook TC-8 FAIL
  before, PASS after.
- **Kept, with reason**: `count_lines` reads whole (task docs, small; a byte count
  needs no decode). `cwf-claude-settings-merge`'s pre-checks and the PerlConventions
  `File::Find` filter stay: the first give the script's own documented diagnoses, the
  second selects which files are scanned. `alignment-resolve` reads an in-repo
  symlinked source with `follow => 1`, as before the strict read, and names its reason.
  A `read_json` content fault (`invalid-utf8` included) now reads as "cannot parse".

### Fix round 2
- **Actual**: `0f7cd01b`. Every round-2 finding recorded `applied`. `each_line` is
  bytes-only with a short-read check; the transcript reader skips `index` on an undef
  marker (the test now fails on any warning) and refuses a file replaced between its
  passes; `config_file_present` agrees with `load_config`; the presence probes became
  read-then-branch-on-`absent`. The stale-status hook's TC fails on `410cddd1`, passes
  after. Tests read needed fixtures through `CWFTest::Fixtures::must_read_bytes/_text`.
- **Kept**: test wrappers that return `''` or `undef` on a missing file do so on
  purpose (the file may legitimately be absent); about ten local writers still forward
  to `Fixtures::write_file` under the name their callers use.

### Fix round 3
- **Actual**: `b0fea766`. Every round-3 finding recorded `applied`. The transcript
  reader's between-pass check is device and inode only (an mtime check dropped the
  live session's own transcript); `config_file_present` treats only ENOENT as no
  config; a wrong-shape manifest is "not a JSON object"; test leftovers removed.
  The owner chose a fourth round over these fixes (round-3 re-review record).

### Fix round 4
- **Actual**: `e858fa48`. Every round-4 finding recorded `applied`: tests for round
  3's three behaviour changes (append/replace between transcript passes, a non-ENOENT
  config lookup, a wrong-shape manifest), `CWF::IO::is_not_object` shared by its three
  callers, stat-slot constants, the hook test on `create_git_repo`/`commit_all`. The
  new tests were not run against the pre-round-3 code; each asserts the behaviour the
  round-3 fix introduced.
- **Kept**: four test `slurp`s (`cwf-manage-update-end-to-end.t`,
  `cwf-manage-update-migrate.t`, `install-bash-read-tree.t`,
  `version-records-commit-sha.t`) return `undef` for a file a test expects may be absent.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `1957566bc0ea-1792086202`

### Security Review

**State**: no findings

Summary: round-3 fixes add no shell or symlink surface (the line reader now never follows symlinks, config and trunk reads fail closed on anything but a missing file); recorded hashes match all five changed modules

### Best-Practice Review

**State**: findings

Summary: last round's six items are fixed; the round-3 changes (transcript append tolerance, ENOENT-only config presence, wrong-shape manifest message) ship with no tests, and two small style slips: stat indices held as upper-case mutable lexicals and one boolean driving three ternaries

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/changeset-reviews/implementation-exec/1957566bc0ea-1792086202/best-practice.md`

### Improvements Review

**State**: findings

Summary: round-3 fixes reuse well; left over: a new test hand-rolls checked git setup that create_git_repo and commit_all already provide, two test writers still create parent dirs that Fixtures write_file creates, and the not-a-JSON-object test is now repeated in three places

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/changeset-reviews/implementation-exec/1957566bc0ea-1792086202/improvements.md`

### Robustness Review

**State**: findings

Summary: last round's three issues are fixed (the transcript check is device and inode only and counts a file once, config-present treats only ENOENT as no file, the hook test checks setup and isolates git); but none of the three round-3 fixes has a regression test, and round 3 was the last review round

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/changeset-reviews/implementation-exec/1957566bc0ea-1792086202/robustness.md`

### Misalignment Review

**State**: findings

Summary: last round's test leftovers are all fixed; minor: the new hook test builds its git repo by hand instead of the Fixtures create_git_repo/commit_all helpers, the install-manifest check adds a third inline copy of the JSON wrong-shape test, and a double blank line is left in closure-gate.t

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.2-chore-route-all-file-and-process-io-through-cwfio/changeset-reviews/implementation-exec/1957566bc0ea-1792086202/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All file and process I/O in `.cwf/` and `t/` goes through CWF::IO; suite and validate
green; NFR1 within bounds.

## Lessons Learned
Stat failure is not absence (only ENOENT is); hand-built hook JSON is injectable; an
mtime check between passes rejects the live file.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived: round-4 findings advisory only (tests, shared predicate, tidies), all applied in e858fa48; suite green

```text
round 1957566bc0ea-1792086202 digest-of-round 672aae947433
superseded re-review
digest 5acc84c02eeb
```
