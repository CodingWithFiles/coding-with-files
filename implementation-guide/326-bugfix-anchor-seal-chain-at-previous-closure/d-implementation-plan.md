# Anchor seal chain at previous closure - Implementation Plan
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2

## Goal
Implement c- D1–D9: a task's seal chain starts at a start derived from history (the
previous task's verified squash commit, or the parent's seal for a subtask), recorded
only in `CwF-Start`, with the owner's `start` seal as the one way past a refusal.

## Trade-offs
- **Spends / buys**: spends Simple (new functions in `CWF::Seal`, one new seal kind, one
  new subcommand form) and some Efficient (history read per check, NFR1); buys Correct
  and Secure: no working-tree edit moves the window a seal judges.
- **Expected size**: 260
- **Existing code (from a-)**: see c-
- **Size against NFR3**: the figure above is edit-lines (added plus deleted), the
  template's measure; NFR3 bounds **net** production lines at 150. Estimate: about 215
  added, 45 deleted, so about 170 net, plus about 8 for the folded-in `previous_round`
  fix (Step 5). Cuts already taken: one history read per check
  (`records` judges `task_context`'s read, no second `git log`); the glossary edits
  three existing entries, adds none. The remaining ~20-line overrun is put to the owner
  at the plan review, before f- starts; f- reports the measured figure.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Seal.pm` — D1, D2, D3, D5, D7, D9: `parse` accepts kind `start` (phase
  `a` only); `records` judges the entries `task_context` read, over
  `$ctx->{lower}..$ctx->{end}` (`end` default `HEAD`); new `task_context_at`,
  `start_of`, `verify_squash`, `seals_judge`; `task_context` derives `baseline` and
  takes `start => 0`; `closure` takes `end`/`ctx` and traps a `Refusal`; `seal_waiver`
  and `_message` gain the `start` form; `waive_line` prints it; `bookkeeping_offenders`
  loses the Baseline Commit check and `records` the "a moved baseline" text.
- `.cwf/lib/CWF/PhaseSetHistory.pm` — D4: export `origin` (from `_replay`/`_take_gone`)
  and `first_v22` (`_first_raise` generalised to rename-followed paths;
  `_migration_commit_why` calls it unchanged).
- `.cwf/lib/CWF/TaskState.pm` — `Refusal` gains `route` and its `""` overload appends it;
  `record_in_git` reads `ctx->{baseline}`; `resolves_findings` and `_round_count` decide
  by `seals_judge`; `_round_count` uses `task_context(..., start => 0)` and stops at a
  passing `start` seal as it does at a passing waiver (both supersede earlier rounds).
- `.cwf/scripts/command-helpers/cwf-seal` — D5: `waive <num> start --start=<sha>
  --end=<sha>`; usage line; `start` is accepted in the letter slot for `waive` only.
- `.cwf/scripts/command-helpers/checkpoints-branch-manager` — D6: `verify [<num>]`.
- `.cwf/scripts/command-helpers/security-review-changeset` — D7, D9: `owns_round` by
  `seals_judge`; a v2.2 task that reaches steps 1–3 refuses instead; the withheld count
  reads `$seal_ctx->{baseline}`; `Upstream::classify` gets `baseline =>
  $seal_ctx->{baseline}` only when `seals_judge` holds, and no `baseline` key otherwise
  (a v2.1 task keeps today's gate).
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — traps a `Refusal` around
  `round_family` and `resolves_findings` and prints `ask-user` with its route.
- `.cwf/scripts/command-helpers/alignment-resolve` (`resolve_anchor`) and
  `.cwf/lib/CWF/Upstream.pm` (`_gate`) — D7: the derived start when `seals_judge`;
  `resolve_anchor`'s v2.1 line branch is unchanged (the inline parsers stay with their
  open backlog item).
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` — the deny message names the `start` form.

### Supporting Changes
- `t/lib/CWFTest/Fixtures.pm` — D8: `baseline_line` builds prior task 900;
  new `no_prior_closure`.
- New `t/seal-start.t` — `start_of`, `verify_squash`, `closure(end =>)`, `seals_judge`,
  `origin`'s outcomes, the readers' failure directions, the `start` seal (e- lists the
  cases).
- `t/seal.t`, `t/seal-closure.t`, `t/phase-set-history.t`,
  `t/checkpoints-branch-manager.t`, `t/workflow-manager-control.t` — extended.
- `.cwf/docs/glossary.md` — FR9a, AC6a: edit the existing `seal`, `review window` and
  `code-review waiver` entries (the chain starts at the derived start; the `start` seal
  is the owner's confirmation; the Baseline Commit line is informational). No new
  entries.
- `.cwf/docs/skills/security-review.md` — the window's start, the Upstream gate's input,
  the waiver's printed range, and a new "Where a task's chain starts" subsection (trunk
  styles, fresh clone, root-commit task, wider start, pre-change residual).
- `.cwf/docs/skills/retrospective-extras.md` — § 10.3: `verify` also checks closure.
- `.cwf/security/script-hashes.json` — refreshed in the same commit for every hashed file
  above that it lists.

## Implementation Steps
### Step 1: Groundwork, measured first
- [ ] Grep `t/` for tests whose results depend on enumerating tasks or the next task
  number (`next-num`, `resolve_num`, `implementation-guide/` listings) among the 15
  `baseline_line` users; pick a number other than 900 if one would change (D8).
- [ ] Time `_replay` on this repository (one call, `time` around a scratch driver). If
  over NFR1's allowance, filter its `git log` pathspec to the task number's directories
  (`implementation-guide/<num>-*/` and the parent's), never the current path alone, so
  renames and re-adds still resolve; the filtered form must pass Step 2's rename and
  re-add `origin` cases.
- [ ] Run the spike (`task-326/spike-closure.pl`, scratch) on main for 325 and 324, and on
  this branch for 326 (expected start: main's `Task 325` squash). Record the three
  answers here; Step 7 compares against them.

### Step 2: Fixtures and history (D8, D4)
- [ ] Test first: `t/phase-set-history.t` cases for `origin` (plain add, rename, re-add
  after delete, root-commit origin, git failure, shallow boundary, task not yet
  committed) and `first_v22` (rename plus header edit).
- [ ] Export `origin` and `first_v22`; `_migration_commit_why` calls `first_v22`.
  `origin` has three outcomes: the record; a `Refusal` of kind `history` on a `_replay`
  error or when `parent` is undef because the commit is a shallow boundary
  (PhaseSetHistory already detects shallow and partial clones); `undef` when the task has
  no committed carrier.
- [ ] Rewrite `baseline_line`: the squash's parent is the current HEAD (a new root commit
  only when there is none); its tree is `HEAD^{tree}` plus
  `implementation-guide/900-chore-fixture/` (built with `create_task_dir` in a temporary
  index); `chore/900-fixture-checkpoints` starts from the same parent and carries a j
  waiver seal whose message comes from `CWF::Seal::_message`; the squash is
  `Task 900: fixture`. Only `commit-tree`/`update-ref` plumbing is local; nothing is
  staged in the caller's index. It returns the same line. Add `no_prior_closure`. The
  15 users must pass unchanged before Step 3 starts.

### Step 3: The start (D3, D2, D1, D9) — one commit with Step 4
Steps 3 and 4 land together, so no intermediate commit derives a start the owner has no
route past; the agent's own `cwf-seal work` and the producer run the new code from then on.
- [ ] Test first: the AC1 fixture (the Baseline Commit line moved forward, committed and
  uncommitted) refused by `closure` and the producer; run it on the current code and
  see it fail.
- [ ] `Refusal`: `route` field and accessor; overload appends `"\n  route: …"`. A
  `Refusal` names commits by sha; any subject, branch name or path it quotes goes
  through `CWF::Common::printable`. Routes carry only validated shas and the task
  number.
- [ ] `parse`: `%TRAILER{Seal}` gains `start`; a `start` seal must carry phase `a` and
  change no files.
- [ ] `task_context(%o)`: `origin` → for a 2.2 task, `undef` refuses with kind
  `uncommitted` and the fixed route "commit a-task-plan.md first" (no waive line) → one
  trailer-only `git log` over `origin^..HEAD` kept on the context, `lower = origin^`, or
  `root => 1` when origin is a true root → `start_of` → `baseline`. `start => 0`
  (tested with `exists`) skips `start_of` and leaves `baseline` undef. Drop the
  `baseline_get` read.
- [ ] `records` judges only the context's own entries for the chain asked, and only
  those reachable from `$ctx->{end}`; it dies when `lower` is undef unless the context
  carries `root => 1` (never inferred from undef).
- [ ] `task_context_at($root, $rel, $sha, $start)` does its own trailer read over
  `$start..$sha` with `lower = $start` and `end = $sha`; it never reuses HEAD's entries.
- [ ] `start_of` rules 1–4 as c- D3, with the top-level candidate walk (first parents
  from `origin^`, D2 mark in Perl on `%s`) and the subtask candidate
  (`get_parent`, newest passing parent seal reachable from `origin`, else
  `start_of(parent)`).
- [ ] `verify_squash` steps 1–6 (D2), its step 6 through `task_context_at`.
- [ ] `closure`: `end`/`ctx` options (dies on `ctx` without `end`); at a commit, the
  diff is `tip..end` and the j rule reads blobs; `Refusal` trapped into
  `(message, route)`.
- [ ] `seals_judge` (D9): returns the effective version (the headers', or 2.2 when
  `first_v22` finds it in history), which goes through `shared_rounds`; `closure` keeps
  `keeps_rounds(<that version>, $letter)`; a history read error dies as a `Refusal` of
  kind `history`, never answers false. When the history is 2.2 but the headers read 2.1 it dies with
  `Refusal(kind => 'format', route => 'restore the 2.2 headers')` (c- D9), so the header
  readers in `control` never disagree with `closure`. Cache only the history result, per
  process and task path.
- [ ] `bookkeeping_offenders`: remove the a-task-plan check and the `records` text.

### Step 4: Owner route and query (D5, D6)
- [ ] `seal_waiver($task, 'start', $end, start => $sha)`: `$SHA` checks, HEAD == end,
  context `task_context(start => 0)`, `start_of` must die with kind `start` (never
  `format`, `uncommitted` or a plain die), ancestry
  and widening checks, `_message` with `CwF-Seal: start`/`CwF-Phase: a`, printed range
  `<sha>..HEAD`. `waive_line($num, 'start', $end, $proposal)` prints `--start=`.
- [ ] `cwf-seal` CLI and usage; TrustFiles deny message.
- [ ] `checkpoints-branch-manager verify [<num>]` (D6).

### Step 5: Callers (D7, D9)
Each reader of the derived start has one failure direction; none falls back to the
Baseline Commit line, and no `start => 0` context reaches any of them. e- tests each.
- [ ] `control`: traps a `Refusal` around `round_family` and `resolves_findings` →
  `ask-user` with the route (kinds `start`, `format`, `uncommitted`; kind `history` is
  reported as an error); any other exception is rethrown.
- [ ] `_round_count` (`start => 0`; kind `uncommitted` → no rounds, not an error),
  `resolves_findings` (`seals_judge`).
- [ ] `_round_count` returns two lists: `runs`, every review round of the phase, and
  `counted_runs`, those after the chain's newest passing waiver or `start` seal.
  `previous_round` reads `runs`, so a waiver no longer hides the previous phase's
  reports from the next phase's reviewers; `_at_limit` (lines 3358–3359 read `runs`
  today) and the line-3486 reader move to `counted_runs`, so the limit still counts from
  the waiver. Owner decision at plan review (part 1
  of the backlog item "A waiver hides the previous phase's rounds from the next phase's
  reviewers"; showing the waiver itself stays in that item).
- [ ] `record_in_git`: `ctx->{baseline}`; a refusal or undef dies (as today on an
  unreadable line).
- [ ] `security-review-changeset`: calls `seals_judge` first, before the round is derived
  from the headers (`stem_round`), inside an eval; a `Refusal` or any other die exits 1
  with its message and route, never a bare die (which can read as exit 2). Then
  `owns_round` by `seals_judge`; the v2.2 refusal before steps 1–3; the withheld count
  from `$seal_ctx->{baseline}` (refuses with the round when the context failed, as the
  seal path does today); passes `baseline => $seal_ctx->{baseline}` to
  `Upstream::classify` only when `seals_judge` holds. e- tests `format` and
  `uncommitted` at the producer.
- [ ] `Upstream::_gate`: `exists $a{baseline}` → uses the passed value, derives nothing,
  undef sets nothing aside; no key → its existing committed-blob read (v2.1 unchanged).
- [ ] `alignment-resolve` `resolve_anchor`: `seals_judge`/`task_context` inside an eval;
  a `Refusal` (matched by class and kind, never by message) → undef (no filtering, its
  existing direction) with one stderr line; anything else is rethrown, and e- tests that
  a runtime error in `start_of` is. The v2.1 line branch is unchanged.

### Step 6: Documentation and hashes
- [ ] Glossary entry edits; `security-review.md` sections.
- [ ] `TaskState.pm` `Refusal` POD: what `route` holds (validated shas and the task
  number only) and the kinds `start`, `format`, `uncommitted`, `history`, each with the
  caller that acts on it.
- [ ] `.cwf/docs/skills/retrospective-extras.md` § 10.3: `verify` now also checks closure;
  a refusal stops the step with its route. e- runs the no-argument form after a fixture
  squash.
- [ ] `script-hashes.json` for every touched hashed file, in the commit that touches it.

### Step 7: Validation
- [ ] `prove -rQ -j16 t/` green; the AC1 test, failing at Step 3's start, now passes.
- [ ] `checkpoints-branch-manager verify 325` and `verify 324` give Step 1's spike
  answers; this branch's derived start equals Step 1's.
- [ ] Count net production lines from the exec tip (NFR3); record the figure.

## Code Changes
### Before
```perl
sub task_context {
    my ($task) = @_;
    ...
    my ($base, $why) = CWF::TaskState::baseline_get("$dir/a-task-plan.md");
    return { ..., baseline => $base, ... };
}
```

### After
```perl
sub task_context {
    my ($task, %o) = @_;
    ...
    my $origin = CWF::PhaseSetHistory::origin($root, $base_rel, $rel)
        // die CWF::TaskState::Refusal->new(kind => 'uncommitted', message => 'the task is not committed yet',
                                            route => 'commit a-task-plan.md first');
    my $ctx = { ..., origin => $origin->{commit}, lower => $origin->{parent},
                root => defined $origin->{parent} ? 0 : 1 };
    $ctx->{seals} = _read_seals($ctx);          # the one history read
    $ctx->{baseline} = start_of($ctx) unless exists $o{start} && !$o{start};
    return $ctx;
}
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
One signal (risk), as at c-; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps executed in order; see f-.

## Lessons Learned
None beyond f- and j-.
