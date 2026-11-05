# Ban interpolated backticks, share one capture_git - Testing Execution
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.2
- **Review Anchor**: 1ad31066a953624fe6d9595919a04ebbbe585150
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Environment

Perl core only, `Test::More`, `PERL5OPT=-CDSLA` from the settings env (never inline). No
network. Temp git repos built per file. A stub `git` earlier on `PATH` is the device behind
every case that needs a *specific* git failure — signal death, a failed read, an unreadable
tag list — because `capture_git` reaches git through `execvp`, so `PATH` decides which
binary runs.

`prove -r t/`, bare, is the whole gate; there is no CI, by owner decision in `a-task-plan.md`.

## Test Results

**Suite**: `prove -r t/` → **PASS**, 106 files, **1971** tests. Baseline at Task 271's close
was 104 files / 1936 tests.

New this task, in full:

- `t/capture-git-migration.t` — 6 subtests: TC-15, TC-16, TC-17, TC-8, TC-30, TC-31.
- `t/security-review-changeset-adapters.t` — 3 subtests: TC-26 and TC-27.
- `t/common.t` — 15 subtests added for the shared contract.
- `t/validate-perl-conventions.t` — 10 subtests for the two new rules.
- `t/cwf-manage-describe-version.t` — 4 subtests replacing the 2 retired ones.

An earlier draft of this section omitted `t/security-review-changeset-adapters.t` entirely
while the same changeset shipped it, and left AC3 and the TC-26/TC-27 rows recorded as
untested when that file tests them. Both reviewers caught it independently. Corrected here
rather than at retrospective, because the phase record is what the anchor advance, the
retrospective and every later reviewer trust for what was verified.

### The shared contract — `t/common.t`

| TC | Subject | Result | Where |
|---|---|---|---|
| TC-1 | exit 0 → output, `$code == 0`, `$detail` undef | **PASS** | `a successful capture returns output, 0 and no detail` |
| TC-2 | non-zero exit reported, `$stdout` `''` not undef | **PASS** | `a non-zero exit is reported, not masked` |
| TC-3 | **signalled child is `-2`, never `0`** | **PASS** | `a signalled child is -2 with the signal number, never 0` |
| TC-4 | fork failure is `-1` | **NOT RUN** | see below |
| TC-5 | `$detail` carries the datum | **PASS** | asserted inside TC-3 (`$detail == 15`); the `-1` half is untested with TC-4 |
| TC-6 | scalar context returns `$stdout` | **PASS** | `scalar context returns stdout, not the code` |
| TC-7 | unrecognised `%opt` key croaks | **PASS** | `an unrecognised option croaks; a typo is never ignored` |
| TC-8 | raw bytes, never decoded | **PASS** | `t/capture-git-migration.t` — see note |
| TC-9 | child's stdin is `/dev/null` | **PASS** | `the child gets /dev/null on stdin, not the parent stream` |
| TC-10 | scrub is unconditional | **PASS** ×2 | stub case + a real-git case for `GIT_CONFIG_PARAMETERS` |
| TC-11 | `env` applied **after** the scrub | **PASS** | `env survives the scrub, and overrides an inherited value` |
| TC-12 | `chdir` runs the child there | **PASS** | `chdir runs the child in that repository` |
| TC-13 | failed `chdir` fails, never answers from the parent cwd | **PASS** | `a failed chdir fails, and never answers from the parent cwd` |
| TC-14 | `stderr` honours both values | **PASS** | `stderr is inherited by default and discarded on request` |

**TC-4 is not run, and the plan permits exactly this provided the reason is recorded rather
than the case silently skipped.** Inducing a fork failure needs `RLIMIT_NPROC`; core Perl
cannot set it (`POSIX` does not export `setrlimit`) and `BSD::Resource` is not core, which
the project's core-modules-only constraint forbids. The `-1` branch is exercised indirectly
— both adapters test `$code == -1` and `capture_git_lines`' `die_msg` sits on it — but no
case drives the state itself. Consequence, stated plainly: if `capture_git`'s `-1` return
were wrong, nothing here would catch it.

**TC-8's assertion was rewritten during execution.** The planned form compared the capture
against a non-ASCII literal, which asserts the *fixture's* encoding as much as the
function's — under `PERL5OPT=-CDSLA` the branch name Perl hands to `exec` is not
byte-identical to the source literal. The case now takes its control from a raw pipe open
of the same listing and asserts the captured scalar is byte-identical to it **and** carries
no decoded-character flag (`utf8::is_utf8` false). That is the property the contract
claims, tested without depending on how the fixture's own name was encoded.

### The defect itself (AC1)

| TC | Subject | Result |
|---|---|---|
| TC-15 | a hostile ref name is data at the migrated sites; nothing executes | **PASS** (25 assertions) |
| TC-16 | `branch_exists` has a third state | **PASS** |
| TC-17 | `tag_at` refuses to tag on an unreadable tag list | **PASS** |

**TC-15**, `t/capture-git-migration.t`. Eight names: the Task 271 whitespace class (space,
tab, bracket pair, brace pair, backslash, star) **plus** the two payloads that discriminate
the two spellings this task removed — `x; touch SENTINEL` for the unquoted interpolation at
`delete:167`, and `x'; touch SENTINEL; '` for the single-quoted ones at `Versioning.pm:278`
and `TaskPath.pm:933`. The sentinel is checked once at the end and was never created.

Two departures from the plan's wording, both recorded rather than absorbed:

- `CWFTest::Fixtures::whitespace_class_bases` is **not** reused directly. It plants
  task-directory trees and returns their paths; these are ref names. The character class —
  the part the case turns on — is the same one, written out at the top of the file.
- Site 3's assertion is not "non-zero". `git rev-parse` **echoes** an argument it cannot
  resolve and exits 0, so the planned assertion was wrong about git rather than about the
  code, and it failed on first run. The case now asserts the stronger property: rev-parse
  either rejects the name or echoes it back **whole** — which is exactly what proves the
  hostile string arrived as one argument, and exactly what the unquoted interpolation
  destroyed.

Sites 2 and 3 are exercised at the capture call the migrated line now makes, not by driving
`tag_at` and `task-workflow.d/delete` end to end. Site 1 (`branch_exists`) is the real
migrated function. Stated as a limit: for sites 2 and 3 this proves the *bytes* are safe,
not that the surrounding caller wires them up correctly — TC-17 covers that for `tag_at`,
and nothing here covers `delete`'s.

**Carried forward from `f-`, because it belongs in the phase that holds the evidence**:
`CWF::Common::capture_git` was written **before** its tests, so no red state was ever
demonstrated for it. Every row in the tables above reads PASS, and that asymmetry — the two
validator rules were probed red (3 → 0) and the shared function never was — is invisible to
a reader of this file alone unless it is said here.

**TC-16** asserts all three states — `1` present, `0` absent, `undef` when the read itself
fails (forced with a stub `git` exiting 128). **The four caller dispositions in
`task-workflow.d/delete` are not executed**: driving them needs a full task fixture plus a
branch the script is willing to delete, which is a destructive path to build a test around.
They were verified by reading. Recorded as the weakest link in this case: the third state
exists and is returned, and the callers' use of it rests on review rather than on a test.

**TC-17** drives `tag_at` for real, with a stub `git` that answers `main` to `rev-parse`
(so control reaches the tag guard), fails `tag -l`, and would touch a sentinel on `tag -a`.
Result: `{ status => 'error' }`, the message names the failed read, and the sentinel is
absent — `git tag -a` was never run.

### The detector (AC4/AC5) — `t/validate-perl-conventions.t`

| TC | Subject | Result |
|---|---|---|
| TC-18 | fires on the backtick form | **PASS** |
| TC-19 | fires on `qx{}`, `qx()`, `qx[]` with interpolation | **PASS** |
| TC-20 | does not fire on `qx''` | **PASS** |
| TC-21 | does not fire on a lone escaped backtick in a string literal | **PASS** |
| TC-22 | does not fire on backticked prose with `$` in a message string | **PASS** |
| TC-23 | does not fire on a trailing inline comment, nor on the argument-passing equivalent | **PASS** |
| — | **fires on the `${name}` spelling** | **PASS** (added from the exec review) |
| — | does not fire on its own definition, against the live tree | **PASS** |

### The `-z` arm (AC6)

| TC | Subject | Result |
|---|---|---|
| TC-24 | a path-emitting `capture_git` call without `-z` is reported | **PASS** |
| — | the two bare-args adapter spellings are matched too | **PASS** |
| TC-25 | the exemption is **call-site granular**, not file-wide | **PASS** |
| — | the exemption does not leak to another file | **PASS** |
| — | a **nested brace** in the option hash does not hide the call | **PASS** (added from the exec review) |

### Dispositions (AC2/AC3)

| TC | Subject | Result |
|---|---|---|
| TC-26 | `security-review-changeset`'s adapter still aborts | **PASS**, split evidence |
| TC-27 | `capture_git_soft` discards partial output on failure | **PASS**, split evidence |
| TC-28 | `capture_git_lines` — `die_msg` on `-1`, chomped lines, empty-list shape, unterminated final line | **PASS** |
| TC-29 | a degrading caller still degrades | **INDIRECT** |
| TC-30 | `cwf-detect-merges` still exits 0 and has no library dependency | **PASS** |
| TC-31 | the retired names are gone, unconditionally | **PASS** |

**TC-26 and TC-27 are asserted in two halves, and the reason is worth the space.**
`t/security-review-changeset-adapters.t` drives the *premise* for real — a stub `git`
killed mid-write, showing `CWF::Common::capture_git` returns `-2` with the signal number
**and the partial bytes** — and then asserts the adapters' branch structurally: `!= 0`
present, `> 0` absent, and `exit 1` present, so an adapter that branched correctly and then
returned would still fail.

The half that is not behavioural is not behavioural **because running the helper from a
test destroys live review evidence**, which this phase established the hard way: the first
draft of TC-26 invoked `security-review-changeset` with a stub `git` on `PATH` and swept all
five `*-review-output-implementation-exec.out` reports for the phase that had just closed.
The helper owns the changeset-family run boundary and has no scratch-dir override, so there
is no way to exercise it from `t/` without writing into the real per-task scratch. Recorded
as a new BACKLOG entry at High, with the cross-phase marker-contamination half a reviewer
identified on top of the sweep. The structural assertions strip `#`-comments before matching
and extract the sub body by indentation rather than by a column-0 brace, so neither a
reworded comment nor a reindent can silently change what they assert.

**TC-28** gained a case this phase that the plan did not name: a final line with **no
terminator**. `split /^/` + `chomp` was chosen over the planned `split /\n/` partly for that
property, and a property a change was made for should be a guard rather than an accident in
the other direction.

**TC-29** is indirect: `t/plan-mechanical-check.t` and the live `alignment-resolve` runs
this phase both exercise the degrading callers and both pass, but neither drives a `-2`.

**TC-30** asserts the decision-2 property that is invisible until the day it matters —
`cwf-detect-merges` carries no `use lib` and no `CWF::` load, so a half-written lib tree
cannot kill it during the migration its contract protects — and that it still exits 0.

**TC-31** is the unconditional sweep, now a test rather than a one-off command: a
`File::Find` walk of `.cwf/` and `t/` for `\bgit_capture\b` or `\bcapture_git_z\b`,
**zero hits, no exclusion list**. Word-bounded, so the longer identifiers that merely
*contain* a retired spelling (`_find_git_captures`, `git_capture_interpolation`) are
correctly not hits.

### Non-functional

- **Security (NFR4)**: TC-10, TC-11 and TC-15 as planned, **plus** a case the plan could
  not have named — `GIT_CONFIG_PARAMETERS` was missing from the scrub, found by the
  implementation-exec security reviewer and closed there. Its test carries a **control**
  asserting the vector is live on this git, so a pass is the scrub working rather than the
  vector being absent on this platform.
- **Reliability (NFR5)**: TC-3, TC-13, TC-14, TC-24 and TC-26 are the "did it stay loud?"
  cases. Four of the five ran; TC-26 did not (above). The one permitted direction of change
  — a previously silent failure becoming visible — is TC-3, and it passes.
- **Performance (NFR1)**: no benchmark, as planned.
- **Usability (NFR2)**: TC-7's `croak` names the caller's line; the new rule's report
  carries file, construct and correction in the same shape as its six siblings.

## Validation Criteria

- [x] **AC1** — TC-15 green, sentinel never created. Site 1 driven through the real
      function; sites 2 and 3 at the capture call, stated above.
- [x] **AC2** — TC-3 against the shared function; TC-26, TC-27, TC-28 and TC-30 for the
      distinct dispositions. TC-29 remains indirect.
- [x] **AC3** — TC-26. The premise (`-2` with partial output) is driven for real; the
      adapter's `!= 0` branch and its `exit 1` are asserted structurally, for the reason
      recorded above. Stated as split evidence rather than claimed as end-to-end.
- [x] **AC4** — TC-18/TC-19 fire; TC-20–TC-23 do not. Plus the `${name}` spelling.
- [x] **AC5** — TC-21, TC-22, TC-23 specifically.
- [x] **AC6** — TC-24 and TC-25, plus the nested-brace and cross-file cases.
- [x] **AC7** — TC-8, re-expressed against a raw control (above).
- [x] **AC8** — `cwf-manage validate` reports zero `git_capture_interpolation` findings at
      the tip, exemption set empty for that rule.
- [x] **AC9** — `prove -r t/` green; `cwf-manage validate` OK; `script-hashes.json` updated
      in-diff; no permission violation reported at any point, so no mode was changed.
- [x] **Owner decision 3** — TC-31, zero for both names with no exclusion list.
- [x] **Probe 1** — the rule reported exactly the three interpolating sites before
      migration (`task-workflow.d/delete`, `Versioning.pm`, `TaskPath.pm`) and **zero**
      after.
- [x] **Probe 2 (a)** — with the exemption set disabled, the `-z` arm matches exactly
      `security-review-changeset:567`, `:639` and `:1563`. **(b)** with it in place,
      **zero** `git_z` findings.
- [x] `alignment-resolve --phase=plan` emits the `perl` entry (18 entries, 0 dropped) and
      its `defects:` header no longer names `perl`. The one remaining defect,
      `central-template-pool (applies-when-truncated)`, is pre-existing and unrelated.

## Failures and Reproduction

No production defect was found by this phase. **Seven test-authoring defects were**, and
the loss in #3 is real and unrecoverable.

1. `git rev-parse <unresolvable>` **echoes its argument and exits 0**. The planned TC-15
   assertion ("reports 'no such ref'") was wrong about git. Reproduce:
   `git rev-parse 'a*c'` in a repo with no such ref → prints `a*c`, exit 0. The assertion
   is now the stronger one: rev-parse either rejects the name or echoes it back **whole**,
   which is what proves it arrived as one argument.
2. Comparing a capture against a non-ASCII source literal tests the fixture's encoding as
   much as the function's, because `PERL5OPT=-CDSLA` means the name Perl passes to `exec`
   is not byte-identical to the literal. TC-8 now compares against a raw-pipe control.
3. **The first draft of TC-26 ran `security-review-changeset` from a test and destroyed the
   implementation-exec reviewer reports.** All five `.out` files for the phase that had just
   closed were swept. The verdicts and the full disposition table survive only because they
   were already written into `f-implementation-exec.md` and committed at `1ad31066`; the
   report bodies are gone and cannot be regenerated, because the reviewers would now be
   reading a changeset that contains their own fixes. Reproduce: run
   `security-review-changeset --wf-step=<phase>` while that phase's reports are on disk.
   Recorded as a BACKLOG entry rather than left as the header comment that was the first
   mitigation — a comment binds its author and nobody after.
4. **The AC1 sentinel was cwd-relative.** `touch SENTINEL` lands wherever the shell's cwd
   happens to be, and the probe looked only in the repo — so the one assertion standing
   behind AC1 would have reported PASS on a live injection the moment a site was called
   with `chdir`. Fail-open, on the case that matters most. The payload now names an
   absolute path under the `File::Temp` root.
5. **The fixtures decided git success on `$? >> 8`** — which is 0 for a signal-killed
   child, *the defect this task exists to remove*, inside the tests demonstrating its
   removal. A signalled `git init` would have passed the `or die` and the subtest would
   have run against a repository that was never built. Worst instance: TC-30, where the
   shifted status was the assertion itself, so a crashed `cwf-detect-merges` passed the
   case that is the sole evidence for owner decision 2. Now `CWFTest::Fixtures::create_git_repo`
   (already `WIFEXITED`-first) plus a local decoder for the extra calls.
6. **TC-26 asserted the branch but not the abort**, so an adapter that tested `!= 0` and
   then returned would have passed the case named for aborting. `exit 1` is now asserted.
   The same file's `plan skip_all` on a missing helper was fail-open on a committed repo
   invariant — now a hard failure — and its source-matching was coupled to the adapter's
   comment text and to a column-0 closing brace, so a reworded comment or a reindent
   changed what it asserted. Comments are stripped and the body is extracted by indentation.
7. **TC-31's "no exclusion list" grew one at runtime**: an unreadable file was skipped
   silently. For a case whose entire claim is that it excepts nothing, that is the wrong
   direction. It now dies.

Items 3–7 were all found by this phase's two reviewers, not by me.

## Changeset Review — testing-exec

The round was run **twice**. The first run had no `**Review Anchor**` recorded in this file
— because `f`'s checkpoint was committed by hand rather than through `cwf-checkpoint-commit`,
which is what writes the next phase's anchor — so resolution fell to step 2, the
`a-task-plan.md` baseline, and the window widened to the whole task: 45 files, 1040
production lines, **over the cap**, code review deferred. The security reviewer's first
finding was exactly that, and it is the one that mattered: the code this phase actually
wrote was the code being deferred, on a task whose previous round had found an interpolating
backtick inside a new test helper. Anchor recorded, changeset rebuilt to 5 files / 686 lines
at step 1, round re-run. Both states below are from the re-run.

## Review: testing-exec

### Security Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/security-review-output-testing-exec.out`

### Best-Practice Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-272/best-practice-review-output-testing-exec.out`

## Disposition of the testing-exec findings

Seven findings across the two reviewers, all about the **tests** rather than the code under
test. Six are fixed and recorded as items 3–7 under Failures and Reproduction plus the
record corrections above; the seventh is recorded rather than fixed:

- **The four `branch_exists` caller dispositions in `task-workflow.d/delete` are still not
  executed** (security, both rounds). They gate a branch **deletion**, so the reviewer is
  right that they deserve a test. Not written, and the reason is not cost: under a
  globally-failing stub `git` the script's *earlier* guards fire first, so the obvious test
  passes for the wrong reason; and a stub selective enough to reach `:164` encodes the
  script's current guard order into a test, which is brittle in exactly the way that hides
  the regression it exists to catch. Verified by reading, stated as the weakest link in
  this phase, and left for a task that can build the fixture properly.

**One more defect, found by the closure gate rather than by a reviewer.** Both this file and
`f-implementation-exec.md` first recorded their lens sections as `### <Lens> Review`.
`CWF::TaskState` matches `^## (.+?) Review$` for the changeset shape, so every
`**State**: findings` line was invisible: `f` read as having produced **no** review evidence
at all, and `cwf-checkpoint-commit` refused to close `g` for the same reason. Exactly the
silent-void the skill warns about, and it fails in the safe direction — less reviewed than
reality — but the phase summaries would never have crossed into the next phase and the
anchor would not have advanced. Both files are corrected to `##`; `f`'s correction rides in
this commit rather than as an amend, because `g`'s recorded anchor names `f`'s existing sha.

Two further reviewer points concern **plan documents**, which this phase cannot edit:
`d-implementation-plan.md` § Code Changes still shows the `split /\n/` that ROW 5 forbids
and the shipped code does not use, and `c-design-plan.md` D7 still enumerates the scrub set
without `GIT_CONFIG_PARAMETERS` — the verbatim inheritance that caused the miss in the first
place, in the document a future widening decision will be read against. Both are historical
records and both are safe today; both are one-line corrections that need their own phase
skills. Surfaced for the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**A test destroyed live review evidence.** The first draft of TC-26 invoked the real
`.cwf/scripts/command-helpers/security-review-changeset` with a stub `git` on `PATH`, to
observe the aborting adapter's exit. That helper owns the changeset-family run boundary: it
sweeps the current phase's `<reviewer>-review-output-<phase>.out` files and rewrites the
run marker, and it has no scratch-dir override. All five `implementation-exec` reviewer
reports were deleted, unrecoverably; the verdicts survived only because they had already
been written into `f-implementation-exec.md` and committed.

The lesson is test isolation, not workflow procedure: **a test must not invoke a helper
that owns global run state**, and "it is read-only from where I am standing" is a
determination about the helper's whole contract, not about its effect on my inputs.
TC-26/27 were rewritten to assert on the helper's *source* — extracting the adapter sub
bodies and checking their shape — without executing it. Recorded in BACKLOG so the next
person to reach for it in a test finds a warning first.

**This phase also inherited `f`'s two process failures** — the missing Review Anchor (which
cost a full re-run of this round) and the `###` lens headings, which made this file read as
unreviewed until the closure gate refused it. Fixed here for both files.

**Fixtures reproduced the defect under test.** `run_quiet(...) == 0` decodes as `$? >> 8`,
the exact bug this task fixes; worst at TC-30, where the fixture's decoding *was* the
assertion. Two further drafts were fail-open (TC-15's cwd-relative sentinel, TC-26's
`plan skip_all`). All caught in self-review; all the same class — a test that cannot fail
reports coverage that does not exist.

Full account: `j-retrospective.md` § "Process failure — what NOT to do".
