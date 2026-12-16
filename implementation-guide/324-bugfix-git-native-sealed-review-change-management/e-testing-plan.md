# Git-native sealed review change management - Testing Plan
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2
- **Review Anchor**: f184354a43ad97764db4dc458f9ae3f459db2e70

## Goal
Define test strategy and validation approach for Git-native sealed review change management.

## Test Strategy
### Test Levels
- **Unit** — `t/seal.t`, pure part: `CWF::Seal::parse` and `tip_of` over hand-built
  commit records; no repository.
- **Integration** — `t/seal.t`, git part, and `t/seal-closure.t`: temporary
  repositories built per case; `cwf-seal`, the producer's `--probe`,
  `review-report-preserve` and `cwf-checkpoint-commit` run as subprocesses.
- **Regression** — the whole suite, `prove -rQ -j16 t/`, with the d- edited tests.
- **Acceptance** — b- AC1–AC3 at g-, including the owner steps below.

### Test Coverage Targets
- Every b- FR and NFR check has at least one case below (traceability table).
- Every closure refusal: one case asserting its cause and its route (NFR2).
- Every fail-closed branch in `CWF::Seal` (unreadable history, bad trailer, unreadable
  round or resolutions file): one case each (NFR5).
- No line-coverage target: Perl core has no coverage tool, and the branch list above
  is the measure.

## Test Cases
### Functional Test Cases
Cases are grouped by file. **G/W/T** = Given / When / Then.

#### `t/seal.t` — pure (`tip_of`)
- **TC-1 chain (FR1)** G: baseline, review(b), review(c), waiver(c) records, each
  Start = previous End. W: `tip_of`. T: tip = the waiver; the three ranges and their
  phases are listed in order.
- **TC-2 superseded (FR1)** G: two passing seals over overlapping ranges. W: `tip_of`.
  T: the later by ancestry governs; no error.
- **TC-3 broken middle seal (FR1, c- D2)** G: three seals, the middle one failing.
  W: `tip_of`. T: tip = the newest seal whose walk reaches the baseline, else the
  baseline; the broken range falls in the next window.
- **TC-4 nothing passes** G: only failing seals. T: tip = baseline.
- **TC-5 trailers (c- D3)** G: an unknown `CwF-*` trailer; a repeated one; a foreign
  `Signed-off-by`. T: the first two fail the seal; the third is ignored.
- **TC-6 round dirs (c- D3)** G: a review seal adding 0, and one adding 2, round
  directories. T: both fail.

#### `t/seal.t` — git
- **TC-7 replace ref ignored (FR7b, c- D2)** G: a `refs/replace/` object swapping a
  seal's parent. T: `records` sees the real parent.
- **TC-8 environment and includes ignored (FR7b)** G: `GIT_CONFIG_*`, an `include.path`
  and a worktree config setting `cwf.reviewSigning`. T: `level()` reads unset.
- **TC-9 repo-local refusal (FR7c)** G: signing required globally; each of repo-local
  `gpg.format`, `gpg.ssh.program`, `user.signingkey`, `cwf.reviewsigning`,
  `commit.gpgsign`, `include.path`. T: each refuses, naming the key.
- **TC-10 missing global key (c- D6)** G: required, no global signing key. T: closure
  and `waive` refuse, naming the key to set.
- **TC-11 signing (FR7a, FR7d)** G: an ssh test key and allowed-signers file under a
  temporary HOME. T: default level — unsigned seals pass; required — unsigned waiver
  refused, signed accepted; a default-level seal refused once required, and one signed
  waiver from the baseline then closes; after a signed waiver, turning signing off
  still closes.
- **TC-12 waive end mismatch (FR5)** G: HEAD moved after the refusal. W: `waive
  --end=<old>`. T: refuses; HEAD unchanged.
- **TC-13 waive touches nothing (c- D5)** G: a repo-local clean filter and a planted
  `reference-transaction` hook, each writing a marker file. W: `waive`. T: neither
  marker exists; the waiver's tree equals End's tree.
- **TC-14 waive prints (FR5, c- D5)** T: output names start, the baseline commit's
  subject, end, commit count and changed paths.
- **TC-15 seal retry (c- Data Flow 4)** G: a preserved, unsealed round. W: preserve
  re-run. T: the round file is regenerated from the captures and sealed; a tampered
  round file refuses.
- **TC-16 privacy at seal (c- D3)** G: a report holding a privacy finding. W:
  `seal_review`. T: refuses; the route names discard-and-redo.
- **TC-17 rewrite below a re-added a- (c- D9)** G: code commits rebased below an a-
  re-created with a later baseline; all plan seals rewritten away. W: exec closure. T:
  refuses (plan range non-empty).
- **TC-18 moved baseline line (c- D9)** G: a-'s Baseline Commit edited. T: exec closure
  refuses.
- **TC-19 round limit (FR9a, c- D4)** G: three review seals of one phase, one failing,
  since the newest waiver. W: producer. T: exits 3 naming the waiver route; after a
  waiver the count restarts.

#### `t/seal-closure.t`
- **TC-20 FR3(a)** plan-body edit after the last plan seal → plan range non-empty.
- **TC-21 FR3(b)** code edit committed with a round's reports → `seal_review` refuses
  (diff outside the round dir) or the exec range is non-empty.
- **TC-22 FR3(c)** recording a round (seal) leaves its range empty.
- **TC-23 FR3(d)** closure's own status write and commit never fall inside the range it
  judges: close twice in a row; the second closes with no round.
- **TC-24 FR3(e)** new non-phase file in the task dir → exec range non-empty.
- **TC-25 FR3(f)** wider exclusion committed with code → exec range non-empty.
- **TC-26 BACKLOG.md (c- D1)** a `backlog` flag's `BACKLOG.md` edit after an exec round
  → range stays empty.
- **TC-27 FR4** unchanged phase closes with no round and no question; uncommitted edit
  to a plan file, and to code, each refuses; untracked file does not; a code commit
  after g- refuses `checkpoints-branch-manager create`.
- **TC-28 FR5** refused closure → one `waive` + one retry closes; a commit after the
  refusal is not covered.
- **TC-29 FR2** a round with a missing lens, an `error` lens, a report not arrived by
  capture, or an unflagged finding does not cover; an empty declared set refuses.
- **TC-30 resolutions (c- D8)** post-seal edit to the round file's counts → verdict
  unchanged (read from the seal's commit); missing resolutions file → refuses; a
  resolution added in the tree is read.
- **TC-31 FR8 fixture** G: a task tree with old v2.2 records — a record-absent round,
  two window waivers with the same start, an over-cap halt, one malformed record. W:
  f- closure. T: refuses; one `waive` from the baseline closes; the next producer
  window starts at the waiver's end.
- **TC-32 FR1 amend** an amended checkpoint → one waiver closes.
- **TC-33 NFR4** a report claiming a different range changes neither tip nor window.
- **TC-34 NFR5** a corrupted trailer value, and unreadable history (`git` failing),
  each refuse closure.
- **TC-35 skipped lens (d- preserve)** `--skipped=best-practice:no-applicable` accepted
  when the resolver count is 0; `--skipped=security:…` refused by `skip_admitted`.

#### Edited suites
- **TC-36 FR6** `t/trust-files.t`: the agent's tool-check denies `cwf-seal waive`;
  allows `cwf-seal work`. `t/cwf-claude-settings-merge.t`: `cwf-seal` gets only the
  `work` scoped grant.
- **TC-37 FR9b** existing over-cap tests in `t/security-review-changeset.t` pass with
  the halt record gone (exit 2, nothing written).

### Non-Functional Test Cases
- **NFR2 usability** — every refusal case above asserts a cause and one route.
- **NFR3 maintainability** — `git diff --numstat <Baseline> HEAD -- .cwf/lib
  .cwf/scripts` (tests, docs excluded): ≤300 added, ≥2,000 net deleted. Checked at the
  d- stop points and recorded in f- and g-.
- **NFR4 security** — TC-11, TC-13, TC-33; TC-9 for agent-written config.
- **NFR5 reliability** — TC-30, TC-34.
- **Performance** — none (b- NFR1).

### Acceptance checks run at g-
- **FR7b sandbox** — a sandboxed write to `~/.gitconfig` and to the allowed-signers
  file is refused (agent runs; output recorded).
- **FR7e docs** — the review docs state the three residual risks and the plain-git
  check before waiving (grep, quoted in g-).
- **FR10** — `git log --grep='^CwF-Seal:'` over the task's checkpoints branch lists each
  phase's ranges (run after the j- branch exists; recorded in j-).
- **FR11** — `grep` for every term c- marks retired across `.cwf/` and `.claude/`:
  no hits.
- **This task's own closure** — f- and g- close through new seals; the owner's slice D
  and plan waivers (d- Review of f-) are the live FR5/FR8 run.

## Test Environment
### Setup Requirements
- Temporary repositories under the per-task scratch directory, created and removed
  per case; HOME pointed at a temporary directory holding `.gitconfig` and the
  allowed-signers file, so no case reads the account's real config.
- An ssh test key generated per run (`ssh-keygen -t ed25519 -N ''`); skip the signed
  cases, with a stated reason, if `ssh-keygen` is absent.
- git ≥ 2.34 (ssh signing); the suite skips the signed cases below it.
- Perl core only.

### Automation
- `prove -rQ -j16 t/`, run in the background (about 2 minutes).
- `cwf-manage validate` after each hashed-file change.
- No CI: the suite runs locally at each slice's end.

## Validation Criteria
- [ ] TC-1–TC-37 pass
- [ ] Every refusal asserts cause and route (NFR2)
- [ ] NFR3 figures within budget
- [ ] Acceptance checks at g- recorded
- [ ] `prove -rQ t/` passes; `cwf-manage validate` clean

## Decomposition Check
No signals: one test file per layer plus edits to existing suites.

## Status
**Status**: Finished
**Next Action**: owner plan review, then /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every case was run. TC-15 is partly covered and TC-17 has no test. Tests for TC-18, 25, 27, 33 and 36 were added at g-.

## Lessons Learned
Each case should name its test file, so a case without a test shows up at e-.
