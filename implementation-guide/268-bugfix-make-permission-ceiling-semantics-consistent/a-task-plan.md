# Make permission ceiling semantics consistent - Plan
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Baseline Commit**: c85237d1fd6d58e9b51029d3b47a530d4c72bd90
- **Source**: BACKLOG entry *"Close the permission-model contradiction once and for all:
  ceiling semantics consistent across validate, fix-security, the suite and git checkout"*
  (Very High; `BACKLOG.md:5484-5728`)
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make the recorded-permissions model self-consistent — one semantic, held the same way by
`cwf-manage validate`, `cwf-manage fix-security`, the test suite, and every CwF write
path — so that `prove -r t/` and `cwf-manage validate` are green on a fresh clone under a
restrictive umask, and the nine-entry backlog cluster collapses to one entry or none.

**Why (intent):** the project's documented model is a **ceiling** (recorded modes are an
upper bound; repair clamps, never raises), but the suite asserts a **floor** in one place,
the recorded modes for `.claude/agents/*.md` silently assume `umask 0022`, and five write
sites hand out `0644` regardless of umask. The result is a gate that goes red on the *more
secure* configuration. A permanently red — or environmentally green — gate stops being read
as a signal, which is the exact failure class CwF exists to close, running against CwF's own
suite. Eight successive backlog entries recorded the mismatch in ever more detail and none
fixed it; a ninth description is not the deliverable.

**Explicit request:** the user named one deliverable, verbatim: *"Close the permission-model
contradiction once and for all: ceiling semantics consistent across validate, fix-security,
the suite and git checkout"*. The backlog entry's own five-item Scope and four Completion
Criteria are carried into this task unnarrowed, including its write-path half
(`atomic_write_text`) and its retirement/fold-in list.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The full test suite passes on a fresh clone under **both** `umask 0077` and
      `umask 0022`, and no permission assertion in it changes verdict with the umask.
- [ ] Integrity validation reports clean on a fresh clone, with no recorded mode that only
      a permissive umask can produce.
- [ ] A tracked file sitting *below* its recorded mode is either visible to an operator, or
      its invisibility is recorded as a deliberate decision naming what still detects it —
      and whichever holds, it is held by a test rather than by prose.
- [ ] No CwF write path widens an existing destination's mode. Demonstrated against a
      `0600` destination under `umask 0077` for every write site that omits an explicit
      mode, since validation structurally cannot see these paths.
- [ ] The permission cluster in `BACKLOG.md` is one entry or zero, never nine; anything not
      fixed is folded into a surviving entry with its reason, not silently dropped.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: High
**Dependencies**: none external. Touches `.cwf/scripts/cwf-manage`,
`.cwf/lib/CWF/Validate/Security.pm`, `.cwf/lib/CWF/ArtefactHelpers.pm`,
`.cwf/security/script-hashes.json`, `t/cwf-manage-fix-security.t`, `install.bash`,
`.cwf/docs/conventions/hash-updates.md`, `CLAUDE.md` § Security Model, `BACKLOG.md`.

## Major Milestones
1. **Read path made self-consistent**: the suite asserts the ceiling everywhere it asserts a
   mode; the whole suite is audited for other floor-shaped assertions; recorded modes for
   the `.claude/agents/*.md` set are settled on their merits with the burden on the wider
   mode.
2. **Detection gap closed or recorded**: restrictive drift is either reported (distinct from
   a violation, never auto-raised) or documented as by-design invisible with its remaining
   detector named — with a reproducing test either way.
3. **Write path made non-widening**: `atomic_write_text` can express the three intents it
   needs (explicit mode / preserve destination / create under umask); each of the five
   omitting call sites is decided on its merits; a regression assertion holds that a write
   never widens an existing destination.
4. **Cluster retired**: the four superseded entries retired, the four fold-in candidates
   assessed and folded or kept with a stated reason, and the model stated once — in
   `CLAUDE.md` and `hash-updates.md` — matching the code.

## Risk Assessment
### High Priority Risks
- **Cheap green by widening**: the shortest path to a green gate is `chmod`-ing files up to
  their recorded mode (Task 252 did exactly this for eight agent files). It inverts the
  security posture, produces no diff line (git records only the exec bit), and does not
  survive the next checkout or clamp.
  - **Mitigation**: treat any change that raises a mode as requiring an explicit argument
    for the wider bits, recorded in the phase file. The backlog entry forbids both this and
    the "require a umask" variant; both prohibitions are restated here in full and carried
    into requirements.
- **Silently disabling the assertion being repaired**: the ceiling form
  `file_perms & ~$recorded == 0` is a Perl precedence trap — `==` binds tighter than `&`, so
  it collapses to a constant and passes for a compliant *and* a violating file. Found in the
  Task 250 review; it is the single most likely way this task lands looking correct and
  asserting nothing.
  - **Mitigation**: parenthesise, and prove the assertion by making it fail — exercise it
    against a deliberately over-permissive fixture in the same test, not only against a
    compliant one.
- **Removing the only detector that ever fired**: TC-8's floor is, by record, the only thing
  that has ever caught under-permissive drift (Tasks 238 and 243, both while `validate`
  reported OK). Inverting it to a ceiling without a replacement answers "why did nothing
  notice?" by deleting the thing that did.
  - **Mitigation**: milestone 2 lands in the same change as milestone 1, not after it.
- **Write-path change reaches adopter hosts**: the five omitting callers write a host's
  `.gitignore`/`.gitattributes`, a host's `CLAUDE.md`, `.claude/settings.json` and
  `BACKLOG.md`. A wrong mode here breaks an installed project, and `validate` cannot see any
  of it — none of these paths is in `script-hashes.json`.
  - **Mitigation**: per-destination decisions rather than one global default; the suite is
    the only available gate, so the regression assertion is a deliverable, not an option.

### Medium Priority Risks
- **Recording `0400` breaks install laydown**: `apply_exact_perms_or_die` sets the exact
  recorded mode after laydown, and `install.bash` copies under the installing user's umask.
  Narrowing the recorded value changes what a fresh install converges to.
  - **Mitigation**: the two install-path entries (Tasks 143, 185) are fold-in candidates for
    exactly this reason; assess them inside this task rather than leaving them to collide
    with it later.
- **Partial landing leaves a ninth entry**: the scope spans a read half and a write half that
  are genuinely separable, so the failure mode is landing one and re-recording the other.
  - **Mitigation**: see the decomposition check — subtasks under this task, with retirement
    of the cluster gated on all of them, never on the first.
- **The clamp manufactures the drift it is then blamed for**: editing a `0444`-recorded file
  leaves it `0600`; the sanctioned repair computes `0600 & 0444 = 0400`, strictly below
  recorded. Observed live while planning this task — `cwf-manage fix-security` clamped six
  Task 267 files, four of them `0444`-recorded, all four landing at `0400`.
  - **Mitigation**: this is evidence for milestone 1's recorded-mode question, not a defect
    to patch separately; carry the measurement into requirements.

## Dependencies
- None external. No third-party service, no other in-flight task.
- Internal: the recorded-permission convention (`.cwf/docs/conventions/hash-updates.md`,
  "recorded permissions are a ceiling" and `#fix-permission-drift-on-sight`) and `CLAUDE.md`
  § Security Model both state the model in prose; whatever is decided, they are part of the
  changeset, not left behind it.

## Constraints
- **Do not resolve this by `chmod`-ing files up to a recorded mode.** Restated in full
  rather than cited: raising permissions to satisfy an assertion is forbidden here whether
  or not it sticks, and under `umask 0077` the next checkout or clamp undoes it anyway.
- **Do not resolve this by requiring a umask.** Making the suite green by telling developers
  to run `umask 0022` fixes the symptom by loosening the environment.
- **Do not close this by recording it more precisely.** A better-written deferral is still a
  deferral; the completion criterion is a green suite.
- `fix-security` in its agent-runnable form must remain clamp-only. The convention's
  justification for letting an agent run it unprompted is precisely that clamping can only
  clear bits. The `exact` mode that raises already exists and is deliberately reserved for
  install-time laydown.
- git tracks only the executable bit, so no recorded mode may depend on a checkout
  preserving anything else.
- Perl core modules only; POSIX targets.
- Measured baseline, recorded so the next reader does not re-derive it: this repo runs
  `umask 0077`; all ten `.claude/agents/*.md` currently sit at `0444` (raised by hand in
  Task 252), so **TC-8 is green today for environmental reasons**. The two suite failures
  presently in `t/cwf-manage-fix-security.t` are TC-1 and TC-10 ("reports zero repairs"),
  caused by live Task 267 drift, now clamped on sight.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- What mode should `.claude/agents/*.md` record — and what, concretely, needs any bit wider
  than owner-read? The burden sits on the wider mode, not on the narrower one.
- Should restrictive drift be *reported* by validation as a distinct, non-violation finding,
  or recorded as by-design invisible? If reported, what is the exit-status contract, given
  that a provisioning finding is not a security finding?
- May any repair path ever raise a bit to the recorded value for non-executable data files,
  and if so, is that strictly a human action rather than an agent-runnable one?
- What vocabulary should `atomic_write_text` expose for the three intents (explicit mode /
  preserve the destination's current mode / create under the caller's umask), and what is the
  default for a caller that says nothing?
- What mode does each of the five omitting destinations want on its own merits — a host's git
  control file, a host's `CLAUDE.md`, `.claude/settings.json`, and `BACKLOG.md` plausibly
  differ?
- **Owner decision, raised by the backlog entry and not decided by it**: the
  `gitattributes-entries` artefact is new in Task 266, so CwF now *creates* `.gitattributes`
  at `0644` on a `umask 0077` host. Pass an explicit mode at `cwf-apply-artefacts:438` now
  (narrowing the write half to the four pre-existing callers), or accept the new destination
  into this task's write half deliberately?
- Should `install.bash` clamp to the recorded ceiling at the end of `post_install` so a raw
  fresh install validates clean, or is that coupling declined and the scope of "validate
  clean" recorded as the update/migration path only? (Fold-in candidates from Tasks 143/185.)
- Which of the four fold-in candidates survive as separate entries, and which are absorbed?
  Naming them is required; deciding is requirements/design work.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Three signals triggered — decomposition is recommended, with one condition.** The concerns
are genuinely distinct: (i) the read path (suite semantics + recorded modes), (ii) the
detection gap, (iii) the write path (`atomic_write_text` vocabulary and five host-facing call
sites), (iv) the cluster retirement. (i) and (ii) share a changeset by necessity — inverting
TC-8 without a replacement detector removes the only thing that has ever caught restrictive
drift — so they are one unit. (iii) touches different files, different risk (adopter hosts,
invisible to `validate`), and could land independently. (iv) is bookkeeping that must go
last.

The condition: the backlog entry's completion criterion is *"the cluster is one entry or
zero, never nine"*. Splitting into subtasks is compatible with that only if retirement is
gated on the whole set completing. Landing the read half and re-recording the write half is
exactly the outcome eight prior entries produced.

**Recommendation to the owner** — a decision, not a change already made: create two subtasks,
268.1 (read path + detection gap, milestones 1-2) and 268.2 (write path, milestone 3), with
milestone 4 retained here and run only after both close. Proceeding as a single task is
viable but carries the partial-landing risk above.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met, in one session (~1h50m against a 2–3 day estimate).

- The suite passes on a fresh clone under **both** `umask 0077` and `umask 0022`, with
  identical counts (102 files, 1847 assertions) and identical post-clamp modes.
- `cwf-manage validate` is OK in both arms after one `fix-security`; no recorded mode
  requires a permissive umask — all 89 recorded values now carry owner bits only.
- Restrictive drift is **reported** (D3 accumulator in `CWF::Validate::Security`,
  aggregated by `cwf-manage validate`, outside the exit code), held by tests TC-A7/A8/A9
  rather than by prose.
- No CwF write path widens an existing destination: `atomic_write_text` now requires an
  explicit `mode`, with `'preserve'` for the five host-facing callers, pinned by a
  call-site scanner that has been demonstrated failing.
- The backlog cluster is **one** entry (this task's own, retired at retrospective); eight
  were retired to `CHANGELOG.md`, three adjacent entries kept deliberately with reasons.

Decomposition: the recommendation was two subtasks; the owner chose a single task. The
partial-landing risk that recommendation guarded against did not occur — the read half,
the detection gap and the write half landed in one changeset.

## Lessons Learned
- **The estimate sized the recording, not the defect.** 2–3 days was derived from nine
  backlog entries. `b-requirements-plan.md` reduced them to one property — a recorded mode
  is exactly reachable under any umask iff `(recorded & 077) == 0` — after which four of
  five scope items became a data change. Sizing a cluster by entry count is sizing the
  wrong thing.
- **The measured baseline in Constraints was load-bearing.** Recording that TC-8 was green
  *for environmental reasons* (files hand-raised in Task 252) is what stopped the first
  green run reading as a passing gate.
- Three of the four High risks were live, and all three were caught by the mitigation as
  written. The fourth — cheap green by widening — was never attempted.
