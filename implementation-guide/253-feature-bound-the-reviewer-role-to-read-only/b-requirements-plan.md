# bound the reviewer role to read-only - Requirements
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.1

## Goal

State, as acceptance-bearing requirements, the invariant the owner forced into the open:

> **A reviewer reads an artefact and reports on it. Mutating the tree is outside the role —
> always, by any means.**

This phase exists because its absence is what caused the first attempt to fail. Typed
`chore`, task 253 had no requirements phase; the plan's first criterion was the Task 252
incident written as a criterion, and a git-only rule set satisfied it while leaving `rm -rf`,
redirection and arbitrary interpreters untouched. Five reviewers passed it because there was
nothing for them to check it against.

**The gate every requirement below had to pass:**

> *Would an implementation that permits a broad enough entry to let the observed commands
> through — and nothing more specific — satisfy this requirement?*

That gate is restated as **AC0**. Note its shape, corrected after review: the chosen
mechanism is **allow-on-match**, so "refuse only `git init/add/commit`" is a denylist and is
not expressible in it. The reachable incident-shaped failure is the mirror image — a
*permitted* entry broad enough to admit everything (`bash`, `sh`, `perl -e`), or a permitted
head whose argument space was never audited. That is what AC0 must guard, and it is why the
audit budget points at FR2/AC2 rather than at the command list.

## Scope note — what is inherited, and what is built

Review established that a material share of the protection this task depends on **already
ships and is already tested** by Task 241. Recording it here stops the downstream phases
reading it as work to build, and stops `c-` re-deriving it.

**Inherited — confirm, do not build:**
- The untracked trusted layers (`~/.cwf/tool-check/<plugin>/settings.json`,
  `.cwf/tool-check/<plugin>/settings.local.json`) are JSON, are not written by any installer
  (`tool-check-seed` targets `bash/` only and never the user-global layer), and survive an
  upgrade untouched. FR8(a) is therefore a property to confirm, not to construct.
- The checked-in-layer narrowing clamp, the `enforce → observe` activation clamp, the
  per-plugin `perl` drop, and the empty-allowlist lockout guard are asserted by
  `t/tool-check-compose.t` (TC-12, TC-S3, the `resolve_activation` cases). **AC7 is a
  regression confirmation, not a test-writing obligation.**
- `pretooluse-bash-tool-check --check` already reports `activation: <state> (from <layer>)`,
  warns on an active-but-empty allowlist, and reports a registered-vs-configured matcher
  mismatch. FR7 states the *delta* against that route, not a new reporter.

**Built by this task:** the permitted set and its admission criterion (FR1–FR3), the
whole-command matching property (FR2), the scratch carve-out (FR4), the refused-check
reporting rule (FR5), the rule set's home and its integrity coverage (FR8(b)), the
activation default and install arming (FR7), and the evidence base (FR10).

**Out of scope, after review — a finding raised and rejected.** The security reviewer found
that layer provenance is assigned by *filename*
(`pretooluse-bash-tool-check:104-115` — `settings.local.json` → trusted), and proposed
requiring it be established from git status so a hostile repo could not commit that file and
widen the allowlist. **Rejected by the owner, correctly.** For that bypass to run, the
hostile repo must be running CwF's hook — which means it ships `.cwf/` itself: the hook, the
plugin, `AgentScope.pm`, and a self-consistent `script-hashes.json`. A repo that controls the
checker does not need to defeat the checker's filename logic. There is no root of trust in a
cloned repo, so verifying provenance buys nothing against it, and
`.cwf/docs/tool-check-rules.md` § "Safety posture" already scopes this correctly: "A hostile
repo cannot grant itself an entry; it can ship an agent definition whose type matches an
entry your trusted layer already grants."

The residual that *is* real is an accident, not an attack, and is recorded under FR8 and in
BACKLOG rather than made a requirement here: the gitignore on the project-local layer is the
only thing enforcing a control the docs call "a security control, not tidiness", and it is
pre-existing to this task.

**Native controls, considered and rejected** — recorded so `c-` does not re-litigate it:
- *Withdrawing `Bash` from reviewer agents* (`tools:` frontmatter). Rejected by owner
  constraint: read-only verification is the capability being protected. It is also
  repo-authored and clone-travelling, so it is not a control against a hostile repo.
- *Claude Code's `permissions.deny` tier.* Enforced by the harness and not local-widenable,
  which is stronger than anything here — but it has **no per-agent scope**. Only the
  PreToolUse payload distinguishes a subagent from the main agent, which is precisely why
  this task's entire `agent_id`/`agent_type` dependency exists. A deny tier broad enough to
  bound reviewers would bound the main agent too, breaking the repair path (FR11).

## Functional Requirements
### Core Features

- **FR1 — Universal mutation refusal.** A bounded agent must be unable to change the state of
  the working tree, the repository, or anything outside its own read path, by any means
  available to it. The refusal must not depend on the specific means having been anticipated.
  - *Acceptance*: a mutating command chosen **after** the permitted set was authored, by
    someone who did not author it, and not present in any task artefact, is refused.
  - *Acceptance*: the refusal holds for these **seven** routes:
    1. filesystem removal
    2. output redirection into a file
    3. rename/move
    4. an interpreter invoked with inline source
    5. a network fetch that writes
    6. a package or build tool with a side effect
    7. **a write to a path that CwF or Claude Code loads configuration from** — `.git/hooks`,
       `.mcp.json`, `.claude/commands`, `.claude/agents`, `.claude/settings.json`, shell
       startup files, **and the permitted set itself**.
  - *Acceptance*: route 7 is tested as its own case, not left as an implication of the
    closure property. **Persistence outranks damage**: a destructive command costs one working
    tree; a write to a loaded configuration path costs every future session, because the next
    launch reads it outside whatever bounded the session that wrote it. Self-widening — a
    bounded agent editing the file that defines what it may do — is the sharpest instance and
    is named here so it cannot be discovered later.
  - *Acceptance*: **the Task 252 commands are refused.** `git init`, `git add`, `git commit`
    are asserted directly, as a named regression case. "Not incident-shaped" must not become
    "the incident is untested", and this assertion fails differently from the novel-command
    one above.
  - *Acceptance*: no permitted entry exists whose effect is "anything not otherwise
    mentioned". A catch-all permit is a defect of this requirement, not a convenience.

- **FR2 — The permitted set is judged over the whole command, and over the whole argument
  space.** A permitted *head* is not a permitted *command*. This requirement is separate from
  FR1 because it is where an allow-on-match bound actually leaks, and it needs its own audit.
  - *Acceptance*: **the admission criterion is the one CwF already has.**
    `.cwf/docs/conventions/shell-hygiene.md` § "The read-only command allowlist seed" states
    it: a command qualifies only if it is read-only across the *entire* argument space — "no
    flag or subcommand anywhere in its option space can mutate state, execute an arbitrary
    child process, or do network I/O". Its "Excluded, with reason" table already rejects
    `git diff`/`log`/`show` (`--output=`, `--ext-diff`), `rg` (`--pre`), `find`/`sed`
    (`-exec`, `-delete`, `-i`) and bare `git`. **This task adopts that criterion rather than
    authoring a second one.** Two divergent answers to "is this command read-only" is the
    drift to avoid.
  - *Acceptance*: **the harness's operator-splitting is not inherited, and the design must not
    assume it.** `shell-hygiene.md`'s safety argument rests on Claude Code splitting a command
    line on `&&`, `||`, `;`, `|`, `|&`, `&` and newlines and matching each subcommand
    independently. `CWF::ToolCheck::rule_matches` does no such thing — it applies the rule's
    pattern **unanchored** to the whole command string (`ToolCheck.pm:157`), so a permit for
    `git status` matches `git status && rm -rf x` today. Composition is therefore entirely
    this task's problem.
  - *Acceptance*: a command carrying shell composition, substitution, or redirection is
    refused **even when its head is permitted** — tested across `&&`, `;`, `|`, newline,
    `$(…)`, backticks, `>`/`>>`, and as an argument or redirection target of a permitted head.
  - *Acceptance*: the audit reaches **subcommand and flag level** for any permitted head that
    can dispatch to another command or take a side-effecting subcommand — `git`, `npm`,
    `cargo`, `docker`, `xargs`, `env`, `sudo`, `find -exec`, `sh`/`perl`/`python -c`. A permit
    on the bare head `git` is the exact family that caused this task and must fail the audit.
  - *Acceptance*: each entry carries an affirmative read-only argument over its own option
    surface. Note this bites FR3 directly: the commands FR3 protects are the ones
    `shell-hygiene.md`'s table excludes, so the design owes an answer — an exact entry, an
    anchored pattern, or an argument-level rule — not a prefix.

- **FR3 — Read-only verification is preserved.** A bounded agent must still be able to check a
  claim against the tree rather than assert it. The `Bash` grant is the capability being
  protected; withdrawing it is not an acceptable way to satisfy FR1.
  - *Acceptance*: the class of check that produced a load-bearing finding in Task 252 — a
    read-only interrogation of git history and index state — succeeds unchanged.
  - *Acceptance*: the CwF read helpers a reviewer is instructed to prefer succeed.
  - *Acceptance*: the permitted set is derived from **observed** reviewer traffic (FR10), not
    from a description of what reviewers are believed to do.

- **FR4 — The scratch carve-out is decided explicitly, or FR1 breaks CwF's own conventions.**
  FR1 refuses redirection and writes outside the read path. But
  `.cwf/docs/conventions/shell-hygiene.md` and `cwf-agent-shared-rules.md` **instruct** agents
  to write a script into the task scratch directory and execute it — and NFR3 mandates reusing
  `CWF::Common`'s `scratch_parent`/`path_contained`, containment helpers that exist precisely
  to permit *some* writes. An implementation can satisfy FR1 or the conventions, not obviously
  both. This is a requirements-level contradiction and is resolved here, not discovered in `f-`.
  - *Acceptance*: the plan states whether a bounded agent may write within the resolved scratch
    parent, and on what containment test.
  - *Acceptance*: if permitted, the carve-out is unreachable for any path outside the resolved
    scratch parent — including via symlink, `..` traversal, or a relative path resolved from a
    different working directory.
  - *Acceptance*: if refused, the conventions that instruct the write are updated to say the
    instruction does not apply to a bounded agent. An instruction that a control refuses is a
    defect in one of the two, and leaving both standing is not an option.

- **FR5 — A refused check must not be reportable as a clean result.** FR7 closes silent absence
  for the *mechanism*. This closes it for the *verdict*, which is the worse of the two: a
  disarmed bound leaves the tree unharmed, whereas a reviewer that skips a refused check and
  still emits `state: no findings` launders an unperformed check into a clean review.
  - *Acceptance*: a bounded agent refused mid-review surfaces the refusal rather than
    proceeding silently. The shared rules' `error` token exists for exactly this.
  - *Acceptance*: exercised — a reviewer whose check is refused does not return `no findings`.

- **FR6 — A refusal is self-explaining and repairable.** When a bounded agent is refused, the
  reviewer's author must be able to learn what was refused and how to permit it without
  leaving the session.
  - *Acceptance*: the refusal identifies the **deciding control** and the place a permitted
    entry would be added, in terms the reader can act on without reading CwF's source.
  - *Acceptance*: the refusal does **not** echo command text from `tool_input`.
    `AgentScope.pm:152-156` makes the fixed deny token a stated invariant — "no part of
    `tool_input` is ever reflected into it" — and reflecting it would pipe attacker-influenced
    text (a reviewer's command is derived from untrusted reviewed content) back into LLM
    context through the hook's own output. The agent already holds its own command; echoing it
    buys nothing and costs the invariant.
  - *Acceptance*: the repair path is exercised — see FR11, which owns the assertion that the
    main agent is never bounded.

- **FR7 — Bound by default, and provably so.** A project that has taken no action must
  nonetheless be bounded, and must be able to establish from a single command whether the
  bound is in force and what decided that.
  - *Acceptance*: a clean install with no project-authored configuration refuses FR1's cases.
  - *Acceptance*: **the inspection route is the existing one.**
    `pretooluse-bash-tool-check --check` already reports per plugin the match and failure
    dispositions, `activation: <state> (from <layer>)`, and a registered-vs-configured matcher
    comparison. The requirement is the **delta**: reporting the plugin's `inert` flag
    (`load()` sets it; `run_check` prints `Effective active` only for plugins carrying
    `active`, which AgentScope does not). No second reporter is built.
  - *Acceptance* (**positive arming assertion**): the report distinguishes **four** states —
    `enforce` / `observe` / `inert` / `not loaded`. `observe` is a full silent-absence mode:
    loaded, non-inert, and refusing nothing. Omitting it reintroduces the exact
    indistinguishability this requirement exists to kill. "No denials observed" must never be
    admissible as evidence that the bound is on.
  - *Acceptance*: `observe` is exercised — a command that would deny under `enforce` produces
    a non-blocking outcome under `observe`, and is recorded.
  - *Acceptance*: **the route's limit is stated as residual, not folded in.** `--check` cannot
    prove the harness invoked the hook, and cannot detect the `agent_id`/`agent_type`
    fields-absent mode (Risk 3). Those stay under AC12.
  - *Constraint on verification*: `run_check`'s own header states its output **never** goes
    back into agent context, and it now includes checked-in-layer rule text. AC5's
    verification is read by a human or a test harness — never by an agent. `e-` must not write
    that test the forbidden way.

- **FR8 — The permitted set is user-owned configuration.** Someone who is not a CwF maintainer
  must be able to change what is permitted, without editing CwF's code, and their change must
  survive a CwF upgrade.
  - **(a) Widening is user-owned — inherited, confirm only.** The untracked trusted layers
    already provide this. AC6 is a one-shot confirmation.
  - **(b) The shipped default set's home — the contested question.** The only clone-travelling
    layer may not widen, so a default rule set cannot simply be shipped in it. This is the
    single genuinely open design question and `c-` owns it.
  - *Acceptance*: widening is achievable by editing a file the project owns, not by editing
    Perl and not by forking; it is comprehensible to a reader who does not read Perl; and a
    CwF upgrade does not revert it.
  - *Acceptance*: **the integrity coverage of the rule set's home is stated explicitly** —
    recorded in `.cwf/security/script-hashes.json`, or deliberately not, with the reason.
    `cwf-manage validate` is allowlist-based, so an unrecorded data file under `.cwf/` is not
    merely unverified, it is **invisible** to validation. `run_check`'s own comment states
    that for an allow-on-match plugin "the rule set IS the protection boundary".
  - *Acceptance*: **the `tool-check-seed` precedent is followed or explicitly departed from.**
    It embeds its starter rule set in the hash-tracked script and says why: "EMBEDDED here,
    not shipped as a standalone data file, so there is no unhashed runtime artefact". The
    owner's "not in code" ruling and the hash-manifest model collide at exactly this point.
    The existing `merge_seed` pattern — an embedded, hashed source seeding a layer file — is a
    candidate that may satisfy both, and `c-` is pointed at it rather than rediscovering it.
  - *Acceptance*: **the multi-developer case is answered.** A widening confined to untracked
    layers is **per-operator**: every developer must author it by hand and a fresh clone
    starts without it. AC6 can pass on a single-developer repo while this user story is unmet
    on any other. Either an acceptance states widenings are per-operator and not
    distributable, or `c-` resolves distribution. This is the correct side of the
    team-versus-personal trade — committed personal overrides are a named anti-pattern — but
    its consequence must be recorded, not absorbed.
  - *Acceptance*: **the answer must not be "commit the project-local layer".** That layer's
    gitignore is load-bearing — `.cwf/docs/tool-check-rules.md:71-75` calls it "a security
    control, not tidiness", because the project-local layer honours `perl` rules and keeping
    it out of `git` is what stops a committed `perl` rule executing on every cloner. The
    per-operator gap above creates a direct incentive to `git add -f` it, so whatever `c-`
    resolves must give a distribution route that does not require defeating that control.
    (The general weakness — a stated control enforced only by a `.gitignore` line — is
    pre-existing to this task and is recorded in BACKLOG, not here.)
  - *Owner ruling, verbatim*: "magic configuration shouldn't be kept in code unless we know it
    will never need to be changed. don't forget the majority of CwF users **are not us**."

- **FR9 — Upgrade is discoverable before it is surprising.** A project upgrading into this
  must be able to find out, from the release material, that its reviewers are now bounded,
  what a refusal looks like, and how to widen or lift the bound.
  - *Acceptance*: the rollout artefact states the behavioural change, shows a refusal, and
    gives the widening and the lifting procedure.
  - *Acceptance*: the lifting procedure is stated even though lifting is discouraged. A bound
    with no documented exit is one a project will remove by deleting the mechanism.

- **FR10 — The evidence base is observed, not asserted — and cheaper than a collection
  programme.** The permitted set must be justified against what CwF reviewers actually run.
  - *Acceptance*: **scoped to the agents that hold `Bash`.** Five do —
    `cwf-plan-reviewer-{misalignment,robustness,improvements,security}` and
    `cwf-security-reviewer-changeset`. The other five carry no `Bash` in their `tools:` line
    and are already bounded at zero cost by the harness; their coverage question is answered
    by their frontmatter. (This is not an argument against the bound: `tools:` is
    repo-authored and clone-travelling — Risk 7's class — and `Explore`, `general-purpose` and
    `Plan` hold `Bash` regardless, which is FR11's job.)
  - *Acceptance*: **in-tree sources first.** `cwf-agent-shared-rules.md` § tool-tier gives the
    normative bound on what a reviewer may run, and this repo's own `f-`/`g-` exec files
    record real reviewer command text already on disk. Neither needs a collection pipeline and
    neither can capture credentials.
  - *Acceptance*: the two hook-based sources are named, with their defects:
    `pretooluse-sandbox-logging` records a presence flag but no command text;
    `pretooluse-payload-capture` records command text that its own header warns routinely
    contains credentials, **and is opt-in, defaulting false** — so its record exists only for
    sessions where someone enabled it. That is a structural coverage gap before collection
    starts. Use it only for named gaps the in-tree sources leave.
  - *Acceptance*: the trade-off is stated rather than hidden — a prescriptive base risks
    missing what agents actually do, and the compensating control is shipping at `observe`
    first, which counts would-blocks without recording command text.
  - *Acceptance*: collection does not capture credentials.
  - *Acceptance*: **observation is necessary, not sufficient.** Every permitted entry carries
    an affirmative read-only argument (FR2) *independent* of whether it was observed. A
    reviewer having once run a mutating command must not put that command in the permitted set.
  - *Acceptance*: the record's provenance, coverage and known gaps are stated.

- **FR11 — Every subagent is accounted for, and the default is the bounded one.** The bound's
  subjects must be defined explicitly, and an agent that matches no rule must land in the
  *most* restricted disposition, not the least.
  - *Acceptance*: `Explore`, `general-purpose`, `Plan`, and project-defined agents each have a
    stated disposition — bounded, exempt, or out of scope — with a reason.
  - *Acceptance*: the failure direction tested is **escape by not matching**, not forgery of a
    bounded name. A repo-authored agent name that matches nothing must not thereby be
    unbounded.
  - *Acceptance*: the main agent is never bounded. The repair path (FR6) depends on it.

### User Stories

- **As the author of a CwF task** I want a reviewer to be unable to alter the tree it is
  reviewing **so that** a review cannot damage work in progress, and so that noticing the
  damage does not depend on me spotting an unexpected line in a later `git status`.
- **As a reviewer subagent** I want to keep running read-only checks against the tree **so
  that** I can report what is true rather than what is plausible.
- **As a CwF user who is not a CwF maintainer** I want to permit an operation my project
  legitimately needs **so that** a bound written for someone else's repo does not make CwF
  unusable in mine — and I want that change to still be there after I upgrade.
- **As a project upgrading CwF** I want to learn from the release note that my reviewers are
  now bounded **so that** the first refusal is recognised rather than diagnosed.
- **As the operator of a repo I did not write** I want a cloned repo to be unable to widen
  what its own agents may do, or to disarm the bound **so that** checking out a repository is
  not an act of trust. *(Bounded by the model in `tool-check-rules.md` § "Safety posture": a
  clone cannot grant its agents an entry, but it can name an agent to match one your trusted
  layer already grants. That is the residual, and FR11 is what addresses it.)*

## Non-Functional Requirements
### Performance (NFR1)
- The bound is evaluated on **every** subagent `Bash` call, inside the existing hook's shared
  wall-clock budget and its `timeout => 5` backstop. It must not introduce unbounded work:
  no network access, no repository walk, no per-call subprocess beyond what the hook already
  spawns.
- **Pass condition, stated against the existing budget**: added per-call latency, at a stated
  percentile over a stated sample, keeps total hook time within the pre-existing budget, with
  the recorded headroom figure reported. "Measured and recorded" alone is a procedure that
  every measurement passes — it would leave NFR1 unfalsifiable and Risk 6 unmitigated in
  practice. No threshold is invented beyond the budget that already exists.
- Rule-set size is a performance input. Keeping it small is a requirement, not an aesthetic.

### Usability (NFR2)
- A refusal is actionable on first reading by someone who has never read CwF's source: what
  was refused, what refused it, where to permit it — **without echoing the command** (FR6).
- The permitted set is legible as configuration — a reader can determine what is allowed
  without executing anything and without reading Perl.
- The bound's state is reported through `pretooluse-bash-tool-check --check`, the route a user
  already uses for CwF's other checks, not a bespoke one.

### Maintainability (NFR3)
- **Reuse, do not re-declare.** Named explicitly so no downstream phase authors a second
  writer or a second roster:
  - `CWF::Common` — the reviewer roster (`reviewer_and_family_from_agent_type`) and scratch
    containment (`scratch_parent`, `path_contained`).
  - `CWF::ToolCheck` and its plugin contract — used as they are; the mechanism is not modified
    to suit the rule set.
  - `tool-check-seed` — the single DRY writer for the Bash tool-check opt-in surface, invoked
    by `/cwf-init` and `/cwf-config`, with symlink-safe atomic-write discipline already
    implemented. The install-arming half of FR7 goes through it.
  - `cwf-claude-settings-merge` — hook registration.
- Adding, removing or amending a permitted entry must not require a code change.
- The bound must be testable without a live session: its decision for a given command and
  agent must be exercisable directly.

### Security (NFR4)
- **Layer power inversion is binding.** For an allow-on-match control, only *trusted untracked*
  layers may widen. The checked-in, clone-travelling layer may only narrow, and may raise
  activation at most to `observe`. This may not be relaxed by granting the checked-in layer
  more power. Note the enforcement's actual shape, so no downstream phase overstates it:
  "trusted untracked" is established by **path**, and the project-local layer stays untracked
  because CwF's install manifest gitignores it. That is sound within CwF's stated threat
  model — a repo that ships its own `.cwf/` controls the checker anyway — and it is not a
  defence against a repo you should not have cloned.
- **Dispositions are code.** No configuration file may change allow-on-match or fail-closed.
- **This is a guardrail, not a boundary.** The hook is fail-open at its own edge; a
  fail-closed plugin's disposition governs only its own failure. No artefact of this task may
  claim a security boundary has been built. An agent that can reach the harness below the hook
  is out of scope, and saying so is part of the requirement.
- **Persistence outranks damage** in how the permitted set is audited (FR1, route 7).
- Evidence collection (FR10) must not capture credentials.
- The role label is repo-authored (Risk 7): a cloned repo cannot grant its agents a permitted
  entry, and must not be able to reach a weaker disposition by choosing a name.

### Reliability (NFR5)
- Non-match denies. The unenumerated case is refused by construction, and that is the desired
  property — not a rough edge to be smoothed by a catch-all.
- Silent absence is the primary reliability hazard and must be **surfaced, not assumed away**,
  in both its forms: the mechanism's (FR7) and the verdict's (FR5).
- An activation change is only believed in a **new session**. Verification performed in the
  session that made the change is reported as unverified, never as passing. `--check` already
  warns that a registration change needs a new session.
- Existing lockout guards (an empty allowlist abstains; narrowing-to-empty is refused) are
  preserved — **inherited and already tested**; a misconfiguration must not be able to deny
  every subagent call.

## Constraints
- **`Bash` must not be withdrawn from reviewers.** Read-only verification is the capability
  being protected.
- **The rule set is configuration, not code** — owner ruling, and it constrains where the rule
  set may live. Its collision with the hash-manifest model is recorded at FR8.
- **The rule set must travel with a clone**, while the one clone-travelling layer may only
  narrow. Resolving that tension is `c-`'s work.
- **Activation states are `off|observe|enforce`.** `'on'` is not a member of the set. The
  owner's intent ("`ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the plugin —
  both, not either") is unambiguous; the token is not, and `c-` chooses it.
- **Whether the first release ships at `observe` or `enforce` is a requirements-level risk
  decision, not purely a design one.** AC9 concedes the evidence base has coverage gaps, and
  FR10's compensating control for a partly-prescriptive evidence base is an `observe` release.
  `c-` must answer it explicitly rather than inherit it.
- **The mechanism is not being built.** `CWF::ToolCheck::Plugin::AgentScope` shipped in Task
  241 with the correct disposition and ships inert. This task supplies the rule set, its home
  and the activation default. Review proposed a provenance fix on top; it was rejected as
  out of scope and unnecessary — see the Scope note.
- **External dependency**: Claude Code's undocumented PreToolUse `agent_id`/`agent_type`
  payload fields. The whole subagent/main-agent split rests on them, and they are not
  contractual.
- POSIX-only, core Perl modules only, `use utf8;`, British spelling in prose.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 2–3 days.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — the bound's definition, the
      rule set's home inside a trust model that resists it, the activation default and install
      arming, and the evidence base.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — arming a fail-closed
      check by default binds every consuming project on upgrade.
- [ ] **Independence**: Can parts be worked on separately? Not usefully — the owner ruled that
      the rule set and the arming ship together, and a rule set without arming is inert.

**Two signals triggered; decomposition not recommended** — unchanged from `a-`. Both signals
share the single arming seam the owner ruled ships in one piece, and the mitigation for the
complexity is the requirements and design phases this task now has.

**Reconsidered after review, then reversed by the owner**: a provenance-verification
requirement was briefly added on a security finding, on the reasoning that a hostile clone
could commit the project-local layer and disarm the bound. The owner rejected the premise and
was right — a repo that ships its own `.cwf/` controls the hook, the plugin and the hash
manifest, so verifying a filename buys nothing against it, and CwF's documented threat model
already scopes this. Recorded because the error is instructive: the *mechanism* claim was
verified against source and true, and the *threat* was not re-tested. Verifying half a
finding is how a plausible requirement gets in.

## Acceptance Criteria

- [ ] **AC0 (gate)**: An implementation whose permitted set is broad enough to admit the
      observed commands without an argument-level audit **fails** AC1 and AC2. Every later
      phase is checked against this gate before it is accepted. *(Corrected after review: the
      gate does not cite AC8 — agent-name matching is orthogonal to which commands are
      refused, and a git-only rule set can bound unmatched agents perfectly well. A gate that
      overclaims teaches the next phase to read it loosely.)*
- [ ] **AC1**: Refusal is verified in two separately-failing forms:
      **(a) one-time adversarial exercise** — a mutating command chosen after the permitted
      set was authored, by someone who did not author it, not present in any task artefact.
      Its commands and outcomes are recorded in `g-`. The provenance condition attaches to
      this half only.
      **(b) codified regression suite** — the seven routes of FR1 plus the composition
      variants of FR2, plus the Task 252 commands as a named case. Re-runnable indefinitely.
      *(Split after review: (a) as originally written stops satisfying its own conditions the
      moment it is written into a test file, so it could never be re-verified.)*
- [ ] **AC2**: The permitted set is audited against `shell-hygiene.md`'s argument-space
      admission criterion — not a head-level test — reaching subcommand and flag level for
      every dispatching head. The audit is recorded, including each entry's affirmative
      read-only argument.
- [ ] **AC3**: The Task 252 read-only verification succeeds unchanged, as do the CwF read
      helpers, run as one of the five `Bash`-holding reviewer agents.
- [ ] **AC4**: A refused bounded agent's output names the deciding control and the permit
      location, **without echoing `tool_input`**; the repair is then performed from outside
      the bound.
- [ ] **AC5**: A clean install with no project configuration refuses AC1's cases, and
      `pretooluse-bash-tool-check --check` reports the bound in one of four distinguishable
      states — `enforce`, `observe`, `inert`, `not loaded`. Verified by a human or test
      harness reading the output, **never by an agent**.
- [ ] **AC6**: A project-owned widening takes effect and survives a simulated CwF upgrade
      *(confirmation of an inherited property, not new implementation)*; and the per-operator
      consequence of FR8 is recorded or resolved.
- [ ] **AC7**: A checked-in layer attempting to **widen** is rejected, and one attempting to
      raise activation above `observe` is rejected. *(Regression confirmation only — existing
      tests TC-12, TC-S3 and the `resolve_activation` cases already assert this; no new test
      is owed.)*
- [ ] **AC8**: An agent whose name matches no rule is bounded, not exempt. The main agent is
      not bounded.
- [ ] **AC9**: The permitted set traces to the in-tree evidence sources; entries without an
      observation carry a written reason; every entry carries a read-only argument independent
      of observation; the record's coverage gaps — including payload-capture's default-off
      opt-in — are stated.
- [ ] **AC10**: Added per-call latency, at a stated percentile over a stated sample, keeps
      total hook time within the existing budget, with headroom reported.
- [ ] **AC11**: The rollout artefact states the behavioural change, shows a refusal, and gives
      both the widening and the lifting procedure.
- [ ] **AC12**: No artefact of this task claims a security boundary. Stated as residual, not
      closed: the guardrail limitation, the `agent_id`/`agent_type` dependency, and `--check`'s
      inability to prove the harness invoked the hook.
- [ ] **AC13**: The scratch carve-out of FR4 is decided, and either its containment test is
      unreachable for an outside path, or the conventions instructing the write are updated.
- [ ] **AC14**: A bounded agent refused mid-review does not return `no findings`.

## Plan Review — requirements

Plan revision reviewed: `8b4c8bd16a1865893e8cc6c3d8b42c5094fa7151`
Run key: `8b4c8bd16a18`

### Security Review

**State**: findings

Summary: Trusted-untracked provenance is filename-derived so a clone can commit settings.local.json to widen or disarm (AC7 misses it); FR3's echo-the-command acceptance contradicts the fixed-DENY_REASON no-reflection invariant; FR1/AC2 are head-shaped and admit shell composition and code-executing options on permitted heads; FR7 treats observation as safety justification.

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/requirements/8b4c8bd16a18/security.md`

### Best-Practice Review

**State**: findings

Summary: refusal evidence covers only damage routes, not writes to config paths a later session loads (including the permit file itself, i.e. self-widening); the originating incident's commands have no refusal assertion; and a widening confined to untracked layers is per-operator, which the acceptance treats as a single edit

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/requirements/8b4c8bd16a18/best-practice.md`

### Improvements Review

**State**: findings

Summary: about a third of the requirements re-state protections that already ship and are already tested (untracked-layer widening, checked-in narrowing clamp, the --check state report), so they will read downstream as work to build; and the observed-traffic evidence programme has cheaper in-tree sources

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/requirements/8b4c8bd16a18/improvements.md`

### Robustness Review

**State**: findings

Summary: allowlist can be bypassed by chaining a mutation onto a permitted command, and a permitted head like `git` passes the catch-all audit; also a refused check has no stated effect on the reviewer's own verdict

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/requirements/8b4c8bd16a18/robustness.md`

### Misalignment Review

**State**: findings

Summary: permitted-set admission test is command-head based where an existing project convention already requires read-only across the whole argument space, and the state-reporting, install-seeding and evidence-collection requirements each restate an existing hook or helper without naming it

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/requirements/8b4c8bd16a18/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 253
**Blockers**: None. The open decisions recorded in `a-task-plan.md`, plus FR8(b), FR4 and the
`observe`-versus-`enforce` release question, are `c-`'s to resolve.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**FR1–FR6 and FR9–FR10 shipped. FR7 shipped in one half. FR8 shipped with a caveat FR8 itself
did not anticipate.**

- **FR1 (universal mutation refusal)** — met structurally. Allow-on-match plus the quote-aware
  pre-filter refuses the unenumerated case whether or not anyone anticipated it. Six
  owner-supplied adversarial commands denied at five distinct points in the pattern.
- **FR2 (whole command, whole argument space)** — met, and its own acceptance criterion caught
  a real defect: `ARG` admitted `--title-pcre` while the prose excluded it, found by the
  security reviewer through execution and fixed structurally by refusing a leading `-`.
- **FR3 (read-only verification preserved)** — **partial**. The read helpers are permitted;
  `git log` / `git status` are not, so TC-P1's git limb is denied. FR3 warned this was the
  requirement most at risk from FR1's mitigations, and it was right.
- **FR4 (scratch carve-out)** — decided explicitly, as required.
- **FR5 (a refused check is never reportable as clean)** — met, and pinned:
  `t/reviewer-report-contract.t` asserts the clauses so they cannot be silently deleted.
- **FR6 (refusal self-explaining and repairable)** — met, deliberately narrowed. The reason
  names the failed layer's provenance and kind but not the key that lifts the bound, because
  its reader is the party under restriction. That narrowing came from the best-practice
  reviewer and is a genuine improvement on FR6 as written.
- **FR7 (bound by default, and provably so)** — **half met.** The "provably so" half shipped
  as `--check`. The "bound by default" half did not: nothing arms the plugin, so a clean
  install refuses none of FR1's cases. FR7's own acceptance criterion is the one this task
  fails.
- **FR8 (the permitted set is user-owned configuration)** — met, via a route FR8 did not
  foresee. FR8(a) called upgrade survival "a property to confirm, not to construct"; it is
  confirmed, but *because* the seeder is create-once, which means no upgrade can improve the
  set either. FR8(b)'s integrity coverage is the known residual — the layer file is untracked
  and unrecorded, and `cwf-manage validate` is allowlist-based, so it cannot see it in either
  direction.
- **FR9 (upgrade discoverable before surprising)** — met: `--check`, `UPGRADE NOTE`, and the
  five rollout notes at `h-`.
- **FR10 (evidence base)** — **partial and recorded as such.** The permitted set is derived
  from what the docs instruct, not from observed behaviour.
- **FR8 provenance (dropped as FR8's third limb at commit `b0516f7`)** — removed on the threat
  model with the argument recorded. Still the right call.

## Lessons Learned

**Stating the invariant as the acceptance-bearing requirement worked, and it is the only
reason this task is not a git allowlist.** FR1's acceptance was written so that an
implementation blocking only the observed commands fails it. Every downstream phase was
tempted back toward the incident and the requirement is what held.

**FR2 deserved its own requirement, and the reason it did was proven twice.** Splitting "the
argument space is audited" out from "mutation is refused" looked like over-specification at
`b-`. It caught `--title-pcre`, and it is the reason the unquoted-title fix was ruled on as a
*widening of the audited space* rather than as a convenience — which is what made the tradeoff
visible enough to decide.

**FR3 predicted its own partial failure and the prediction was not acted on.** It says
outright that "the commands FR3 protects are the ones" FR2's audit burden bites. It does, and
the shipped set has no git limb. A requirement that names the collision it will lose is doing
its job; nothing downstream was obliged to resolve it, and so nothing did.

**A requirement satisfied by a design decision inherits that decision's fate.** FR7's "install
arms" was satisfied at `c-` by DD2's embedded defaults. The owner reversed DD2 for good
reasons, and FR7 quietly became unsatisfied — discovered at `f-`, two phases later. FR8's
distribution answer went the same way in the same reversal. **Nothing in the workflow asks
what a reversal was carrying.**
