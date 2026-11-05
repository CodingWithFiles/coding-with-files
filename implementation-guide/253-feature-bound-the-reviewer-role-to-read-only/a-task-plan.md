# bound the reviewer role to read-only - Plan
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Baseline Commit**: 682d71177065c3c9d1eb59cf528d2e2c067aa007
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Bound the reviewer role to read-only.

**Why (intent):**

**A reviewer reads an artefact and reports on it. Mutating the tree is outside the role —
always, by any means.** The `Bash` grant exists so a reviewer can *verify a claim* against
the tree rather than assert it; that capability is worth protecting and must not be
withdrawn. What must end is the reviewer's ability to *change* the thing it is reviewing.

Today nothing bounds it. A reviewer subagent holds `Bash` with no constraint, in a working
tree the author is mid-task on.

In Task 252 that came due: a design-phase plan reviewer verified a git-pathspec claim by
building a scratch repository **in the repo root** — `git init`, `git add`,
`git commit -m init` — producing commit `018751c` (author `t <t@t>`) on the live task
branch, sweeping in a stray one-byte `wf.md` fixture and every untracked task stub, and
becoming the branch tip. Nothing was lost, but the only thing that caught it was the author
noticing an unexpected line in the next checkpoint's `git status`.

**That incident is evidence, not specification.** It is one route to the harm; `rm -rf`,
`> file`, `mv`, `python3 -c` and `curl` are others, several worse. A bound built around the
observed commands would leave every unobserved one open, and would satisfy its own
acceptance criteria while doing so. The requirement is the invariant, and the incident is
the reason we now know we need it.

The control already exists and ships **inert**: `CWF::ToolCheck::Plugin::AgentScope` is an
allow-on-match, fail-closed, subagent-scoped Bash allowlist, wired into
`pretooluse-bash-tool-check`, with `ACTIVATION_DEFAULT => 'off'` and no rules ever authored.
Its disposition is exactly right for this: **non-match denies**, so a role bound expressed as
an allowlist refuses the unenumerated case by construction. This task supplies the rule set
and arms it.

**Explicit request:** From the owner, verbatim:
- "Author the reviewer allowlist under `.cwf/tool-check/agent-scope/` and arm activation.
  Read-only git (`diff`, `log`, `show`, `ls-files`, `rev-parse`, `merge-base`, `cat-file`,
  `hash-object`, `diff-tree`), the CwF read helpers (`cwf-markdown-reader`, the resolvers),
  and the standard read tools. Not `init`, `add`, `commit`, `reset`, `checkout`, `rm`, `mv`."
- "Decide whether a fixture repo is permitted at all, and if so bind it to the scratch dir —
  the reviewer's need was legitimate, and the failure was location, not intent."
- "**Decided by the owner**: `ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the
  plugin. Both, not either." *(The token `'on'` is not valid — the state set is
  `off|observe|enforce`; see Open Decisions. The intent is unambiguous, the token is not.)*
- "Consequence to handle in rollout, not to discover: once both land, every consuming
  project's reviewers become bounded on upgrade. … Worth a release note regardless."
- "magic configuration shouldn't be kept in code unless we know it will never need to be
  changed. don't forget the majority of CwF users **are not us**."
- Owner framing: "very important for both correctness and security."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

### Why this task was recreated, and what it cost

This began as task 253 typed **`chore`** — a label taken verbatim from the BACKLOG entry and
passed explicitly to `/cwf-new-task`, which **bypasses type inference entirely**. The chore
step set is a/d/e/f/g/j: no requirements phase, no design phase, and therefore no design
review of a rule set that *is* a protection boundary.

The consequence was not hypothetical. Written under that label, the plan's first success
criterion read "a subagent attempting the Task 252 failure — creating or advancing git
history in the working tree under review — is refused": **the incident, written as the
criterion.** A git-only rule set satisfied it completely while leaving `rm -rf`, redirection
and arbitrary code untouched. Five plan reviewers examined that plan and none caught it,
because there was no requirement for it to be checked against — they reviewed the plan
against itself.

The chore/feature tension was raised at creation and then under-sold as an aside, and its
consequence was later recorded in the plan as "a decision, not an oversight" — dressing an
omission up as an owner ruling. Recorded here because the mislabel, not the rule set, is
what actually caused the wrong work.

The BACKLOG entry still reads `### Task-Type: chore`; `backlog-manager modify` supports only
`--priority`, so it is corrected when this task retires the entry.

## Success Criteria

<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->

**Written against the invariant, not the incident.** The test each of these had to pass:
*would a bound that blocks only the Task 252 commands satisfy it?* If yes, the criterion is
incident-shaped and was rewritten. That check is the whole reason this task exists in its
current form.

- [ ] A reviewer subagent cannot change the state of the tree it is reviewing by **any**
      means available to it — not merely by the means already observed. A newly-invented
      route is refused without anyone having had to anticipate it.
- [ ] A reviewer can still verify a claim against the tree. The class of check that produced
      a load-bearing finding in Task 252 still succeeds, unchanged and unprompted.
- [ ] A refusal tells the reviewer's author what was refused and how to permit it, without
      leaving the session — and the means of permitting it lies outside what can be refused.
- [ ] A project that has done nothing to arm the bound is nonetheless bound, and can
      determine from one command whether it is, and what decided that.
- [ ] The set of permitted operations can be changed by someone who is not a CwF maintainer,
      without editing CwF's code, and their change survives a CwF upgrade.
- [ ] A project upgrading into this can discover — before it is surprised — that its
      reviewers are now bounded, what a refusal looks like, and how to widen or lift it.
- [ ] Nothing a CwF reviewer legitimately does today is refused, established against
      observed reviewer behaviour rather than against a description of it.

## Original Estimate
**Effort**: 2–3 days
**Complexity**: Medium-High. The mechanism is built and tested; the difficulty is that both
failure modes are silent — an over-tight bound reports nothing amiss while breaking every
consuming project's reviewers, and a disarmed bound behaves exactly like today. It sits on
the hot path of every subagent `Bash` call.
**Dependencies**:
- `CWF::ToolCheck::Plugin::AgentScope` + `CWF::ToolCheck` (shipped Task 241). Mechanism
  unchanged; this task supplies the rule set, its home, and the activation default.
- `CWF::Common` — already holds the reviewer roster (`reviewer_and_family_from_agent_type`)
  and scratch containment (`scratch_parent`, `path_contained`). Neither is re-declared.
- `pretooluse-bash-tool-check` registration — rule edits are live per call, but an
  **activation** change is only believed in a new session.
- `.cwf/security/script-hashes.json` for anything under `.cwf/` this task adds or edits.
- The install path, for "install arms the plugin".

## Major Milestones
1. **State the invariant as a requirement** with acceptance criteria that a
   block-only-what-we-saw implementation fails. This is `b-`, and its absence is why the
   first attempt went wrong.
2. **Design the bound**: what "read-only" admits, where the rule set lives so that
   non-maintainers can change it, and how it is trusted without granting that trust to any
   cloned repo. This is `c-`, and it is the phase the `chore` label removed.
3. **Establish observed reviewer behaviour** as the evidence base for the permitted set.
4. **Implement and arm**, both halves together.
5. **Prove both directions** — the harm is refused, the capability survives — and prove the
   bound is actually *on*, which is a separate assertion from either.
6. **Ship the consequence**: `h-rollout.md` now exists for this.

## Risk Assessment
### High Priority Risks
- **Risk 1 — Scope drifts back to the incident.** It already did once. Every downstream
  artefact will be tempted to reason about `git commit`, because that is the concrete story.
  - **Mitigation**: `b-` states the invariant as the acceptance-bearing requirement; the
    criteria above are written so an incident-shaped implementation fails them; the design
    review in `c-` reviews the *posture*, not the command list.
- **Risk 2 — An over-tight bound breaks reviewers in every consuming project on upgrade.**
  Allow-on-match and fail-closed: the unenumerated case denies. That is the desired property
  and simultaneously the blast radius.
  - **Mitigation**: derive the permitted set from observed behaviour; widening lives in a
    layer a non-maintainer owns; the release note ships with it; the main agent's `Bash` is
    never denied, so the repair path is always open.
  - **Not mitigated by weakening the bound.** A denial is the protection working. The
    instinct to minimise denials is what produced a catch-all permit last time.
- **Risk 3 — The bound is silently absent.** Activation is not integrity-checked, and the
  `agent_id`/`agent_type` payload fields it keys on are undocumented harness surface: if a
  build stops supplying them, every call reads as main-agent and the plugin abstains —
  failing **open** despite being fail-closed, with no `validate` signal.
  - **Mitigation**: stated as a residual, not claimed closed. A **positive** arming assertion
    (something must report the bound loaded and non-inert) is a distinct acceptance criterion,
    because every silent-absence mode otherwise looks identical to a clean run.

### Medium Priority Risks
- **Risk 4 — A command line is a parsing problem, not a matching problem.** Quoting, compound
  operators, redirection, substitution and indirection all defeat naive matching. The
  disposition is right (non-match denies) but a loose rule still admits a trailing mutation,
  and a quote-blind one refuses ordinary commands.
  - **Mitigation**: an explicit design obligation in `c-`, with adversarial cases in `e-`.
- **Risk 5 — Arming mid-session gives false confidence.** Registrations are read once at
  session start; a plugin raised to enforcing mid-session is believed-on and absent.
  - **Mitigation**: verification happens in a fresh session, or is reported as unverified.
- **Risk 6 — Hot-path cost.** The bound is evaluated on every subagent `Bash` call under a
  shared wall-clock budget with a `timeout => 5` backstop.
  - **Mitigation**: keep the rule set small; measure and record the added latency rather than
    inventing a threshold.
- **Risk 7 — The role label is repo-authored.** Whatever identifies "a reviewer" is defined
  in clone-travelling files. A hostile repo cannot grant itself a permitted entry, but it can
  name its agent to land wherever the rules are weakest.
  - **Mitigation**: prefer roles the operator controls; ensure the weakest bucket is not the
    unnamed default — the failure direction to check is *escape by not matching*, not
    *forgery of a bounded name*.

## Dependencies
- **External**: Claude Code's undocumented PreToolUse `agent_id`/`agent_type` fields. The
  entire subagent/main-agent split rests on them.
- **Technical**: the `ToolCheck` layer and trust model; the install path; the hash manifest;
  the gitignore entry for `.cwf/tool-check/*/settings.local.json`.
- **Depends on this**: the next task that runs reviewers. The BACKLOG status reads "take
  before the next task that runs reviewers", which is why it is Very High.

## Constraints
- **`Bash` must not be withdrawn from reviewers.** Read-only verification is the capability
  being protected, not the one being removed.
- **The rule set is configuration, not code.** It must be changeable by someone who is not a
  CwF maintainer, without editing Perl, and their change must survive an upgrade. This is an
  owner ruling and it constrains where the rule set can live.
- **The layer power inversion is binding.** For an allow-on-match plugin only the *trusted*
  untracked layers may widen; the checked-in, clone-travelling layer may only narrow, and may
  raise activation at most to `observe`. This is what makes the "where does it live" question
  hard, and it may not be relaxed by simply granting the checked-in layer more power.
- **Dispositions are code, not configuration** — no settings file can change allow-on-match
  or fail-closed.
- **This is a guardrail, not a boundary.** The hook is fail-open at its own edge; a
  fail-closed plugin's disposition governs only its own failure. The task must not claim to
  have built a security boundary.
- POSIX-only, core Perl modules only, `use utf8;`, British spelling in prose.

## Open Decisions

- **What does "read-only" admit?** Is the bound a closed allowlist over command heads with
  every unenumerated head refused, or something narrower? The success criteria demand the
  former's *property*; whether the whole argument space is audited for every permitted head,
  or only for the ones where it is known to matter, is a design question.
- **Where does the rule set live, given that it must be user-changeable and must travel, but
  the one clone-travelling file at the owner's named path may only narrow?** Naming the
  question, not answering it: the module was tried and rejected by the owner, and the
  untracked layers do not travel.
- **How is a shipped rule set trusted at runtime without granting that trust to an arbitrary
  cloned repo?** Related to the above and not identical to it.
- **Is a fixture repo permitted at all, and if so bound to what?** The owner asked this
  directly. Sub-question first: can a subagent call even present a working directory outside
  the project root — if not, a `cwd`-keyed answer is unreachable.
- **What identifies "a reviewer", and what happens to every other subagent?** `Explore`,
  `general-purpose`, `Plan` and user-defined agents are also subagents holding `Bash`.
- **What is the activation default?** The owner said `'on'`; the valid set is
  `off|observe|enforce`. Which, and does a release ship at `observe` first?
- **How is observed reviewer behaviour collected?** The two available sources have opposite
  defects: one records no command text, the other records command text that "routinely
  contains credentials".
- **Does the release ship the bound and the default flip together, or staged?**

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 2–3 days.
- [ ] **People**: >2 people on different parts? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — (a) defining the read-only bound,
      (b) siting a user-changeable rule set inside a trust model that resists it,
      (c) the activation default and install arming, (d) collecting the evidence base.
- [x] **Risk**: high-risk components needing isolation? Yes — arming a fail-closed check by
      default binds every consuming project on upgrade, and the blast radius of an over-tight
      bound dwarfs the rest of the task.
- [ ] **Independence**: separable parts? Not usefully — the owner has ruled that the rule set
      and the arming ship together, and a rule set without arming is inert.

**Two signals triggered; decomposition not recommended.** Both share the single arming seam
the owner ruled ships in one piece. The complexity is handled by the requirements and design
phases this task now has — which is the mitigation the `chore` step set removed, and the
direct cause of the first attempt's failure.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 253
**Blockers**: None. The open decisions above are for `b-`/`c-` to resolve, which is what
those phases are for.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**5 of 7 success criteria met, 1 partial, 1 not met.** The table is at
`j-retrospective.md` § "Executive Summary". Criterion 4 — *"a project that has done nothing to
arm the bound is nonetheless bound"* — is **not met**: the release ships inert. Criteria 2 and
7 are partial (no `git log`/`git status` in the shipped set; the evidence base is prescriptive
rather than observed).

Delivered against the explicit request: the rule set, its home, the trust model, `--check`,
the documentation and 1,461 passing tests. **Not delivered**: the second half of *"both, not
either"* — nothing arms the plugin.

Estimate 2–3 days, actual 2. On target, and misleading: the estimate assumed the work was
authoring a rule set, and the rule set was the cheapest part.

## Lessons Learned

**Rewriting one sentence was the highest-value act of this task.** The predecessor's first
criterion was the incident written as a criterion — *"a subagent attempting the Task 252
failure … is refused"* — which a git-only rule set satisfies while leaving `rm -rf`,
redirection and arbitrary code untouched. The test that caught it generalises: **state the
cheapest implementation that would tick the box, and check that it does not.**

**The `chore` mislabel, not the rule set, caused the first attempt to fail.** A type taken
verbatim from a BACKLOG entry and passed explicitly to `/cwf-new-task` bypasses inference, and
the chore step set has no `b-` and no `c-`. Five plan reviewers then reviewed that plan against
itself, because no requirement existed to check it against. **Reviewers cannot supply a missing
requirement.**

**The open decisions listed here were the right ones, and one of them came back.** "What is the
activation default?" was answered (`enforce`). "Does the release ship the bound and the default
flip together, or staged?" was answered by `c-` DD2 and then **un-answered** when the owner
reversed DD2 — which nothing detected until `f-`.
