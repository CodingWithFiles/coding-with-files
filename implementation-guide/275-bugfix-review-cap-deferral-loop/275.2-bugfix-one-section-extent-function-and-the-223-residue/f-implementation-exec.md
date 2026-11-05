# The 223 residue and the two live defects - Implementation Execution
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute [d-implementation-plan.md](d-implementation-plan.md) S1–S6.

## Commits
- `89d9b5ba` — S1 producer, S2 consumer.
- `51abd299` — S3 diagnostics.
- `24875f0d` — S4 classify, S5 sweep, S6 records.

Each commit ran `prove -r t/` green and `cwf-manage validate` OK, with the manifest refreshed in
the same commit.

**Regression-first, by method**: `git archive be711925 .cwf` was extracted into scratch and the
new `.t` files were copied beside it, so the new tests ran against the baseline code. At
`be711925`: the `Over cap` tests all read `no` (15 failing cases, the over-cap run among them);
TC-31a/c/e fail (the diagnostic is lost in a repo without `.cwf/`, a symlinked log file does not
fall through, the base log does not exist); re-cased TC28 fails (a stale `-docs.out` decides the
state).

## Step Results

### S1: The producer
- **Actual**: `# cap production %d cap %d breach %s`, unconditional, from `$over_cap`, rendered
  through `$scrub`. Legend gains it. The "three record types" count is removed from the block's
  header comment. TC-223-5 (no phase letter) now asserts `breach yes`; TC-CAP1b and TC-CAP1c
  assert agreement with `# breach` and exactly one `breach no` record.
- **Deviations**: none.

### S2: The consumer
- **Actual**: `_over_cap_of` in `review-report-preserve`: unconditional `O_NOFOLLOW` open, first
  line must be the block header, scan ends at the terminator or the first non-`#` line, chomped
  records, grammar per `c-` D3. Order: unreadable → malformed (no terminator, not exactly one
  `# anchor`) → stale → no-record → malformed (duplicate or ungrammatical) → `yes` if the record
  or a `# breach` says so, else `no`. Plan family `n/a`.
- Tests: the value set (11 cases, including non-ASCII digits and trailing junk), bounded scan
  (record after the terminator; `#` line past a non-`#` line), dangling symlink and symlink to a
  valid artefact, plan `n/a`, and the end-to-end cases against the real producer: over-cap `yes`,
  within-cap `no`, and the over-cap artefact with its cap record stripped reads
  `unknown (no-record)`.
- **Deviations**:
  - **`unknown (no-rev)` is not implemented, because it cannot be reached.** The helper already
    refuses a marker with no `rev` at `:227-231` (`fail('no-rev', …)`, exit 1) before any report
    is preserved, and a test pins that. A branch for it would be dead code.
  - **Case (i) is a one-off demonstration, not a committed test.** A committed test cannot assert
    the baseline's wrong `no`; the baseline run above is the demonstration, and case (iii) is
    committed.
  - `c-` D3's last bullet still says "the cap record carries the anchor sha". `d-` S2 superseded
    it (compare `# anchor`, no new field), and the code follows `d-`. `c-` is not edited from
    this phase.

### S3: Diagnostics
- **Actual**: `diag()` replaces the load-time `$DIAG_LOG` at all 11 call sites. Destination 1 is
  used when `<root>/.cwf` is a real directory, and the walk moves on if `append_diagnostic`
  returns false. Destination 2 goes through the inline base guard (mkdir 0700, reject `-l`,
  require `-d`), with the reason at the line. Its line is prefixed `[<root>]`, control characters
  scrubbed, or `[(no git root)]`. The script-relative fallback is gone.
- Tests (TC-31): a repo without `.cwf/` logs to the base with attribution; a CwF repo logs
  locally and not to the base; a symlinked log file is not written through and the line lands in
  destination 2; exhaustion (base is a regular file, no `.cwf/`) exits 0 with empty stdout and
  stderr, writes nothing and creates nothing; a newline in the repo path gives exactly one line;
  this checkout's log is unchanged.
- **Deviations**:
  - **TC-31 repoints `$SCRATCH_BASE` through a wrapper** that loads `CWF::Common`, sets the
    variable and `do`s the hook. The base is an EUID literal that reads no environment, so
    without this exhaustion could not be reached and every case would write the real base log.
  - **TC-30 now counts `$SCRATCH_BASE/changeset-review-capture.log`**, since throwaway repos
    have no `.cwf/`. It counted this checkout's log before, which no throwaway repo could reach,
    so it was vacuous.
  - **Surfaced, not fixed**: the other capture cases in this file run the real hook against
    throwaway repos, so each `prove` now appends their diagnostics to the real
    `/tmp/claude-<uid>/changeset-review-capture.log`. Before the fix those lines were silently
    lost. Moving every case onto the wrapper would rewrite the file's fixture plumbing.

### S4: `security-review-classify`
- **Actual**: `context_state` reads only the primary artefact. The one-element loop is collapsed.
  The `:229-232` comment is rewritten. The `-e || -l` guard stays and its reason no longer
  mentions `-docs.out`. TC28's over-cap case is re-cased: a stale `-docs.out` carrying a block
  beside a block-less primary reads `absent`.
- **Deviations**: the new and re-cased cases are one test. It is the plan's regression-first
  case (both artefacts present, differing context state) and it fails at `be711925`.

### S5: The sweep
Denominator: files in `3da49ca1` (Task 223) outside `implementation-guide/`, plus a grep of
`.cwf/`, `.claude/` and `t/` for `docs.out`, `doc-scoped`, `doc review`, `deferred doc`,
`second confirmation`, `doc line`, `D > 0` and `over-cap breach`, plus `d-`'s listed sites.

| Site | Disposition |
|---|---|
| `security-review.md` window-source sentence (`:429`) | rewritten: one source for the window; the `# cap` record is not it |
| `security-review.md` skip-the-halt reason (`:431`) — inverted | reason rewritten (a re-run phase keeps its earlier terminal lens sections); conclusion kept |
| `security-review.md` halt-before-stop history (`:433`) — inverted | same |
| `TaskState.pm` window-optional reason (`:1492-1494`) | same; the rule stays |
| `security-review-changeset` "NO LETTER, NO RECORD" reason | same |
| `security-review-changeset` header (`:66-69`) | rewritten: breach stops with no reviewer |
| `security-review-changeset` `extra_sweep` reason (`:504-510`) | rewritten; `extra_sweep` stays, with its reason |
| `security-review-changeset` `doc_pathspec` call-site comment (`:640-642`) | "deferred doc diff" clause deleted |
| `security-review-changeset` confirmation-line comment (`:722-723`) | rewritten: one line on every exit |
| `security-review-changeset` breach-record comment (`:1405-1406`) | doc-scoped copy clause deleted |
| `security-review-changeset` `doc_pathspec` header (`:1640-1644`) | rewritten |
| `security-review-changeset` Task 223 history at the exit-2 branch | accurate as history; kept |
| both exec SKILLs, best-practice routing | deferred-doc branch deleted |
| `cwf-implementation-exec` SKILL, alignment-resolve and `--expect` paragraphs | docs-`.out` wording deleted |
| `cwf-project.json.template` `_security-review-note` | rewritten |
| `t/security-review-changeset.t` Task 223 section header and TC-223-5 preamble | rewritten |
| `cwf-record-code-review-disposition:91-97` | already correct; unchanged |
| `TaskState.pm:1069-1071`, `:2251`; `t/closure-gate.t:730`; `t/exec-changeset-reviewers.t` | already describe the withdrawal; unchanged |

Generated output: `security-review-changeset --wf-step=implementation-exec` run on this branch;
its block carries the legend line and `# cap production 439 cap 2000 breach no`, and no
`record types` count in the header. `grep` of the source trees for the terms above now finds
only the kept history and the `extra_sweep` name.

- **Surfaced, not absorbed**: `doc_pathspec` still returns an `include` form with no caller. It
  is the reviewed-set half of the withdrawn split. It is recorded at the sub, not removed: that
  would be a code change past a stale comment, and S5 says those go to the owner.

### S6: Records and gates
- **Actual**: the record-type count is removed from the producer, `security-review.md` and the
  glossary. The example block and the glossary entry gain the cap record. `plan-review.md`'s header
  example reads `Over cap: n/a`, with a sentence on the changeset values. Hashes are refreshed in
  the commit that changed each file. Review window measured once, after S5: 439 production lines
  against a cap of 2000, so no breach.
- **Deviations**: the window was measured once rather than after both S3 and S5. It was under
  cap after S5, so it was under after S3 as well.

## Review: implementation-exec

### Security Review

**State**: findings

Summary: capture-hook diagnostics fall back to a shared scratch-base log that no reader is pointed at, so a symlink planted at the log file diverts the evidence; TC-31 builds shell and Perl commands from paths inside single quotes

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/implementation-exec/be71192510a1-1789567716/security.md`

### Best-Practice Review

**State**: findings

Summary: `render_context_block` takes twelve positional arguments with two adjacent integers; the over-cap pattern captures two unused numbers and reads a numbered third; TC-31's wrapper close/chmod are unchecked

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/implementation-exec/be71192510a1-1789567716/best-practice.md`

### Improvements Review

**State**: findings

Summary: the unused `include` pathspec is explained, not deleted, and the comment below it is stale; a third copy of the context-block open/walk; the hook repeats one level of the scratch-base guard

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/implementation-exec/be71192510a1-1789567716/improvements.md`

### Robustness Review

**State**: findings

Summary: the fallback log is written but every reader pointer names only the per-repo log; the ledger hook keeps the script-relative log path this change forbids; the end-to-end preserve test swaps `$HELPER` without `local`

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/implementation-exec/be71192510a1-1789567716/robustness.md`

### Misalignment Review

**State**: findings

Summary: the context-block first-line check has three copies and the hoist the design said was filed was not; `doc_pathspec` still builds a dead `include` whose comment describes a withdrawn reviewed set

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/implementation-exec/be71192510a1-1789567716/misalignment.md`

**Capture**: 5 of 5 on disk, the first full round this task. A classify run as the hand-backs
arrived read `missing:` for one lens and `error` for three; run again after the completion
notifications, it read `findings` for all five. Filed in BACKLOG as a race.

**Disposition — for the owner's review, not applied**:
- **Filed in BACKLOG this phase**: the context-block hoist (a `b-`/`c-` obligation missed at
  planning); the ledger hook's script-relative log; the fallback log missing from reader
  pointers (security and robustness agree); the hand-back/capture race; test litter in the real
  base log.
- **Not yet decided**: whether to delete `doc_pathspec`'s `include` now (two lenses; S5 put it to
  the owner), the named-argument refactor of `render_context_block`, the unused captures in
  `_over_cap_of`, and the test-harness nits (unchecked `close`/`chmod`, `local $HELPER`,
  list-form `system`).

**Owner-directed follow-up, applied after review** (one commit, suite green, 2195 tests):
- `doc_pathspec` returns just the exclude pathspec; the `include` form and its FR2 comment are
  gone. `t/fence-converged-sites.t` pins the new return.
- `render_context_block` takes named arguments and dies on a missing required key. `withheld`
  and `breach` stay optional.
- TC-31d2 (in `g-`) now asserts TC-31d's full silence as well: empty stdout and stderr, the
  symlink intact, the target and its directory empty, nothing in the repo.
- Not applied: the unused regex captures in `_over_cap_of` and the remaining test-harness nits.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (except D3's anchor-field bullet, which `d-` superseded)
- [x] No planned work deferred without user approval

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 275.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
S1–S6 landed in three commits. Each was green on its own, and the three defects were
demonstrated failing at `be711925`.

## Lessons Learned
Classify only after every launched reviewer's completion notification. Classifying on
hand-back messages raced the SubagentStop capture and gave `missing` and `error` (filed in
BACKLOG).
