# Arm agent-scope with a seeded permitted set - Requirements
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Specify what must be true for the `agent-scope` bound to be **in force on a host**, not
merely available to be typed — the unshipped half of Task 253's owner ruling
(*"`ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the plugin. Both, not
either."*). See `a-task-plan.md`.

**Inherited prohibitions, restated in full because a prohibition reduced to a citation
reads as permission:**
- **`seed-agent-scope` is create-once. Do not replace it with a merge.** For an
  allowlist, deletion is the security-preserving edit, so `merge_seed`'s re-add-absent-ids
  behaviour runs the *unsafe* way here.
- **A deny reason must never name the disarm key, the writable layer paths, or any layer
  content.** Its reader is the bounded subagent — the party under restriction.
  Remediation belongs on operator-invoked surfaces (`--check`, rollout docs) only.
- **The permitted set may be widened only by a trusted layer.** The checked-in
  (clone-travelling) layer may only narrow, and may never narrow to empty.
- **Do not weaken the bound to make verification pass.** No turning `enforce` down, no
  bypass hatch, no widening a permit to get a green run.

**Most of this task is verification and wiring, not construction.** The plugin, the
seeder, the lint, the `--check` diagnostic and the lockout tests all ship. Requirements
below say so where they say so, because a requirement that reads as new work invites `c-`
to rebuild something that exists.

## Functional Requirements
### Core Features
- **FR1 — An ordinary setup path arms the plugin, and confirms it armed.** After the setup
  path a user is expected to run, and with no hand-typed seed command, the `agent-scope`
  permitted set exists in a trusted layer and the plugin is loaded, non-inert and
  enforcing. Arming that *reports success while leaving the host inert* is a failure of
  this requirement, not a partial success: `load()` marks the plugin inert when the lint
  keeps no rules (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:617-622`), and an inert
  plugin abstains silently.
  - *Acceptance (a)*: on a host prepared only by the ordinary path,
    `pretooluse-bash-tool-check --check` reports `agent-scope` with a non-empty rule set,
    `inert: no`, and activation `enforce`.
  - *Acceptance (b)*: the arming path itself loads back what it just wrote, asserts a
    non-empty kept set, and reports loudly on an operator surface if the host would be
    inert. Fail-closed, not fail-silent.
  - *Acceptance (c)*: **if** the chosen surface touches `cwf-init` or `cwf-config`, `c-`
    restates in full whatever survives of DD15 and cites the ruling that made it
    conditional (see FR2). If it does not, DD15 is untouched and nothing is owed.
  - *Not fixed here*: **which** surface does the arming — that is `c-`'s to choose from
    the candidates in `a-task-plan.md`. Note for `c-`, not a requirement:
    `scripts/install.bash:280-291` already carries a post-install block that invokes an
    idempotent helper unconditionally, added precisely because a raw install has no
    `/cwf-init` or `cwf-manage update` completion caller. One call added to an existing
    block is the likely shape; no new component is required.

- **FR2 — DD15's `f-` prohibition is conditional, and its premise is already gone by
  ruling.** DD15 forbade an `agent-scope` branch in `tool-check-seed`,
  `.claude/skills/cwf-config/SKILL.md` and `.claude/skills/cwf-init/SKILL.md`. Task 253's
  own owner ruling retired the first limb and made the rest conditional: *"The prohibition
  on drive-by edits to `cwf-config`/`cwf-init` stands unless writing the defaults requires
  them"*
  (`implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/c-design-plan.md:1374-1376`,
  the decision that reversed DD2 and put the seeder back in scope).
  - *Acceptance*: discharged through FR1 acceptance (c). This is grounding for that
    clause, not a separate deliverable — DD15 only bites if `c-` picks that surface.

- **FR3 — The permitted set is decided on evidence of what reviewers actually need, in
  both directions.** Task 253's set was derived from what CwF's documents *instruct*
  rather than from what reviewers *run*; the unquoted-title denial is the worked failure
  (`implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/j-retrospective.md`).
  Two instruments, because each is one-sided:
  - **Under-permitting** is detected by shipped machinery: `observe` activation downgrades
    a deny to an abstain and records the would-be-deny
    (`.cwf/lib/CWF/ToolCheck.pm:400-458`), which the hook persists to a size-capped
    `observe.log`. Running this repo's own reviewers with the candidate set at `observe`
    falsifies "the set is too narrow" without new instrumentation. The record deliberately
    carries plugin id, outcome, kind and layer **only, never the command text** — so it
    flags that a permit is missing and does not name the invocation; the transcript
    supplies that, and only for the calls it flags.
  - **Over-permitting** never fires under `observe`, so every exclusion keeps the argued
    reason Task 253 already wrote (`AgentScope.pm:222-231`), re-derived against this
    standard rather than inherited.
  - **The instructed-but-unobserved capability has a stated tie-break**, because silence
    here is how the evidence reform under-permits into Risk 2. A capability that the
    shipped instruction corpus *mandates* for bounded reviewers but that no observed run
    happens to exercise is **either** permitted with `instructed, unobserved` recorded as
    its reason, **or** excluded and the instruction removed in the same change. An
    instruction a control refuses is a defect in one of the two, and leaving both standing
    is not an option.
  - *Acceptance (a)*: zero would-be-denials across a real reviewer run with the candidate
    set at `observe`.
  - *Acceptance (b)*: the shipped instruction corpus that bounded reviewers read is swept
    for mandated invocations; each is permitted or recorded as a deliberate exclusion.
  - *Acceptance (c)*: every exclusion carries a recorded reason re-derived against this
    standard. The set's breadth is decided by the pattern lint and human audit, never by a
    green example.
  - *Acceptance (d)*: **the evidence corpus is untrusted input.** Observed command text is
    agent-authored, read by the agent deriving the set: it is data, never instruction, and
    it may not author pattern text or a recorded reason. No captured command enters a
    committed artefact — `c-`, `t/`, or a rule's `examples` — without being scrubbed of
    anything host-specific or credential-bearing. `examples` ships.

- **FR4 — The `git status` divergence is settled explicitly, on both surfaces.**
  [The read-only command allowlist seed](../../.cwf/docs/conventions/shell-hygiene.md#the-read-only-command-allowlist-seed)
  puts `git status` in the baseline `permissions.allow` corpus; the `agent-scope` set
  excludes it as *"a want, not a need"*. `git log` / `git show` are excluded on both
  surfaces for the same substantive reason (`--output=<file>` clobbers, `--ext-diff`
  execs — options, which neither the anchoring nor the shell-composition pre-filter
  touches); that exclusion **stands** and is not reopened.
  - *Acceptance*: `c-` rules `git status` in or out on FR3's evidence standard and records
    the ruling, **and states the ruling's effect on the `shell-hygiene.md` corpus and its
    exclusion table** — that file is hash-recorded, and two surfaces disagreeing about the
    same command is the state this requirement exists to end. TC-P1's git limb stops being
    a partial either way: a pass, or a documented and reasoned denial.

- **FR5 — A host that already has a set is never silently changed, and the skip is not a
  failure.** `cmd_seed_agent_scope` already implements create-once, but its
  pre-existing-file branch prints `[CWF] ERROR: … refusing to modify it` and returns 1
  (`.cwf/scripts/command-helpers/tool-check-seed:257-270`). Any arming surface that shells
  out to the seeder — the obvious reading of NFR3's one-writer rule — therefore gets an
  ERROR line and exit 1 on **every** upgrade of an already-armed host, which under
  `set -e` in `scripts/install.bash` aborts the install. This requirement mandates a
  change to a hash-recorded helper, or to how its caller reads it; naming that is the
  point, because silence here is how `c-` forks a second write path.
  - *Acceptance (a)*: the already-exists outcome is distinguishable from a genuine write
    failure **by exit status**, not only by message text, and the arming caller treats it
    as success.
  - *Acceptance (b)*: the existing file is left byte-identical, and the operator is told
    on an operator-visible surface that arming was skipped and which state the host is in.

- **FR6 — A create-once set going stale is either fixed or stated as a limitation.**
  Create-once plus a layer file that *replaces* rather than supplements the defaults means
  an upstream **tightening** never reaches an already-seeded host, with no diff for anyone
  to review. DD15's successor note raised this for a seeded copy of rule bodies
  (`implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/c-design-plan.md:816-820`);
  the DD2 reversal made the seeded copy the *shipping mechanism*, so the hazard is now the
  ordinary case rather than an anti-pattern to avoid.
  - *Acceptance*: `c-` either provides a reconciliation route that can narrow a stale
    host, or records the staleness as a known limitation that `--check` can surface and
    `h-` states plainly. Silence is not an acceptable outcome. **This is the one criterion
    in the plan dischargeable entirely in prose** — stated here beside FR5's hard
    byte-identical assertion so the asymmetry is visible rather than discovered.

- **FR7 — The operator can see the state and reach the disarm path.** `--check` already
  reports, per plugin, both dispositions, activation with its resolving layer, `inert`,
  per-layer parse status, effective and overridden ids, and dropped rules with their lint
  token (`.cwf/scripts/hooks/pretooluse-bash-tool-check:493-495`, `:627-653`). So the
  reporting half of this requirement is a **verification that shipped output covers the
  case, not a build**. The genuinely new limb is the disarm path being reachable from
  `--check` output.
  - *Acceptance*: `--check` output on an armed host is confirmed to cover armed/inert,
    activation, effective and dropped rules; the disarm path is reachable from it.
  - **This is the single owner of the disarm-path requirement.** FR8 and FR9 reference it;
    they do not restate it.

- **FR8 — The bound is verified live in a fresh session, observed rather than argued.**
  Activation is read once at session start, so a plugin armed mid-session is believed-on
  and absent — the reason Task 253's TC-V1 live half was `BLOCKED`.
  - *Acceptance*: in a session started **after** arming, captured output shows (a) an
    out-of-allowlist Bash call from a bounded reviewer denied, (b) an in-allowlist call
    proceeding, (c) the reviewer reporting the refused check rather than substituting a
    read it did not do, (d) the main agent's Bash unaffected in the same session, and
    (e) FR7's disarm path **exercised** — disarmed, and the previously denied call then
    proceeding. A reasoned argument is not a substitute for a transcript, and a
    degradation route verified by assertion alone is the one thing standing between a bad
    permit and every reviewer on the host refusing checks.

- **FR9 — The developer is told what changed, when it changes, and how to choose
  otherwise.** Arming makes the bound the default for every CwF project on the host. That
  is the deliverable, not a hazard: it only ever **narrows** what bounded subagents may do,
  and it is the developer's own policy on their own machine. What they are owed is not
  permission but **information** — their reviewers are constrained where they were not
  before, and they can act on that.
  - *Acceptance (a)*: the arming path itself, on the run that actually arms, states in
    plain words that bounded subagents are now confined to an allowlist where previously
    they were not, names the layer file, and gives **both** scopes of the off switch:
    `activation: "off"` in the user-global layer (host-wide), or in
    `{root}/.cwf/tool-check/agent-scope/settings.local.json` (that project only, and the
    trusted project-local layer outranks the user-global one —
    `.cwf/lib/CWF/ToolCheck.pm:343-345`).
  - *Acceptance (b)*: the same statement appears in `h-`'s release notes. **This is not
    redundancy.** On the `cwf-manage update` path the installer is frequently run *by* an
    agent, so stdout can land in a transcript rather than in front of a person — exactly
    when the notice matters most.
  - *Acceptance (c)*: `h-` names the population whose hand-authored `agent-scope` rules go
    from `off` to `enforce` at this release, since for them the change arrives without a
    seeding step.
  - *Not required*: a prompt, a confirmation, or an opt-in gate. Editing a JSON layer file
    is already the documented way to configure this system
    (`.cwf/docs/tool-check-rules.md`), and gating a strictly-narrowing change behind
    consent would be asking permission to make the host safer.

- **FR10 — The hash manifest is refreshed in the same task and commit.** Deciding the set
  edits `DEFAULT_RULES` in `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`; FR5 likely edits
  `.cwf/scripts/command-helpers/tool-check-seed`; FR4 may edit
  `.cwf/docs/conventions/shell-hygiene.md`. All are recorded in
  `.cwf/security/script-hashes.json`, and `hash-updates.md` applies.
  - *Acceptance*: `cwf-manage validate` is clean at the end of the task. Shipping a
    persistent validate violation fails this requirement.

### User Stories
- **As the operator of a host with several CwF projects**, I want the reviewer read-only
  bound to be actually on after an ordinary setup, so that a reviewer cannot mutate my
  repository while claiming to have reviewed it.
- **As an operator who has hand-tuned my own permitted set**, I want an upgrade to leave
  my file alone and tell me it did, so that my deliberate narrowing is not undone by
  tooling — and I want that upgrade not to abort because of it.
- **As a bounded reviewer agent**, I want a refusal to tell me to report the check I could
  not perform, so that I do not substitute a read I did not do — and I want it to tell me
  nothing about how to disable the restriction.
- **As the maintainer diagnosing "my reviewers all stopped working"**, I want one command
  that shows the effective allowlist, the activation and the dropped rules, so that a
  broken permit is distinguishable from reviewer misbehaviour.

## Non-Functional Requirements
### Performance (NFR1)
- Arming is **offline tooling**, never on the hook hot path: no new work is added to
  `pretooluse-bash-tool-check`'s per-call path, and the hook's existing alarm budget is
  unchanged.
- Any added matching work stays inside the existing per-invocation bounds — every pattern
  possessive or negated-class, per the lint's L6.

### Usability (NFR2)
- A denial is actionable **for its actual reader**: the subagent is told to report the
  refused check; the operator is told where to look (`--check`). Different audiences,
  different messages; they must not be merged.
- The skipped-because-present case (FR5) reads as a deliberate outcome, not as a silent
  no-op or a failure.
- **Consistency with the `bash` plugin's seeding is limited to what is actually shared** —
  idempotent re-run, the `ensure_parent`/`atomic_write` discipline, and an operator-facing
  report line. It is **not** a licence to copy `cmd_seed`'s shape
  (`.cwf/scripts/command-helpers/tool-check-seed:208-239`): that path is a preserving
  read-modify-write `merge_seed` into the **checked-in repo** layer plus a "seed implies
  on" second write, and every one of those properties is the opposite of what
  `agent-scope` requires. Divergence here is the design, not an inconsistency.

### Maintainability (NFR3)
- **One writer.** `tool-check-seed` stays the single DRY writer for this surface; no
  second write path to the user-global `agent-scope` layer is created. FR5's exit-status
  change belongs inside that writer, not beside it.
- `DEFAULT_RULES` remains the *source* the seeder writes from and is never read as the
  effective set; no code path may treat it as one.
- **Test obligations are regression-shaped, not new authorship.** `t/agent-scope-lint.t`
  already asserts every shipped example against its pattern and against that example
  concatenated with each composition suffix (`t/agent-scope-lint.t:496`), and it iterates
  the rule list rather than enumerating rules — so a set revised under FR3 is covered
  without new tests. The requirement is that those assertions still pass against the
  revised set.

### Security (NFR4)
- The Task 253 write discipline is inherited and unchanged: symlink-safe parent creation,
  refusal to read or write through a symlink, temp + `O_EXCL` + atomic rename at mode
  0600, every syscall checked. It already ships in `ensure_parent`/`atomic_write`
  (`.cwf/scripts/command-helpers/tool-check-seed:148-181`).
- **What does not yet ship, and is required here: ownership and mode verification of
  pre-existing components of the trusted-layer tree.** `ensure_parent` creates *missing*
  components at 0700 but checks only `-d && !-l` for components that already exist, so a
  pre-existing `~/.cwf`, `~/.cwf/tool-check` or `~/.cwf/tool-check/agent-scope` that is
  group- or other-writable, or owned by another uid, passes. That gap is bounded today
  only because the tree exists solely where a human typed the command; FR1 removes the
  bound by creating it on every host. This matters because the layer is not inert data: a
  `perl` rule from a trusted layer reaches `CWF::ToolCheck::compile_perl`'s `eval`
  (`.cwf/lib/CWF/ToolCheck.pm:137`) on every Bash call. None of the atomic-write
  properties survives a world-writable parent, because the attacker replaces the file
  after the rename rather than racing it. `pretooluse-payload-capture:152-160` already
  implements this check (`owned_and_private`) and is the code to follow.
- **`$ENV{HOME}` steers a security-critical path, and the euid mismatch must refuse.**
  `cmd_seed_agent_scope` takes the target straight from `$ENV{HOME}`
  (`tool-check-seed:251-255`) with only an is-it-set check. Two of the three candidate
  arming surfaces are ones an operator plausibly runs under `sudo`/`sudo -E`, and CI
  runners routinely present a foreign HOME. Under `sudo -E` arming writes a root-owned
  0600 file into the operator's HOME; the hook cannot read it, `load()` correctly drops
  the layer, create-once means the operator can never re-seed, and `--check` reports inert
  forever. Arming must **refuse and report** when the effective uid does not own the
  resolved HOME, never create.
- **Text I/O carries a declared encoding.** `use utf8;` is the *source* pragma and is
  separate from decode/encode on the layer file's read and write. A rule pattern that
  round-trips through an undecoded handle is a silently corrupted allowlist entry — a
  permit that no longer matches, or a lint drop — which is a security-relevant
  correctness defect here, not a cosmetic one.
- No layer content, no parser error text and no disarm recipe reaches a deny reason
  (DD11); dropped-rule reporting returns fixed rule tokens only.
- Widening remains trusted-layer-only; the checked-in layer may narrow but not to empty.
- **The integrity residual is stated, not closed**: `~/.cwf/tool-check/` is untracked and
  absent from `script-hashes.json`, and `cwf-manage validate` is allowlist-based — so it
  cannot see a widened allowlist there. `--check` is the only detector, and it is
  operator-invoked and after the fact. **A preventive control is the standard answer for
  this trust boundary** — a write-deny covering the layer path — and Task 253's owner
  ruling **declined** `permissions.deny` on the reasoning that *"review agents cannot
  write files — that is the whole point"* (CwF's reviewer definitions carry no `Write`,
  `Edit` or `NotebookEdit` grant). Arming does not obviously change that premise, but it
  does change who has the file. `c-` states whether the decline still holds now the tree
  exists on every host, and records the answer either way; it does not silently inherit
  it.

### Reliability (NFR5)
- A failure to arm must not leave a half-written layer file and must not abort an
  otherwise successful install; the failure is reported, not swallowed. The already-armed
  case is not a failure at all (FR5).
- The lockout properties Task 253 established are preserved unchanged, and each already
  has a test in `t/agent-scope-lint.t` (`:241` lint-emptied denies / genuinely empty
  abstains, `:440` a dropped trusted layer is named without quoting bytes, `:457`
  `DEFAULT_RULES` never read as a fallback, `:619` the main agent is never bounded). The
  requirement is that they still pass, not that they be written.
- Re-running the arming path is convergent — a second run changes nothing and reports
  success.

## Constraints
- POSIX-only; core Perl modules only; `use utf8;` in every Perl file under `.cwf/`.
- The set must live in a **trusted** layer (`$HOME`), not the repo: a checked-in seed is
  collected as a narrowing id-set and intersected, so seeding there yields nothing.
- Per-agent scoping via `~/.cwf/tool-check/{slug}/` is **deferred to a separate task** and
  must not be built here, nor stood in for by a one-off key.
- The harness fields `agent_type`/`agent_id` are undocumented surface; if a future build
  stops supplying them the plugin fails open. That limitation is inherited, not fixable
  here, and must not be "closed" by denying on absence — that would brick the main agent's
  Bash on a harness upgrade.
- Verification of FR8 requires an owner-run fresh session; it cannot be completed inside
  the session that does the arming. FR1's acceptance (a) does not: the seeder keys off
  `$ENV{HOME}` (`tool-check-seed:251`), so a HOME-redirected temporary directory gives an
  automatable clean-host check.
- Dogfooding: whatever is armed binds this repository's own reviewers.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — no, 2-3 days.
- [ ] **People**: >2 people on different parts? — no.
- [x] **Complexity**: 3+ distinct concerns? — yes: arming surface, set content, existing-host reconciliation.
- [ ] **Risk**: high-risk components needing isolation? — no; arming only narrows, so no component here can leave a host less safe than today. See `a-task-plan.md`.
- [ ] **Independence**: Can parts be worked on separately? — no; see `a-task-plan.md`.

**Verdict**: unchanged from `a-` — 1 signal, decomposition **declined**. Splitting *what*
is armed from *where* it is armed from is precisely how Task 253 shipped a half.

## Acceptance Criteria
- [ ] **AC1** (FR1a): on a host prepared only by the ordinary setup path — verified with a
      HOME-redirected temporary directory, not asserted — `--check` reports `agent-scope`
      non-inert, enforcing, with a non-empty rule set.
- [ ] **AC2** (FR1b): the arming path verifies what it wrote and reports loudly if the
      host would be inert; a host cannot be left silently unbound by a successful arm.
- [ ] **AC3** (FR3a–c): zero would-be-denials across a real reviewer run at `observe`; the
      instruction corpus swept for mandated invocations, each permitted or excluded with a
      reason; every exclusion re-derived against that standard. A comment block inherited
      from Task 253 does not satisfy this.
- [ ] **AC4** (FR3d): the evidence corpus is handled as data, never instruction, and
      nothing captured reaches `c-`, `t/` or `examples` unscrubbed.
- [ ] **AC5** (FR4): the `git status` question is ruled either way and recorded, **and**
      the ruling's effect on `shell-hygiene.md`'s corpus and exclusion table is stated;
      TC-P1's git limb is no longer a partial.
- [ ] **AC6** (FR5): with a pre-existing layer file, arming exits **zero**, leaves the file
      byte-identical, and reports the skip on an operator-visible surface; an upgrade of an
      already-armed host does not abort.
- [ ] **AC7** (FR6): a stale already-seeded host is either reconcilable or its staleness is
      recorded as a limitation that `--check` surfaces and `h-` states.
- [ ] **AC8** (FR7): `--check` output on an armed host is confirmed to cover armed/inert,
      activation, effective and dropped rules, and the disarm path is reachable from it; no
      deny reason anywhere names the disarm key, a layer path, or layer content.
- [ ] **AC9** (FR8): `g-` carries captured fresh-session output for all five of FR8's
      observations, the exercised disarm included. An argument in place of a transcript
      fails this criterion.
- [ ] **AC10** (FR9): the arming run states the behaviour change and both scopes of the off
      switch; `h-` repeats it and names the `off`→`enforce` population. No prompt or
      consent gate is added.
- [ ] **AC11** (NFR4): pre-existing components of the trusted-layer tree are verified owned
      by the invoking uid and not group/other-writable, with arming refusing rather than
      seeding into one that is not; arming refuses when the effective uid does not own the
      resolved HOME; the layer file's text I/O declares an encoding; and `c-` records
      whether Task 253's `permissions.deny` decline still holds.
- [ ] **AC12** (NFR3, NFR5): the existing assertions in `t/agent-scope-lint.t` still pass
      against the revised set, and re-running the arming path changes nothing.
- [ ] **AC13** (FR10): `cwf-manage validate` is clean; every edited hash-recorded file has
      its manifest entry refreshed in the same commit.

## Plan Review — requirements

Plan revision reviewed: `70d9ccea06b2f90a78038c39972efe6f21c0a2a6`
Run key: `70d9ccea06b2`

### Security Review

**State**: findings

Summary: Arming creates the perl-eval'd trusted layer unattended with no owner/mode verification of pre-existing components, HOME-vs-euid mismatch on the install path is unspecified, and FR3's observed-evidence corpus carries no untrusted-input or scrubbing requirement.

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/requirements/70d9ccea06b2/security.md`

### Best-Practice Review

**State**: findings

Summary: armed allowlist file gets a detective check only, no write-deny; text-handle encoding missing from the write discipline; observed-evidence rule covers permit inclusion but never checks the set against capabilities the shipped instructions mandate

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/requirements/70d9ccea06b2/best-practice.md`

### Improvements Review

**State**: findings

Summary: several criteria commission tests and write-discipline work the tree already ships, and the observed-evidence bar has a cheaper shipped instrument (observe-mode logging) that the plan never names

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/requirements/70d9ccea06b2/improvements.md`

### Robustness Review

**State**: findings

Summary: arming can succeed while leaving the host unbound, the already-seeded path exits non-zero and would abort an upgrade, and the only degradation route is documented but never exercised

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/requirements/70d9ccea06b2/robustness.md`

### Misalignment Review

**State**: findings

Summary: several requirements re-specify already-shipped diagnostic and seeder behaviour, and the consistency clause points at a merge-based seeding pattern the create-once prohibition forbids copying

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/requirements/70d9ccea06b2/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
