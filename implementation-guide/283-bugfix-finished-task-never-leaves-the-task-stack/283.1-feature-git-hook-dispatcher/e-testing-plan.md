# git hook dispatcher - Testing Plan
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.2
- **Review Anchor**: 8bf1fc2396152226c3010d8641da6ba1e5021c9c

## Goal
Define test strategy and validation approach for git hook dispatcher.

This file is the only home for the test cases. `d-implementation-plan.md` cites them
by TC id. The cases trace to `b-requirements-plan.md` (FR1–FR3, NFR4, NFR5) and to
`c-design-plan.md` (E1–E6, A1–A4). They replace the parent's TC-D and TC-I for this
subtask.

## Test Strategy
### Test Levels
- **Unit**: `verified_paths`, and the dest-allowlist exception in both mirrors.
- **Integration**: the dispatcher, and `cwf-apply-artefacts`, each run as a
  subprocess in temp repos. `validate` is run against temp repos.
- **System**: real `git checkout` and `git commit` runs firing the stub.
- **Acceptance**: the self-hosting one-off on this repository (E5), at
  g-testing-exec.

### Test Coverage Targets
- Every *Acceptance* case in b FR1, FR2, NFR4 and NFR5 maps to a TC below.
- **Fail-first** (b AC1): every TC is new behaviour. Each is run before its code
  exists and shown failing, and g-testing-exec records that.
- **Regression**: `prove -r t/` has no new failures (the known
  `t/backlog-roundtrip-live.t` failure is pre-existing).

## Test Cases
### Functional Test Cases
**TC-V — manifest, allowlist, `validate` (`t/validate-security.t`)**
- **V1**: *Given* a manifest with a recorded entry, and one with an empty digest,
  *when* `verified_paths` runs, *then* the first maps to its sha256 and the second
  is absent. `cwf-manage`'s truthiness lookup still answers 1 or 0.
- **V2**: *Given* a manifest entry `git-hooks`, `kind: hooks-dispatch`,
  `dest: .githooks/`, *then* `Security.pm` accepts it and `cwf-apply-artefacts`
  accepts it (its `@INVENTORY` strategy is `hooks-dispatch`).
- **V3**: *Given* a `.githooks/` dest on any other entry, including one that declares
  `kind: hooks-dispatch` under another id, *then* both mirrors refuse it (A4).
- **V4**: *Given* `core.hooksPath=.githooks`, with a marked stub and a CwF part both
  matching their templates, *when* `validate` runs, *then* there is no violation.
- **V5**: The same setup with an edited marked stub → a `sha256` violation. With an
  edited `1[0-9]-cwf-*` part → a violation.
- **V6**: A project's own unmarked hook, a `README`, and a `.x.XXXXXX` temp file in
  `.githooks/` → no violation (A2).
- **V7**: A marked stub that is a symlink → a violation. A CwF part reached through a
  symlinked `.d` → a violation (A2).
- **V8**: `.githooks/` absent → no violation.
- **V9**: `core.hooksPath` unset, or pointing elsewhere → the check does not run.

**TC-D — dispatcher (`t/cwf-git-hook-dispatch.t`, FR1, NFR4)**
- **D1 order and names**: parts `10-a`, `50-b` and `90-c` run in that order.
  `10-cwf-x~`, `50-repo-default.orig` and `README` are not run and are not printed.
- **D2 bad parts**: a symlinked part, a directory named like a part, and a
  non-executable part are each a named failure. Later parts still run, and the exit
  is 1.
- **D3 input**: each part sees the hook's arguments and the whole of stdin.
- **D4 early exit**: a part that exits without reading more than 64 KiB is followed
  by a part that receives all of it. The dispatcher survives.
- **D5 failure**: a failing part is named with its status, and the exit is 1.
- **D6 hook names**: an unknown name, `proc-receive`, `fsmonitor-watchman`, and each
  push-time hook (`pre-receive`, `update`, `post-receive`, `post-update`,
  `push-to-checkout`) → exit 2, and the name is not echoed (A1).
- **D7 verification**: a CwF part with a wrong hash, with no template entry, and with
  an unreadable manifest, and one with an unparseable manifest → each refused. A
  project part beside it still runs.
- **D8 swap**: a project part in slot `05` rewrites a CwF part in slot `10` → the
  rewritten part is refused (verification happens just before the part runs).
- **D9 empty**: no `.d` directory, and an empty `.d` → exit 0.
- **D10 terminal stdin** (manual, at g-testing-exec): run from an interactive shell,
  the dispatcher returns at once and does not wait for input.

**TC-S — stub (`t/cwf-git-hook-dispatch.t`)**
- **S1**: *Given* a temp repo with `core.hooksPath=.githooks`, the stub at
  `.githooks/post-checkout`, and a probe part, *when* `git checkout` runs, *then* the
  probe ran with git's three arguments.

**TC-I — install (`t/cwf-apply-artefacts-hooks.t`, FR2, NFR4, NFR5)**
- **I1 fresh**: no hooks → `core.hooksPath=.githooks`, no previous value recorded.
  Also: `.githooks/` present and the path unset, as in a fresh clone → the path is
  set and reported.
- **I2 move**: an executable `pre-commit` → copied to `50-repo-default`, mode `0700`,
  with the stub at `.githooks/pre-commit`. A commit runs it exactly once, the move is
  reported, and the original is removed only after the re-read.
- **I3 symlinked hook**: its target's content is copied as a regular file, and the
  log names the target.
- **I4 left in place and reported**: a `.sample`, a non-executable hook, and
  `README`.
- **I5 skips** (nothing changes, the helper still exits 0, and the warning names the
  hook): a dangling link; a link to a FIFO; `proc-receive`; `post-receive` (A1); a
  foreign `.githooks/pre-commit`; a differing `50-repo-default`; `.githooks` as a
  symlink; `.githooks/pre-commit.d` as a symlink.
- **I6 paths**: an in-repo `core.hooksPath` → moved. An absolute path to
  `.git/hooks` → inside. A relative path escaping with `..` → outside, warned. A
  global-scope path outside the repo, written to the temp `$HOME/.gitconfig` →
  outside, warned.
- **I7 manager-owned**: a `.husky/` path, and a hook carrying the `pre-commit`
  marker → hooks and config unchanged, CwF parts written, and the warning gives the
  direct-call line.
- **I8 env overrides**: `GIT_CONFIG_PARAMETERS` set, and `GIT_CONFIG_COUNT` set →
  the hooks step is skipped and the variable named (A3).
- **I9 worktree scope**: `extensions.worktreeConfig` with a worktree-scope
  `core.hooksPath` → phase 6 does not run, and the originals are in place and still
  run.
- **I10 tracked original**: an original that is tracked is kept and reported.
- **I11 `$0`**: a hook mentioning `$0` is moved, and warned about.
- **I12 upkeep**: an older marked stub is rewritten, and a stale `1[0-9]-cwf-*` part
  is removed and logged.
- **I13 source gate**: a template that fails its recorded hash → the step refuses and
  writes nothing.
- **I14 modes**: under `umask 022`, `.githooks/` and each `.d` are `0700`, a stub and
  a CwF part are `0500`, and `50-repo-default` is `0700`.
- **I15 previous path**: `cwf.previousHooksPath` is recorded once. A second install,
  after the path has become `.githooks`, leaves it unchanged.
- **I16 re-runs and failures**:
  - a second run → "already up to date";
  - `--dry-run` → no change;
  - a pre-created `.git/config.lock` makes the config write fail → `$EXIT_PATH`, and
    the originals are still in place and still run;
  - a run interrupted after part of phase 4 (simulated by pre-writing some targets),
    then re-run → converges;
  - run from a linked worktree → the same result as from the main one.

### Non-Functional Test Cases
- **Security (NFR4)**: V3, V5, V7, D1, D2, D6, D7, D8, I5, I13 and I14.
- **Reliability (NFR5)**: I2 (removal after the re-read), I9 and I16's lock case.
- **Usability (NFR2)**: every skip and warning in I5–I11 names the hook or variable
  and the repair.
- **Performance (NFR1)**: not measured. D1 shows each part runs once.

## Test Environment
### Setup Requirements
- Temp repos from `CWFTest::Fixtures::create_git_repo`.
- Every test that runs git sets `HOME` and `XDG_CONFIG_HOME` to its temp directory,
  sets `GIT_CONFIG_NOSYSTEM=1`, and clears `GIT_CONFIG_*`, all through `local %ENV`.
  I8 then sets its own variables deliberately.
- The dispatcher tests copy the dispatcher, `.cwf/lib`, and a fixture
  `script-hashes.json` into the temp repo.
- I7's `pre-commit` marker is the exact string confirmed in d Step 1.
- Tests never touch this repository's hooks or git config, or the developer's.

### Automation
- `prove -r t/`, with no inline `PERL5OPT`. Core Perl only. The measured baseline is
  git 2.43.

## Validation Criteria
- [ ] Every TC passes, and each was recorded failing before its code existed.
- [ ] `prove -r t/` has no new failures.
- [ ] `cwf-manage validate` is OK.
- [ ] D10 has been checked by hand.
- [ ] The E5 one-off on this repository:
  - the dispatcher is installed;
  - `cwf.previousHooksPath` holds the old absolute path;
  - a checkout runs the probe;
  - the probe and its stub are then removed.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned TC passes, plus six added in review: TC-V10, TC-D11, TC-S2, TC-I17,
TC-I18 and TC-NO-GRANT. TC-I8 was rewritten in g- when A3 was narrowed. TC-D10 and E5
were run by hand. Results are in g-.

## Lessons Learned
See `j-retrospective.md`.
