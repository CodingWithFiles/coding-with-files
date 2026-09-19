# Namespace reviewer captures per run - Implementation Plan
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.1
- **Review Anchor**: af192601a3b7d878cd928411444f684c4585c767
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement Namespace reviewer captures per run following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## The one decision this plan owes the design

`c-design-plan.md` DD0 settled the *criterion* for the component that carries automatic
preservation and left the *choice* here. The qualifying candidates, weighed:

| Candidate | Meets FR8 fully? | Cost |
|---|---|---|
| **Move** the existing preserve invocation to the end of REDUCE | No — two skippable steps, but correctly ordered | **Zero helper changes**: a prose reordering in four files the plan already edits |
| Fold preserve *over* classify (skills call preserve instead) | No — one skippable step | Preserve must grow a second copy of classify's four-shape stdout contract, and the REDUCE inherits preserve's seven pre-classify `exit 1` paths |
| `Stop` hook | Yes — nothing to skip | Marker carries neither family nor roster; runs `git add` from a hook |
| New round-end component | Yes | A new component, which DD0 says must be justified against the other two |

**Decision: MOVE the invocation. Not the fold, and the `Stop` hook is not built here.**

An earlier draft of this plan chose the fold. Three lenses independently showed it costs
more than it saves, and the correction is recorded rather than quietly swapped:

- **The fold drops output the skills are required to act on.**
  `security-review-classify --dir` prints four line shapes; `review-report-preserve` prints
  one and a half. `changeset-context: present|absent|unreadable` has no analogue at all and
  is acted on by both exec skills ("never read it as a clean review"). `run-attribution:`
  is worse than absent — preserve *cannot* derive it from the call it already makes, because
  `classify_dir` returns `attribution => undef` whenever the caller supplies `run_epoch`,
  and preserve always does. Deleting the sweep makes attribution the *only* thing dating a
  report, so retiring its report line in the same change is exactly backwards.
- **The move buys the whole stated benefit anyway.** This plan's own rationale for the fold
  was that "the reports are in git before the author does anything else" — that is
  *ordering*, and ordering is what the move fixes. The fold's extra gain was one fewer
  skippable step.
- **The move is smaller**: `review-report-preserve` leaves Primary Changes entirely (four
  code files become three plus the checkpoint helper), classify keeps its published exit
  contract, and both output gates keep their emitter.

**FR8 and AC7 are NOT fully met, and that is an owner decision, not one this plan takes.**
Both the move and the fold leave preservation as a step a compacted session can skip; only a
hook removes it. AC7 asks for "a test that does not invoke the preserve helper by hand",
which no prose-carried mechanism can satisfy. **Disposition recorded here**: AC7 is restated
as what the move can verify — exactly one preserve invocation site per skill, immediately
after the classify call, checked by grep — and the residual is carried by the `Stop`-hook
backlog entry. If the owner wants AC7 as written, the hook must be built in this task; the
mechanical blocker to weigh is that the marker carries neither `--family` nor the lens
roster. (The other cost sometimes cited against a hook — "it runs `git add`" — is weaker
than it looks: the anti-pattern it leans on is about *deleting* without review, which is
what this task removes.)

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ArtefactHelpers.pm` — `begin_review_run`: delete the report sweep (step 1's
  `readdir` + `_unlink_guarded` loop over `*-review-output-<phase>.out`). `extra_sweep`
  entries are still removed, so `_unlink_guarded` stays and keeps its one caller. Rewrite
  the "THREE JOBS" header comment to two jobs, and the paragraph describing the sweep.
- `.cwf/lib/CWF/SecurityReview.pm` — `classify_dir` only. Move the `O_NOFOLLOW` open ahead of
  the dating; take the mtime from `fstat` on that descriptor; treat an undeterminable mtime
  as stale; use `mtime <= $run_epoch`. **Bookkeeping that must move with it**: `$found{$who}
  = 1` is set *only after* the stale `next`, or a previous round's report would suppress its
  own `missing:` line; and a **failed open still counts as found and classifies `error`** —
  that is Task 243 D9's deliberate decision that a planted symlink must never surface as
  `missing:`, and it is a read failure, not an undeterminable mtime. The function stays a
  pure data-returning classifier: it raises nothing and exits nothing.
- `.cwf/scripts/command-helpers/security-review-classify` — **this is where FR3's second half
  lives**, not in the library. After the `classify_dir` call, when the helper resolved
  attribution *itself* and got no epoch, refuse: `[CWF] ERROR:` naming the attribution
  reason, non-zero, before the `missing:` loop. Scoped to discovery mode, so
  `review-report-preserve` (which always passes `run_epoch` under `ttl => 'exempt'`) is
  unaffected. **This changes a published exit contract** — the helper's header says "0 on any
  successful run… a shortfall is a reportable state, not a helper failure", and
  `plan-review.md` binds a model to "a non-zero exit is a usage error, not 'no reports'".
  Both must be edited in the same change, and the relationship to the existing non-fatal
  `run-attribution: unavailable (<reason>)` line stated: that line remains for every other
  attribution shortfall; the refusal fires only where a report would otherwise be presented
  undated.
- `.cwf/scripts/hooks/subagentstop-changeset-review-capture` — `read_existing` returns the
  mtime taken from `stat $fh` **on the `O_NOFOLLOW` descriptor it already holds** (a path
  `stat` would follow symlinks and re-create the check-then-use pair this change removes
  elsewhere); a failed `fstat` returns an undefined mtime. The gate treats an existing report
  as stale only when **strictly older** than the marker epoch — see the asymmetry note below,
  the predicate here is `<`, not `classify_dir`'s `<=`. `(-1, …)` stays a refusal. FR6's
  `[CWF] WARNING:` covers **every** non-write path — marker unusable, scratch unavailable, no
  path formed, newline in target, unreadable existing target, failed write — and goes to
  **STDERR** in addition to `diag`, never stdout, which is the hook's block-decision JSON
  channel.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — `git add` the preserved run
  directory alongside the wf file it stages today. This is the mechanism DD0 required and
  left to this plan: preserve stages at REDUCE, the Author Response is written afterwards,
  `destination-exists` blocks a second preserve, and the checkpoint commits the index without
  `-a` — so without this the committed review record systematically carries pre-response
  bytes. Observed on this task's own phase b.
- ~~`.cwf/scripts/command-helpers/review-report-preserve`~~ — **no change**. The move needs
  none.

### Supporting Changes

**The invocation move** — in each of these four, `review-report-preserve` moves from the
Record step to immediately after the classify call at the end of REDUCE. The classify
invocation stays exactly where it is.
- `.cwf/docs/skills/plan-review.md` § "Preserving the reports" → end of § 2.
- `.cwf/docs/skills/security-review.md` — same move.
- `.claude/skills/cwf-implementation-exec/SKILL.md`,
  `.claude/skills/cwf-testing-exec/SKILL.md` — agent-steering files, so a stale invocation
  keeps being executed.

**Sweep prose that becomes false** (DD1 removes the sweep):
- `.cwf/docs/glossary.md` § run marker — "the same call sweeps the previous run's reports
  for its phase", and a reader cannot tell a fresh report "from one that survived the
  sweep". This is the terminology source of truth.
- `.cwf/docs/skills/plan-review.md` — § 0b's ordering claim and its exit-1 consequence
  sentence, **and** § 2's "before this, a report surviving the sweep classified exactly like
  a fresh one". Three sites, not one.
- `.cwf/scripts/command-helpers/plan-mechanical-check` and
  `.cwf/scripts/command-helpers/security-review-changeset` — both header comments describe
  the sweep at length ("a failed sweep leaves stale reports", "the sweep is deliberately
  NARROW"). These are the two `begin_review_run` callers and the first thing a maintainer
  reads. Both are hashed.
- `.cwf/lib/CWF/ArtefactHelpers.pm` — the "THREE JOBS" header becomes two. The replacement
  paragraph must record **why it is safe to stop removing reports**, in the
  `safe here because <invariant>` form: the scratch leaf is created `0700` through the
  mkdir-then-lstat-recheck triad and each report is written `0600`, so exposure is same-uid
  only. Nothing in CwF removes these files after this change, so that invariant is the sole
  remaining bound and this comment is where a future reader will look for it.

**Published contracts the classify refusal changes**:
- `security-review-classify`'s own header `Output:` / `Exit:` blocks.
- `.cwf/docs/skills/plan-review.md` § 2's "a non-zero exit is a usage error".
- `.cwf/docs/skills/security-review.md` § "Run attribution".
- `.cwf/docs/skills/best-practice-review.md` § Classification — states the classify
  invocation as a rule and spells it in a fenced block. Hash-recorded, agent-steering, and
  missing from the earlier draft entirely.

- `.cwf/security/script-hashes.json` — refresh **every** edited recorded file: the four code
  files, plus `plan-review.md`, `security-review.md`, `glossary.md`,
  `best-practice-review.md`, `plan-mechanical-check`, `security-review-changeset`.
- `t/artefacthelpers.t`, `t/security-review-module.t` (the `CWF::SecurityReview` unit tests),
  `t/security-review-classify.t`, `t/review-report-preserve.t`,
  `t/subagentstop-changeset-review-capture.t` — see `e-testing-plan.md`. (An earlier draft
  cited a non-existent `t/securityreview.t`; the mechanical check caught it.)

## Implementation Steps

### Step 1: Patterns first
- [ ] Re-read `begin_review_run`, `classify_dir`'s dating branch, `read_existing` + the
      monotonic gate, and `review-report-preserve`'s per-lens print loop.
- [ ] Confirm `_unlink_guarded` keeps a caller after the sweep goes (it does —
      `extra_sweep`), so nothing becomes dead code.
- [ ] Note the recorded permissions of each hashed file before editing; restore to the
      **recorded** value afterwards, not a bumped one.

### Step 2: Failing tests first
- [ ] FR1 regression, both families: write a report through the capture path, begin a second
      run for the same task and phase, read the first report's bytes back unchanged. Must
      fail on the pre-change code — capture the failure output for `f-implementation-exec.md`,
      since AC1 cannot be re-verified afterwards.
- [ ] FR1 second half: after the second boundary, a reviewer of the new run is still
      captured (not refused by the monotonic gate).
- [ ] The equal-mtime case, **fabricated** with `utime`, not timed for.
- [ ] The undeterminable-mtime case, and the no-attribution case.

### Step 3: Core implementation, in dependency order
- [ ] `classify_dir` first (DD3): it is the guard the other two rely on, and the only change
      that makes removing the sweep safe. Includes the `%found` bookkeeping.
- [ ] `security-review-classify`: the attribution refusal, scoped to discovery mode.
- [ ] `begin_review_run` (DD1): delete the sweep.
- [ ] The capture hook (DD2): run-scoped gate with strict `<`, three-way arm preserved,
      FR6 warning on every non-write path.
- [ ] `cwf-checkpoint-commit`: stage the preserved run directory.
- [ ] The move (DD0): in all four skill/doc files, the existing preserve invocation goes to
      the end of REDUCE, immediately after the classify call.

### Step 4: Documentation and manifest
- [ ] Every site in Supporting Changes, each resolved explicitly — rewritten or recorded as
      deliberately unchanged. Silence leaves a false statement in an agent-steering file.
- [ ] `cwf-manage recompute` for the edited recorded files, then restore recorded
      permissions.

### Step 5: Validation
- [ ] `prove -r t/` green.
- [ ] `cwf-manage validate` clean.
- [ ] **Source-level grep, not only artefacts**: search the tree for remaining prose
      describing the sweep, and for every `review-report-preserve` and
      `security-review-classify` invocation site. Each remaining hit must be accounted for
      as intentional — the smoke test over generated artefacts cannot see any of this,
      because none of it appears in the output.
- [ ] AC7 as restated: exactly one preserve invocation site per skill, immediately after the
      classify call.

## Code Changes

### `classify_dir` — the dating branch

Before (the guard the sweep was backstopping):

```perl
if (defined $run_epoch) {
    my @st = stat "$dir/$file";
    if (@st && $st[9] < $run_epoch) { warn ...; next; }
}
...
if (sysopen(my $rfh, "$dir/$file", Fcntl::O_RDONLY() | Fcntl::O_NOFOLLOW())) {
```

After (open first, date from the descriptor, fail closed — and note where `%found` is set):

```perl
if (sysopen(my $rfh, "$dir/$file", Fcntl::O_RDONLY() | Fcntl::O_NOFOLLOW())) {
    my @st = stat $rfh;                      # fstat: no second path lookup
    # STALE unless strictly newer than the run. An undeterminable mtime is
    # stale too: with the sweep gone this comparison is the only thing keeping
    # a previous round's verdict out of the current round's record, and the
    # two failure directions are not symmetric HERE — a wrongly-skipped report
    # is a loud `missing:` line, a wrongly-accepted one is a silent false
    # verdict.
    if (!@st || $st[9] <= $run_epoch) { close $rfh; warn ...; next; }
    $found{$who} = 1;                        # AFTER the stale next, never before
    ...
} else {
    $found{$who} = 1;                        # a planted symlink is NOT `missing:`
    push @{ $out{states} }, [$who, 'error'];
}
```

### The monotonic gate — and why its predicate differs

```
existing report present
  ├─ mtime <  marker epoch   → stale: diag, allow the write
  ├─ mtime undeterminable    → NOT stale: today's monotonic rule
  └─ otherwise               → today's monotonic rule (error → verdict only)
cannot read the target (-1) → refusal, unchanged, + [CWF] WARNING: on STDERR
```

**Strict `<` here, `<=` in `classify_dir`, deliberately.** The two consumers sit on
opposite sides of the same asymmetry. In the classifier a wrong "stale" costs a loud,
recoverable `missing:` line, so erring towards stale is safe. In the gate a "stale" verdict
*licenses a destructive overwrite*, so erring towards stale destroys a real report — and the
message that would overwrite it is routinely the reviewer's post-hand-back acknowledgement,
which is precisely the loss this task exists to prevent and which hit all five reports of
this task's own design round. A wrong "current" in the gate costs nothing: the monotonic
rule still admits a genuine verdict-bearing upgrade. So the predicate is **not** spelled
once; it is spelled twice, in opposite directions, and each site must carry this reasoning
in a comment.

**Deletes**: nothing. The sweep is a loop removed from inside `begin_review_run`; no named
symbol is deleted, and `_unlink_guarded` keeps its `extra_sweep` caller.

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

## Plan Review — implementation

Plan revision reviewed: `f671669c036d63f20beb8c2a979ca4685257e7f2`
Run key: `f671669c036d-1789823849`

Round note: capture worked for all five lenses this round. The launch prompt carried an
explicit instruction to end the turn on the report with nothing after it, which is the
mitigation for the known post-hand-back capture defect recorded in `BACKLOG.md`.

### Security Review

**State**: findings

Summary: replacing the classify invocation with the preserve helper drops the run-attribution and changeset-context disclosure lines that are now the only check on a report's age, and moving the staleness test past the found-marker would make a previous round's report record nothing at all instead of an absent capture

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/implementation/f671669c036d-1789823849/security.md`

### Best-Practice Review

**State**: findings

Summary: making an attribution shortfall a non-zero refusal contradicts the classify helper's published "shortfall is a reportable state, not a failure" exit contract and duplicates an existing non-fatal signal; and folding preserve over classify drops two documented output lines the skills act on, with neither helper's documented output block listed as a site to edit

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/implementation/f671669c036d-1789823849/best-practice.md`

### Improvements Review

**State**: findings

Summary: merging the preservation helper into the reconcile step is costed as a one-line print but silently drops two documented output gates the reconcile acts on, when simply running the existing preservation step earlier removes the ordering hazard with no helper change; a proposed refusal also belongs in the calling script rather than the shared library

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/implementation/f671669c036d-1789823849/improvements.md`

### Robustness Review

**State**: findings

Summary: the hook reuses the classifier's stale predicate although a wrong "stale" there permits an overwrite rather than a loud miss, so a re-sent acknowledgement can destroy a real report; the reordered classify loop leaves a planted-symlink report able to flip from a loud error to a silent absence; and moving preservation into round completion gives seven early-exit paths the power to erase the round's verdict table with no stated fallback

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/implementation/f671669c036d-1789823849/robustness.md`

### Misalignment Review

**State**: findings

Summary: swapping the reduce step's classifier call for the preserving helper drops the whole-round run-attribution line and the per-lens absence vocabulary that the skills are required to record, and the edit list names the preserve call sites rather than the classifier call sites it actually rewrites, missing one hash-recorded agent-steering doc entirely

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/plan-reviews/implementation/f671669c036d-1789823849/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned step executed. Three deviations, all recorded in `f-implementation-exec.md`:
`.claude/skills/*/SKILL.md` are not registered in `script-hashes.json`, which the plan had
assumed (so no hash refresh was owed for them); `CWF::SecurityReview::overwrite_licensed`
was added unplanned at the security lens's suggestion; and the preservation step was moved
before the classify rather than left where the plan put it.

## Lessons Learned
The plan's sequencing — failing tests first, then core implementation in dependency order,
then docs and manifest, then validation — held without rework, and the "patterns first"
step is what kept the change subtractive.

The plan's one bad assumption (that the exec `SKILL.md` files are hash-tracked) was cheap
here but is the recurring shape: assuming a file is covered by an integrity mechanism
without checking the manifest. `cwf-manage validate` is allowlist-based, so an unrecorded
file is invisible to it — absence of a complaint is not evidence of coverage.
