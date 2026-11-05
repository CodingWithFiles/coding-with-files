# Make the exec skills own report preservation - Testing Plan
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.2
- **Review Anchor**: 1443fb00d70156c02ee7104545e153e974d7a6d5

## Goal
Define how the preserve helper, the marker and module changes it consumes, and the closure
gate are verified — and, for the parts that are documentation rather than code, say what
stands in for a test rather than leaving the gap unnamed.

## Two acceptance criteria the design amendments have overtaken
Recorded here rather than tested as written, because a test written to a superseded
criterion passes and means nothing:

- **AC6's second clause is void.** "The bounded search refuses at its bound" tested the
  epoch-advancing collision guard, which `d-` deletes: `EEXIST` now always means this run
  again. The first clause stands and is TC-11 — a permission error refuses immediately
  rather than trying another name.
- **AC3's substance holds, its wording does not.** A report that cannot be attributed to
  this run is *not copied* — that is the property FR4 asks for — but it is reported
  `capture-absent` at exit zero, not "refused with its cause". Refusing would hard-stop a
  phase over a legitimately recorded absence. TC-3 asserts the not-copied half.

## Test Strategy
### Test Levels
- **Unit**: `CWF::Common` marker grammar and the run-key composer/recogniser pair;
  `CWF::SecurityReview::classify_dir` at the module boundary.
- **Integration**: `review-report-preserve` end to end against a temp repo with a real
  marker, real capture files and a real `git add` — the `t/plan-mechanical-check.t`
  temp-repo-plus-`chdir` harness is the established pattern and needs no new seam.
- **Contract/regression**: `security-review-classify` byte-identical after the extraction;
  `plan-round-resolve` unchanged after the regex relocation; `_lens_corroborated`'s two
  shapes.
- **System (manual, once)**: this task's own `f-` phase preserving its own reports.

### Test Coverage Targets
- **Every named refusal cause reachable by a test.** The vocabulary is declared closed and
  pinned in the helper header; a cause with no test is a cause that cannot be shown to be
  reachable, and the design already records one refusal (`no-rev`) that is nearly
  unreachable by construction. Each cause is either exercised or annotated in the test file
  with why it is not.
- **Critical paths, 100%**: the copy path (open → fstat → read → compose → write → verify →
  stage → verify staged), the age demotion, and the closure gate's vintage branch.
- **Regression**: `prove -r t/` green, with `t/security-review-classify.t` and
  `t/plan-round-resolve.t` **unedited** — an edit to either is evidence the extraction or
  the relocation changed behaviour rather than structure.

## Test Cases
### Functional Test Cases

- **TC-1 (AC1)**: A preserved report is committed, header-marked and byte-identical in body.
  - **Given**: a temp repo with a run marker carrying `task`, `phase`, `run` and `rev`, and
    a `findings` capture file for one lens.
  - **When**: `review-report-preserve --family=changeset --task-num=<n> --expect=<lens>`.
  - **Then**: exit 0; the destination exists under `changeset-reviews/<phase>/<rev12>-<epoch>/`;
    the bytes after the header equal the source bytes exactly; the header carries reviewer,
    phase, task, the full 40-hex identity, run key, producer and handling instruction.

- **TC-2 (AC2)**: Two rounds leave two directories, the earlier untouched.
  - **Given**: TC-1's state, then a second run boundary producing a new marker epoch.
  - **When**: the helper runs again.
  - **Then**: two run directories; round 1's bytes unchanged, mtime unchanged; both keys
    match `$RUN_KEY_RE`.

- **TC-3 (AC3, amended)**: A previous round's surviving report is not copied.
  - **Given**: a capture file whose mtime predates the marker epoch, and `--expect` naming
    that lens.
  - **When**: the helper runs.
  - **Then**: no destination file for that lens; the lens is reported `capture-absent`;
    exit 0. **This is the case D2a exists for** — it must be run with an *expired* marker
    too, since that is where the age check would silently disappear if `run_epoch` were
    re-derived instead of passed.

- **TC-4 (AC4)**: The run is required and cannot be faked.
  - **Given**: (a) no marker; (b) a marker whose `task` names another task; (c) a
    future-dated marker.
  - **When**: the helper runs.
  - **Then**: (a) `marker-unusable`; (b) `task-mismatch`; (c) refused even under
    `ttl => 'exempt'` — the waiver is upper-bound only. All non-zero, nothing written.

- **TC-5 (AC5)**: Partial rounds behave.
  - **Given**: three expected lenses — one `findings`, one `no findings`, one whose source
    is unreadable.
  - **When**: the helper runs.
  - **Then**: the `findings` lens is preserved and staged; the `no findings` lens yields no
    file and no failure; the unreadable one is a named refusal; exit 3; **no partial file**
    for the failed lens; the successful one is kept and staged, not rolled back.

- **TC-6 (AC7)**: A symlinked source is refused at open.
  - **Given**: the capture path replaced by a symlink to a file outside the scratch leaf.
  - **When**: the helper runs.
  - **Then**: refused (`ELOOP` surfacing as `source-unreadable`), the target never read.
    Written so that a `lstat`-then-open implementation would pass it and the `O_NOFOLLOW`
    one fails it — the test must distinguish the two, or it is not testing NFR4.

- **TC-7 (AC8)**: Bytes survive.
  - **Given**: a capture file containing a non-ASCII character and, separately, an invalid
    UTF-8 byte sequence.
  - **When**: the helper runs.
  - **Then**: the body bytes are identical to the source; the destination size equals
    header octets + `fstat` length. The header is composed in a `use utf8` file, so this is
    the assertion that catches an encode-after-concatenate mistake.

- **TC-8 (AC9)**: One code path serves both families.
  - **Given**: a plan-family marker and a changeset-family marker.
  - **When**: the helper runs for each.
  - **Then**: both allocate `<rev12>-<epoch>`; both keys match the *relocated*
    `$RUN_KEY_RE`; `plan-round-resolve` resolves a predecessor from each derivation with its
    own tests unedited.

- **TC-9 (AC10)**: The closure gate.
  - **Given**: exec records — (a) pre-cutover task number, `findings`, no `Report:` line;
    (b) post-cutover task number, `findings`, no `Report:` line; (c) post-cutover,
    `findings`, pointer resolving under this task's tree at the recorded run key;
    (d) post-cutover, `error`, no pointer; (e) post-cutover, pointer present on disk but
    **untracked**.
  - **When**: `_lens_corroborated` runs via the closure gate.
  - **Then**: (a) passes; (b) fails; (c) passes; (d) fails; (e) fails. Case (b) is the one
    the model-omission finding turns on: the record is indistinguishable from (a) by its own
    content, so the discriminator must be the task number.
  - **Where**: `t/checkpoint-anchor.t`, amending the `TC9/TC10: disk corroboration is
    PLAN-SHAPE ONLY` subtest. Not `t/closure-gate.t`, which asserts nothing about
    corroboration.

- **TC-10**: A failed git call does not read as corroborated.
  - **Given**: the tracked-ness check unable to run.
  - **When**: the gate runs.
  - **Then**: not corroborated. Broken must never read as clean.

- **TC-11 (AC6, first clause)**: A permission error refuses immediately.
  - **Given**: the reviews directory made unwritable.
  - **When**: the helper allocates.
  - **Then**: an immediate named refusal — not a retry, not another candidate name.

- **TC-12**: Same-run re-invocation.
  - **Given**: a round where one lens refused and was fixed.
  - **When**: the helper is re-run under the same marker.
  - **Then**: the **same** directory is reused; only the missing lens is written; an
    existing lens file is `destination-exists`, never an overwrite; no sibling directory.

- **TC-13**: Argument validation.
  - **Given**: `--expect` containing a name that is not a known reviewer.
  - **When**: the helper runs.
  - **Then**: usage error, exit 1, before any path is constructed.

- **TC-14**: Task resolution failure.
  - **Given**: a `--task-num` with no task directory.
  - **Then**: the named cause `task-unresolved`, not an unnamed die.

- **TC-15**: Staging is verified, not assumed.
  - **Given**: a written report that `git add` did not stage.
  - **Then**: `not-staged`, non-zero. `plan-review.md` § "Stated limits" currently asserts
    this case produces no warning; this test is what retires that sentence.

- **TC-16 (extraction contract)**: `security-review-classify` output is byte-identical.
  - **Given**: the stdout/stderr baseline captured **before** any edit.
  - **Then**: identical after the extraction, including line order
    (`<who>:` sorted, then `missing:`, then `changeset-context:`, then `run-attribution:`)
    and `warn` text.

- **TC-17 (marker grammar)**: `rev` round-trips, is validated when present, is optional for
  readers, and an unrecognised key is still ignored.

- **TC-18 (D9 default)**: The review exclusion holds with no per-project config — the
  built-in default, asserted with the config key absent, not merely with the template
  present.

### Non-Functional Test Cases
- **Security**: TC-4, TC-6, TC-13, TC-14 are the NFR4 set — provenance, containment,
  no-follow, closed vocabulary. Containment is additionally asserted *after* `mkdir`:
  `path_contained` treats an unresolvable path as not contained, so a test that gates a
  not-yet-created directory would assert the wrong thing.
- **Reliability**: TC-5, TC-10, TC-12, TC-15 — partial failure, fail-closed, idempotent
  re-entry, no silent success.
- **Integrity**: TC-7, TC-11, AC11 — `cwf-manage validate` clean with every new and edited
  recorded file registered in the same commit.
- **Performance**: not applicable. Five reports of 7–12 KB, once per phase; no benchmark is
  worth writing and none is claimed.
- **Usability**: `--help` renders from the header comment, and the eleven-minus-one causes
  it documents match the ones the code can emit — asserted by test, not by reading.

## Test Environment
### Setup Requirements
- Temp repo per test (`t/plan-mechanical-check.t`'s harness), a real `git init`, a written
  run marker, and capture files whose mtimes are set deliberately relative to the marker
  epoch — the age tests are meaningless with incidental mtimes.
- **No test database or production data is involved**; every test writes inside its own
  temp tree. `cwf-manage validate` is the exception noted in the memory index — it resolves
  the git root itself and cannot be pointed at a temp directory, so AC11 is verified against
  the real repo and nothing else is.
- Perl core modules only; no new test dependency.

### Automation
- `prove -r t/`, the project's existing runner. No CI change.
- The one manual step is the system check: this task's own `f-` phase. It cannot be
  automated because it is the feature running on itself.

## Validation Criteria
- [ ] TC-1 – TC-18 passing
- [ ] `prove -r t/` green, with `t/security-review-classify.t` and `t/plan-round-resolve.t`
      unedited
- [ ] Every named refusal cause either exercised or annotated with why it is unreachable
- [ ] `cwf-manage validate` clean (AC11)
- [ ] This task's own `f-` and `g-` phases carry no `deferred` lens state (AC12) — with the
      owner's directive that a cap breach means launching the changeset reviewers manually
- [ ] The two overtaken acceptance criteria above are recorded as amended, not quietly
      dropped

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

TC-1 through TC-18 all pass. `t/review-report-preserve.t` is new at 745 lines and 19
subtests (18 planned, plus the post-checkpoint-commit re-run case that only became
visible once the idempotent re-run existed); `t/checkpoint-anchor.t` gained TC9b–TC9e;
`t/security-review-changeset.t` gained TC-274 and TC-274b. Final suite: **109 files,
2104 tests**, from 1899 at the baseline.

The regression evidence this file named held: `t/security-review-classify.t` and
`t/plan-round-resolve.t` are **unedited and passing** after the Step 2 lift.

The coverage target was met in the amended form this file proposed — every named refusal
cause **exercised or annotated**. Two are annotated: `stage-unverified` and `not-staged`.
Probing established that every break failing the `ls-files` probe also fails the `add`,
and every break sparing one spares the other. An earlier draft shipped a test that always
skipped; it was replaced, because a skipping test reports as coverage.

## Lessons Learned

- **Probe for a lever before writing the test.** Five candidate breaks (unreadable HEAD,
  unreadable object store, HEAD-as-directory, dangling ref, unreadable `refs/heads`) took
  minutes to rule out and produced a better artefact than the test they replaced.
- **A test that always skips is worse than no test.** It occupies the slot and reports as
  coverage. The annotation names what was tried, which is what the next person needs.
- **The best test in this file was not planned.** "A re-run *after* the checkpoint commit
  still reports preserved" only became writable once idempotency existed, and it is the
  case that proved `git status --porcelain` is the wrong index oracle.
