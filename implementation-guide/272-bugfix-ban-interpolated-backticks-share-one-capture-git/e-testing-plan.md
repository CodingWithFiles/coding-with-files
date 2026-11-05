# Ban interpolated backticks, share one capture_git - Testing Plan
**Task**: 272 (bugfix)

## Task Reference
- **Task ID**: internal-272
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/272-ban-interpolated-backticks-share-one-capture-git
- **Template Version**: 2.2
- **Review Anchor**: 77e7885a07b1aa25a13e28af9fb55fa0eb7bf543

## Goal
Define test strategy and validation approach for Ban interpolated backticks, share one capture_git.

## Test Strategy

### Test Levels
- **Unit** — `capture_git`'s contract in `t/common.t`, and the two new
  `PerlConventions` behaviours in `t/validate-perl-conventions.t`. The bulk of the work.
- **Integration** — each migrated caller's *disposition* against the shared function:
  abort, degrade, never-abort, and the two adapters.
- **System** — `prove -r t/` and `cwf-manage validate` over the real tree, plus the two
  measurement probes from the design round re-run as gates.
- **Acceptance** — AC1–AC9 in `b-requirements-plan.md`, each mapped to a case below.

### What this plan deliberately does not chase
A coverage percentage. The subject is one function and one rule row; the meaningful
target is that **every state named in the contract has a case**, and the two states that
have never been observable in this codebase (signalled child, failed `chdir`) have one
each. A percentage over `Common.pm` would be satisfied by the easy states and silent about
exactly those two.

### Test Coverage Targets
- **`capture_git` contract**: every documented return state — 100%, enumerated in TC-1–TC-14.
- **Detector**: one positive and **five negatives**, the negatives being the measured
  false-positive classes rather than invented ones.
- **Migrated dispositions**: one case per *distinct* disposition, not per call site
  (AC2 — after the migration there is one status decode, so per-caller repetition buys
  the same evidence repeatedly).
- **Regression**: the existing suite passes unchanged; `t/plan-round-resolve.t`,
  `t/security-review-changeset.t` and `t/checkpoint-anchor.t` are the ones that exercise
  migrated code paths hardest.

## Test Cases

### Functional — the shared contract (`t/common.t`)

- **TC-1**: Exit zero returns output and `$code == 0`.
  - **Given**: a temp git repo with one commit.
  - **When**: `capture_git({}, 'rev-parse', 'HEAD')`.
  - **Then**: `$code == 0`, `$stdout` is the sha plus newline, `$detail` is `undef`.

- **TC-2**: Non-zero exit is reported with its status, not as failure-to-run.
  - **Given**: the same repo.
  - **When**: `capture_git({}, 'rev-parse', '--verify', 'no-such-ref')`.
  - **Then**: `$code > 0`, `$stdout` is `''`, `$detail` is `undef`.

- **TC-3**: A signalled child is `-2`, not `0`. **The task's central regression.**
  - **Given**: a stub executable named `git` earlier on `PATH` that raises `SIGTERM` on
    itself (the mechanism FR1 requires, written once and reused by TC-27–TC-29).
  - **When**: `capture_git({}, 'anything')`.
  - **Then**: `$code == -2` and `$detail` is the signal number. **Explicitly assert
    `$code != 0`** — the old `$? >> 8` forms all reported this as success.

- **TC-4**: Fork failure is `-1`.
  - **Given**: an injected failure at the single `fork`/`open` call the sub makes.
  - **When**: `capture_git({}, 'status')`.
  - **Then**: `$code == -1`, `$stdout` is `''`, `$detail` is the `$!` value.
  - **If injection proves impractical**: the case is **documented as untested with the
    reason**, per FR1's acceptance. A silent skip is not acceptable.

- **TC-5**: `$detail` carries the datum at the moment it is true — covered by TC-3/TC-4's
  assertions rather than as a separate case, because `$detail` has no meaning apart from
  the state that produced it.

- **TC-6**: Scalar context returns `$stdout`, not `$code`.
  - **Given**: the repo of TC-1.
  - **When**: `my $out = capture_git({}, 'rev-parse', 'HEAD');`
  - **Then**: `$out` is the sha, not `0`. Guards the trap that makes a missed adapter site
    compile silently.

- **TC-7**: An unrecognised `%opt` key `croak`s.
  - **When**: `capture_git({ scrubb => 1 }, 'status')` — a plausible typo.
  - **Then**: it dies, and the message names the caller's line (`croak`, not `die`).

- **TC-8**: Output is raw bytes, never decoded (**AC7**).
  - **Given**: a repo with a branch whose name contains non-ASCII bytes.
  - **When**: `capture_git({}, 'branch', '--list', $name)`.
  - **Then**: the bytes come back unchanged; the handle carries no `:utf8` layer despite
    `PERL5OPT=-CDSLA` setting process-wide defaults.

- **TC-9**: The child's stdin is `/dev/null`.
  - **Given**: the parent holding readable data on stdin.
  - **When**: a capture runs.
  - **Then**: the child cannot consume it — the hook case, where stdin carries harness JSON.

- **TC-10**: The environment scrub is unconditional.
  - **Given**: `GIT_EXTERNAL_DIFF` and `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0` set in the parent.
  - **When**: `capture_git({}, …)` with **no** options at all.
  - **Then**: none is present in the child. No flag is needed to get this.

- **TC-11**: `env` is applied **after** the scrub. **The ordering nothing else would catch.**
  - **Given**: `env => { GIT_ATTR_NOSYSTEM => '1' }` — a name that is itself in
    `@GIT_ENV_SCRUB`, and exactly what `plan-round-resolve:830` passes.
  - **When**: the capture runs.
  - **Then**: the child has it **set**. Invert the order and this is the only case that
    fails; the scrub test, the eleven call sites and every other case still pass.

- **TC-12**: `chdir` runs the child in the named directory.
  - **Given**: two temp repos with different HEADs.
  - **When**: `capture_git({ chdir => $second }, 'rev-parse', 'HEAD')`.
  - **Then**: the **second** repo's sha.

- **TC-13**: A failed `chdir` fails loudly, and never silently answers from the wrong repo.
  - **Given**: `chdir => '/no/such/path'`, invoked from inside a valid repo.
  - **When**: the capture runs.
  - **Then**: non-zero `$code`, empty `$stdout`, and **not** the parent repo's sha. Catches
    an implementation that omits `or POSIX::_exit(127)` and returns well-formed data from
    the wrong repository with `$code == 0`.

- **TC-14**: `stderr` honours both values.
  - **Given**: a command that writes to stderr and fails.
  - **When**: called with `stderr => 'discard'`, then `stderr => 'inherit'`.
  - **Then**: suppressed in the first, reaches the parent's stderr in the second; `$stdout`
    is unaffected either way — git's message never lands in the captured output.

### Functional — the defect itself (**AC1**)

- **TC-15**: A hostile ref name is data, at each of the three migrated sites.
  - **Given**: branch/tag names drawn from `CWFTest::Fixtures::whitespace_class_bases`
    (Task 271's helper — space, tab, and the rest) **extended with** a single quote and a
    `;` metacharacter.
  - **When**: `branch_exists`, the `Versioning` tag guard, and
    `task-workflow.d/delete`'s `rev-parse` are each called with one.
  - **Then**: each returns the answer it returns for a benign name, the bytes reach git
    intact, and **nothing is executed** — asserted by a sentinel file the injected `;`
    payload would create.

- **TC-16**: `branch_exists` has a third state.
  - **Given**: a git invocation forced to fail.
  - **When**: `branch_exists($name)`.
  - **Then**: `undef` — distinct from `0`. And its four callers in `task-workflow.d/delete`
    (`:164`, `:178`, `:284`, `:293`) treat `undef` as "cannot tell", not as "absent".
    Without this the FR4 fix is encoding-only here: a failed read would still read as
    "the branch is not there".

- **TC-17**: `create_tag` refuses to tag blind.
  - **Given**: the `tag -l` guard's git call forced to fail.
  - **When**: `create_tag(…)`.
  - **Then**: `{ status => 'error', … }` carrying `$detail`; `git tag -a` is **not** run.

### Functional — the detector (`t/validate-perl-conventions.t`, **AC4/AC5**)

- **TC-18**: Fires on an interpolating git capture — backtick form.
- **TC-19**: Fires on `qx{}`, `qx()` and `qx[]` carrying interpolation.
- **TC-20**: Does **not** fire on `qx''` (non-interpolating delimiter).
- **TC-21**: Does **not** fire on a lone escaped backtick inside a string literal — the
  `AgentScope.pm:209` shape, `index(";|&<>()\$\`", $ch)`.
- **TC-22**: Does **not** fire on backticked prose containing `$` inside a message string —
  the `plan-mechanical-check:298` shape.
- **TC-23**: Does **not** fire on a backtick in a trailing inline comment (the stripper
  removes whole-line comments only), nor on the argument-passing equivalent.

  TC-21–TC-23 are the **measured** false-positive classes, not invented ones: the
  unanchored candidate produced 11 hits against the roots, 8 of them these shapes.

### Functional — the `-z` arm (**AC6**)

- **TC-24**: A path-emitting `capture_git` call without `-z` is reported.
  - **Given**: a fixture file containing `capture_git({}, 'ls-files')`.
  - **Then**: a `git_z` violation naming it. Proves migration did not silently remove the
    rule's reach.

- **TC-25**: The exemption is **call-site granular, not file-wide**.
  - **Given**: a fixture file that carries an exempted call **and** an artificial
    non-`-z` `ls-files` capture.
  - **Then**: the exempted call is not reported and the artificial one **is**.
  - **Why this case exists**: every existing exemption mechanism in the module is keyed on
    `$rel` (`PerlConventions.pm:469`), and all three real exemptions live in one file. A
    file-keyed implementation passes every other case here while switching the rule off
    for the whole of `security-review-changeset`.

### Integration — dispositions, one per distinct behaviour (**AC2/AC3**)

- **TC-26**: `security-review-changeset`'s adapter still aborts.
  - **Given**: the TC-3 signalling stub on `PATH`.
  - **Then**: the helper exits 1. Asserts `$code != 0` catches `-1`/`-2`, not only `> 0` —
    the failure that would otherwise turn a git crash into an empty changeset recorded as
    a clean review.
- **TC-27**: `capture_git_soft`'s adapter returns `('', 0)` and **discards** partial output
  on failure, preserving its refusal to hand back a truncated diff.
- **TC-28**: `cwf-manage`'s adapter — `capture_git_lines` after the decision-3 rename —
  `die_msg`s on `-1` with `$detail`, and its four call sites still receive chomped lines.
  The rename is covered by TC-31; this case asserts the behaviour behind the new name,
  including the empty-output shape `find_git_root:104` destructures.
- **TC-29**: A degrading caller still degrades — `plan-mechanical-check` and
  `alignment-resolve` continue rather than abort, and now also see `-2`.
- **TC-30**: `cwf-detect-merges` still always exits 0, and still has **no** library
  dependency (owner decision 2 — asserted, so a later refactor cannot quietly add one).
- **TC-31**: The name `git_capture` is gone (owner decision 3).
  - **Given**: the tree at the tip of the task branch.
  - **When**: sweeping `.cwf/` and `t/` for `capture_git_z` and for `git_capture`.
  - **Then**: zero hits for each, **with no exclusion list**. This is the case the earlier
    draft could not state: with the two test-local helpers kept it had to except 19
    occurrences, and a check carrying its own exemptions is one an implementer relaxes by
    hand the moment it fires. The renames it verifies are `cwf-manage`'s adapter to
    `capture_git_lines` and the test-local helper to `git_out` in `t/checkpoint-anchor.t`
    and `t/security-review-changeset.t`.
  - **Not asserted**: prose hits in historical wf files and `BACKLOG.md` / `CHANGELOG.md`,
    which record past tasks and sit outside the sweep's scope.

### Non-Functional Test Cases

- **Security (NFR4)**: TC-10, TC-11 and TC-15 are the security cases. TC-15 closes FR4(a)
  for the three sites; TC-10/TC-11 keep the `GIT_EXTERNAL_DIFF` / `GIT_CONFIG_*`
  command-execution path shut. **Stated limit, tested nowhere because it is not claimed**:
  `system("git … $x")`, piped-`open` string forms, shell scripts, and consumer Perl outside
  `.cwf/` are not covered by the rule and have no case here.
- **Reliability (NFR5)**: no failure mode becomes quieter. TC-3, TC-13, TC-14, TC-24 and
  TC-26 are each a "did it stay loud?" case. The single permitted direction of change —
  a previously-silent failure becoming visible — is TC-3.
- **Performance (NFR1)**: no benchmark. The change removes one `/bin/sh` per converted call
  and adds no traversal; a benchmark here would be the unmeasured optimisation the
  requirements phase already demoted.
- **Usability (NFR2)**: TC-7's `croak` message names the caller's line; the new rule's
  report carries file, construct and correction in the same shape as its five siblings.

## Test Environment

### Setup Requirements
- Perl core only, `Test::More`; no non-core modules, macOS system Perl must run it.
- `PERL5OPT=-CDSLA` from the settings env — **never** set inline on the command.
- Temp git repos via `CWFTest::Fixtures::create_git_repo`; hostile names via
  `whitespace_class_bases`, extended with quote and metacharacter cases.
- A stub `git` earlier on `PATH` for TC-3, written once and reused.
- `mode_guard` / `permissions_enforced` where a case touches modes, so a mid-test die
  cannot leave an unrestorable tree.
- No network. `cwf-manage:397`'s `ls-remote` path is exercised through its adapter, not
  against a remote.

### Automation
- `prove -r t/`, bare. This is the whole gate; there is no CI to integrate with, by owner
  decision recorded in `a-task-plan.md`.
- The two design-round probes are re-run as scripted checks (see Validation Criteria), not
  as `t/` cases: they measure the *real tree*, which is not a fixture.

## Validation Criteria
- [ ] **AC1** — TC-15 green at all three sites, sentinel file never created.
- [ ] **AC2** — TC-3 once against the shared function; TC-26, TC-27, TC-29, TC-30 for the
      distinct dispositions.
- [ ] **AC3** — TC-26: same abort, same exit status.
- [ ] **AC4** — TC-18/TC-19 fire; TC-20–TC-23 do not.
- [ ] **AC5** — TC-21, TC-22, TC-23 specifically.
- [ ] **AC6** — TC-24 and TC-25.
- [ ] **AC7** — TC-8.
- [ ] **AC8** — `cwf-manage validate` reports zero instances of the new rule at the tip,
      with an empty exemption set **for that rule** (the `git_z` rule's three entries are a
      separate, owner-approved set).
- [ ] **AC9** — `prove -r t/` green; `cwf-manage validate` OK; `script-hashes.json` updated
      in-diff; edited scripts at their **recorded** mode.
- [ ] **Owner decision 3** — TC-31: the unconditional sweep returns zero for both retired
      names. No acceptance criterion in `b-requirements-plan.md` covers this; it is a
      naming decision taken after that phase closed, recorded here so it is verified
      rather than assumed.
- [ ] **Probe 1** — the D3 rule reports exactly the three interpolating sites before
      migration, zero after.
- [ ] **Probe 2**, as two separable claims — (a) with exemptions **disabled**, the `-z` arm
      matches `security-review-changeset:567`, `:639`, `:1563`; (b) with them in place,
      validate reports **zero** `git_z` findings.
- [ ] `alignment-resolve --phase=plan` emits the `perl` entry **and** its `defects:` header
      no longer names `perl` (the over-length summary is fixed in the same edit).

## Decomposition Check
- [ ] **Time**: >1 week? — No.
- [ ] **People**: >2 people? — No.
- [x] **Complexity**: 3+ concerns? — Triggered; unchanged since `a-task-plan.md`.
- [ ] **Risk**: high-risk components needing isolation? — No.
- [ ] **Independence**: separable parts? — No.

**Outcome**: 1 of 5. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned test cases executed and passing; TC-31 added by amendment (`fc5d221e`). Suite
at 106 files / 1971 tests, up from 1936 at Task 271's close. Two new files:
`t/capture-git-migration.t` and `t/security-review-changeset-adapters.t`.

One planned case could not be realised as written: `capture_git`'s `$code == -1` (fork
failure) has no portable trigger — forcing it needs `RLIMIT_NPROC`, which core Perl cannot
set. Recorded in BACKLOG rather than faked. The `-2` signalled-child path is tested.

## Lessons Learned
The test code carried the very defect under test. The first fixtures decoded child status
as `$? >> 8` — the bug this task exists to fix — and at TC-30 that decoding *was* the
assertion, so the test could have passed for the wrong reason. Replaced with
`CWFTest::Fixtures::create_git_repo` and explicit `POSIX::WIFEXITED`.

Two further drafts were fail-open: TC-15's sentinel path was cwd-relative, so its only AC1
assertion could pass vacuously, and TC-26 used `plan skip_all` without asserting the
helper's exit. Both caught in self-review. The general form: when a test plan targets a
defect in a common idiom, the fixtures are written in that same idiom and inherit it — plan
an explicit check that the harness does not reproduce the bug it is measuring.
