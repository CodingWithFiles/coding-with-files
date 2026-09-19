<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 277
     Plan revision: f671669c036d63f20beb8c2a979ca4685257e7f2   Run key: f671669c036d-1789823849
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- The fold drops three of classify's four line shapes; move the existing invocation instead: **applied in full.** The decision section is rewritten to MOVE, with the reasoning recorded rather than quietly swapped. `review-report-preserve` leaves Primary Changes entirely — no helper change at all. Your `attribution => undef` observation is what made this decisive: preserve *cannot* derive the line it would have had to print. Security and misalignment reached the same conclusion independently.
- D3d's refusal belongs in the script printer, not the library: **applied** — `security-review-classify` is now a Primary Change and carries the refusal, scoped to discovery mode; `classify_dir` stays a pure data-returning classifier that raises and exits nothing. Your note that `t/security-review-module.t` calls it with no `run_epoch` is exactly the contract break this avoids.
- The Author Response staging mechanism is unchosen: **applied** — `cwf-checkpoint-commit` stages the preserved run directory beside the wf file. Verified your reading: it stages only the wf file and commits without `-a`. This was owed by DD0 and I had dropped it.
- Note on `_unlink_guarded`'s caller count: you are right that it has ledger callers too, so "one caller" was conservative. Left as-is since the conclusion (not dead code) is unchanged.

**Improvements review — implementation plan, Task 277**

**Inputs read.** `d-implementation-plan.md` (whole). Prior plan files: `a-task-plan.md` (whole) and `b-requirements-plan.md` (whole), both declared written; `c-design-plan.md` read structurally via `cwf-markdown-reader sections` plus lines 25–304 (§ "What this task is actually fixing", DD0–DD5) — its later sections were not needed to settle any claim here. Prior-lens review (`plan-reviews/design/6824d8ffd277-1789823161/improvements.md`) read whole; marker confirms `Reviewer: improvements`, and it reviewed the **design**, not this file. All three of its design-phase findings are recorded applied and I confirmed each landed in `c-design-plan.md` (DD3 consolidated into `classify_dir` with no `source-stale` token, DD0's candidate list widened to the fold and the `Stop` hook, the FR8 honesty bullet). None is re-raised. `prior_round_lens_review` is `none — first round on this plan file`; `plan_change_committed` likewise; `plan_change_worktree` not supplied (file untracked at HEAD). I did **not** read the eight `plan_source_history` artefacts: every claim below is settled against the current source, which is the stronger check, and none of my findings turns on how a file got to its present state.

Codebase checks: `.cwf/lib/CWF/SecurityReview.pm` (`classify_dir`, lines 301–409), `.cwf/scripts/command-helpers/security-review-classify` (dir-mode printer, lines 262–324), `.cwf/scripts/command-helpers/review-report-preserve` (lines 230–400, 560–625), `.cwf/scripts/hooks/subagentstop-changeset-review-capture` (`read_existing`, line 255), `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (lines 75–110), `.cwf/docs/skills/plan-review.md` §§ 2 and 3, `.claude/skills/cwf-{implementation,testing}-exec/SKILL.md`, `.cwf/docs/skills/security-review.md`.

The plan is a genuine reduction in most of its parts: DD1 is a deletion, `_unlink_guarded` is kept rather than re-invented, DD5 mints nothing, and the `Stop` hook is correctly not built. No premise finding — the losses are real, the change should happen. Three findings, all on the fold.

---

### 1. The fold is costed as one `print` change, but it drops three of `security-review-classify`'s four dir-mode line shapes — and the cheaper move achieves the stated benefit with no helper change at all

**Where**: § Files to Modify, the `review-report-preserve` bullet ("print the classify token per lens … the fold's only helper change"); § Implementation Steps 3, last box; § Supporting Changes, "the three stdout-consumption points still resolve against the folded invocation".

`security-review-classify --dir` prints **four** line shapes (`security-review-classify:276–317`): per-lens `<reviewer>: <token>`, `missing: <reviewer>`, `changeset-context: present|absent|unreadable`, and `run-attribution: …`. `review-report-preserve` reproduces one and a half: `preserved`/`nothing to preserve (<state>)` per lens (`:373`, `:596`). The two it cannot reproduce cheaply are documented gates, not decoration:

- **`changeset-context:`** is acted on by both exec SKILLs (`cwf-implementation-exec/SKILL.md:178`, `cwf-testing-exec/SKILL.md:153`) and by `security-review.md` § "When the block is absent" — "never read it as a clean review". Nothing in preserve emits it; it reads the `# cap` record for a different purpose (`review-report-preserve:359`).
- **`run-attribution:`** is required to be named in the REDUCE summary (`plan-review.md:494`). Preserve **cannot** get it from the call it already makes: `classify_dir` returns `attribution => undef` whenever the caller supplies `run_epoch` (`SecurityReview.pm:405–408`), and preserve always supplies it and reads its marker `ttl => 'exempt'` — so resolving attribution inside preserve would report `marker-expired` for exactly the slow round the exemption exists for.

So the fold is either (a) larger than one print — preserve grows a second copy of classify's dir-mode printer plus its own attribution posture, i.e. two helpers spelling the same stdout contract, which is more surface than the plan's stated "reduction"; or (b) the skills keep calling classify at REDUCE anyway, in which case the fold saves no invocation and the plan's whole justification for it evaporates. Related and unaddressed: preserve exits 1 before printing any per-lens state on `marker-unusable`, `task-unresolved` and `allocation-failed` (`:230–348`), so folding puts the REDUCE's ability to read *any* verdict behind preserve's exit contract — the inverse of DD0's own criterion 4.

**Named simpler alternative, and it is already in the codebase**: leave both helpers alone and **move the existing `review-report-preserve` invocation from the Record step to the end of the REDUCE step**, immediately after the classify call (`plan-review.md:668–674` → after `:487`; same for `security-review.md:774` and both exec SKILLs at `:193` / `:168`). That is a prose reordering in four files — files the plan is already editing — and it buys the entire benefit the plan claims for the fold: the plan says itself that "the fold removes the *ordering* rule that every observed loss broke… That is the whole of the observed failure." Ordering is what the move fixes. Zero helper edits, `review-report-preserve` drops out of Primary Changes (4 files → 3), classify keeps its published exit contract and both gates keep their emitter.

**Trade-off, stated rather than asserted**: the move leaves two skippable prose invocations instead of one; the fold halves them. But the plan already concedes FR8 is unmet either way ("what it does not buy is non-skippability"), so the difference is between two skippable steps and one — against, on the fold's side, a helper that must grow a duplicate of another helper's output contract, a second place for the four line shapes to drift, and the REDUCE inheriting preserve's early exits. On R3 I would take the move. If the fold is kept regardless, the plan must name what emits `changeset-context:` and `run-attribution:` after the change, and the honest minimal form is to factor classify's printer into `CWF::SecurityReview` so there is one spelling rather than two — say so in § Files to Modify instead of "the fold's only helper change".

### 2. D3d's refusal is placed in `classify_dir`, where it costs a library contract change; the script printer is the smaller home

**Where**: § Files to Modify, the `CWF::SecurityReview.pm` bullet — "refuse (non-zero, with a `[CWF] ERROR:`) when attribution is unavailable".

`classify_dir` is a pure data-returning classifier: even the worst input it meets, an unopenable directory, is returned as `unreadable_dir => 1` with every lens in `missing`, not raised (`SecurityReview.pm:308–319`). It has two script callers plus direct unit-test callers, and `t/security-review-module.t:84` calls it with **no** `run_epoch` in a directory with no marker — precisely the shape the new refusal would reject. A "non-zero exit" is not a thing a library function has in any case.

**What to do**: put the refusal in `security-review-classify`'s dir-mode printer, which already owns the exit contract: after the `classify_dir` call at `:266`, refuse when `$res->{run_epoch}` is undefined — `[CWF] ERROR:` naming the attribution reason, exit non-zero, before the `missing:` loop at `:287`. That satisfies FR3(b) verbatim ("non-zero, `[CWF] ERROR:`-shaped… emits no `missing:` line"), is roughly three lines, and leaves `classify_dir`'s contract, its other caller and its unit tests untouched. **Trade-off**: an in-process caller other than the two scripts would not inherit the guard — there is none today, and preserve always passes an epoch, so the exposure D3d names (`security-review-classify --dir` standalone) is fully covered by the script-level placement.

### 3. The plan does not make the choice DD0 explicitly handed it: what re-stages the Author Response

**Where**: absent from the whole file; owed by `c-design-plan.md` DD0 § "How the Author Response reaches git" ("The implementation plan chooses the mechanism … what is settled here is that the mechanism must exist").

Verified: `cwf-checkpoint-commit` stages **only** the wf file (`:92`) and commits without `-a` (`:102`), so any edit made to a preserved report after preserve staged it is not in the commit. Preserve refuses a second copy with `destination-exists`, so there is no second-preserve route. Moving preservation to REDUCE (fold or move — this bites either way) widens the gap from a papercut to the normal case: every Author Response written after the REDUCE is left unstaged.

**Named minimal mechanism**: one additional `git add` of the preserved run directory in `cwf-checkpoint-commit`, beside the existing `git add $wf_file` at `:92` — no new component, no new helper, no change to preserve. **Trade-off**: it pulls a fifth hashed file into the changeset and makes the checkpoint stage a path it does not own today; against that, doing nothing means the committed review record systematically carries pre-response bytes, which is a silent loss of exactly the evidence this task exists to protect. Either resolve it in § Files to Modify or record explicitly that the response-staging gap is accepted and why — silence here reads as the decision having been dropped rather than taken.

---

### Not findings, recorded so their absence is not read as oversight

- **The `Stop` hook correctly not built.** The reasoning (marker carries neither family nor roster; `git add` from a hook) is the right call and matches what I argued at the design round.
- **DD1's sweep deletion and keeping `_unlink_guarded` for `extra_sweep`** is a clean reduction with no dead code — Step 1's explicit confirmation of the remaining caller is the right check to plan.
- **`read_existing` widening to carry the mtime** is forced, not optional: it closes its descriptor at `:263`, so an `fstat` inside it is the only non-check-then-use source of the mtime. No cheaper form exists.
- **The doc/test site list is not padding.** Every entry in Supporting Changes is either a documented spelling `b-requirements-plan.md` § Constraints names or a hash-manifest consequence of one.

```cwf-review
state: findings
summary: merging the preservation helper into the reconcile step is costed as a one-line print but silently drops two documented output gates the reconcile acts on, when simply running the existing preservation step earlier removes the ordering hazard with no helper change; a proposed refusal also belongs in the calling script rather than the shared library
```