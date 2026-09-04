# Make permission ceiling semantics consistent - Testing Plan
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.1
- **Review Anchor**: b9c06b12e70cd8cc91e8475d97c95b123c16d72e

## Goal
Define test strategy and validation approach for Make permission ceiling semantics consistent.

**The task's completion criterion is a green suite, so this file carries more weight than
usual.** Eight prior backlog entries closed by describing the defect more precisely; the one
thing none of them produced was a gate. Every test case below exists because some claim in
`b-`/`c-`/`d-` is otherwise held only by prose.

## Test Strategy

### Test Levels
- **Unit** — `_resolve_mode`'s branches and refusals (`t/artefacthelpers.t`); the
  under-permissive accumulator (`t/validate-security.t`).
- **Integration** — `cwf-manage validate` and `fix-security` over a fixture tree that copies
  the real `.cwf/` and reads the real manifest (`t/cwf-manage-fix-security.t`,
  `t/validate-security.t`); the six converted write call sites through their own suites.
- **System** — the two-umask fresh-checkout arms (AC1/AC2), run by hand at `g-`.
- **Acceptance** — AC1–AC7 from `b-requirements-plan.md`, mapped in § Traceability.

### Test Coverage Targets
- **Critical paths, 100%**: every branch of `_resolve_mode`; both directions of the ceiling
  comparison (excess → violation, below → report, equal → silent); the clamp's output on a
  recorded-vs-drifted pair.
- **Edge cases**: `mode => 0`; a numeric-looking string; setuid and out-of-range numeric
  modes; symlink and non-regular destinations under **both** `'preserve'` and numeric modes.
- **Regression**: the existing TC-1…TC-10 in `t/cwf-manage-fix-security.t` and the whole of
  `t/validate-security.t` keep passing unchanged except where this task deliberately edits
  them; `prove -r t/` green overall.
- **Not a target**: line-coverage percentage. There is no coverage tool in this suite and
  introducing one is out of scope; the targets above are stated as named cases instead.

## Test Cases

### Functional Test Cases

- **TC-1 — TC-8 asserts the ceiling** (FR2, AC3)
  - **Given**: the fixture tree, and a manifest-tracked non-`.cwf/` path.
  - **When**: `assert_ceiling($dst, $recorded, …)` runs.
  - **Then**: it passes when the file carries no bit outside the recorded mask, under
    `umask 0077` and `umask 0022` alike. The assertion is parenthesised and masked to
    `07777`.

- **TC-2 — the ceiling assertion bites** (FR2, AC3)
  - **Given**: a fixture deliberately at `0666` against a `0400` recorded mask.
  - **When**: the same expression is evaluated.
  - **Then**: `isnt(perms & ~recorded & 07777, 0, …)` — a **standing** negative assertion, so
    the bite stays pinned in the committed suite rather than being demonstrated once and
    discarded. This is the case that distinguishes a working assertion from the precedence
    trap that collapses to a constant.

- **TC-3 — the clamp manufactures under-permissive drift** (FR4, AC4)
  - **Given**: an entry recorded `0444` with the file on disk at `0600`.
  - **When**: `fix-security` runs.
  - **Then**: the file is `0600 & $recorded`, with `$recorded` **read from the manifest**, not
    a literal — so the assertion is invariant under D1's recorded-value change. `validate`
    reports OK on the result (it is below the ceiling, not above it).

- **TC-4 — under-permissive drift is reported** (FR4, AC4)
  - **Given**: a tracked file whose mode is strictly below its recorded mask, and no other
    anomaly.
  - **When**: `cwf-manage validate` runs.
  - **Then**: the path appears in **one aggregated** `log_msg` line carrying a count and the
    joined paths; the exit status is **unchanged** from the no-anomaly case; the wording does
    not match the security-violation text. This is the NFR2 contract, and without it
    "visibly not a security violation" is unfalsifiable.

- **TC-5 — the report is silent on a converged tree** (FR4, AC4)
  - **Given**: a tree clamped by `fix-security` under either reference umask.
  - **When**: `under_permissive_files()` is called.
  - **Then**: empty. This is the assertion that keeps D3 defensible: it fires the moment a
    future recorded value carrying a group or other bit reintroduces the permanently
    non-empty report.

- **TC-6 — a missing file is reported once, not twice** (FR4)
  - **Given**: a recorded path that does not exist.
  - **When**: `validate` runs.
  - **Then**: one existence **violation**, and no under-permissive entry for that path.

- **TC-7 — every recorded mode is owner-only** (FR3, AC2)
  - **Given**: `.cwf/security/script-hashes.json`.
  - **When**: each entry's `permissions` value is read.
  - **Then**: `oct($v) & 077 == 0`. Umask-independent, true in both arms, and it catches the
    next mode change without anyone re-running the two-checkout procedure. It does **not**
    replace TC-16/TC-17 — it removes the need to repeat them.

- **TC-8 — `mode` is required** (FR5, AC5)
  - **Given**: `atomic_write_text($path, $blob)` with no `mode`.
  - **When**: called.
  - **Then**: croaks, and the message reports the **caller's** file and line, not a line
    inside `CWF::ArtefactHelpers`. The caller-location half is the point: D4's mechanism is
    that the next caller is told what they did.

- **TC-9 — `mode => 0` is legal** (FR5)
  - **Given**: an explicit `mode => 0`.
  - **When**: called.
  - **Then**: accepted, not treated as absent. This is the `exists`-not-truth case; a
    required-argument check written as `$opts{mode} or croak` fails here.

- **TC-10 — a numeric-looking string is refused** (FR5)
  - **Given**: `mode => '0600'`.
  - **When**: called.
  - **Then**: croaks. It must not numify to decimal 600 (`01130`) and land an arbitrary mode
    on a host file. Same for any string that is not exactly `'preserve'` — a typo
    (`'preserv'`) must not resolve to a mode.

- **TC-11 — an unsafe numeric mode is refused** (FR5, NFR4)
  - **Given**: `mode => 04755`, and separately a mode with bits outside `07777`.
  - **When**: called.
  - **Then**: croaks in both cases. setuid/setgid/sticky are never accepted from a caller,
    which makes the `07000` rule a property of the helper rather than of one branch.

- **TC-12 — `'preserve'` preserves an existing mode exactly** (FR5, AC5)
  - **Given**: a destination at `0640`, under `umask 0077`.
  - **When**: written with `mode => 'preserve'`.
  - **Then**: still `0640`. **The fixture is asymmetric on purpose**: `0640` distinguishes
    preserve from an explicit fixed mode and from any single default. A `0600` destination
    would not — "preserve" and "default to `0600`" both pass it, so it cannot fail against
    the shortcut FR5 forbids.
  - **And**: a destination at `0666` stays `0666`. `'preserve'` preserves; it does not clamp.
    This case exists because the design briefly specified a `~022` narrowing, and this
    assertion is what stops it being reintroduced.

- **TC-13 — `'preserve'` creates owner-only** (FR5, AC5)
  - **Given**: no file at the destination.
  - **When**: written with `mode => 'preserve'`, under `umask 0077` and again under
    `umask 0022`.
  - **Then**: `0600` in both — in particular **no group or other bits**, and not `0644`. The
    create branch does not depend on umask, which is the write-half of the owner-only
    principle.

- **TC-14 — `'preserve'` refuses a destination whose mode it cannot meaningfully read**
  (FR5, NFR4)
  - **Given**: a symlink at the destination; and separately a directory (or FIFO).
  - **When**: written with `mode => 'preserve'`.
  - **Then**: croaks in both cases, before any temp file is created. The symlink case matters
    because `lstat` reports `0777` on a symlink, so preserving it would publish a
    world-writable regular file.

- **TC-15 — a numeric-mode caller still replaces a planted symlink** (FR5, NFR5)
  - **Given**: a symlink at the destination.
  - **When**: written with `mode => 0600`.
  - **Then**: **succeeds**, leaving a regular file at `0600`. This is the guard against an
    over-broad implementation of TC-14: three call sites document a reliance on
    temp+rename replacing a planted symlink harmlessly, and an unconditional refusal would
    turn one `ln -s` into an availability defect.

- **TC-16 — the suite is green under `umask 0077`** (AC1)
  - **Given**: a checkout made under `umask 0077`.
  - **When**: `prove -r t/`.
  - **Then**: green.

- **TC-17 — the suite is green under `umask 0022`** (AC1)
  - **Given**: a checkout made **under `umask 0022`** — a second clone, not the same
    worktree. Setting `umask` before `prove` does not change modes of files already on disk,
    so a single-worktree double run records a green that proves nothing.
  - **When**: `prove -r t/`.
  - **Then**: green, and no permission assertion changes verdict between TC-16 and TC-17.

- **TC-18 — clamp-then-validate is clean on a fresh clone** (AC2)
  - **Given**: a fresh clone under each reference umask.
  - **When**: `cwf-manage fix-security`, then `cwf-manage validate`.
  - **Then**: validate clean. **Not** validate-on-a-bare-clone: a clone is never clean under
    either umask, because checkout sets modes from umask and data files land with owner-write
    outside their mask. Recorded in `b-requirements-plan.md` § "A correction to the source
    backlog entry".

- **TC-19 — `exact` has exactly one caller** (D7, NFR4)
  - **Given**: the tree.
  - **When**: `apply_exact_perms_or_die` is grepped across `.cwf/scripts` **and** `.cwf/lib`.
  - **Then**: exactly its known call site (plus the one non-call mention in `install.bash`'s
    comment). The wide scope is deliberate: a single-file grep would still pass green if the
    sub were ever lifted into a module, which is precisely the refactor that would defeat it.

- **TC-20 — the workflow-file writer still round-trips** (D5, regression)
  - **Given**: `t/fence-convergence.t`'s existing `0600` and `0640` workflow-file fixtures.
  - **When**: `status_set` writes through the converted `CWF::TaskState` path.
  - **Then**: the mode is unchanged, as before the conversion. Reusing these fixtures rather
    than writing new ones is deliberate — they already cover the case, and the conversion is
    meant to be behaviour-preserving.

### Non-Functional Test Cases

- **Security (NFR4)** — TC-11, TC-14, TC-15 and TC-19 are the security cases. Additionally,
  no test may assert that any repair path *raises* a bit: `fix-security` stays clamp-only,
  and the existing TC-10 in `t/cwf-manage-fix-security.t` ("file left at `0400`, not raised
  to recorded") is preserved unchanged as the standing guard.
- **Reliability (NFR5)** — idempotency: `fix-security` run twice changes nothing the second
  time (existing TC-7, preserved). And the suite's verdict is umask-independent (TC-16/17),
  which is this task's primary reliability property.
- **Usability (NFR2)** — TC-4's wording and exit-status assertions; TC-8's caller-location
  assertion. Both are about what an operator or a caller *sees*, and neither is covered by a
  functional pass/fail.
- **Performance (NFR1)** — no benchmark. The only measurable claim is that `validate` gains
  no full-tree scan; that is a structural property (it remains allowlist-driven over manifest
  entries) and is verified by reading the change, not by timing it. Stated so its absence
  reads as a decision.

## Test Environment

### Setup Requirements
- Perl core only; no CPAN modules. `Test::More` and `File::Temp` are core.
- Fixtures copy the real `.cwf/` tree and read the **real** `.cwf/security/script-hashes.json`
  — that is what makes TC-3's manifest-read expectation invariant under D1, and what makes
  TC-7 meaningful.
- `cp -p` for fixture provisioning, so fixture modes are umask-independent.
- **No test may write into the live scratch directory.** There is a standing backlog entry on
  exactly this hazard; fixtures use their own `File::Temp` directories.
- The two-umask arms need two clones. `$TMPDIR` per the project's scratch convention.

### Automation
- `prove -r t/` is the runner. No CI service; the gate is run locally at `g-testing-exec` and
  again before merge.
- `PERL5OPT=-CDSLA` is already in the session environment — `prove -r t/` bare, never with an
  inline assignment.
- TC-16/TC-17/TC-18 are **manual** system tests: they need fresh clones under two umasks and
  cannot run inside the suite. They are recorded as executed-by-hand at `g-`, with the
  commands and observed output transcribed — that transcription *is* their evidence.

## Traceability

| AC  | Covered by |
|-----|------------|
| AC1 | TC-16, TC-17 |
| AC2 | TC-7, TC-18 |
| AC3 | TC-1, TC-2 |
| AC4 | TC-3, TC-4, TC-5, TC-6 |
| AC5 | TC-8 – TC-15, TC-20 |
| AC6 | Verified at `g-` by `backlog-manager list` plus a heading grep; no automated case — it is a documentation outcome, and stating so is better than a test that greps prose. |
| AC7 | Verified at `g-` by the recorded audit of the five documentation sites; same reasoning as AC6. |

AC6 and AC7 having no automated case is a deliberate gap, named rather than hidden: both are
"the prose now says X", which a test can only check by pattern-matching prose — a gate that
fails on rewording and passes on a wrong statement.

## Validation Criteria
- [ ] TC-1 – TC-15, TC-19, TC-20 pass in `prove -r t/`
- [ ] TC-16, TC-17 pass on two fresh clones, one per reference umask, with output transcribed
- [ ] TC-18 passes on both clones
- [ ] TC-2 was observed **failing** against a compliant fixture before being inverted to its
      standing negative form — i.e. the assertion is known to be capable of firing
- [ ] No permission assertion in `t/` changes verdict between the two umask arms
- [ ] `cwf-manage validate` clean; no `sha256` violation smoothed; no mode raised to green a
      gate
- [ ] The `t/` floor-assertion audit result recorded, including "none beyond TC-8"
- [ ] AC6/AC7 verified by hand and recorded at `g-`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned test case was executed and recorded in `g-testing-exec.md`; no case was
dropped and none was deferred. The two-arm clone design (TC-16/17/18) delivered the task's
headline evidence: fresh clones made **under** each umask start at `600/600/700` and
`644/644/755` and converge on identical `400/400/700`, both `validate: OK`, both
`prove -r t/` PASS with identical counts (102 files, 1847 assertions; baseline 1832).

Two test failures occurred, both in this task's own new tests, both fixed before any
commit: an FR4 regex matching lower-case `below` against a message saying `BELOW`, and the
`'preserve'` call-site pin finding 3 sites instead of 5 because two callers wrap their
argument list across lines.

Coverage is expressed as named cases rather than line coverage — `Devel::Cover` is not a
core module and the project is core-only. Stated as a decision, not an omission.

## Lessons Learned
- **The clone must be made under the umask.** Setting `umask` before `prove` does not
  change modes already on disk; the single-worktree shortcut would have recorded a green
  that proves nothing. The plan called this out and it was the right call.
- **Plan the mutation, not just the assertion.** Four whole-tree scanner pins were each
  broken deliberately and watched to fail. Two of them, as first written, could not have
  failed at all. A pin whose green is indistinguishable from "matched nothing" is not a
  control — and "scan reached N files" assertions are the cheap guard against it.
- Running the second arm via `git stash create` plus a throwaway branch kept the working
  tree untouched; worth reusing whenever an arm needs the current uncommitted state.
