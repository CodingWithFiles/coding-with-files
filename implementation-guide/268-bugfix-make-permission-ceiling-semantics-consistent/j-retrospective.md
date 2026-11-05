# Make permission ceiling semantics consistent - Retrospective
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-04
- **Review Anchor**: df29a5377f489f492c751a625f0a0aa9eb6cea9d

## Executive Summary
- **Duration**: one session, 2026-09-04 09:09–10:56 (~1h50m wall clock) against an estimate
  of 2–3 days. Seven checkpoint commits, `26c7dd45` … `df29a537`.
- **Scope**: delivered unnarrowed. The backlog entry's five Scope items and four Completion
  Criteria were all carried in at `a-`, and all four criteria were met. The decomposition
  check recommended two subtasks; the owner chose a single task, and the partial-landing
  risk that recommendation guarded against did not materialise — both halves landed in the
  same changeset.
- **Outcome**: success. 49 files changed (+4851/−410), of which 16 are source/test
  (+770/−106); suite 1832 → **1847 assertions across 102 files**, green under *both*
  `umask 0077` and `umask 0022` on fresh clones; `cwf-manage validate` OK in both arms.
  The nine-entry backlog cluster is now **one** entry — this task's own, retired here.

## Variance Analysis

### Time and Effort
- **Estimated**: 2–3 days total (High complexity), not broken down by phase.
- **Actual**, from checkpoint commit timestamps:
  - Planning (a): 09:09
  - Requirements (b): 09:37 (~28 min)
  - Design (c): 09:50 (~13 min)
  - Implementation plan (d): 09:58 (~8 min)
  - Testing plan (e): 10:00 (~2 min)
  - Implementation exec (f): 10:37 (~37 min, including a 5-reviewer round)
  - Testing exec (g): 10:56 (~19 min, including a 2-reviewer round)
- **Variance**: roughly an order of magnitude under estimate. The reason is specific and
  worth recording rather than generalising: the estimate was sized on the *nine* backlog
  entries, and `b-requirements-plan.md` reduced them to a single property — **a recorded
  mode is exactly reachable from a checkout under any umask iff it carries owner bits only**
  (`(recorded & 077) == 0`). Once that was named, four of the five scope items collapsed to
  a data change (35 × `0444` → `0400` in `script-hashes.json`) and the estimate no longer
  described the work. The estimate was not wrong about the *difficulty*; it was wrong about
  the *size*, and it was the requirements phase that changed the size.

### Scope Changes
- **Additions**:
  - **A real defect found by review, fixed in-task**: `cwf-claude-settings-merge`
    `read_settings` tested `-e` before `-l`. `-e` follows the link, so a *dangling* symlink
    at `.claude/settings.json` — what a dotfile manager leaves before its target exists —
    read as absent, and the subsequent write died uncaught, aborting install/update at
    `install.bash:295`. Adjacent to the write-path half, and fixing it elsewhere would have
    meant shipping a known-broken path.
  - **Documentation of the invariant** beyond the two sites the plan named: three new
    `glossary.md` entries plus `DESIGN.md`, because the invariant is now load-bearing for
    the clamp-then-validate convergence argument and had no home.
- **Removals / declined**: none from the task's own scope. Three backlog entries adjacent to
  the cluster were assessed and **deliberately kept** rather than folded (the installer-clamp
  *decision*, the `permissions.allow` entry — a different sense of the word — and the
  content-drift-blocks-clamp entry). Recording them as kept, with reasons, is what AC6 asked
  for; silently absorbing them would have been the failure mode.
- **Impact**: the additions cost minutes, not phases. No timeline effect.

### Quality Metrics
- **Test coverage**: no line-coverage tool (core-modules-only constraint rules out
  `Devel::Cover`); coverage is expressed as named cases, and every planned case appears in
  `g-`'s traceability table. 1832 → 1847 assertions; 102 files.
- **Defect rate**: two failures during the phase, both in *this task's own new tests*, both
  fixed before any commit — a case-sensitivity slip in an FR4 regex, and the `'preserve'`
  call-site pin finding 3 sites instead of 5 because two callers wrap their argument list
  across lines. Zero defects escaped to a commit. Ten reviewer reports, every one
  `findings`; 21 findings applied, 4 rejected with recorded reasons.
- **Performance**: not a performance task; no targets set or measured.

## What Went Well

- **The two-clone convergence run is the right shape of evidence.** Two fresh clones, one
  made *under* each umask, start at `600/600/700` and `644/644/755` and converge on
  identical post-clamp modes `400/400/700`, both `validate: OK`, both `prove -r t/` PASS
  with identical counts. It proves the property directly rather than arguing it. The clone
  had to be made under the umask — setting `umask` before `prove` would not change modes
  already on disk, and that single-worktree shortcut would have recorded a green proving
  nothing.
- **Every whole-tree scanner pin was mutation-tested.** Four pins (the ceiling bite pin, the
  `exact` call-site detector, the owner-only manifest invariant, the `'preserve'` call-site
  pin) were each broken deliberately in a disposable clone and watched to fail. A scan whose
  green is indistinguishable from a scan that matched nothing is not a control, and this
  phase produced two live examples of exactly that.
- **Review caught the defect the task was most likely to ship.** The bite pin re-typed
  `assert_ceiling`'s expression instead of calling it — so it would have stayed green
  through precisely the `perms & (~$recorded == 0)` precedence trap it existed to guard.
  `a-`'s risk register named that failure mode; the reviewers found it anyway, in the
  artefact meant to prevent it.
- **A design decision was reversed on evidence, in the right direction.** `c-` had the
  `chmod` failure `croak`; the best-practice reviewer argued `die`, because by that point
  `_resolve_mode` has already validated the value, so any failure is environmental. This
  phase supplied its own counter-example: ten `chmod failed: Read-only file system` events
  under the sandbox, none preventable by any caller.
- **Both constraints the backlog forbade were honoured.** Nothing was `chmod`-ed up to green
  a gate, and no umask is required to pass. The `EROFS` batch was diagnosed as the Bash
  sandbox rather than a clamp defect — worth noting because its wording is identical to a
  genuine permission fault.

## What Could Be Improved

- **Eight prior entries described this defect; none fixed it.** The cluster grew by
  re-filing, each time in more detail, over roughly a month. The mechanism is visible in the
  entries themselves: each was written by a task that *encountered* the contradiction while
  doing something else, and correctly refused to absorb it — but "record and move on" has no
  escalation, so nine recordings of a Very High item read the same as one. The fix here was
  a human deciding to run it as a task; nothing in the process would have done so.
- **Two of this task's own new tests were wrong on first run.** Neither was subtle, and both
  were caught by running them — but a test written and never seen to fail is the same class
  of artefact as the bite pin the reviewers rejected. The habit that caught them (run it,
  then break it) should be the default when writing a pin, not a reaction to a red run.
- **A claim was written into `f-` before it was verified.** An audit result about `t/` floor
  assertions was asserted, then the sweep was run to confirm it. It happened to hold, and
  the sweep surfaced a stale comment worth fixing — but the ordering was backwards, and this
  is the second task in recent memory to record it.
- **The `f-` checkpoint was refused once** because the review sections were written as `###`
  headings; the exec shape requires top-level `##`. Correct refusal, and the gate did its
  job — but the shape is stated in the skill and the mistake was avoidable.

## Key Learnings

### Technical Insights
- **The reachability property is the whole defect.** A recorded mode is exactly reachable
  from a git checkout under any umask iff `(recorded & 077) == 0`. Git preserves only the
  exec bit, so a checkout lands at `0666 & ~umask`; clamping that yields the recorded mode
  precisely when there are no group/other bits. A recorded `0444` under `umask 0077` gives
  `0600 → 0400` and sits permanently below a value it can never reach. Nine entries described
  symptoms of this; none named it.
- **The bracketing is not cosmetic.** `perms & ~$recorded == 0` parses as
  `perms & (~$recorded == 0)` and collapses to a constant that passes for compliant *and*
  violating files. The convention doc's own shorthand carried the unbracketed form — written
  during this task's `f-` phase, and corrected in `g-` after the security reviewer caught it.
  Writing the trap into the document that warns about the trap is a genuinely easy mistake.
- **"Preserve the destination's mode" needs an explicit failure vocabulary.** Mapping every
  `lstat` failure to a default is how a preserve-mode write ends up *narrowing* a host-owned
  file — the one thing it promises not to do. Only `ENOENT` may mean "absent"; `EACCES`,
  `ELOOP` and `ENAMETOOLONG` must croak.
- **Scope a refusal to the intent that needs it.** The symlink and non-regular-file refusals
  are attached to `'preserve'` only. Numeric callers keep replace-the-destination semantics,
  which two existing call sites rely on — a blanket refusal would have been a silent
  behaviour change dressed as a safety improvement.

### Process Learnings
- **The requirements phase can change the estimate by an order of magnitude, and that is the
  phase working.** The gap here was not estimation error to be tuned away; it was nine
  descriptions being reduced to one property. Sizing a cluster by its entry count sizes the
  *recording*, not the defect.
- **A test's green is only evidence if its red has been seen.** Applied to four pins here,
  and it changed the verdict on one of them.
- **Advisory lenses earned their place.** The five-reviewer round on `f-` produced the
  dangling-symlink fix (robustness), the bite-pin defect (robustness *and* improvements,
  independently), and the `chmod` reversal (best-practice) — none of which the security lens
  alone would have surfaced.

### Risk Mitigation Strategies
- Of the four High risks named in `a-`, three were live and all three were caught by the
  mitigation as written: the precedence trap (parenthesise *and* prove by failing), removing
  the only detector that ever fired (milestones 1 and 2 landed together, so the D3
  under-permissive accumulator existed before TC-8's floor was inverted), and the write path
  reaching adopter hosts (per-destination decisions, plus a regression assertion as a
  deliverable). The fourth — cheap green by widening — was never attempted.
- **Early warning that proved valuable**: `a-` recorded the measured baseline, including
  that TC-8 was green *for environmental reasons* (files hand-raised to `0444` in Task 252).
  Without that line the first green run would have looked like a passing gate.

## Recommendations

### Process Improvements
- **A backlog entry re-filed a third time is a scheduling signal, not a bookkeeping one.**
  Worth a periodic sweep for near-duplicate entries; a cluster is evidence the recording
  mechanism is being used as a substitute for the fix.
- **When writing a pin, break it before committing it.** Cheap, and it is the difference
  between a control and a comment.

### Tool and Technique Recommendations
- The two-arm clone harness (`umask-arm.sh`) and the mutation harness (`bite-scanners.sh`)
  are both worth reaching for again whenever a property is claimed to be
  environment-independent. Both are throwaway shell over a disposable clone; the
  `git stash create` + temporary-branch pattern used for the second arm keeps the working
  tree untouched.

### Future Work
- **No new backlog items are created by this retrospective.** The one adjacent decision that
  remains open — *"Decide whether fresh `install.bash` should clamp perms to the recorded
  ceiling"* — was already an entry before this task, was assessed here, and was deliberately
  kept as an owner decision. This task's two-arm run is new evidence for it: a bare clone is
  **not** `validate`-clean under either umask, and exactly one `fix-security` makes it so.
  That evidence has been folded into the entry.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-04
**Sign-off**: Completed by the maintainer with Claude Code

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (checkpoints `26c7dd45`, `93ebb292`,
  `4fa960b1`, `b9c06b12`, `a4df032f`)
- Execution: `f-implementation-exec.md` (`a80ffa6b`), `g-testing-exec.md` (`df29a537`)
- Plan reviews: `plan-reviews/`
- Changeset reviews: `changeset-reviews/implementation-exec/` (5 lenses),
  `changeset-reviews/testing-exec/` (2 lenses) — verbatim reports, each with an
  `# Author Response` block
- Convention homes for the invariant: `.cwf/docs/conventions/hash-updates.md`
  ("Recorded permissions are a ceiling"), `.cwf/docs/glossary.md`, `CLAUDE.md`
  § Security Model, `DESIGN.md`
