# Arm agent-scope with a seeded permitted set - Plan
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Baseline Commit**: bcc5c3376708a9b3eeeaaf83cf7ea68c6e1dcdfd
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Arm `agent-scope` with a seeded permitted set, so the reviewer read-only bound is
actually in force on a host rather than merely available to be typed.

**Why (intent):** Task 253 built the `agent-scope` plugin, filled in the reviewer
permits and flipped `ACTIVATION_DEFAULT` to `enforce` — but nothing calls
`tool-check-seed seed-agent-scope`. `scripts/install.bash` contains no `tool-check`
reference, `/cwf-init` seeds the *`bash`* plugin only, and `/cwf-config` offers
`<on|off|seed>`. The operative allowlist therefore exists only where a human has
typed the command, the lockout guard leaves the plugin inert everywhere else, and
`pretooluse-bash-tool-check --check` reports `inert: yes` on every host. The bound
that Task 252's incident motivated is in force nowhere.

The owner's ruling, recorded verbatim in Task 253's `a-task-plan.md`:
*"`ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the plugin. Both, not
either."* Half shipped. **The ruling is not open, it is unsatisfied** — it was
answered by a mechanism (DD2's rules-in-Perl, so the plugin had rules from load)
that the owner later reversed on its own merits, and the satisfaction argument at
`c-design-plan.md:212` went with it. It needs a new mechanism.

**Explicit request:** the owner selected this backlog entry verbatim —
*"`Arm agent-scope (feature) — unshipped half of Task 253: tool-check-seed
seed-agent-scope has zero callers, so the bound is in force nowhere.`"* — and the
entry's own Acceptance clause names the deliverables: *"Whatever is chosen must
produce a host where `--check` reports the bound loaded and non-inert, and must let
TC-V1's live half — unobserved in Task 253 — actually be observed. Verification must
happen in a **fresh session**: activation changes are read once at session start, so
a plugin raised mid-session is believed-on and absent."* The entry additionally
requires that two things Task 253 left partial be **settled** before arming: the
`git log` / `git status` exclusion, and the prescriptive (not observed) evidence
base for the permitted set.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] On a host that has completed the ordinary CwF setup path and has never had the
      seed command typed by hand, the tool-check diagnostic reports the `agent-scope`
      bound loaded, non-inert, and enforcing.
- [ ] The live half of Task 253's TC-V1 is **observed, not argued**: in a fresh
      session, a bounded reviewer's out-of-allowlist Bash call is denied and an
      in-allowlist one proceeds, with the captured output recorded in `g-`.
- [ ] The main agent's Bash is demonstrably unaffected on the same armed host — the
      narrow-scope guarantee the no-bypass posture rests on still holds.
- [ ] The permitted set in force is justified by what bounded reviewers are **observed**
      to run, not only by what the documentation instructs; every included and every
      excluded capability carries a recorded reason.
- [ ] A host that already carries a hand-authored or previously seeded set is not
      silently widened, narrowed or overwritten by whatever arming mechanism is chosen,
      and the operator can see which state their host is in.
- [ ] A developer whose host is armed by an upgrade is **told at the moment it happens**:
      that their bounded reviewers are now constrained where they were not before, where
      the file is, and how to turn it off both host-wide and for one project. The same
      statement reaches them in the release notes, not only on stdout.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: High
**Dependencies**: Task 253's shipped `agent-scope` plugin, `tool-check-seed
seed-agent-scope`, and `CWF::ToolCheck::resolve_activation`; a fresh Claude Code
session for verification.

## Major Milestones
1. **Settle the two partials**: decide the `git log` / `git status` question against the
   config baseline's stated minimum, and replace the prescriptive evidence base with
   observed reviewer invocations.
2. **Re-derive DD15**: establish whether the constraint forbidding an `agent-scope`
   branch in `cwf-init`/`cwf-config` survives the loss of its premise.
3. **Choose and build the arming mechanism**, including its behaviour on a host that
   already has a set.
4. **Verify live in a fresh session**: `--check` non-inert, TC-V1's live half observed,
   main-agent Bash unaffected.
5. **Rollout**: tell the developer their reviewers are now bounded where they were not,
   and give both scopes of the off switch — on the arming path itself and in the release
   notes.

## Risk Assessment
### High Priority Risks
**Direction of change, stated first because it decides which risks are real.** Arming
strictly **narrows** what bounded subagents may do. Before it, a reviewer's Bash is
unbounded; after it, a reviewer's Bash is confined to an allowlist. There is no direction in
which arming makes the host less safe, so "the bound is now on" is not a hazard to mitigate
— it is the deliverable. The only way this change degrades anything is by narrowing **too
far**, which is Risk 1 below and the sole downside worth a register entry.

What the developer is owed is therefore a **notice, not a gate**: their reviewers just
became more constrained, here is where the file is, and here is the off switch at both
scopes. That is a requirement (`b-` FR9), not a mitigation, and it is tracked there.

- **Risk 1 — A wrong permit denies a check and looks like reviewer misbehaviour**: a
  bounded reviewer denied a read it needs reports "check not performed", which reads as
  a lazy agent rather than a broken permit. The unquoted-title denial in Task 253 is the
  worked example, and it came from exactly the prescriptive evidence base still in place.
  This is the *only* way arming can leave a host worse off than before.
  - **Mitigation**: derive the set from observed invocations; sweep the instruction corpus
    for capabilities CwF itself mandates; assert every shipped example against its pattern;
    make the diagnostic's dropped-rule report part of the verification, not an afterthought.
- **Risk 2 — Verification that cannot see what it claims to test**: activation is read
  once at session start, so a plugin armed mid-session is believed-on and absent. Task
  253's TC-V1 live half went unobserved for this reason.
  - **Mitigation**: verification runs in a fresh session, as a hard gate in `e-`/`g-`;
    a reasoned argument is not an acceptable substitute for captured output.

### Medium Priority Risks
- **Risk 3 — Overwriting an operator's own set**: `seed-agent-scope` is create-once
  precisely because deletion is the security-preserving edit for an allowlist. Any
  arming mechanism that runs on upgrade meets hosts whose file already exists, possibly
  hand-edited.
  - **Mitigation**: preserve create-once semantics; make the pre-existing-file case an
    explicit, tested outcome rather than a fall-through.
- **Risk 4 — DD15 re-derived carelessly in either direction**: honouring a constraint
  whose premise is gone forecloses the narrower mechanism; discarding it without
  re-derivation loses whatever else it was protecting.
  - **Mitigation**: read DD15 in place, state what it rested on, and record the
    re-derivation as a decision in `c-` either way.

## Dependencies
- Task 253's shipped plugin, seeder subcommand and `--check` diagnostic (all in tree).
- `.cwf/docs/skills/cwf-agent-shared-rules.md`, `subagent-tool-selection.md` and
  `shell-hygiene.md` — the documents the current permitted set was derived from, and
  whose instructions any change to the set must stay coupled to.
- Observed reviewer Bash traffic, needed for the evidence base. Its availability is the
  one input not already in the repository.
- A fresh Claude Code session, owner-run, for the live verification.

## Constraints
- POSIX-only, core Perl modules only.
- The permitted set may be widened only by a **trusted** layer; the checked-in layer may
  only narrow. This is why the seeder targets `$HOME` and not the repo, and it bounds
  where any new mechanism may write.
- **`seed-agent-scope` is create-once and must stay so.** For an allowlist, deletion is
  the security-preserving edit, so `merge_seed`'s "re-add absent ids" behaviour runs the
  unsafe way here. Do not replace create-once with a merge.
- **A deny reason must never carry layer content or the disarm recipe.** The plugin's
  refusal text is read by the bounded subagent — the party under restriction. Remediation
  belongs on operator-invoked surfaces (`--check`, rollout docs) only.
- **Do not weaken the bound to make verification easier.** Turning `enforce` down, adding
  a bypass hatch, or widening a permit to get a green run defeats the task.
- The system is dogfooded: whatever is armed binds this repository's own reviewers.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- **Which surface arms the plugin?** `scripts/install.bash` / `cwf-manage update`
  (the default becomes host-wide on upgrade), `/cwf-init` only (leaves existing installs
  unbounded and silently so), or both with different roles? The backlog entry names the
  first two as the only candidates in the current design. Per-**agent** scoping via
  `~/.cwf/tool-check/{slug}/` is filed separately and is not built here — but note that
  per-**project** control already exists and is not an open question: the trusted
  project-local layer (`{root}/.cwf/tool-check/agent-scope/settings.local.json`) outranks
  the user-global one and can set `activation: "off"`
  (`.cwf/lib/CWF/ToolCheck.pm:343-345`). It is deliberately untracked — a checked-in
  `off` is ignored (`:327-328`), because a repo that could commit its own disarm is the
  hostile-repo case the trust asymmetry exists to prevent.
- **Does DD15 survive?** It forbids an `agent-scope` branch in `cwf-init`/`cwf-config`
  and was written when DD2 had no seeder. Its premise is gone — is the constraint still
  load-bearing for another reason, or is it retired?
- **Are `git status` and `git log` in the shipped set?** TC-P1's git limb is denied
  today, which diverges from the config baseline's stated minimum. `git log`/`git show`
  are excluded on a substantive read-only argument (`--output=<file>`, `--ext-diff`);
  `git status` is excluded as "a want, not a need". Arming without deciding this denies
  reviewers a check they currently perform.
- **What evidence base replaces the prescriptive one?** How are observed reviewer
  invocations to be collected, and what is the bar for a capability to earn a permit?
- **What happens on a host whose set already exists?** Leave untouched and report,
  report-and-prompt, or narrow-only reconcile?
- **Where does the developer learn what changed and how to opt out?** The arming path's own
  output, `--check`, the release notes — and in what words? **Resolved in principle: a
  notice, not a gate.** Arming only ever narrows what bounded subagents may do, so there is
  no direction in which it makes a host less safe and nothing to ask permission for; what
  is owed is that the developer knows their reviewers changed and can act on it. Editing a
  JSON layer file is already the documented way to configure this system
  (`.cwf/docs/tool-check-rules.md`), so the notice is sufficient. What remains open is the
  wording and which surfaces carry it.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, 2-3 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — yes: the arming surface, the permitted-set content, and the existing-host reconciliation.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — no. Arming only narrows what bounded subagents may do, so there is no component here whose failure makes a host less safe than it is today; the one degradation mode is a too-narrow set (Risk 1), which is content, not a separable component.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — no. The set's content and the arming surface must be decided together: arming a set derived from the wrong evidence is the failure mode the backlog entry warns about, and settling the set without arming it repeats Task 253.

**Verdict**: 1 signal triggered; decomposition **declined**. *What* is armed and *where* it
is armed from cannot be sequenced apart without shipping another half, which was Task 253's
defect exactly. The complexity is carried by the design phase and by the fresh-session
verification instead.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
