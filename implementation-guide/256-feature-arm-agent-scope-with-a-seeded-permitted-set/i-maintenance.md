# Arm agent-scope with a seeded permitted set - Maintenance
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.1

## Goal
State what this feature costs to keep working. The template's shape is
service-operational — uptime, SLAs, on-call, scaling — and none of it applies:
there is no service, no telemetry, and no team. What this feature actually needs
is a **standing obligation** (the permitted set has to stay in step with the
instruction corpus) and a **runbook** (what an operator does when a reviewer is
refused). Those are the two sections that carry weight; the rest are marked
not-applicable with the reason, rather than filled with plausible-sounding
numbers.

## The Standing Obligation

**`DEFAULT_RULES` in `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` is a permitted
set for commands CwF's own instructions tell bounded subagents to run. Every time
those instructions change, the set can fall behind, and the failure is silent
until a reviewer is refused.**

This is the maintenance cost of the feature and it does not decay. It was already
demonstrated inside this task: the `mdr-frontmatter` permit exists because a
corpus sweep during `f-` found `cwf-markdown-reader frontmatter` mandated at four
sites, two of them tier-2 instruction sentences, against one site the earlier
sweep had recorded. The sweep's grep required `cwf-markdown-reader <subcommand>`
adjacency and the instruction prose did not supply it.

**When this obligation is triggered** — any of:
- A skill, `.cwf/docs/` convention, or agent definition gains an instruction to
  run a specific command.
- A helper under `.cwf/scripts/command-helpers/` gains a subcommand a reviewer
  would be told to use.
- A reviewer agent definition's `tools:` list gains `Bash`.

**What to do**: sweep the corpus for mandated invocations, and for each either add
a permit or record an exclusion with a reason.
`.cwf/docs/conventions/shell-hygiene.md` § "The read-only command allowlist seed"
holds the standard, including the two-corpora distinction added by this task: the
shell-hygiene corpus is a *convenience* boundary over an **unbounded** party; the
`agent-scope` permitted set is a *capability* boundary over a **bounded** one.
They are not the same list and `git status` is deliberately in one and not the
other.

**And note what adding a permit does not do.** Seeding is create-once, so a new
permit reaches only hosts that have not yet been armed. Every already-armed host
stays as it is — see § Common Issues, issue 3.

## Monitoring Requirements

### System Health
**Not applicable.** There is no service, no process to be up, and no resource to
exhaust. The feature is a PreToolUse hook that runs synchronously inside the
harness; if it fails to run, the harness reports it inline.

### Application Metrics
**No telemetry, and none should be added.** CwF collects nothing and adding
collection for this feature would be a larger decision than the feature. The
signals that exist are all pull, not push:

| Signal | Where it comes from | What it means |
|---|---|---|
| A refused command in a reviewer's output | The reviewer's own report | Either the bound working as designed, or the permitted set is too narrow |
| `--check` output | `.cwf/scripts/hooks/pretooluse-bash-tool-check --check`, run on demand | Full per-plugin state: dispositions, activation and resolving layer, `inert`, per-layer parse status, effective and overridden ids, dropped rules with their lint token |
| Drift counts | Printed by `seed-agent-scope` on exit `3`, i.e. every upgrade of an already-armed host | How far this host's layer has fallen behind the shipped set |
| `observe.log` | `${TMPDIR}/<dashified-repo-root>-tool-check/observe.log`, only while `activation: observe` | Would-be denials as `{plugin, outcome, kind, layer}` — **never the command** |

### Alerting Rules
**None, and none is appropriate.** The refusal is synchronous and lands in the
transcript of the run that hit it. There is no channel to alert on and no
recipient other than the operator already reading that transcript.

## Maintenance Tasks

### Regular Maintenance Schedule
No calendar schedule. Everything here is **event-driven**, and a periodic task
nobody is assigned to is a task that does not happen:

| Trigger | Action |
|---|---|
| Instructions change (see § The Standing Obligation) | Sweep the corpus; add a permit or record an exclusion |
| Any edit to a hash-recorded file in this feature | Refresh `.cwf/security/script-hashes.json` in the **same commit** (`.cwf/docs/hash-updates.md`) |
| Upgrade of an already-armed host | Read the drift report on exit `3`; decide whether to take the new rules |
| A permit is added or a regex changed | `prove t/agent-scope-lint.t` — every rule's `examples` are asserted against the shipped pattern *and* against that example concatenated with each composition suffix |

### Preventive Maintenance
- **`cwf-manage validate` stays clean.** The hash-recorded files this feature
  touches are `tool-check-seed`, `pretooluse-bash-tool-check`,
  `pretooluse-payload-capture`, `CWF/Common.pm`, `AgentScope.pm` and
  `shell-hygiene.md`. Permission drift is fix-on-sight via `cwf-manage
  fix-security`; a sha256 violation is surfaced, never smoothed.
- **`payload-capture` stays off.** The knob is
  `"tool-check": { "payload-capture": true }` in
  `implementation-guide/cwf-project.json`, defaulting false. When it is on, the
  sink at `<state_dir>/payload-capture.jsonl` records **every Bash command
  including credentials**. If it is ever turned on for a diagnosis, turn it off
  and remove the sink afterwards. Removing the sink is a full reset — the
  `.capped` sentinel is cleared with it, deliberately, so a re-enabled capture is
  never registered, armed and permanently silent.
- **Dead-code audit** (`.cwf/docs/dead-code-audit.md`) — the ordinary periodic
  sweep; nothing feature-specific.

## Incident Response

### Common Issues

**Issue 1 — A reviewer reports it could not run a command.**
*Symptoms*: reviewer output contains a refused check; the reviewer says so rather
than substituting a read it did not do (that reporting behaviour is the designed
outcome, FR8(c)).
*Diagnosis*: `pretooluse-bash-tool-check --check`. Confirm `[agent-scope]` shows
`activation: enforce`, `inert: no`, and inspect the effective rule set. If the
command genuinely should be permitted, this is § The Standing Obligation, not an
incident.
*Resolution, graduated*: set `"activation": "observe"` in
`{repo}/.cwf/tool-check/agent-scope/settings.local.json` first — it refuses
nothing and records what *would* have been denied. Host-wide `observe`, then
`off`, are the blunter steps. **Activation is read once at session start**, so any
of these takes effect in the next session, not the current one.

**Issue 2 — Every reviewer on the host is refusing everything.**
*Symptoms*: no bounded subagent can run any command.
*Diagnosis*: `--check`. Most likely the layer file was edited into a state where
the effective set is empty or the rules do not match what is being run.
*Resolution*: `activation: "off"` in the user-global layer, or delete
`~/.cwf/tool-check/agent-scope/settings.json` to return the host to the
pre-release state (empty allowlist → `inert` → fail-open). A subsequent install
re-arms it.
*Note*: an empty effective set does **not** produce this symptom — the lockout
guard abstains and the plugin goes `inert` (`AgentScope.pm:700-703`). If every
call is being denied, the set is non-empty and simply wrong.

**Issue 3 — A host never receives new rules.**
*Symptoms*: a permit added in a later release is absent on an existing host; the
reviewer is refused a command that works elsewhere.
*Diagnosis*: this is expected. Seeding is create-once; the drift report on exit
`3` names the absent shipped ids.
*Resolution*: edit the layer file by hand to add the rules named in the drift
report, or delete the file and re-run `seed-agent-scope` to take the shipped set
wholesale — **accepting that this resurrects anything you had deliberately
removed**. Do not move the file aside and re-seed as a routine: that performs by
hand the resurrection create-once exists to prevent, and without a diff of what
came back.

**Issue 4 — Install printed `agent-scope: NOT armed on this host`.**
*Symptoms*: the closing summary carries that line; a `[CWF] WARNING` appeared
earlier.
*Diagnosis*: one of the exit-`4` conditions in `h-` § The refusal-to-arm
population. Most commonly the installer was run under `sudo` (`env_reset` gives
`HOME=/root`, which would arm the wrong home).
*Resolution*: fix the condition and re-run the installer, or run
`.cwf/scripts/command-helpers/tool-check-seed seed-agent-scope` directly. The
install itself succeeded — the refusal is loud and non-fatal by design (DD12).

**Issue 5 — `--check` shows the layer as `unreadable`.**
*Symptoms*: the `[agent-scope]` layers table reports a parse failure.
*Diagnosis*: malformed JSON, or a file that is not a regular file. Note this is a
**fail-open** state for `agent-scope`: an unreadable layer contributes nothing, the
effective set is empty, the plugin is `inert`.
*Resolution*: fix or delete the file. Do not assume the bound is in force while
this state persists.

### Escalation Procedures
**Not applicable.** Single-maintainer project, no on-call, no tiers. The
escalation path for anything not covered above is a BACKLOG entry.

## Performance Optimisation

**Not applicable, and measured rather than assumed.** `read_layer_file` ends this
task with the same `-e`/`-f`/`-l` stats it began with — the unplanned ownership
predicate was reversed out in `f-` — plus `->utf8` on an existing decode, which
changes no syscall count. Everything else this task added is offline tooling
(`tool-check-seed`, the installer arm) or `--check`, neither of which is on the
per-call path. NFR1 passed by inspection on exactly this reasoning.

There is nothing to scale. The hot path is one hook invocation per Bash call by a
bounded subagent.

## Documentation

### Runbooks
- **Operator-facing**: `.cwf/docs/tool-check-rules.md` — the layer hierarchy, the
  trust asymmetry, `observe` before `off`, and (corrected in this task) the fact
  that a clean install now *has* the layer and the installer is what arms it.
  Five statements in that file were false before this task and are now true.
- **Release-facing**: `h-` § Release Notes and § Rollback Plan.
- **The permitted-set standard**: `.cwf/docs/conventions/shell-hygiene.md`
  § "The read-only command allowlist seed".

### Knowledge Base
The design record is `c-`'s numbered decisions (DD1–DD13), and the three defects
review caught are in `f-` § Response. Both are the durable artefacts here — the
reasoning for *why* create-once, *why* no consent gate, and *why* `HOME` is
checked on write bits only is not recoverable from the code alone.

## Follow-Up Work Opened

Three BACKLOG entries were raised during this task and remain open:

1. **Trusted tool-check layer is never re-checked at the point of use, and the
   obvious fix disarms the plugin** (feature, High) — the real one. A layer that
   becomes foreign-owned or group-writable *after* seeding is not re-verified when
   it is read, and the straightforward predicate was tried in `f-` and reversed
   out because dropping the sole `agent-scope` layer means abstain, which means
   fail-open. Needs a fix that fails *closed* on that path.
2. **`cwf-manage fix-security` cannot clamp permissions on a file whose content
   also drifted** (bugfix, Medium) — the ordinary mid-task state; forces a manual
   `chmod`.
3. **`anchor-malformed` reason token is unreachable; a hand-edited anchor reads as
   no anchor** (bugfix, High) — the key regex already embeds `[0-9a-f]{40}`, so a
   malformed anchor cannot reach the token meant to report it. Hit live in `g-`.

## Success Criteria
- [x] Monitoring described as the pull signals that actually exist, with no
      invented telemetry or alerting
- [x] Maintenance defined as event-driven triggers, not an unowned calendar
- [x] The standing obligation named explicitly, with the trigger conditions and
      the worked instance from this task
- [x] Five common issues documented with symptoms, diagnosis and resolution
- [x] Not-applicable sections marked with the reason, not padded
- [x] Follow-up work recorded and carried
- [x] Next steps suggested

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None. AC9/FR8 live observation remains an open gate on the merge,
tracked in `h-` § Outstanding Gate and carried to `j-`.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
No maintenance performed — the feature has not shipped. This phase records the
obligation and the runbook.

One thing changed state during it: `payload-capture` was considered as a
diagnostic aid for the outstanding AC3 observation and **rejected**, because the
`observe` record already carries the would-be-denial count that AC3 asks for
without recording any command text. The knob stays off. That is the maintenance
posture for it generally — on only for a specific diagnosis that `observe` cannot
answer, off and sink removed immediately afterwards.

**That posture was then tested, and the answer is less comfortable than it looked.**
The live AC3 run during `j-` produced 13 would-be denials, and `observe` cannot say
which commands they were — by design. The cheap alternative, asking the bounded
reviewer what it ran, was refused by the reviewer as a suspected injection lure,
correctly. So the standing obligation in § The Standing Obligation currently has
**no cheap instrument**: detecting that the set is too narrow is easy, and
diagnosing *where* requires the credential-bearing sink. That gap is a BACKLOG
entry raised in `j-`, and until it closes, "turn payload-capture on for a specific
diagnosis" is not a rare exception but the only route.

### Addendum (Task 257): the paragraph above is wrong — do not act on it

**The paragraph immediately above is left standing because it was wrong when it was
written, and the record of having been wrong is worth more than a clean page.** It
is corrected here, not edited there.

**What it gets wrong.** It concludes that diagnosing *which* commands `agent-scope`
refused requires `payload-capture` — the credential-bearing sink this same file
correctly warns about fifteen lines earlier — and that there is no cheap
instrument. **There is one, and it needs nothing switched on.** Every `Agent` spawn
already writes a transcript to disk; each `tool_use` block in it carries the command
under `input.command`. Task 257 used exactly that to resolve the AC3 result
completely, and committed the scripts under
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`.
**Those scripts are the interim instrument, not the durable one** — `BACKLOG.md` names
the proper home, a `tool-check-attribute` helper under
`.cwf/scripts/command-helpers/`. Prefer that once it exists.

**So the maintenance posture is the opposite of what the paragraph says.** The
standing obligation in § The Standing Obligation *does* have a cheap instrument.
`payload-capture` stays off — not as a reluctant exception, but because the job it
was nominated for does not need it.

**The route has one hard bound, and it is not optional.** A transcript is read
**only through a projection of `input.command`**, never whole into an agent's
context: read whole it carries full tool *outputs* too, a broader payload than the
observe record deliberately withholds. Recorded bare, the cheapest reuse is
`Read <output_file>` into an orchestrator, which is what the BACKLOG entry forbids.

**A stricter bound on a neighbouring corpus already exists, and the two are not the
same scope.** `.cwf/docs/fork-prompt-cache.md` § "This method is for a human to run,
not an agent" says of the *session transcript tree* that automation "must emit only
the numeric `usage` counters — never transcript text, headings, prompts, or paths
from inside the corpus". That fence is drawn where it is because that tree sits
outside any repository and holds arbitrary text from **every** project in it. The
route here is narrower on both axes: one named subagent `output_file`, from the run
under measurement, in this project — and what it emits (`input.command`, plus this
repo's own absolute paths) is command text the observe sink was designed to record
the *existence* of. Neither bound is relaxed by the other; whoever builds the durable
helper should reconcile them in one place rather than leave two.

Full account: `j-retrospective.md` § Addendum (Task 257).

## Lessons Learned
- **The maintenance cost of an allowlist is the sweep, not the code.** The code is
  written once; the set has to be re-derived every time the instructions it mirrors
  change, and nothing in the system will tell you when that happens. Naming the
  trigger conditions is the only defence, and it is a weak one.
- **Create-once buys safety and sells reach.** It is the right trade for an
  allowlist — a re-seed cannot tell a new rule from one you deleted — but the
  price is that a fix ships to nobody who already has the file. The drift report
  is detection, not delivery, and it is worth being clear-eyed that those are
  different things.
- **A template that assumes a service will produce fiction if filled in
  literally.** Uptime targets, on-call tiers and scaling triggers for a PreToolUse
  hook would all have been writable and all been false. Marking a section
  not-applicable *with its reason* is more useful than a plausible number.
