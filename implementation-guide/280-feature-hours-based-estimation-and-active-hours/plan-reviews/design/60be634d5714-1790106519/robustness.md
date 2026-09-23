<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 280
     Plan revision: 60be634d571450c0a507055becc02538475f1d8c   Run key: 60be634d5714-1790106519
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Out-of-order timestamps: applied — stable sort by timestamp per file before D-A; markers travel with their entry.
- 2 Removed worktrees undercount: applied — lexical cwd check, and project-dir discovery by encoded-root prefix (finds removed in-repo worktrees); out-of-root worktrees are a glossary limitation.
- 3 Time after all phases close / earlier phase left In Progress: applied — open phase must be at or after the last boundary's phase; otherwise the time is unattributed.
- 4 Mixed-branch gap owner: applied — the earlier entry's branch and cwd tag the gap.
- 5 Partial pruning: applied as a stated limitation (glossary), not detected.
- 6 Pre-amend rework misattributed: applied as a stated limitation (glossary).
- 7 Baseline undefined; vanished files: applied — baseline is the task's recorded Baseline Commit's committer time; vanished/unopenable files skipped, counted as `unreadable`, total labelled incomplete.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/280-feature-hours-based-estimation-and-active-hours/c-design-plan.md` (design lens).

**Inputs.** The prior-lens report (requirements phase) carries the robustness marker. All four of its findings are applied in this design: the per-kind shape check (D-E), membership by task number (D-B), an open phase that ends at the last recorded activity (D-C), and the unmeasured signal (Data Flow step 6). This is the first round on this file, so there was no prior round or change record for it. I did not read the one supplied source-history artefact (`design.md`) because no finding depends on it. The citation-set cap is not a gap for this lens.

**What I checked.** I read `CWF::TaskPath::parse_branch` (it requires `type/num-slug`, so the `/<num>-` pre-filter is consistent with it) and `CWF::Common::path_contained` (it resolves paths with `Cwd::abs_path`; an unresolvable path counts as not contained). I also read `worktree-process.md` (worktrees live under `.claude/worktrees/` and are routinely removed through `ExitWorktree`). On two recent session files I extracted only the `gitBranch` and `timestamp` values:
- `gitBranch` changes within a session, so D-B's per-entry branch assumption holds.
- In one file, **278 of 6146 timestamps are earlier than the entry before them in file order.**

Findings:

1. **Timestamps out of file order break D-A's intervals.** D-A measures the gap "between two consecutive timed entries of one transcript", which implies file order. With the measured disorder, some gaps are negative, which gives `[start, end]` pairs with start > end. The interval algebra (`merge`/`subtract`/`clip`) and the per-phase split are not defined for those. Fix: state the rule, e.g. a stable sort by timestamp per file before D-A, or a non-positive gap counts as zero. Also state how turn-end and prompt markers behave after the sort. Add a fixture AC with out-of-order entries.

2. **Work in a removed worktree is lost, and nothing flags the total.** D-D confines entries with `path_contained`, which calls `abs_path` and treats a nonexistent path as not contained. So every entry whose `cwd` was a `.claude/worktrees/*` tree that has since been removed (the normal `ExitWorktree` path) is cwd-excluded. Discovery also enumerates only `git worktree list`, so a removed worktree's own project directory is never read. The result is a partial undercount. Only a count reports it, and neither the unmeasured flag nor the total label marks it. Fix: the `cwd` is only compared and never opened, so use a lexical check instead (absolute, no `..`, equal to or under the repo root or a listed worktree path). Also discover the project directories whose encoded name starts with the repo root's encoding plus `-`, and let confinement drop other repos' entries. At minimum, add this to the glossary's undetectable cases and label the total when `cwd_excluded > 0`.

3. **Time after the last boundary has no owner once every phase is terminal.** The open-phase rule picks "the first non-terminal phase". Work after the retrospective checkpoint (squash, fixes) on the task branch, with all phases Finished or Skipped, is not assigned anywhere. The same rule mis-assigns time when a phase earlier than the last checkpointed one was left `In Progress`. Fix: define both cases, e.g. such time goes to unattributed or to a labelled "after close" line, and the open phase must not precede the last boundary's phase.

4. **Nothing says which branch a mixed-branch interval belongs to.** When consecutive entries sit on different branches (the branch-creation turn, a `git checkout` mid-turn), Data Flow step 3 "tags by branch" without saying whether the earlier or the later entry decides. That decides whether the creation turn counts, and it has to be a stated rule for FR3's determinism to be testable. Fix: specify it, e.g. the earlier entry's branch, and add a fixture.

5. **Partly pruned history is a silent undercount.** NFR5's unmeasured signal fires only when a phase has zero seconds. When harness retention has removed some of a phase's sessions but not all, the phase shows too few hours with no flag. Fix: either detect it, e.g. flag phases whose span starts before the oldest surviving transcript's first entry, or add it to the undetectable cases alongside other machines and cloud sessions.

6. **Rework before an amend goes to the wrong phase.** D-C calls stability under amend a benefit, but amending a checkpoint to fold in rework keeps the original author time. So the rework done between the original checkpoint and the amend is attributed to the next boundary's phase. Fix: record this in the glossary's limitations, or say why it is acceptable.

7. **Two pre-filter and read-failure gaps.**
   - "Baseline commit time" is never defined. The mtime pre-filter is conservative only if the baseline is no later than the task's first activity. Name the commit, e.g. the fork point of the task branch.
   - A transcript file that vanishes or cannot be opened between listing and read (harness cleanup, or an active session) has no defined outcome. The refusal list covers only unreadable directories. State whether such a file is skipped and counted, or causes a refusal.

The architecture is sound: the pure library is fixture-testable, D-E stops early, and D-D confines paths.

```cwf-review
state: findings
summary: interval rules break on the transcripts' out-of-order timestamps; removed-worktree and partly pruned work silently undercounts; time after all phases close, cross-branch gaps and pre-amend rework have no defined owner; the pre-filter baseline and vanished-file handling are undefined
```