# Arm agent-scope with a seeded permitted set - Design
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.1
- **Review Anchor**: 12fdf4aa6f2d35ee29454540ba203cca4731da40
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Choose the arming surface, settle the four questions `a-task-plan.md` left open, and
specify the smallest set of changes that puts the `agent-scope` bound in force on a host
and lets a fresh session observe it.

**Inherited prohibitions, restated in full — a prohibition reduced to a citation reads as
permission:**
- **`seed-agent-scope` is create-once. Do not replace it with a merge.** Deletion is the
  security-preserving edit for an allowlist.
- **A deny reason must never name the disarm key, the writable layer paths, or any layer
  content.** Remediation lives on operator-invoked surfaces only.
- **Widening is trusted-layer-only.** The checked-in layer may narrow, never to empty.
- **Do not weaken the bound to make verification pass.**

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### DD1 — The arming surface is `install.bash`'s `post_install`, and that single site covers upgrades too
- **Decision**: add one guarded call to `tool-check-seed seed-agent-scope` in
  `post_install` (`scripts/install.bash:271-303`), immediately after the existing
  `cwf-claude-settings-merge` call and before the version-file write.
- **Rationale**: `cwf-manage update` does not lay files down itself — it delegates to the
  target ref's `scripts/install.bash` with `CWF_FORCE=1`
  (`.cwf/scripts/cwf-manage:530-549`) and then re-runs the settings merge. So
  `post_install` is already the **single choke point** through which both a raw install and
  an upgrade pass. Adding the call there arms both with one call site; adding it to
  `cwf-manage` as well would double-arm and fork a second caller of the one writer (NFR3).
- **Rejected — `/cwf-init` only**: leaves every existing install unbounded and silently so,
  which is the state this task exists to end, and arms nothing on upgrade.
- **Rejected — a separate branch in `cwf-manage update`**: a second call site for the same
  writer, guarded by different conditions, kept in step by hand.
- **Scope, and why it is not a trade-off.** The permitted set lives at
  `$HOME/.cwf/tool-check/agent-scope/settings.json`, so arming makes the bound the default
  for every CwF project on the host. That is the point: it is the developer's own policy on
  their own machine, applied machine-wide, which is what the owner's ruling asks for
  (*"install arms the plugin"*). It is **not** a cost to be weighed, because arming only
  ever **narrows** what bounded subagents may do — there is no direction in which it leaves
  a host less safe than it is today. An earlier draft of this decision called it a "blast
  radius" reaching "projects that never asked" and flagged it for owner sign-off; that
  framing is withdrawn. A project does not get a vote on the developer's machine, and there
  is nothing to ask permission for in a change that only removes capability from bounded
  agents.
- **Per-project control already exists and is the intended hatch.** The trusted
  project-local layer `{root}/.cwf/tool-check/agent-scope/settings.local.json` outranks the
  user-global one and can set `activation: "off"` for that project alone
  (`.cwf/lib/CWF/ToolCheck.pm:343-345`). It is untracked **by design**, not as a
  shortcoming: a checked-in `activation: "off"` is ignored outright (`:327-328`), because a
  repo able to commit its own disarm is the hostile-repo case the whole trust asymmetry
  exists to prevent. So the developer keeps per-project control without committing local
  policy into someone else's repository.
- **Consequence — deletion is not a durable disarm; `activation: "off"` is.** Because
  arming runs on every upgrade and keys on the file's existence, deleting the layer file
  re-arms with the full shipped set at the next `cwf-manage update`. DD10, DD13 and `h-`
  all say so. This does not weaken the create-once prohibition — it is why create-once
  alone is not a disarm mechanism.
- **The only real downside is a set narrowed too far**, which is `a-task-plan.md` Risk 1
  and is content, not surface: DD7's two instruments and FR8's live cases are what address
  it. DD3/DD4/DD12 make a *failed* arm recoverable; DD13 makes a *successful* one visible.

### DD2 — DD15 is not engaged by this design, and the reason is recorded rather than assumed
- **Decision**: no `agent-scope` branch is added to `.claude/skills/cwf-init/SKILL.md` or
  `.claude/skills/cwf-config/SKILL.md`. DD15's surviving limb is therefore untouched and
  **remains in force**, restated here in full: *do not add an `agent-scope` branch to those
  two skills.*
- **Its third limb — `tool-check-seed` — was already retired by owner ruling** before this
  task: *"A seeder is back in scope. DD15's blanket '`agent-scope` has no seeder and `f-`
  must not build one' no longer holds for the defaults themselves"*
  (`implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/c-design-plan.md:1374-1376`).
  DD3 edits that helper under this ruling, not against DD15.
- **Consequence**: FR1 acceptance (c) is discharged as *not applicable*, with this decision
  as the record of why.

### DD3 — `seed-agent-scope` gets a four-value exit contract, and its own documentation is part of the change
- **Decision**:
  - `0` — wrote the layer file and verified it (DD4).
  - `3` — the file already exists and passed the target-file safety check (DD5); nothing
    written, nothing changed. Drift is reported here (DD9).
  - `4` — **refused to arm this host** on a host-hygiene condition: `HOME` unset, not
    absolute, or not owned/private to the effective uid; an unsafe pre-existing component;
    an unsafe pre-existing target file. Nothing written.
  - `1` — a genuine failure: write error, or DD4's post-write verification failed.
  - Any other status (a `die` reaching `255`) means an unhandled fault and is treated as
    `1` by the caller. The contract states this rather than leaving it inferred.
  The already-exists message moves from an `[CWF] ERROR:` line on stderr to a notice on
  stdout. Its body is unchanged, including the refusal to suggest moving the file aside.
- **Rationale**: today that branch prints an ERROR and returns 1
  (`.cwf/scripts/command-helpers/tool-check-seed:257-270`). Under DD1 that lands inside
  `install.bash`, so **every upgrade of an already-armed host would abort the install**.
  Distinguishing outcomes by *exit status* rather than by message text is what lets the
  caller be a one-liner instead of a stderr grep.
- **Rejected — the caller pre-checks whether the file exists**: a second reader of the layer
  path outside the single writer (NFR3), and check-then-use against a path the writer
  re-checks immediately.
- **`3` carries a different meaning here than elsewhere in CwF, and the header must say so.**
  Across `cwf-checkpoint-commit`, `workflow-manager.d/gate` and `task-context-inference`,
  exit `3` is a refusal the caller must **not** proceed past. Here it is a benign skip the
  caller **does** proceed past. Reusing the numeral is fine; leaving a reader to infer the
  meaning from the shared value is not.
- **The helper's own documentation is in scope, not a follow-up.** The header block states
  `<anything else>  # exit non-zero, usage to stderr, NO write` (`tool-check-seed:16`) and
  *"A hard failure exits non-zero"* (`:44-48`); after this change both read false. `usage()`
  (`:93-110`) describes `seed-agent-scope` with no exit information. All three are updated
  in the same commit — an exit contract whose only accurate statement lives in a plan file
  is not a contract.
- **Known test impact, planned rather than discovered**: `t/tool-check-seed.t:264-266`
  (TC-A2) asserts `isnt($e2, 0)` — still true at `3` — **and** matches `/already exists/`
  against **stderr**. Moving the notice to stdout fails that second assertion. One-line
  test edit, named here so it is a planned change and not a red run in `f-`.

### DD4 — The seeder verifies the file it just wrote, and unlinks it if the verification fails
- **Decision**: after the atomic write, `cmd_seed_agent_scope` re-reads the file it wrote
  with its **own** `read_settings` (`tool-check-seed:124-143`), assembles a **single
  `user-global` layer** from it, and passes that one-element list to
  `CWF::ToolCheck::Plugin::AgentScope::load()`. It asserts the returned state is not
  `inert` and has no `lint_emptied`. On failure it **unlinks the file it just wrote**,
  reports each dropped rule's id and lint token, and exits `1`.
- **Correction to an earlier draft of this decision, recorded rather than quietly fixed**:
  a previous version claimed the read-back "cannot drift from what the hook will actually
  do". That is not obtainable. `load()` performs **no file I/O** — it takes already-decoded
  layer hashes (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:494-541`); the assembly is
  `layer_paths`/`read_layer_file`/`read_layers` inside the hook script
  (`.cwf/scripts/hooks/pretooluse-bash-tool-check:104-158`), not in a library the seeder
  can reach. The claim is therefore narrowed to what is true and to what FR1 acceptance (b)
  actually asks: **the file just written parses, lints, and keeps a non-empty set.**
- **Scope, stated so it is not read as more**: this is a claim about the **file**, not about
  the **host**. A checked-in layer that narrows the set, or a project-local layer that
  shadows ids, is outside this verification. `--check` is what answers the host question,
  and FR1 acceptance (a) uses it.
- **Rejected — hoist `read_layers` into `CWF::ToolCheck` so both sides share it**: it would
  buy the fidelity the earlier draft claimed, at the cost of moving hot-path layer-reading
  code for an offline caller's benefit. The regression surface is the hook. Recorded as a
  deliberate decline, not an oversight.
- **Rejected — have `post_install` run `--check` as the verification**: `--check` prints
  checked-in-layer rule text and carries an explicit prohibition on that output reaching
  agent context (`pretooluse-bash-tool-check:503-505`, `:720-721`), and `install.bash` is
  routinely run *by* an agent through `cwf-manage update`.
- **Why the unlink**: without it, a failed verification leaves a create-once file on disk
  that is permanently inert and can never be re-seeded — the precise unrepairable state
  DD5 refuses to create by another route. The write is not complete until it verifies.

### DD5 — Ownership and mode are verified on the target file as well as its parents, and the predicate is shared, not copied
- **Decision**:
  - `owned_and_private` is **hoisted into `CWF::ToolCheck`** and called from both
    `tool-check-seed` and `.cwf/scripts/hooks/pretooluse-payload-capture`, which today holds
    the only implementation (`:110-123`). Its semantics are the shipped ones exactly —
    owned by the effective uid **and no group or other bits at all** (`($mode & 07777) & 077`
    must be zero), not the weaker "not group- or other-writable" an earlier draft of this
    decision specified.
  - `ensure_parent` gains an opt-in `verify_owner` mode: each **already-existing** component
    must satisfy the predicate. Only `cmd_seed_agent_scope` passes it.
  - **The pre-existing target file is checked too**, on the exit-`3` branch. Today that
    branch is a bare `-e $path || -l $path` (`tool-check-seed:257`), so a layer file owned
    by another uid, or group/other-accessible, would be reported as "already armed" and the
    install would proceed. Under DD1 that is the ordinary path on every host.
  - The resolved `HOME` must be **absolute, free of `..`, and satisfy the same predicate**
    before any component is derived from it.
- **Rationale**: the layer is executable policy, not inert data — a `perl` rule from a
  trusted layer reaches `CWF::ToolCheck::compile_perl`'s `eval` (`.cwf/lib/CWF/ToolCheck.pm:137`)
  on every bounded Bash call. `ensure_parent` creates *missing* components at 0700 but
  checks only `-d && !-l` for existing ones (`:148-160`), and the atomic write does not
  help: the attacker replaces the file *after* the rename. `pretooluse-payload-capture`
  already checks both the directory and the sink, with a comment stating that a
  pre-created file owned by someone else is exactly what the other guards miss — the
  target-file check is that same argument arriving through the one door the parent check
  does not cover.
- **The `HOME`/euid clause is the `sudo` case.** `cmd_seed_agent_scope` takes its target
  straight from `$ENV{HOME}` with only an is-it-set check (`:251-255`), and DD1 puts it on
  a path an operator plausibly runs under `sudo -E`. That writes a root-owned 0600 file
  into the operator's `HOME`; the hook cannot read it, `load()` correctly drops the layer,
  create-once means it can never be re-seeded, and `--check` reports inert forever.
  Refusing is the only outcome that does not create an unrepairable state. `$ENV{HOME}` is
  an env var steering a security-critical path, hence the canonicalisation clause.
- **Create-once becomes a filesystem property, not a window.** `atomic_write` uses `O_EXCL`
  on the *temp* file and then `rename`s unconditionally over the target (`:165-176`), so a
  file appearing between the `-e` test and the rename is clobbered. DD1 makes concurrent
  invocation plausible across parallel project upgrades. This caller opens the **final**
  path with `O_CREAT|O_EXCL`.
- **Scoped to the user-global path deliberately**: `verify_owner` is opt-in so the `bash`
  plugin's `{root}/.cwf/` path is unaffected. A group-writable checkout is a pre-existing,
  unrelated condition with its own population; tightening it is a behaviour change to a
  shipped path and is not this task's.

### DD6 — The encoding requirement is **not** already satisfied; the hook decodes without `->utf8`
- **Correction to an earlier draft, recorded rather than quietly fixed.** That draft
  verified only the seeder's own read and write — `read_settings` opens `:raw` and decodes
  with `JSON::PP->new->utf8->decode` (`tool-check-seed:132-141`), `encode_settings` emits
  UTF-8 octets (`:181-184`) — and concluded nothing was owed. The path that matters is the
  hook's, and it does not match: `read_layer_file` opens `:raw` and then calls
  `JSON::PP->new->decode($blob)` with **no `->utf8`**
  (`.cwf/scripts/hooks/pretooluse-bash-tool-check:137-141`). Verified in the tree this
  phase.
- **Decision**: add `->utf8` to that decode.
- **This is not latent.** Four shipped `guidance` strings carry U+2014 em-dashes
  (`AgentScope.pm:283`, `:297`, `:307`, `:316`), so every seeded host produces mojibake in
  `--check`'s guidance output the moment DD1 arms it.
- **Bounded, and the bound is why this is a correctness item and not a security one**: the
  `regex` fields are ASCII, so matching is unaffected, and every deny reason is a fixed
  constant.
- **Stated consequence**: the fix applies to the `bash` plugin's layers too, since
  `read_layer_file` is shared. That is a deliberate consequence, not a side effect to be
  discovered in `f-`.

### DD7 — `git status` stays excluded by default; the two corpora are documented as having different subjects
- **Decision**: `git status` is **not** added to `DEFAULT_RULES` on the strength of the
  baseline corpus alone. It is admitted **iff** the FR3 observe run flags it as a
  would-be-denial for a real bounded reviewer.
- **Rationale — the divergence is not an inconsistency, and that is the substantive
  finding.** The two corpora have different subjects. `permissions.allow` answers *"what
  may the operator's main agent run without a confirmation prompt?"* — a convenience
  boundary over a party that is already unbounded. `agent-scope` answers *"what is the
  complete set a bounded subagent may run at all?"* — a capability boundary over a party
  with nothing else. A command can rightly be prompt-free for the first and absent from
  the second. Reading the baseline as a floor for the bound is a category error, and it is
  the one this open decision was really about.
- **`git log` / `git show` stay excluded on both surfaces**, unchanged and not reopened:
  they write via `--output=<file>` and exec via `--ext-diff`, which are *options*, so
  neither the pattern anchoring nor the shell-composition pre-filter touches them.
- **An exclusion binding any observe-driven widening**: no permit may be admitted on
  observe-run evidence if the permitted command's own **output** names the layer path or
  the `activation` key — `pretooluse-bash-tool-check --check` explicitly. A bounded
  reviewer that tried the diagnostic after a deny is a plausible observed invocation, and
  admitting it would hand the disarm instruction to the party under restriction, defeating
  DD10 and the inherited prohibition. This belongs here, where the widening decision is
  made, not only in DD10.
- **The documentation note extends the existing statement rather than duplicating it.**
  `AgentScope.pm:242-245` already says, of the adjacent pair, *"THE GENERATED GRANT IS A
  SEPARATE SURFACE … The two sets are not coupled and must not be assumed to track each
  other."* The note added under
  [The read-only command allowlist seed](../../.cwf/docs/conventions/shell-hygiene.md#the-read-only-command-allowlist-seed)
  makes the same argument about a different pair, so it **cross-references** that comment
  rather than restating it. Two independent statements of "these sets are not the same set"
  in two files is how they drift; `f-` must not author a third.
- **Consequence**: TC-P1's git limb stops being a partial. It becomes a **documented,
  reasoned denial** unless the observe run overturns it — at which point it becomes a pass
  and the note records that too.

### DD8 — Task 253's `permissions.deny` decline stands, on a new reason
- **Decision**: no `permissions.deny` rule over the layer path is added. The decline is
  re-derived, not inherited.
- **Task 253's reason** was that review agents cannot write files — CwF's reviewer
  definitions carry no `Write`, `Edit` or `NotebookEdit` grant. Still true; DD1 does not
  change it.
- **The new reason, which is the one that actually decides it**: the threat a deny would
  address is a *non-reviewer* agent with `Write` widening the allowlist — and the only such
  agent is the main agent. But the main agent's ability to edit that file **is** the repair
  path. Task 253's DD7 makes the plugin's whole no-bypass posture rest on the repair path
  lying outside what the plugin can deny; a deny over the layer path would close it from
  the other side, converting a bad permit from recoverable into a reinstall. A control that
  removes the recovery route for the failure it guards against is a net loss.
- **What is kept from the finding**: the residual is real and stays stated. DD9 makes it
  say more.

### DD9 — Drift is reported by the seeder on its exit-`3` branch, by content digest, not by `--check`
- **Decision**: on the already-armed branch the seeder compares the effective set against
  `DEFAULT_RULES` and reports **counts**: shipped ids absent from the effective set, local
  ids the shipped set does not know, and shipped ids present but whose **content differs**.
  No rule ids or rule text are echoed. No rewrite, no prompt, no auto-narrowing.
- **Why the seeder rather than `--check`**: `run_check`'s per-plugin body is deliberately
  plugin-agnostic — it touches only the plugin interface (`PLUGIN_ID`,
  `MATCH_DISPOSITION`, `load`, `ACTIVATION_DEFAULT`), never which plugin it holds. Drift
  needs `DEFAULT_RULES`, which is not on that interface, and `BashRules` has no analogue
  (its shipped set is `starter_rules()` inside the seeder), so the comparison is not
  uniformly reachable. The seeder already `use`s the plugin and already reads
  `DEFAULT_RULES` (`tool-check-seed:61`, `:276`). Putting it there costs no new plugin
  interface surface and adds no plugin-name branch to the composition loop.
- **And it reaches the right population at the right moment**: exit `3` fires on every
  upgrade of an already-seeded host — exactly the population FR6 is about — so the report
  is *push*, not a pull the operator must think to perform. An operator who wants it on
  demand runs `tool-check-seed seed-agent-scope`, which is a no-op exit `3` that prints it.
- **Trade-off**: `--check` remains the single *diagnosis* surface for what is in force,
  and drift now lives elsewhere. Accepted; the alternative is a special case in the one
  loop Task 253 spent its design budget keeping generic.
- **Content, not just ids** — this is the half an id-set comparison misses. A rule keeping
  a shipped id while its `regex` was rewritten more permissively is a silent widening of an
  executable allowlist, and it produces no id difference and no lint drop. A per-id digest
  is enough, and the seeder is out of any hot path.
- **Counts, not ids** — effective-set ids come from operator- or attacker-writable trusted
  layers and are **not** filtered through `valid_rule_id` on the kept path
  (`AgentScope.pm:612` keeps `%$r` with the raw id; only `@dropped` sanitises). The
  seeder's stdout is agent-read on the `cwf-manage update` path. Counts carry the signal
  and carry no attacker-chosen bytes.
- **Not reconciled, deliberately**: auto-narrowing would resurrect rules the operator
  deleted, which is what create-once exists to prevent. This discharges FR6 by its
  **first** branch — a route that *shows* the stale host — and `h-` still states the
  limitation.

### DD10 — The disarm instruction is reachable from `--check`, and is not in any deny reason
- **Decision**: when `--check` reports a plugin as non-inert and `enforce`, it prints one
  additional line naming the `activation` key as the durable disarm, **attached to the
  layer line already printed** — it does not re-derive the path. `run_check`'s `layers:`
  block already prints each layer's provenance, state and path
  (`pretooluse-bash-tool-check:589-602`), so the line reuses `$l->{path}` rather than
  composing a second copy of the layer path inside the hook. Nothing changes in
  `DENY_REASON`, `PREFILTER_REASON`, `OVERSIZE_REASON` or `DROPPED_REASON`.
- **The line names both scopes, and which disarm is durable.** `activation: "off"` in the
  user-global layer turns the bound off host-wide; the same key in
  `{root}/.cwf/tool-check/agent-scope/settings.local.json` turns it off for that project
  alone, because the trusted project-local layer outranks the user-global one
  (`.cwf/lib/CWF/ToolCheck.pm:343-345`). Per DD1, both survive an upgrade and deleting the
  file does not. These are the developer's intended controls, not remediation for a fault,
  and the line reads that way.
- **The guarantee is scoped to the deny-reason surface, and the title says only that.** It
  is true that a bounded reviewer cannot run `--check` — `DEFAULT_RULES` admits only
  `cwf-markdown-reader` and `wc -l` — and DD7 now carries the exclusion that keeps it that
  way. But bounded reviewers **read files**, and this repository's own `g-` will contain
  pasted `--check` output. **Constraint, stated here so `e-`/`g-` do not decide it by
  accident**: `--check` output quoted into a wf file has the disarm line elided.

### DD13 — The arm-time notice: a notice, not a gate, and only on the run that arms
- **Decision**: the seeder's **exit-`0`** path prints a short notice with four things, in
  this order:
  1. **What changed, in behavioural terms** — bounded subagents (CwF's reviewers) are now
     confined to an allowlist for `Bash`; previously they were not. Not "a layer file was
     written", which tells the reader nothing about their reviewers.
  2. **That it is a narrowing** — nothing gained new capability; the main agent is
     unaffected.
  3. **Where the file is.**
  4. **Both scopes of the off switch** — `activation: "off"` in the user-global layer for
     host-wide, or in `{root}/.cwf/tool-check/agent-scope/settings.local.json` for one
     project. Plus `--check` to see what is in force.
- **Exit `3` stays quiet about this.** On an already-armed host nothing changed, so
  repeating the notice on every upgrade trains the reader to skip it — and that is the run
  on which DD9's drift counts, which *are* new information, need to be read. The
  already-exists notice and the drift counts are what exit `3` prints.
- **No prompt, no confirmation, no opt-in.** Arming only narrows, so there is nothing to
  seek consent for; and editing a JSON layer file is already the documented way to
  configure this system (`.cwf/docs/tool-check-rules.md`), so a developer who wants a
  different policy has an ordinary, documented means to it. A gate here would be asking
  permission to make the host safer, and it would leave every host that declined to answer
  unbounded.
- **The notice needs a second home, and this is not redundancy.** On the `cwf-manage
  update` path the installer is frequently run *by* an agent, so stdout lands in a
  transcript rather than in front of a person — precisely the case where the notice matters
  most. `h-` carries the same statement in the release notes (`b-` FR9 acceptance (b)).
- **Rejected — put it in `DENY_REASON` so the reader learns it when they hit the bound**:
  that reader is the *bounded subagent*, the party under restriction, and handing it the
  disarm recipe is the prohibition restated at the top of this file.

### DD11 — The evidence corpus never reaches a committed artefact verbatim
- **Decision**: `examples` in `DEFAULT_RULES` stay **author-written**, as today. An observed
  invocation may be *cited as a description* in `f-`/`g-` — what the reviewer was trying to
  do, and which permit was missing — never pasted.
- **Rationale**: the observe record deliberately carries plugin id, outcome, kind and layer
  only, never the command text (`.cwf/lib/CWF/ToolCheck.pm:400-458`, sink at
  `pretooluse-bash-tool-check:261-288`). So the only route by which a captured command
  could reach the tree is an author pasting one out of a transcript. Naming that as the
  sole route makes the rule enforceable in one line instead of a scrubbing procedure for a
  corpus that does not exist.

### DD12 — A refusal to arm is loud and non-fatal; a failed verification is fatal
- **Decision**: `post_install` treats exit `0` and `3` as success and continues; exit `4`
  as a **loud non-fatal** outcome — `[CWF] WARNING`, naming the condition and directing the
  operator to `--check` — and continues; anything else as fatal (`die`), as the
  `cwf-claude-settings-merge` block above it does.
- **Rationale, because inheriting the neighbouring precedent is what an earlier draft did
  and it does not transfer.** That precedent guards the install's **own** artefacts under
  the repo root. The agent-scope layer is a user-global path **outside** the install tree,
  and three of the refusal causes are host conditions unrelated to the rest of the install:
  a `sudo -E` invocation, a pre-existing group-accessible `~/.cwf` shared with the `bash`
  plugin's tree, or an unsafe pre-existing target file. Making those fatal means a
  condition entirely inside `$HOME` aborts every CwF install and upgrade in every project
  on the host — while leaving the host no more bounded than before.
- **And on the upgrade path the cost is worse than "the install stops".** A non-zero
  `install.bash` exit dies at `.cwf/scripts/cwf-manage:549`, which is **before**
  `run_apply_artefacts` (`:553`), `run_settings_merge` (`:556`) and
  `apply_exact_perms_or_die` (`:560`). So a host-hygiene condition in `$HOME` would leave
  an upgrade with the tree laid down, artefacts unapplied, settings unmerged and the
  recorded-permission clamp never run.
- **The counter-cost is stated, not waved past**: exit `4` continuing means the host is
  left unbounded, which is the state FR1 exists to end. That is why the warning is loud,
  why it names `--check`, and why `--check` must distinguish *absent* from *present but
  unreadable* — a silent unbounded host is the failure; a **stated** one is a host whose
  operator has been told.
- **A failed verification stays fatal** because DD4 has already unlinked the file: the host
  is in a clean unarmed state, and the cause is a defect in the shipped `DEFAULT_RULES`
  rather than in the host, so it should stop the release reaching further hosts.

## System Design

### Component Overview
- **`scripts/install.bash` → `post_install`** — the arming site (DD1). One `-x`-guarded
  invocation of the seeder implementing DD12's status handling. Reached by both a raw
  install and `cwf-manage update`. Not hash-recorded, so not in the FR10 refresh list.
- **`.cwf/scripts/command-helpers/tool-check-seed` → `cmd_seed_agent_scope`** — the single
  writer, create-once posture unchanged. Gains: `HOME` canonicalisation and safety check,
  the target-file safety check, `O_CREAT|O_EXCL` on the final path (DD5); the four-value
  exit contract and its header/`usage()` documentation (DD3); the post-write verification
  with unlink-on-failure (DD4); the drift report on the exit-`3` branch (DD9).
- **`.cwf/scripts/command-helpers/tool-check-seed` → `ensure_parent`** — opt-in
  `verify_owner` mode; the `bash` plugin path is untouched (DD5).
- **`.cwf/lib/CWF/ToolCheck.pm`** — gains `owned_and_private`, hoisted from the capture
  hook so there is one implementation of a security predicate rather than two (DD5).
- **`.cwf/scripts/hooks/pretooluse-payload-capture`** — calls the hoisted predicate instead
  of its local copy (DD5). Behaviour unchanged; this is the hoist, not a change of policy.
- **`.cwf/scripts/hooks/pretooluse-bash-tool-check`** — `read_layer_file` gains `->utf8`
  (DD6); `run_check` gains the disarm line attached to the existing layer line (DD10). The
  hot path gains no work.
- **`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`** — `DEFAULT_RULES` revised only if the
  FR3 instruments say so (DD7). `load()` reused unchanged by DD4.
- **The FR3 corpus sweep** — `b-` FR3 acceptance (b) requires the shipped instruction
  corpus that bounded reviewers read to be swept for mandated invocations, each permitted
  or excluded with a reason. **`f-` owns this, and it is not the observe run**: the observe
  run answers the observed half, the sweep answers the instructed-but-unobserved half, and
  collapsing them into one instrument is how the Task 253 unquoted-title failure
  reproduces. The corpus is small — `cwf-agent-shared-rules.md` and
  `subagent-tool-selection.md` mandate little beyond `cwf-markdown-reader` and `wc -l`, all
  already permitted — so this is cheap; leaving it unassigned is the risk.
- **`.cwf/docs/conventions/shell-hygiene.md`** — the two-corpora note, cross-referencing
  the existing statement in `AgentScope.pm` (DD7).
- **`.cwf/security/script-hashes.json`** — refreshed for every recorded file above (FR10).

### Data Flow

**Arming, on install or upgrade:**
1. `cwf-manage update` (or a raw `bash install.bash`) → `install.bash main` → `post_install`.
2. `post_install` → `cwf-claude-settings-merge` (existing) → **`tool-check-seed
   seed-agent-scope`** (new).
3. Seeder: resolve `HOME`; refuse (`4`) unless absolute, `..`-free and owned-and-private.
4. Seeder: if the layer file exists → check it is owned-and-private; refuse (`4`) if not;
   otherwise print the notice and the DD9 drift counts, exit `3`.
5. Seeder: `ensure_parent(verify_owner => 1)` → refuse (`4`) on an unsafe existing component.
6. Seeder: build rules from `AgentScope::DEFAULT_RULES` (minus `examples`); write via
   `O_CREAT|O_EXCL` on the final path.
7. Seeder: re-read with `read_settings`, assemble a single `user-global` layer, `load()`,
   assert not inert and not `lint_emptied` → print DD13's notice, exit `0`; else unlink,
   report dropped ids and lint tokens, exit `1`.
8. `post_install`: `0`/`3` → continue. `4` → `[CWF] WARNING`, continue. Anything else →
   `die`, before the version is recorded.

**Enforcement, in a session started afterwards** — unchanged by this task:
1. Session start reads activation once; the hook enumerates plugins.
2. A bounded subagent's call carries `agent_type`; `verdict()` judges it against the
   effective allowlist.
3. The main agent's calls carry no caller identity and abstain at gate 1.

**Diagnosis, operator-invoked:**
1. `pretooluse-bash-tool-check --check` → per-plugin block, now with the disarm line on the
   layer line when the plugin is non-inert and `enforce`.
2. `tool-check-seed seed-agent-scope` on an armed host → exit `3` plus drift counts.

### Interface Design

**`tool-check-seed seed-agent-scope` — exit contract (DD3)**
```
0   wrote the layer file; verified it parses, lints and keeps a non-empty set;
    DD13's behaviour-change notice printed
3   layer file already present and safe; nothing written; drift counts reported,
    and DD13's notice deliberately NOT repeated (nothing changed on this host)
4   refused to arm this host (HOME unsafe/unresolvable, unsafe pre-existing
    component, unsafe pre-existing target file); nothing written
1   failure: write error, or post-write verification failed (file unlinked)
    any other status is an unhandled fault and is treated as 1 by the caller
```

**`CWF::ToolCheck::owned_and_private($path)` (hoisted, DD5)**
```
true  iff the path is owned by the effective uid AND ($mode & 07777) & 077 == 0
      (no group or other bits at all — the shipped semantics, unchanged)
```

**`ensure_parent($base, $plugin_dir, %opt)`**
```
verify_owner => 1   each already-existing component must satisfy owned_and_private;
                    otherwise refuse. Created components are 0700 as today.
                    Omitted => today's behaviour exactly.
```

**`--check`, per-layer line — the added clause (DD10)**
```
  layers:
    user-global   ok   <path>   [disarm: set "activation": "off" here — survives upgrades]
```
Printed only for a plugin that is non-inert and `enforce`. It reaches no deny reason, and
`--check` output quoted into a wf file has this clause elided.

## Constraints
- POSIX-only; core Perl modules only; `use utf8;` in every Perl file under `.cwf/`.
- The one-writer rule (NFR3) is load-bearing for DD3: the caller must not learn the
  already-armed state by reading the layer path itself.
- `install.bash` must remain able to run standalone; the seeder call is `-x`-guarded like
  the merge helper above it.
- The hot path gains no work. DD6's `->utf8` is one call on an existing decode; everything
  else is offline tooling or `--check`.
- Verification of FR8 needs an owner-run fresh session. FR1 acceptance (a) does not — a
  `HOME`-redirected temporary directory gives an automatable clean-host check, and DD5's
  checks are satisfiable there.
- `--check` output quoted into any wf file has DD10's disarm clause elided.
- Dogfooding: arming binds this repository's own reviewers, including the five that
  reviewed this plan.

## Decomposition Check
- [ ] **Time**: >1 week? — no.
- [ ] **People**: >2 people? — no.
- [x] **Complexity**: 3+ concerns? — yes, unchanged from `a-`/`b-`.
- [ ] **Risk**: high-risk component? — no. Arming only narrows; no component here can leave
      a host less safe than today. The one degradation mode is a too-narrow set, which is
      content, not a separable component.
- [ ] **Independence**: separable? — no.

**Verdict**: decomposition **declined**, unchanged. The review grew the change list (DD5's
hoist, DD6's fix, DD12, DD13) but did not add a second deliverable: it is still one helper,
one lib predicate, two hook lines, a notice and a convention note.

## Validation
- [ ] Design review completed — five lenses, findings applied (see § Plan Review — design)
- [ ] DD13's notice wording reviewed by the owner — it is the one thing a developer reads
      at the moment their reviewers change behaviour, and no test can tell whether it says
      the right thing
- [ ] Integration points verified: `install.bash` → the four-value exit contract; seeder →
      `read_settings` → single-layer `load()`; capture hook → hoisted `owned_and_private`;
      `--check` → the disarm clause

## Plan Review — design

Plan revision reviewed: `70674bc78f931fb946625094a70fe894521b0848`
Run key: `70674bc78f93`

### Security Review

**State**: findings

Summary: The already-armed exit-3 branch adopts a pre-existing perl-capable layer file with no owner/mode check; DD4's failure exit leaves the create-once file written and permanently inert; the read-back's layer composition is unspecified; and DD7's observe-driven widening could admit the command whose output carries DD10's disarm line.

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/design/70674bc78f93/security.md`

### Best-Practice Review

**State**: findings

Summary: DD9's drift detector compares rule ids only, so a rewritten body on a shipped id is invisible on the design's sole detector for an executable policy file; DD3 changes tool-check-seed's published exit contract but no component owns updating the helper's own header/usage text, which currently states the contradicted "exits non-zero" rule

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/design/70674bc78f93/best-practice.md`

### Improvements Review

**State**: findings

Summary: DD9 adds plugin-specific state to the generic --check loop where the seeder's exit-3 notice already has DEFAULT_RULES in hand; DD4 promises a no-drift read-back that load()'s layer-list signature cannot deliver; DD6's "already satisfied" is wrong — the hook's read_layer_file decodes without ->utf8 against shipped em-dashed guidance, a one-line fix rather than a deferral

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/design/70674bc78f93/improvements.md`

### Robustness Review

**State**: findings

Summary: a seeding refusal aborts the whole install or upgrade, on the upgrade path before the permission-clamp step, and deleting the layer file to disarm is silently re-armed by the next upgrade

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/design/70674bc78f93/robustness.md`

### Misalignment Review

**State**: findings

Summary: an ownership-check helper would be copied and weakened rather than shared, a diagnostic gains a plugin-name branch in a deliberately plugin-agnostic loop, and a post-write verification names a loader that performs no file reads

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/design/70674bc78f93/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
