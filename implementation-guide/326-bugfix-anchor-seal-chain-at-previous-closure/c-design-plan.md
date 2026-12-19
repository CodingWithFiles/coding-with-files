# Anchor seal chain at previous closure - Design
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Anchor seal chain at previous closure.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `.cwf/lib/CWF/Seal.pm`: changes (D1–D6). `task_context` takes its start from D3, not
  `baseline_get`, and walks the seals once (D3). `closure` takes an `end` option (D1).
  New: `start_of` (D3), `verify_squash` (D2), `seals_judge` (D9), the `start` seal kind
  (D5). `bookkeeping_offenders` loses its Baseline Commit check and the "a moved
  baseline" problem text (D7). `waive_line` gains the `start` form (D5).
- `cwf-seal`: changes (D5): `waive <num> start --start=<sha> --end=<sha>`.
- `cwf-checkpoint-commit`, `cwf-set-status`: stay; they call `closure`. A start refusal
  reaches them as `($cause, $route)` (D3).
- `.cwf/scripts/command-helpers/workflow-manager.d/control`: stays (calls
  `tip(task_context(...))`; a start refusal is reported as its error).
- `checkpoints-branch-manager`: changes (D6): `verify [<num>]`.
- `security-review-changeset`: changes (D7, D9). `owns_round` decides by `seals_judge`,
  not the working-tree header; a v2.2 task never reaches the line/merge-base steps 1–3
  (a phase with no chain refuses instead); the withheld count reads `ctx->{baseline}`.
- `CWF::TaskState`: changes (D7, D9). `record_in_git` reads `ctx->{baseline}`;
  `resolves_findings` and `_round_count` decide v2.2 by `seals_judge`.
- `cwf-active-hours`: stays on the line (D7).
- Found here, not named in a-:
  - `alignment-resolve` `resolve_anchor` and `CWF::Upstream::_gate`: change to
    `ctx->{baseline}` from `Seal::task_context` when `seals_judge` holds; no second
    derivation (D7).
  - `.cwf/scripts/command-helpers/task-workflow.d/delete`: stays on the line (D7).
  - `CWF::PhaseSetHistory`: changes (D4).
  - `CWF::ToolCheck::Plugin::TrustFiles`: the deny message names the `start` form too
    (the guard regex already matches it).
  - `t/lib/CWFTest/Fixtures.pm`: changes (D8).
  - Docs: the glossary (FR9a); `.cwf/docs/skills/security-review.md` (the window's start,
    the Upstream gate's input, the waiver's printed range, and a new "Where a task's
    chain starts" subsection holding the adopter costs and residuals named below).
  - `.cwf/security/script-hashes.json`: refreshed for every hashed file touched.

### Architecture Choice
- **Decision**: keep everything in `CWF::Seal`. `closure` judges a chain at HEAD with
  the working tree, or at any commit with `end => $sha` (D1). The start is derived from
  history (D3) and recorded only in `CwF-Start` trailers (FR5a). A squash commit is
  verified by `closure(..., end => <checkpoints tip>)` (D2). The owner's confirmation is
  an explicit seal kind, `CwF-Seal: start` (D5). One predicate, `seals_judge`, decides
  whether seals judge a task at all (D9).
- **Rationale**: the spike (Task 326 scratch, `spike-closure.pl`) showed the seal
  functions already work commit to commit except where they read HEAD and the working
  tree; an `end` option is the smallest change that gives FR7's single judgement.
- **Trade-offs**: Correct over Simple, moderately: roughly 150–200 production lines
  (D1–D9), for a start no edit can move. Simple over Efficient: the top-level candidate
  is re-derived from history at every check rather than cached. Reversibility: D3 is one
  function.
- **Rejected**:
  - A separate `closes_at` beside `closure`: two functions sharing the tip, diff and
    mask logic (c- round 1).
  - A new module (`CWF::Closure`): it would share every private helper of `Seal.pm`.
  - A new trailer or file for the start: duplicates `CwF-Start` and leaves every
    existing squash commit unverifiable (b- round 3).
  - A waiver with `CwF-Phase: a` as the confirmation: a reader could not tell its
    meaning from the trailer. Both options change only `Seal.pm`'s parser, so the
    explicit kind costs nothing more.

### D1 — `closure` at HEAD or at a commit
- `records($ctx, $chain, $level, $end)`: `$end` defaults to `HEAD`.
- `closure($task, $letter, %o)`:
  - **at HEAD** (no `end`): unchanged (FR8): chain tip, the round-limit and finding
    checks (they read the working-tree phase files), the work-after-tip check against
    the working tree and index, the untracked-file check, the j masked-line rule.
  - **at a commit** (`end => $sha`): the chain tip over `start..$sha`; work after the
    tip as `git diff tip $sha` with the same pathspecs; the j masked-line rule on blobs
    at the tip and at `$sha`. The round-limit and finding checks and the untracked check
    are **not** run: they read working-tree files that describe the current task, not a
    past one. That is safe because every round's record is verified from its seal commit
    (`_round_problem` reads the round file from git), and the squash gate already ran
    the finding checks at HEAD before that task's squash. FR7's agreement is about the
    start and the chain; the finding layer is a HEAD-only addition, stated here.
- The context for a past commit is built by one named constructor,
  `task_context_at($root, $rel, $sha, $start)`: task directory and version from the tree
  and blobs at `$sha`, the given start, no candidate and no `verify_squash`, so FR6's
  no-recursion rule is structural. `closure` accepts `ctx => $ctx` only with
  `end => $sha` (it dies on `ctx` without `end`, so HEAD is never judged from a
  caller-chosen start; tested), and then skips `seals_judge` and `detect_format`, which
  read the working tree. Only `verify_squash` builds such a context.

### D2 — verifying a squash commit (FR4a, FR6, FR13)
- **The mark (FR4a)**: a commit is a squash candidate when its subject (tested in Perl
  on `%s`, never `--grep`) starts `Task `. A candidate must (1) match
  `^Task (<TASK_NUM_RE>): \S`, (2) have one parent, (3) carry no `CwF-Seal` trailer, and
  (4) add that task's directory (`implementation-guide/<num>-<type>-<slug>`, parsed with
  `CWF::TaskPath::parse_dirname`) — else it refuses as "looks like a squash commit but
  is not one" with the failed condition. A seal or `cwf-seal work` commit fails (3); a
  later checkpoint commit fails (4); a commit not starting `Task ` is not a candidate.
- **Branched before the squash**: the predecessor's a- checkpoint commit passes (1)–(4).
  Verification then refuses at step 3 below with "the newest squash candidate's tree
  differs from its checkpoints branch: was this task branched before the previous task
  was squashed?".
- `verify_squash($root, $sha)` returns `()` or a cause:
  1. the mark, as above;
  2. exactly one local branch `refs/heads/<type>/<num>-<slug>-checkpoints`, found with
     `CWF::TaskPath::parse_branch` on the name less `-checkpoints`, number compared
     exactly; none or several refuse;
  3. `S^{tree}` equals the branch tip's tree;
  4. exactly one task directory for `<num>` in that tree (top-level only, FR4);
  5. the branch's recorded start equals `S^`: its seals are read over `S^..<tip>` (not
     through `origin`, which reads HEAD's history), and `start_of`'s rules 1 and 2
     (chains agree, `start` seal precedence, passing seals only) apply to them with no
     candidate step; a branch made before seals has none and refuses;
  6. `closure('j', squash => 1, ctx => task_context_at($root, $rel, <tip>, S^),
     end => <tip>)`, at the configured signing level (NFR4).
- **Trunk styles (FR13)**, documented under "Where a task's chain starts":
  - fast-forward (CwF's route): verifies;
  - host squash-and-merge: the parent and usually the subject differ, so step 5 (or 1)
    refuses; FR11/FR12 apply, once per task;
  - merge commit: two parents, so it is either malformed (refuses) or not a candidate
    (reviewed in the next task's first range).
  - fresh clone: checkpoints branches exist only under `refs/remotes`; step 2 reads
    local branches only (a remote ref is no more trusted), so the first task after a
    clone needs FR12 or a local branch made by the owner.

### D3 — the start (FR1–FR5b, FR11)
- **First commit (FR3)**: `CWF::PhaseSetHistory::origin` (D4). When `origin` is the
  repository's root commit it has no parent: the walk below has no lower bound, there is
  no candidate (refusal `no-squash`), and a confirmation (D5) may name `origin` itself,
  its route naming the root commit's content as unreviewed.
- **One read, one judgement**: `task_context` reads every seal over `origin^..HEAD` once,
  trailers only (`git log` + `parse`). It judges (`records`: round file, signing) only
  the chain the caller asks for, plus the seals the start depends on: each chain's
  oldest seal and the newest `start` seal. `tip` uses the judged list.
- **Recorded start**: from **passing** seals only (at the configured level): the newest
  passing `start` seal if any (D5), else each chain's oldest seal if it passes. A failing
  oldest seal counts as no record, so rule 4 runs; an unsigned seal cannot set the start
  under required signing. Raising the level mid-task re-derives the start; if the
  evidence has gone, the task refuses and takes D5.
- **Candidate start**, derived only when rule 4 needs it:
  - top-level: walk first parents from `origin^`, testing each subject in Perl; the first
    candidate (D2 mark) is it; a malformed candidate refuses; none → `no-squash`. Only
    history is read, so a pruned branch changes nothing.
  - subtask (`CWF::TaskPath::get_parent` on the number, the parent's directory from the
    origin path): the newest passing seal of either parent chain reachable from
    `origin`; none → the parent's start, `start_of(parent)`.
- **`start_of($ctx)`** returns the start or dies with the existing
  `CWF::TaskState::Refusal` (no new class), which gains a `route` field and accessor and
  whose `""` overload appends the route. Kind `start` for every refusal below (D5 may
  confirm past it), kind `format` for D9's; callers test `kind`, never the text. A git
  failure dies as a plain string:
  1. both chains' recorded starts differ → refuse;
  2. a `start` seal is the record: it passes (above), its start is an ancestor of
     `origin` and, for a top-level task with a candidate, an ancestor of or equal to the
     candidate, so a confirmation only widens; else refuse. A subtask's confirmation is
     bounded only by `origin`: a narrowing there leaves the parent's own range, which the
     parent's next seal reviews (the subtask is fast-forwarded into it), so no work goes
     unreviewed;
  3. a top-level recorded start must equal the candidate (FR5b: a pre-change task with a
     moved line fails here); a subtask's recorded start must be `start_of(parent)` or a
     passing seal lying on the parent's `CwF-Start` walk from that start (membership by
     the walk, since a waiver carries no task identity); else refuse;
  4. no recorded start → the candidate; for a top-level task `verify_squash` must pass,
     else refuse with its cause; never an older candidate.
- **Callers**: `closure` traps a `Refusal` and returns `($refusal->message,
  $refusal->route)`, the route being `waive_line($num, 'start', ...)` for kind `start`;
  `control` traps it around both `round_family` and `resolves_findings` and prints
  `ask-user`; `cwf-seal` and the producer print it. A plain die stays a die. Callers that
  need only one chain's records (`TaskState::_round_count`) use
  `task_context(..., start => 0)`, so a start refusal never surfaces as "rounds
  uncountable" and round counting does not pay for derivation; any other caller that
  stringifies the refusal still carries the route.
- **Ancestry is strict**: "ancestor of `origin`" means a proper ancestor
  (`merge-base --is-ancestor` plus `≠ origin`); `origin` itself is allowed only when it
  is the root commit (above).
- **When a seal is written**, its `CwF-Start` is the current tip, as today; for the
  first seal that is `start_of` (FR5a). The second chain's first seal starts from the
  same recorded start (rule 1).
- **Known residual**: a pre-change task's squash candidate was never verified; rule 3
  only checks equality. In this repository that is Task 326 alone; g- verifies Task
  325's squash by hand (AC7). Stated in "Where a task's chain starts".

### D4 — `CWF::PhaseSetHistory` made reusable
- Export `origin($git_root, $base_rel, $task_rel)` → `{commit, parent, path, paths}`:
  `_replay`'s origin map and `_take_gone`, plus every path the carrier had (renames).
- Export `first_v22($git_root, $origin)`: `_first_raise` generalised to walk the
  carrier's rename-followed paths from `origin`, so a rename plus a header edit cannot
  hide a 2.2 history; `_migration_commit_why` calls it with unchanged behaviour.
- f- times `origin` on this repository before wiring it in; if one call exceeds NFR1's
  allowance, f- adds a task-path filter to `_replay` (same parser) before going on.

### D5 — the owner's start confirmation (FR12)
- `cwf-seal waive <num> start --start=<sha> --end=<HEAD>` writes a seal with
  `CwF-Seal: start`, `CwF-Phase: a`, `CwF-Start: <sha>`, `CwF-End: <HEAD>`, no file
  changes. `parse` accepts `start` (kind) only with phase `a`; `records` admits a
  `start` seal into both chains' walks (FR12 e).
- Extends `CWF::Seal::seal_waiver` and `_message`, no second writer: the existing
  `$SHA` check on `--end`, the HEAD == `--end` check and the printed range are reused;
  `--start` gets the same `$SHA` check before any git call and must name a commit. The
  `start` form builds its context with `task_context($task, start => 0)` (no
  derivation), then calls `start_of` itself to confirm it refuses.
- The printed route proposes the candidate, or `origin^` when there is none, so the
  confirmed start equals the next squash's parent and the successor task verifies. A
  wider start, or a root-commit task (its squash has no parent, so it fails mark
  condition 2), leaves the next task needing its own confirmation; stated under "Where a
  task's chain starts".
- Accepted only when `start_of` dies with a `Refusal` of kind `start` (never a plain git
  failure, never kind `format`),
  `<sha>` is an ancestor of `origin` (and of the candidate when one exists), and the
  signing level is met (`_sign`). Accepted with seals already present: the `start` seal
  becomes the record and the walk stops at it, so earlier seals are superseded and the
  printed range (`<sha>..HEAD`) is what the owner waives. This is the route for every
  refusal in D3, including `disagree` and a pre-change mismatch.
- Owner-only: it runs under the existing `TrustFiles` guard (`cwf-seal\s+waive`,
  matched anywhere in the command), which refuses the agent (FR12 f); the deny message
  names the form. The guard is a hook: detection, not prevention, at the default level.

### D6 — verify on request (FR10)
`checkpoints-branch-manager verify [<num>]`: `<num>` is checked against `TASK_NUM_RE`.
No number, or the current task's number: today's checks plus
`closure($task, 'j', squash => 1)`. Another number: the first-parent commit whose
subject passes the D2 mark for exactly that number, then `verify_squash`. Exit 0
verified, 1 refused, with the cause.

### D7 — readers of the Baseline Commit line (FR9)
| Reader | Use | Outcome |
|---|---|---|
| `Seal::task_context` | chain start | derived start (D3) |
| `Seal::bookkeeping_offenders` | j seal must not move the line | check and its text removed |
| `TaskState::record_in_git` | round-record provenance range | `ctx->{baseline}` |
| `security-review-changeset` seal path, withheld count | review scope | `ctx->{baseline}` |
| `security-review-changeset` steps 1–3, `ladder_commit` | review scope | v2.1 only; a v2.2 task refuses instead (D9) |
| `alignment-resolve` `resolve_anchor` | alignment glob filter | `ctx->{baseline}` when `seals_judge`, else the line |
| `CWF::Upstream::_gate` | which vendored files are set aside | `ctx->{baseline}` when `seals_judge` |
| `task-workflow.d/delete` | owner's unmerged-work listing, detach point | line; a mismatch with the derived start lists more or fewer commits to the owner and detaches elsewhere, and decides no review |
| `cwf-active-hours` | timing pre-filter | line; a mismatch makes the pre-filter looser or tighter, timing only |

### D8 — fixtures (AC5)
`CWFTest::Fixtures::baseline_line($repo)` builds a verifiable prior task, then returns
the same line text naming its squash commit:
- creates the root commit itself when the repository has none;
- uses task number 900 (passes `TASK_NUM_RE`); f- first greps `t/` for tests whose
  results depend on enumerating tasks or the next task number, and moves the number if
  one would change;
- builds `implementation-guide/900-chore-fixture/a-task-plan.md` (v2.2), a checkpoints
  branch `chore/900-fixture-checkpoints` with a j waiver seal from the root, and the
  squash commit `Task 900: fixture` (that tree, parent the root), all with
  `git commit-tree`/`update-ref`, so the test's untracked files are never staged;
- leaves HEAD at the squash with the prior task's directory in the working tree, and the
  test's own task to be first committed afterwards.
`no_prior_closure($repo)` gives the FR11 case, including a task whose first commit is
the repository's root commit.

### D9 — one predicate: are seals judging this task? (FR2)
`Seal::seals_judge($task)`: true when the working-tree headers read 2.2 (returned
without reading history) or `first_v22(origin)` finds a 2.2 header in the task's
history; false when the headers read 2.1 and the task has no committed `origin` yet.
The working-tree header is read on every call; only the history result is cached, once
per process per task path, so a header edit later in the same process is seen. A task
whose history is 2.2 but whose headers now read 2.1 dies with a `Refusal` of kind
`format`, route "restore the 2.2 headers" (not a waiver; D5 does not accept it);
`control` prints it as `ask-user`.

It decides **whether seals judge the task**, at: `closure`'s early return,
`TaskState::resolves_findings` and `_round_count`, `security-review-changeset`
`owns_round`, `task_context`, `alignment-resolve` and `Upstream::_gate`. The other
working-tree header reads (`round_limit`, `_at_limit`, `phase_review_audit`,
`round_letter`/`round_family`/`stem_round`, `plan-round-resolve`,
`cwf-checkpoint-commit`, `CWF::ReportPreserve`) stay: they shape a round's bookkeeping,
and a 2.1 reading there cannot close a phase or open a range, because every close passes
`closure`, where `seals_judge` refuses that task first.

## System Design
### Component Overview
- **`CWF::Seal::closure`**: the one closure judgement, at HEAD or a commit.
- **`CWF::Seal::start_of`**: the start, from history and recorded seals.
- **`CWF::Seal::verify_squash`**: a squash commit against its checkpoints branch.
- **`CWF::Seal::seals_judge`**: whether seals judge the task.
- **`CWF::PhaseSetHistory::origin`, `first_v22`**: a task's first commit and version history.
- **`cwf-seal waive … start`**: the owner's confirmation.
- **`checkpoints-branch-manager verify`**: the owner's query.

### Data Flow
1. A check calls `seals_judge`; false → today's v2.1 behaviour.
2. `task_context` → `origin` → one `records` walk per chain → `start_of`: candidate from
   history, recorded start from seals, comparison; on first use `verify_squash`.
3. `start_of` → `ctx->{baseline}`; `tip_of`, windows and provenance read it unchanged.
4. `closure` at HEAD for phase close and the squash gate; at a checkpoints tip for
   `verify_squash`.

## Interface Design
### Commands
- `cwf-seal waive <num> start --start=<sha> --end=<sha>` (owner only).
- `checkpoints-branch-manager verify [<num>]`.

### Data Models
Seal trailers keep their four names. New value: `CwF-Seal: start`, with `CwF-Phase: a`,
the owner's start confirmation.

## Constraints
- NFR3's 150 net lines is at risk (estimate 150–200); D7's removals offset part of it.
  f- reports the count; a breach is recorded, not hidden.
- NFR1: f- times `origin` before wiring it (D4); g- measures the gates.

## Decomposition Check
- [ ] **Time**: No.
- [ ] **People**: No.
- [ ] **Complexity**: No: one concern.
- [x] **Risk**: the closure gate, which is the whole task.
- [ ] **Independence**: No: D3 needs D1 and D2.

One signal; no subtasks.

## Validation
- [ ] Design review completed
- [ ] Integration points verified

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. The one gap: telling "no repository" from "git failed" in `locate` (exit 128 is git's generic fatal), fixed at f- round 3 and hardened at g-.

## Lessons Learned
A fail-open branch on an error code needs its own design line; git's exit 128 covers both cases.
