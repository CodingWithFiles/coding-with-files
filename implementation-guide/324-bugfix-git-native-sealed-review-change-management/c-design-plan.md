# Git-native sealed review change management - Design
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2
- **Review Anchor**: aaff504e906280ec2d1052727f4805bc3db20f87
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Define architecture and design decisions for Git-native sealed review change management.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Architecture Choice
- **Decision**: a **seal** is a git commit on the task branch. Its parent is the
  reviewed end; its own diff is that round's output and nothing else (a waiver's diff
  is empty). Its message carries four `CwF-*` trailers. Coverage is the chain of seals
  read from history; closure is "no work under review differs from the chain's tip".
  One small module (`CWF::Seal`) reads and writes seals; everything that inferred
  windows, ends, dispositions and owner records from file contents goes.
- **Rationale**: git already gives order (ancestry), integrity (the tree hash),
  attribution (signing) and history after the squash (the checkpoints branch). Using
  them deletes the code that re-derived each (b- Background: 16,799 lines in scope).
- **Alternatives rejected**: *git notes* on reviewed commits — notes are not part of
  the branch, are not carried to the checkpoints branch by `git log`, and are rewritten
  separately from the commits they annotate. *A side ref* holding seals outside HEAD's
  ancestry — needs its own preservation path at the squash and its own ancestry checks,
  and `git log` on the branch no longer shows coverage (b- FR10). Commits on the branch
  lose to neither on rewrite: an amend or scrub breaks all three.
- **Trade-offs**: Simple and Efficient gain heavily; Correct holds (order and coverage
  become facts git checks rather than rules CwF infers). Useful loses a little: in-flight
  phases need one owner waiver (b- FR8), and a history scrub that rewrites commits
  invalidates seals after it, so the owner waives once after a scrub (D7).

### Existing code (from a-)
- `TaskState.pm` `latest_end` and helpers (cluster G): **goes**. `previous_round`
  **changes**: it returns the run directory of the previous phase's newest passing
  review seal (the round directory its diff adds), found through `CWF::Seal`.
- `TaskState.pm` `waiver_cover`, `record_deleted_text` (L), masking (H, except what the
  v2.1→v2.2 migration needs), the closure gate (J, except `finding_resolution_refusal`),
  its refusal text (O), off-record evidence (P), disposition records (Q, Q'),
  `anchor_get`/`anchor_set`, `review_block_set`, `_wf_named_keys`,
  `review_runs_unaccounted`: **go**. `baseline_get` and its section reader **stay**
  (D9). Trade-off: removes ~3,500 lines; the migration keeps its own readers.
- `security-review-changeset`: **changes**. Anchor steps 0–3 and the disposition and
  window-record readers go; its window start is `CWF::Seal::tip` of the phase's chain.
  It refuses uncommitted work under review and writes its end sha into the artefact.
  `--probe` stays as closure's emptiness question, measured from the tip. Exclusion
  rules stay, read from the tip's commit (D1).
- `cwf-record-code-review-disposition` and `CWF::OwnerDialog`: **go**. The waiver is
  `cwf-seal waive`; the over-cap halt needs no record (the range simply has no seal).
  Trade-off: drops the transcript-verified dialog (b- Trade-offs, accepted there).
- `cwf-checkpoint-commit`: **changes**. `closure_refusal` → `CWF::Seal::closure`;
  `privacy_fix`'s waiver-cover branch goes; `record_review_anchor` goes.
- `review-report-preserve`: **changes**. Stops writing the `## Review:` block and
  reading the reviewers-launched line; writes the round file as lens lines and `limit`
  only (no `start`, `end`, `head`, `ignored`, `digest`, body hashes); then seals (D3).
  Re-running it on a preserved round with no seal regenerates the round file from the
  capture record and the preserved copies, refusing on disagreement, then seals; it
  never re-stages an existing round file as it stands. The masked plan identity goes
  (run marker `masked`/`end`/`head` in `ReportPreserve.pm`, the `masked-absent`
  refusal); `rev` stays.
- `plan-round-resolve`: **changes** for v2.2: previous-round key and lens states come
  from the chain. Its v2.1 path and readers (`plan_review_header_get`,
  `plan_review_states_get`, `reviewers_launched_get`) stay for v2.1 tasks.
- Docs: `security-review.md`, `checkpoint-commit.md`, `plan-review.md`, the glossary,
  `.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md`: **change** (FR11 map below).
- `.cwf/security/script-hashes.json`: **changes** in the same commit as each addition
  or deletion (`.cwf/docs/conventions/hash-updates.md`).
- Tests: tests of retired code are deleted with it; D10 names the rest.

### Found, not named by a-
- `.cwf/scripts/command-helpers/cwf-record-reviewers` and the reviewers-launched line:
  **go** (b- FR2). 184 lines.
- `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence`: **goes** with P.
- `.cwf/scripts/command-helpers/cwf-set-status`,
  `.cwf/scripts/command-helpers/workflow-manager.d/control`,
  `.cwf/scripts/command-helpers/status-aggregator-v2.1`,
  `.cwf/lib/CWF/Validate/Workflow.pm`, `.cwf/scripts/command-helpers/cwf-history-scrub`,
  `.cwf/lib/CWF/Privacy.pm`, `.cwf/lib/CWF/ArtefactHelpers.pm`,
  `.cwf/scripts/command-helpers/checkpoints-branch-manager`: **change**, each dropping its
  disposition, anchor or closure-gate call (consumer table below).
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm`: **changes**: the owner-route pattern
  also denies `cwf-seal waive`. At the default level this is a convention, not a
  control (D5).

### Technology Stack
- Perl core modules (`docs/conventions/perl.md`); git ≥ 2.34 (ssh signing,
  `verify-commit`, `--no-includes`). No new dependency.

## System Design
### Component Overview
- **`CWF::Seal`** (new lib, budget ~200 lines). Two layers:
  - *Pure*: `parse($commit_record)` (strict on `CwF-*` trailers, others ignored) and
    `tip_of(\@records, $baseline)` → `(sha, $problem)` — the D2 rule over parsed
    records; no git, so most cases test without a repository.
  - *Git*: `records($task_dir, $chain)`, `closure($task_dir, $letter)`,
    `seal_review(...)`, `seal_waiver(...)`, `level()`, `verify($sha)`. Every git call
    goes through `CWF::Common::pinned_git` / `head_commit` (no replace objects, no
    grafts, location variables dropped) and `CWF::Common::capture_git` (its child environment scrubbed by `CWF::IO`),
    with `HOME` from `getpwuid`.
- **`cwf-seal`** (new helper, thin CLI, ~50 lines): `work <num> <letter> [--add=<path>]
  --co-developed-by=<v>` commits tracked edits to the phase's work under review;
  `waive <num> <letter> --end=<sha>` (owner).
- **Shared with the checkpoint**: the `--co-developed-by` allowlist moves from
  `cwf-checkpoint-commit` into a lib; staging is `CWF::ArtefactHelpers::stage`; every
  commit with agent-written content (`work`, `seal_review`) runs the checkpoint's two
  `cwf-privacy-check` calls (`--staged`, `--message=<file>`) first, as
  `cwf-checkpoint-commit` does for installs without hooks.
- **Producer** (`security-review-changeset`): window = `tip..HEAD`, filtered by chain
  paths (D1), then the exclusions read at the tip.
- **Preserve** (`review-report-preserve`): writes reports and round file, then seals.
- **Closure** (`cwf-checkpoint-commit`, `cwf-set-status`; the squash in
  `checkpoints-branch-manager` for the exec chain): `CWF::Seal::closure`.

### Data Flow
1. Agent finishes the phase's work; `cwf-seal work` commits it (HEAD = End).
2. Producer: `tip = Seal::tip(chain)`; refuses when `paths_differing_from_head` finds
   work under review uncommitted; writes the `tip..HEAD` changeset and its end sha;
   over-cap exits 2 as today (no record written).
3. Reviewers run; capture hooks write reports to scratch (unchanged).
4. Preserve copies reports and writes the round file, then `seal_review`: refuses unless
   HEAD equals the artefact's end sha; stages the round directory; runs the privacy
   check; commits only it (`git commit --only -- <round dir>`), parent End, D3
   trailers, `-S` when required. On failure it prints the cause and the route: re-run
   preserve; a privacy refusal routes to discard-and-redo (`cwf-review-round-discard`),
   as the glossary's privacy step says, since a preserved report is never rewritten.
5. Author responses and flags edit files inside the round directory: round output,
   never work under review; committed at the checkpoint.
6. Fix round: back to 1; its window starts at the new tip.
7. Closure: signing preflight (D6) → `tip` (D2; for the exec chain, plan-chain
   closure first, D9) → tip's findings resolved (D8) → `security-review-changeset --probe` from the tip,
   counting work under review in the tree about to be committed; 0 → close. The status
   write and commit follow the decision (today's order, kept).
8. A refused closure prints its cause and one route: run a review round, or
   `! .cwf/scripts/command-helpers/cwf-seal waive <num> <letter> --end=<HEAD>`.
9. Owner runs `waive`: signing preflight; prints start (the tip), the baseline's
   subject, end, commit count and changed paths; writes the seal with
   `git commit-tree <end>^{tree} -p <end>` (`-S` when required), then
   `git -c core.hooksPath=/dev/null update-ref HEAD <new> <end>`, which refuses if
   HEAD ≠ `--end`. No index, worktree, filter or hook is touched.

### Decisions
- **D1 — Chains and paths.** Plan chain: letters b–e; work under review =
  `<task>/[a-e]-*.md`. Exec chain: f, g; work under review = every tracked path outside
  the task directory, plus task-directory files that are neither phase files
  (`[a-j]-*.md`) nor round output (`plan-reviews/`, `changeset-reviews/` under the task
  directory), and not `BACKLOG.md` (owner's decision, round 3: a `backlog` flag edits
  it after the round; this amends b- FR3's set; `backlog_differs` and
  `backlog_flagged_uids` go). Exclusion settings and the task-directory prefix are read from the tip's
  commit; a change to them in `tip..HEAD` is work under review. Trade-off: phase-file
  prose of f–j is unreviewed (owner's decision, b- FR3); path tests only.
- **D2 — Tip rule** (pure). A seal passes when its `CwF-*` trailers parse, its parent
  equals `CwF-End` and is an ancestor of HEAD, its own diff touches only its round
  directory (review) or nothing (waiver), a review's round file names a state for every
  declared lens with none `error` or missing (D8), and it verifies at the current level
  (D6). Pass state depends only on the seal's own commit and the level. The tip is the
  newest passing seal whose `CwF-Start` walk, through passing seals' own commits,
  reaches the baseline; else the baseline. One rule for producer, closure and `waive`:
  commits behind a broken seal fall inside the next window, so the ordinary probe
  refusal covers a gap and either route closes it. Seals off the walk are superseded.
  Trade-off: "later governs" by construction; no overlap or gap rule.
- **D3 — Seal format.** Subject `Task <num>: <letter> <kind> seal`, trailers:
  ```
  CwF-Seal: review | waiver
  CwF-Phase: <letter>
  CwF-Start: <40-hex sha of previous tip or baseline>
  CwF-End: <40-hex sha, = parent>
  ```
  A review's run key is the name of the one round directory its diff adds (a diff
  adding none, or more than one, fails the seal). An unknown or repeated `CwF-*`
  trailer fails the seal; other trailers (hooks, templates) are ignored. The chain
  follows from the phase letter. The tree is the digest; there is no other digest.
  Review seals commit as `cwf-checkpoint-commit` does: hooks live, plus the explicit
  privacy check for installs without hooks. Only the waiver turns hooks off (D5); it
  carries only code-written text, so it needs no privacy check.
- **D4 — Closure.** For b–g: preflight (D6); unresolved findings on the tip → `finding_resolution_refusal`; probe
  count > 0 → "work changed since the last review or waiver", both routes. a- and j-
  have no chain; the squash calls `closure` for the exec chain (b- FR4). Round limit
  (b- FR9a): `_round_count` counts every review seal of the phase, passing or not,
  since the chain's newest waiver seal; `third_round_refusal`, `at_limit` and their
  callers (producer, `plan-mechanical-check`, `workflow-manager.d/control`) stay. At
  the limit the owner's route is a waiver. The owner round record, its Re-review kind
  and discarded-round counting go.
- **D5 — Waiver.** `cwf-seal waive` is meant for the owner's terminal; TrustFiles
  denies it to the agent's shell, and no skill names it except as the printed route.
  At the default level that is a convention: the agent could write the same commit
  with plain git (b- FR7e). At the required level a waiver needs the owner's key, but
  the owner signs through in-repo code the agent can edit, so the guarantee holds only
  while `cwf-seal` and `.cwf/lib/CWF/` are unchanged since the tip; the FR7e docs give
  the owner the plain-git check (`git -c core.fsmonitor= diff --no-ext-diff --quiet
  <tip> <end> -- .cwf/scripts/command-helpers/cwf-seal .cwf/lib/CWF/`). No in-code
  refusal: the code under suspicion would run it. It never reads old records
  (b- FR8): Start = the tip (D2), End = `--end`. It writes by `commit-tree` and
  `update-ref` with `core.hooksPath=/dev/null` (Data Flow 9), so it runs no filter, hook
  (`reference-transaction` included), fsmonitor or pager. It prints the baseline
  commit's subject, so a moved baseline is visible to the owner.
- **D6 — Signing.** `level()` reads `cwf.reviewSigning` (`required` or unset) from
  system then global scope (`--no-includes`), global winning. When required:
  - closure and `waive` first check that global config names a signing key and
    `gpg.ssh.allowedSignersFile` (or the gpg equivalent); a missing one refuses, naming
    the key to set;
  - any repo-local or worktree `gpg.*`, `user.signingkey`, `cwf.reviewsigning`,
    `commit.gpgsign`, `include.*` or `includeIf.*` refuses, naming it, before any git
    call that would read signing settings — in `level()`/`verify()`, so every caller
    (producer, closure, waive) checks first;
  - seals are written with `-S`; `verify($sha)` runs `git verify-commit`; non-zero fails
    the seal (D2).
  When unset, seals are written with `-c commit.gpgSign=false` and nothing verifies, so
  a per-repo signing identity is harmless. Assumption: the sandbox denies the agent
  writes to the global config and the allowed-signers file (b- FR7b; g- checks it).
  Residual risk, stated in the FR7e docs: review seals are signed in the agent's
  session, so at the required level a signature on a review proves the user's presence,
  not that a captured review ran.
- **D7 — Old records and rewrites.** Nothing reads old window records, dispositions or
  owner records for coverage. A phase with only old records has tip = baseline and
  closes through one waiver. A scrub or amend that rewrites a seal's ends fails it (D2);
  the same routes apply; the tip rule (D2) puts the rewritten range in the next window.
- **D8 — FR2 check.** From the seal's own commit: the round file names a state for
  every lens in `expected_lenses($letter)` (`%PHASE_LENS_OVERRIDE`, kept); none is
  `error` or missing; each `findings` lens has its report in the seal's diff. An empty or
  unknown declared set refuses. Finding resolution (D4) is judged for the tip only:
  `finding_resolution_refusal` takes the tip seal's round directory, reads its round
  file and reports from the seal's commit, and only its resolutions from the working
  tree (they are committed at the checkpoint); an
  unreadable round file or resolutions file refuses; its owner-record branch goes.
  A tip that is a waiver has nothing to resolve.
- **D9 — Baseline.** `baseline_get` reads a-'s `**Baseline Commit**`. Exec closure
  also runs `closure` for the plan chain. a- is committed after its own baseline and
  is plan work under review, so a moved line or an a- re-created by a rebase leaves the
  plan range non-empty: it needs a review or the owner's waiver, signed at the required
  level; at the default level forging it is the FR7e residual. The first-added
  cross-check is superseded and dropped.
- **D10 — Tests.** New `t/seal.t`: pure tip cases (chain, overlap, gap, superseded,
  rewrite, unknown `CwF-*` trailer, foreign trailer ignored) and git cases (replace ref
  ignored, moved baseline refused, rebase below a re-added a- refuses exec closure,
  rewritten middle seal then one waiver closes, repo-local clean filter not run by
  `waive`, privacy finding refuses `seal_review`, signing with an ssh test key,
  repo-local refusal, environment override ignored, missing global key refused, end
  mismatch refused, seal retry, unflagged finding on the tip refuses, missing
  resolutions file refuses, round limit counted since the newest waiver with one
  failing seal, planted `reference-transaction` hook not run by `waive`, all plan
  seals rewritten and a- re-added after a later baseline refuses exec closure,
  post-seal edit to the round file's counts ignored, preserve re-run regenerates a
  tampered round file or refuses, `BACKLOG.md` edit does not reopen the exec range). New `t/seal-closure.t`: b- FR3 a–f, FR4, FR5, FR8 fixture. Deleted with their
  code: `t/latest-end.t`, `t/waiver-cover.t`, `t/owner-dialog.t`,
  `t/cwf-record-code-review-disposition.t`, `t/checkpoint-anchor.t`,
  `t/review-runs-unaccounted.t`; edited: `t/closure-gate.t`,
  `t/security-review-changeset.t`, `t/task-state.t`, `t/status-aggregator-walker.t`,
  `t/workflow-manager-control.t`, `t/history-scrub.t`, `t/fence-convergence.t`,
  `t/review-report-preserve.t`, `t/plan-round-resolve.t`. d- lists each edit.

## Interface Design
### Commands
- `cwf-seal work <num> <letter> --co-developed-by=<v> [--add=<path>]...` — commit tracked edits to work
  under review (and named new files); exit 0 with the commit sha, 1 on refusal.
- `cwf-seal waive <num> <letter> --end=<sha>` — owner; prints the range; exit 0 with
  the seal sha; 1 if HEAD ≠ end or the level cannot be met.
- `security-review-changeset` — unchanged flags; new refusal `uncommitted` (exit 1);
  the artefact's context block gains `# end <sha>`.
- Inspecting a chain: `git log --grep='^CwF-Seal:'` (no new command).

### Data Models
- Seal = commit + D3 trailers.
- Round file: lens lines and `limit`; reports and resolutions unchanged.
- Git config key `cwf.reviewSigning` (`required` | unset), system or global scope.

### FR11 — glossary map
| Term | Answer |
|---|---|
| seal (new) | define: D3 |
| review anchor | retire (tip replaces it) |
| review window | redefine: a seal's range |
| mark, review end, disposition coverage | retire (the chain replaces them) |
| code-review waiver | redefine: a waiver seal |
| owner route | redefine: `cwf-seal waive`; a convention at the default level |
| over-cap halt | redefine: the producer stops; nothing recorded |
| halt discharge, supersession, waived, disposition-unverified | retire |
| off-record evidence marker | retire |
| reviewers launched | redefine: preserve's `--expect` roster in the round file; no phase-file line |
| round record | redefine: lens lines and limit only |
| run key, preserved report, privacy step, round limit, flag, finding, at the limit, agent close | keep |
| closure waiver (migration), migrated-rounds record | keep (migration only) |
| `refuse-on-states` tokens `deferred`, `waived` | retire |

### FR11 — consumers of replaced records
| Consumer | Answer |
|---|---|
| closure (`cwf-checkpoint-commit`, `cwf-set-status`) | change → `Seal::closure` |
| next-window anchor (producer steps 0–3, `anchor_get/set`) | drop → `Seal::tip` |
| verdict summaries between phases (`previous_round`, v2.2 `plan-round-resolve`) | change → from the chain |
| v2.1 `plan-round-resolve` readers | keep (v2.1 tasks) |
| declared lens set (`%PHASE_LENS_OVERRIDE`) | keep |
| `workflow-manager.d/control` | keep finding/limit calls; owner text names `cwf-seal waive` |
| status walk `code_review` field, disposition lines | drop; round lines kept |
| `cwf-manage validate` agent-close check | keep |
| `checkpoints-branch-manager` | drop `review_runs_unaccounted`; add the exec-chain closure |
| `cwf-history-scrub`, `Privacy.pm` disposition and off-record reseal | drop |
| v2.1→v2.2 migration readers | keep |
| `migrate-v2.1-to-v2.2` `closure_refusal` call | drop that check; its readers stay |
| `closure_refusal_explain` (`plan-mechanical-check`, producer) | drop; round-limit wording moves beside `third_round_refusal` |
| `owner_round_record`, Re-review kind, discarded-round counting | drop (D4) |
| `cwf-review-round-discard` | change: deletes the unsealed round directory; its discarded-rounds record goes |
| masked identity (`plan-mechanical-check` L244–261, `ReportPreserve.pm` marker, preserve `masked-absent`, `probe_measure` masked compare) | drop; `rev` kept |
| `probe_measure` `backlog_differs`, `backlog_flagged_uids` | drop (D1) |

## Constraints
- Line budget (b- NFR3): `CWF::Seal` + `cwf-seal` ≈ 250 added; deletions estimated at
  4,000+ across TaskState clusters G, H (part), J, L, O, P, Q, Q', the round file's
  window fields, the producer's anchor code, the disposition recorder, OwnerDialog,
  `cwf-record-reviewers` and `cwf-mark-off-record-evidence`.
- Bootstrapping: b–e of this task closed under the old code; f- and g- close under the
  new code once it lands, so this task's exec chain is all new seals. Its plan chain
  has no seals, so exec closure (D9) needs one owner plan waiver from the baseline
  (b- FR8), taken at g-.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one module and its
  callers
- [x] **Risk**: Are there high-risk components that need isolation? The closure path
- [ ] **Independence**: Can parts be worked on separately? Deletion follows the module

One signal; no subtasks.

## Validation
- [ ] Design review completed
- [ ] Integration points verified (consumer table)

## Review: design

Run key: `781076106d8d-1797232803`

### Improvements Review

**State**: findings

Summary: the probe's special case for backlog-flag entries is unplanned, so a clean exec round with a backlog flag still refuses closure; review seals disable hooks for a reason only the waiver had; the masked plan identity's producers are not marked for removal; the round count should stay in one shared function

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/design/781076106d8d-1797232803/improvements.md`

### Misalignment Review

**State**: findings

Summary: the design moves the round-limit count into the changeset producer, leaving the mechanical check and workflow control on a shared count that reads records being deleted; the existing round-discard owner tool is unaddressed, and the new seal privacy-failure route edits preserved reports, which the glossary says are never rewritten

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/design/781076106d8d-1797232803/misalignment.md`

### Robustness Review

**State**: findings

Summary: a chain gap has a waiver start rule but none for the review route, so "run a review round" cannot close it — use one tip rule everywhere; round-file states read from the working tree can be edited after the seal; preserve re-seals an existing round file without its old provenance check; round-limit count of failing seals unstated

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/design/781076106d8d-1797232803/robustness.md`

### Security Review

**State**: findings

Summary: the owner-run waiver's update-ref still runs an agent-writable reference-transaction hook outside the sandbox; a plan chain with no passing seal counts as a passing plan tip, so a rebase that moves the baseline past the agent's code still closes exec unreviewed

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/design/781076106d8d-1797232803/security.md`

### Privacy Review

**State**: no findings

Summary: design plan and its changeset name no person, host, account, private service or internal URL; the maintainer's local git version from last round is removed

### Best-Practice Review

**State**: no findings

Summary: design records consequences, alternatives, assumptions and superseded decisions, and labels the default-level waiver as a convention rather than a control; last round's privacy-check gap on seal commits is closed

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 324
**Blockers**: None

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The design was implemented as specified. The only change was the plan-phase waiver, dropped at f- on the owner's decision. D5 is due to be reversed by the backlog entry on verifiable owner answers.

## Lessons Learned
Untracked work counts as work under review. e- TC-27 still says otherwise and is out of date.
