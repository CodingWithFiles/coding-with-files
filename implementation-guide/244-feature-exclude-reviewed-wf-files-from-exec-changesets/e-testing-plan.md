# Exclude reviewed wf step files from exec changesets - Testing Plan

**Task**: 244 (feature)

## Task Reference

- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.1

## Goal

Define how the reduction is proven correct, proven bounded, and proven to have saved
something — including the numeric bar that lets the saving *fail*, which `d-` Step 11
deferred to this file.

## Test Strategy

Three levels, chosen so that the expensive level tests the least:

| Level | Harness | What only this level can prove |
|---|---|---|
| **Unit (pure)** | `t/changeset-reduction.t` | the classification rule and its guard precedence, over literal inputs |
| **Unit (collector)** | `t/security-review-changeset.t` | git-fact collection, including the failure path |
| **Integration** | `t/security-review-changeset.t`, synthetic repos | that the wiring composes, and that the non-wf changeset is unchanged |
| **Consumer** | `t/alignment-resolve.t`, `t/security-review-classify.t` | that the artefact's downstream readers still work |
| **Measurement** | manual, recorded in `g-` | the saving, against the bar below |

Making `classify_wf_files` pure was a testing decision before it was a design one: it moves
all nine reason codes and every overlap case out of fixture-repo territory into a table.
The integration level then only has to prove that real git facts reach the classifier
correctly — not that the classifier is right.

**Perl, core modules only.** `Test::More` as the existing suite uses; no new dependency.
`prove -r t/` bare.

## Coverage Targets

- **Every reason code**: nine, one table row minimum each.
- **Every guard-precedence pair that can co-occur**: overlap rows, not just per-code rows.
  A per-code table would pass while the precedence is undefined.
- **Every `b-` AC**: a named test, except FR4's second AC, deferred per `d-` § Known Gap.
- **Existing suite unmodified**: the real FR5 check.

## Functional Test Cases

### Unit — the classifier (`t/changeset-reduction.t`)

- **TC-U1** — *Given* `|L(f)| == 2` and a clean working tree, *when* classified, *then*
  `omitted` / `unchanged-since`, review point `L[1]`.
- **TC-U2** — *Given* `|L(f)| == 3`, *then* `supplied` / `changed-after`, review point
  `L[1]`.
- **TC-U3** — *Given* `|L(f)| == 1`, *then* `supplied` / `never-authored`.
- **TC-U4** — *Given* no history entry at all, *then* `supplied` / `untracked`.
- **TC-U5** — *Given* a dirty working tree, *then* `supplied` / `uncommitted-modification`.
- **TC-U6** — *Given* the candidate absent from the working tree, *then* `supplied` /
  `deleted`.
- **TC-U7** — *Given* a non-regular file, *then* `supplied` / `not-regular-file`.
- **TC-U8** — *Given* the history collector's `$ok` false, *then* **every** candidate
  `supplied` / `unresolvable-history`. Without the flag reaching the classifier this code
  is unreachable and the block would misreport why a run was fully included.
- **TC-U9** — *Given* a path containing a newline, *then* `supplied` / `unsafe-path`.
- **TC-U10** — *Given* a path containing a control character, *then* `supplied` /
  `unsafe-path`.

**Precedence overlaps** — the cases a per-code table misses:

- **TC-U11** — `|L|==2` + clean + newline in path ⇒ `supplied` / `unsafe-path`. **This is
  the test that matters most in the file**: if precedence is wrong, the omitting rule wins,
  the file is omitted, and a forged `# omitted` record can be injected into a block the
  reviewer trusts.
- **TC-U12** — `|L|==2` + clean + symlink ⇒ `supplied` / `not-regular-file`.
- **TC-U13** — `|L|>2` + dirty tree ⇒ the precedence-defined code, asserted explicitly.
- **TC-U14** — `|L|==2` + clean + deleted ⇒ `supplied` / `deleted`.

**Boundaries and contract:**

- **TC-U15** — empty candidate list ⇒ empty list returned, not `undef`.
- **TC-U16** — `--wf-step=a`: nothing is lettered earlier ⇒ no candidates.
- **TC-U17** — a missing required named key ⇒ `croak`, reported at the caller's location.
- **TC-U18** — an unrecognised named key ⇒ `croak`. Named arguments lose arity checking,
  so a typo would otherwise pass silently.
- **TC-U19** — `render_block` over a record set: header carries the task directory once,
  record lines carry basenames, counts match the record set.

### Unit — collectors (`t/security-review-changeset.t`)

- **TC-C1** — *Given* a git failure on the history pass, *then* `({}, 0)` — an explicit
  empty hashref with a false flag, not a bare `return;`. A bare return yields the empty
  list, binding `$data` to `undef` for a two-value caller.
- **TC-C2** — *Given* the collectors run, *then* the working-tree probe has executed before
  `git add -N`. Ordering is observable through what the probe reports for an untracked
  candidate.

### Integration — synthetic repos

- **TC-244-1** — *Given* every earlier phase written exactly once, *when* the helper runs at
  an exec step, *then* those files are absent from the changeset and recorded
  `unchanged-since`.
- **TC-244-2** — *Given* an earlier phase amended after its authoring commit, *then* it is
  present, its hunk anchored at `W(f)`, recorded `changed-after`.
- **TC-244-3** — *Given* the same repo state, *then* the **non-wf portion** of the changeset
  is byte-identical to the pre-change helper's. Golden obtained via
  `git show <base>:<path>` into a temp executable in the fixture — the pre-change helper is
  not on disk once the change lands, and an unstated golden is not a test.
- **TC-244-4** — *Given* a reduction, *then* production count and exit code are unchanged
  **and** the printed `wrote <N> lines` equals `wc -l` of the artefact. Repeated for a
  cap-breach run, where the `<D>` doc line is parsed by both exec SKILLs.
- **TC-244-5** — *Given* a cap breach, *then* `-docs.out` omits the same set and carries the
  block.
- **TC-244-6** — *Given* one fixture carrying both a symlink and a deleted candidate, *then*
  both codes reach the block. Tests the **collectors** mapping filesystem facts to
  classifier inputs; the codes themselves are covered at unit level and TC-GUARD1a already
  asserts symlink retention.
- **TC-244-7** — *Given* a fixture with an embedded-newline path and a git-C-quoted path,
  *then* the `git log --name-only -z` parser handles both. The riskiest code in the change:
  unit rows feed the classifier literals, so the parser that *produces* those paths is
  otherwise untested against exactly the input `unsafe-path` exists for.
- **TC-244-8** — *Given* an amended earlier phase **and** an advanced `**Baseline Commit**:`
  line in `a-task-plan.md`, *then* the drift is still reported and `a-` is still supplied.
  This is the proof of the unbounded-history decision: bounding classification by an anchor
  read out of a candidate file would let a tampered `a-` conceal its own tampering.
- **TC-244-9** — *Given* an unknown or absent task type, *then* `get_workflow_files` falls
  back to the `feature` list and the omitted set is not widened beyond files that exist and
  pass every guard.
- **TC-244-10** — *Given* a merge commit touching a wf file (consumer-repo shape, not this
  repo's), *then* `--full-history` still yields the true `|L|`. Default path-limited
  simplification can prune an intermediate modification and leave `|L|==2` for a file
  modified three times — the one direction that wrongly omits.
- **TC-244-11** — *Given* a drifted candidate whose own `git diff W(f)` fails, *then* the
  candidate returns to the primary diff and the run still succeeds. Without the invariant
  this converts a working run into exit 1 with the file's content dropped.

### Consumer

- **TC-244-12** — *Given* a reduced artefact, *when* `alignment-resolve --changeset=<path>`
  runs, *then* exit 0 and **no new `defects:` line**. `git apply --numstat` failing there
  disables the `Applies-to` filter *wholesale*, leaving only a header line — a silent
  degradation of every exec alignment review. If this fails, the recorded fallback is to
  append the block after the diff rather than prepend it.
- **TC-244-13** — *Given* an artefact with no `# changeset-reduction:` block, *then*
  `security-review-classify` emits its degraded token.

## Non-Functional Test Cases

- **NFR1 (performance)** — the classification adds a bounded number of git invocations:
  one `git log` pass and one `git diff --name-only` pass, regardless of candidate count.
  Asserted by counting git invocations in a fixture run, not by timing.
- **NFR3 (maintainability)** — `prove -r t/` green with **no existing test modified**. If a
  pre-existing test needs editing to pass, the narrowing has reached beyond task prose and
  the change is wrong.
- **NFR4 (security)** — TC-244-8 (anchor cannot conceal), TC-U9/U10/U11 (no forged
  records), TC-244-3 (production coverage intact). Plus `cwf-manage validate` clean with
  three correct hash entries — including `CWF::ChangesetReduction`, whose omission
  `validate` cannot detect, being allowlist-based.
- **NFR5 (reliability)** — every degradation path yields a changeset **no smaller** than
  current behaviour: TC-U8, TC-C1, TC-244-9, TC-244-11.

## The Measurement Bar

`b-` FR9 requires a bar stated in advance so the measurement can fail. Stated here, before
any figure is taken:

**Baseline** — a deliberate pre-change invocation of the exec MAP at a stated commit sha,
taken before the reduction lands. Recorded with model, reasoning effort, cache-read vs
cache-write/uncached split, and session position (changeset handoff as the first
substantive turn). Both runs at the same position; a run at a different position or cache
state is not a measurement of the same artefact.

**Pass conditions**, both required:

1. **Line count** — the earlier-phase wf-step prose in an exec changeset falls by **≥ 60%**
   against the pre-change helper over the same repo state. This half needs no live
   baseline: the pre-change helper is retrievable from git, deterministic, and takes repo
   state as input, so it can be run after the fact over the same historical changeset.
2. **Token cost** — the exec MAP's total per-reviewer input cost falls by **≥ 30%**
   against the live baseline, normalised per production line.

**Fail** — either condition unmet. A failed measurement is a finding, not a reason to
restate the bar. If the bar is missed, the recorded outcome is the figure and the reason,
and whether to accept it is the owner's call.

**Reported alongside, and not subject to the bar** (`a-` Risks 3 and 4):

- **Net, including adjudication.** A reviewer without recorded rationale may flag as
  unjustified something the design already justified, moving cost from reviewer tokens to
  adjudication tokens. The reviewer figure alone can improve while the net does not.
- **Findings lost, sized explicitly.** The plan MAP and exec MAP read the same files
  through different lenses at different times; the exec reading is not purely redundant.
  Sizing it is required; the size is not gated.

Both are recorded in `g-` as figures with commentary, because neither has a defensible
threshold on a single task.

## Test Environment

- The repo itself, `prove -r t/` bare. `PERL5OPT=-CDSLA` is already in the settings env —
  never assigned inline.
- Synthetic repos via the existing `make_synthetic_repo` (`t/security-review-changeset.t:57`);
  no second fixture style is introduced.
- **No live agent runs in the automated suite.** Reviewer MAPs are the measurement, taken
  manually and recorded in `g-`.
- **Agent-definition and skill edits are session-cached.** Nothing in this task edits an
  agent definition, but the two helper edits and the `security-review.md` change need a
  fresh session for any end-to-end reviewer behaviour check. Everything above is verifiable
  in-session against the helpers and the module.

## Validation Criteria

- [ ] `prove -r t/` green, no existing test modified.
- [ ] Every reason code and every co-occurring precedence pair covered.
- [ ] `cwf-manage validate` clean, three hash entries correct in the same commit.
- [ ] Both consumer tests (TC-244-12, TC-244-13) green.
- [ ] Baseline captured **before** the reduction lands, with model, effort, cache split and
      session position recorded.
- [ ] Both bar conditions evaluated and recorded in `g-`, pass or fail.
- [ ] Net cost and findings-lost sized and reported.

## Decomposition Check

- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: isolable high-risk components? No.
- [ ] **Independence**: separable parts? No.

**Outcome**: 0 signals triggered. No decomposition.

## Status

**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Executed at `g-`: 26 new unit subtests plus 14 integration cases, 1375 tests overall.
Both bar conditions passed, the second measured the strong way (both helper versions over
the same repo state). NFR3 failed and is recorded as a failure. NFR1's stated cost was
wrong and was corrected: `2 + |drift|` git processes, not a flat two.

`TC-244-8` was **replaced rather than fixed** — its premise did not hold, because
advancing the anchor removes the file via `git diff` before the reduction is consulted.
Rewritten to prove what unbounded history actually buys. `TC-244-10` asked for a merge
fixture for the wrong reason and turned out to be worth far more than the reason given.

Two planned cases (`TC-C1`, `TC-244-11`) cannot be triggered without corrupting an object
store; both rest on inspection and `g-` says so rather than claiming coverage.

## Lessons Learned

Stating the measurement bar in advance is what made the result usable — the alternative
is choosing a threshold after seeing the number, which measures nothing. Equally, stating
it in advance is what forced NFR3 to be recorded as failed rather than reinterpreted.

Two test cases here were right for the wrong reasons and one was wrong outright. Planning
a test by naming the *property* it must establish, rather than the scenario it runs,
would have caught all three at plan time.
