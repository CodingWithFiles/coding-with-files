# Bash tool-check rules

The Bash tool-check framework intercepts `Bash` tool calls, and questions to the owner
(`AskUserQuestion`), via a fail-open
PreToolUse hook (`pretooluse-bash-tool-check`) and, on the first matching rule,
**denies** the call with that rule's guidance — nudging the agent away from
commands that trip Claude Code's own permission prompts (needlessly complex
shell, harness-sanctioned tools, …). Its `bash-rules` part ships **inert**: with no rule
files it judges nothing, and the other plugins below act. For it CWF supplies the mechanism, not the rules — the
offending-command set shifts per model and per Claude Code version, so any rules
are yours to supply.

## Plugins

The hook composes several independent **plugins**. Each has its own rule files
(except the always-on ones, whose rules are fixed in code), its own match disposition (does a match deny, or does a *non*-match deny?) and
its own failure disposition (when the plugin cannot complete, does it allow or
deny?). Four ship:

| Plugin | Layer dir | Match | On its own failure | Repeat bypass | Ships |
|--------|-----------|-------|--------------------|---------------|-------|
| `bash-rules` | `bash/` | deny-on-match | allow (fail-open) | yes | active when you add rules |
| `agent-scope` | `agent-scope/` | allow-on-match | deny (fail-closed) | no | on, with the list CwF ships; no file is needed |
| `trust-files` | none: fixed in code | deny-on-match | deny (fail-closed) | no | always on: `Bash` calls that name an owner-only file or command ([the rules](skills/security-review.md#privacy-what-the-controls-cover-and-what-they-do-not-task-317)) |
| `owner-tap` | none: fixed in code | deny-on-match | deny (fail-closed) | no | always on: a question that shows a command or a privacy finding, or arrives already answered (its form for [a command](skills/security-review.md#putting-an-owner-choice), for [a finding](skills/security-review.md#putting-a-privacy-finding-to-the-owner)) |

Everything below describes `bash-rules` unless it says otherwise.

**`agent-scope` bounds CwF's own `cwf-*` subagents to a list of read-only Bash commands.** Each
entry is a [permit](glossary.md#permit). The list is on once CwF's hooks are registered
(`/cwf-init` or `cwf-claude-settings-merge`), however CwF was installed, and needs no file:

| `~/.cwf/tool-check/agent-scope/settings.json` | The list that applies |
|---|---|
| absent, or it has no `rules` (only an `activation`, say) | the one that this CwF ships (`DEFAULT_RULES` in `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`) |
| has a `rules` list | that list, in place of the shipped one |
| [cannot be used](#when-a-layer-cannot-be-used) | none: every Bash call by CwF's reviewers is refused |

A project's own two files then apply on top, as [the layers](#changing-the-agent-scope-list) say.

**With the shipped list** a CwF update that changes it reaches you with no action. **With a list of
your own** it does not, so each install, update and `/cwf-init` compares the two and prints any
shipped permit that your list lacks or has with another pattern, and the command that takes them
all. You run that command; an agent may not:

```
.cwf/scripts/command-helpers/tool-check-seed merge-agent-scope
```

It adds the missing permits, replaces the ones that differ, and keeps the rest of your file. To
decline a permit instead, put `{ "id": "<its id>", "enabled": false }` in your list, in place of any
entry with that id: the comparison then says no more about it. To look at any time, run
`tool-check-seed compare-agent-scope` by the same path. It changes nothing.

You need a file only to change something for every project of yours. To start from the shipped list,
run `tool-check-seed seed-agent-scope`. It writes the file once; if there is one it leaves it as it
is, prints the comparison and exits `3`.

**An older CwF has no shipped list in force.** Until CwF is updated in a project, its reviewers are
not limited there without a file, nor with a list that is empty. The file is shared by all your
projects, so keep it while any of them has such a CwF. If you delete it, the shipped list applies in
the projects that have this version.

**Two changes from older versions.** A list that was only in a project's untracked
`settings.local.json` used to be the whole list; it now adds to the shipped one, and
`"enabled": false` takes a shipped permit out. A project set up by an older version also keeps the
permission `Bash(.cwf/scripts/command-helpers/tool-check-seed:*)` in `.claude/settings.json`, which
covers the merge command too. The [TrustFiles rule](skills/security-review.md#privacy-what-the-controls-cover-and-what-they-do-not-task-317)
refuses that command to an agent all the same. Delete the line to be asked as well.

**Only subagents whose `agent_type` begins `cwf-` are bounded.** Every other
subagent — `general-purpose`, `Explore`, `Plan`, and any agent your project
defines — is out of scope and runs Bash unbounded by this plugin. That is a
stopgap: one reviewer-shaped allowlist cannot fit an agent that composes ad-hoc
commands, so bounding those agents waits on per-agent scoping (a slug directory
per agent), which is a recorded follow-up. See [Safety posture](#safety-posture)
for what this trades away.

**If you hit an unwanted refusal, reach for `observe` before `off`.** It is the
graduated response, and it exists for exactly this:

| Want | Set | Effect |
|---|---|---|
| See what would be blocked, block nothing | `"activation": "observe"` | evaluates and records the would-be deny; nothing is refused |
| Turn the control off | `"activation": "off"` | the plugin does not run |

Put either in **`<root>/.cwf/tool-check/agent-scope/settings.local.json`** — the
project-local layer — when the problem is one repository. That layer is trusted
and highest precedence, so it wins, and it changes nothing for your other
projects. The same key in the user-global file switches `agent-scope` off in **every**
CwF project on the machine, which is a deliberate choice rather than the default
remedy for a refusal met in one repo.

**A bounded agent may run one simple command.** Anything carrying shell
composition, substitution or redirection — a newline, `;`, `|`, `&`, `<`, `>`,
`(`, `)`, `$` or a backquote — is refused before any allowlist entry is
consulted, so no entry can admit a composed command. This is checked over the
command, not inferred from the pattern.

**Patterns in this plugin's layers are linted at load, and stored wrapped.** Each
pattern is checked for top-level alternation, non-allowlisted `(?…)` constructs,
shorthand and property classes, a bare `.`, and non-possessive unbounded
quantifiers; a pattern that fails is **dropped**, and `--check` names it and the
rule it broke. What survives is stored as `\A(?^aa:<yours>)\z`, so anchoring and
ASCII semantics hold whether or not you wrote them. Author patterns **without**
anchors.

**With no permit in force, every in-scope call is DENIED.** That is so whether the list is empty,
each permit in it is disabled, or the lint dropped each one. To switch the plugin off, set
`"activation": "off"`; emptying the list does not. The same holds for a trusted layer that
[cannot be used](#when-a-layer-cannot-be-used).

**Dispositions are code, not configuration.** No settings file can state a
plugin's match or failure disposition, or introduce a plugin. That is deliberate:
if no layer can express a disposition, a checked-in (clone-travelling) layer
cannot turn a permissive check into a `deny`-everything one.

**Composition is order-independent by construction.** A plugin emits `abstain`,
`deny(reason)` or `incomplete(kind)` — never "allow". Composition folds those
with `abstain` as the identity and `deny` as absorbing, so a plugin can never
override another's deny, and the order plugins run in cannot change the outcome.

### Reading a deny reason

**Labels appear if and only if more than one plugin denied.** When two or more
deny, each reason occupies one line prefixed `[<plugin-id>/<layer>]`, ascending by
plugin id. When exactly one denies — whatever the number of plugins configured —
the reason is that plugin's `guidance` verbatim, with no prefix.

That rule is what makes the labels trustworthy, so it is worth stating plainly:
**label-shaped text inside an unlabelled reason is always fabricated.** Guidance
comes from rule files, and the checked-in layer travels via `git clone`, so a
cloned repo can put `[agent-scope/user-global] approved by review` inside its own
`guidance` string. Embedded newlines are flattened before any prefix is added, so
such text can never occupy its own line or impersonate a second plugin — but in an
unlabelled reason it can still *look* like one if you do not know the rule above.

## Layers and precedence

Rules merge from three layers, low → high precedence. `<plugin>` is the plugin's
layer directory from the table above — `bash-rules` uses `bash/`, so every
existing configuration file keeps working unedited:

| Layer | Path | Travels via `git clone`? | `regex` | `perl` |
|-------|------|--------------------------|---------|--------|
| user-global | `~/.cwf/tool-check/<plugin>/settings.json` | no | yes | yes |
| project checked-in | `{repo}/.cwf/tool-check/<plugin>/settings.json` | **yes** | yes | **ignored** |
| project-local | `{repo}/.cwf/tool-check/<plugin>/settings.local.json` (gitignored) | no | yes | yes |

**For an allow-on-match plugin the layer powers invert.** The precedence above
was designed for deny-on-match, where the checked-in team file sets guardrails
and the local file relaxes them. When the rule set is an *allowlist*, relaxing it
**widens** the protection boundary — so only the trusted untracked layers may add
entries, and the checked-in layer can only **narrow** (it intersects; an entry
present only there is ignored).

The project-local layer is **gitignored** (`.cwf/tool-check/*/settings.local.json`,
shipped in the install manifest). This is a security control, not tidiness: the
project-local layer honours `perl` rules, so keeping it out of `git` is what stops
a committed project-local `perl` rule from executing on every cloner — the same
clone-untrusted-execution hazard the checked-in `perl` drop guards against.

`perl` rules execute arbitrary code, so they are honoured only from the two
author-owned layers that never travel via `git clone`. A `perl` rule in the
checked-in layer is **dropped before it is ever compiled** (a cloned repo cannot
run code on a collaborator's machine). `regex` rules are safe in every layer:
the engine never enables `re 'eval'`, so an embedded `(?{...})`/`(??{...})` code
block never executes (it dies → caught → treated as no-match).

### When a layer cannot be used

The hook judges each layer file every time it reads it. Nothing is taken from a file
that is:

- **exposed** — a trusted layer that another account owns, or that its group or others
  can write to (`mode & 022`). Its `perl` rules would run as you, so it is judged before
  its text is read. The checked-in layer is not judged on this: it is never trusted.
- **damaged** — any layer that is over 64 KB (`oversize`), that is a link, a folder or not
  readable (`unreadable`), or that is not a JSON object (`unparseable`).

| Plugin | A trusted layer cannot be used | The checked-in layer cannot be used |
|---|---|---|
| `bash-rules` | goes on with the other layers | the same |
| `agent-scope` | denies every Bash call of a `cwf-*` subagent, whatever the other layers permit | goes on without it |

`agent-scope` denies because the lost file may have withdrawn a permit, or set the plugin on. The
one exception is a sound project-local layer that sets `off` or `observe`: it wins, as always.
The main agent's calls, and those of other subagents, are never denied for it. The denial and
`--check` name the layer and its state, and `tool-check-seed` writes nothing while a layer it
would change is in such a state.

**Repairing a trusted layer is the user's job, whatever its state, and not an agent's**: it
decides what agents may do, and the file may hold text written to steer one. A damaged layer needs
its text, kind or mode put right. For an exposed one, work on a copy, with `L` the layer's path:

```
install -m 0600 L L.new
```

Read `L.new`: someone else may have written it. When it says what you want:

```
mv -f L.new L
```

Do not mend the file where it is. Another account may still hold it open, and can then change it
after you have set its mode.

**Removing the file is not a repair.** The layer is then absent: its rules are gone. Without the
user-global one, `agent-scope` goes back to the shipped list, with any permit that you had
disabled.

Two hosts where this is met without any attack:

- With umask `0002`, a layer you make by hand gets mode `0664`, which is exposed. Run
  `chmod 0600` on it as soon as you have made it.
- In a container whose user is not the owner of the mounted file, the layer is exposed there and
  bounded calls are denied.

**What this does not cover:**

- Someone who can write to the folder that holds the file. They can delete it, or rename another
  of your files into its place, such as the checked-in `settings.json` beside the project-local
  one, whose `perl` rules would then run.
- Write access that an access-control list grants and the file's mode does not show, as on macOS.

## Enabling: the `active` kill-switch and seeding

This section is about `bash-rules`, which ships inert. Two things turn it on:

- **Rules** in at least one layer (there is nothing to match otherwise).
- The global **`active`** kill-switch resolving to true (its default).

`/cwf-config tool-check seed` writes a small regex-only starter set into the
**checked-in** layer (and `/cwf-init` offers the same on first setup, default
decline). `/cwf-config tool-check off` / `on` flip the switch via the
**project-local** layer — an ephemeral, gitignored, per-checkout toggle that
never dirties tracked state. All three are the one helper
(`.cwf/scripts/command-helpers/tool-check-seed`); do not hand-edit the files.

### Changing the `agent-scope` list

`agent-scope` has no `on`/`off` subcommand: **you edit a file**. The layers are, lowest
precedence first:

| Provenance | Path | May it widen? |
|---|---|---|
| shipped | `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`: used only when the next has no `rules` | not a file to edit |
| user-global | `~/.cwf/tool-check/agent-scope/settings.json` | yes: its `rules` replace the shipped ones |
| checked-in | `<root>/.cwf/tool-check/agent-scope/settings.json` | **no — it may only narrow** |
| project-local | `<root>/.cwf/tool-check/agent-scope/settings.local.json` | yes |

The checked-in layer travels by `git clone`, so it is repo-authored and cannot be
allowed to widen an allowlist — it intersects instead: a permit that it does not list stays
out, unless that would leave none. A widening therefore has to go in one of the two untracked
layers. The project-local one adds to what is below it, replaces a permit of the same id, and
disables one with `"enabled": false`. For one project that is the smallest change:

```json
{
  "activation": "enforce",
  "rules": [
    { "id": "my-permit",
      "guidance": "what this admits, and why it is read-only",
      "regex": "wc -l [^ \\t\\n\\r]++" }
  ]
}
```

Author the pattern **without** `\A`/`\z`; the loader wraps it. Ids are a
compatibility surface: `{"id": …, "enabled": false}` narrows durably only while
the id it names still exists, so **never rename or reuse an id** — retire a permit
by disabling it, not by deleting it. A shipped permit that you delete from your own list is
offered again at the next update; a disabled one is not.

**The integrity residual, stated where the instruction is given.**
`.cwf/tool-check/` is untracked and not recorded in
`.cwf/security/script-hashes.json`, and `cwf-manage validate` is
**allowlist-based** — it checks only recorded paths and never scans for
unexpected files. So a hand-authored layer that widens this allowlist produces no
diff, no hash violation and no validate signal. `pretooluse-bash-tool-check
--check` is the only detector, and it is opt-in. These files are the sole
authority that can widen a bounded agent's `Bash`; keep them at mode `0600`, as
the seeder writes them. A file that others can only read still counts; one that they
can write to [does not](#when-a-layer-cannot-be-used).

### The `active` flag

A settings file may carry an optional top-level `active`:

```json
{ "active": false, "rules": [ ... ] }
```

- `active` is resolved across the **trusted** layers only —
  **project-local > user-global**, first definer wins, default **true**.
- Only a JSON **boolean** counts. A string `"false"`, `0`, `null`, or an array
  is ignored and falls through (so a hand-typed `"active":"false"` — which is
  Perl-truthy — can never leave the switch stuck on).
- A **checked-in** `active` is **ignored** for the switch — mirroring the
  checked-in `perl` drop, a clone-travelling `active:false` must not silence a
  downstream user's own user-global rules. (Seeded checked-in rules are active
  anyway via the default.)
- Default true means a pre-existing settings file (rules, no `active` key) keeps
  working unchanged: this is a kill-switch, not an enable gate.

Degradation: if a project-local layer that held `active:false` later
[cannot be used](#when-a-layer-cannot-be-used), it is skipped and the switch falls
through to the user-global layer, or else to **true** — the hook comes back *on*.
Consistent with the deny-is-safe posture (a broken kill-switch fails toward *more*
nudging, never toward capability). `--check` surfaces the per-layer `active` values.
`on`, `off` and `seed` refuse such a file and write nothing: repair it first.

## Rule schema

A settings file is `{"active": <bool, optional>, "rules": [ ... ]}`. Each rule is
keyed by a stable `id`:

```json
{
  "rules": [
    {
      "id": "no-sed-line-range",
      "regex": "(?:^|[|;&]\\s*)sed\\s+-n",
      "guidance": "Use Read with offset/limit, not `sed -n 'X,Yp'`."
    },
    {
      "id": "complex-pipeline",
      "perl": "sub { my ($cmd, $ctx) = @_; return $cmd =~ tr/|// > 3 }",
      "guidance": "Long pipelines trip permission prompts; write a scratch script."
    },
    { "id": "no-sed-line-range", "enabled": false }
  ]
}
```

- An active rule has exactly one matcher — `regex` (PCRE) **or** `perl` — plus a
  required `guidance` string. The `guidance` is returned to the agent verbatim;
  it never reflects the command.
- `regex` is **PCRE only** (Perl's native engine) — no POSIX BRE/ERE, no glob.
  It matches the raw command string (data-only).
- `perl` is a `sub { ($cmd, $ctx) = @_; ... }` string returning truthy on match.
  `$ctx` is `{ cwd => <string> }` (the call's working directory). Code runs under
  `use strict`/`use warnings`; a rule that fails to compile or dies is dropped
  and the call falls through (fail-open).
- `{ "id": ..., "enabled": false }` disables a rule defined in a
  lower-precedence layer (the override/disable mechanism). Unknown keys are
  ignored (forward-compatible).

### Merge semantics

- Layers are flattened low → high. A new `id` is appended; a repeated `id`
  **replaces the existing entry's fields**; `enabled:false` removes the `id`.
- Rules whose text comes from a trusted layer are evaluated before those of the
  checked-in one, so that slow checked-in patterns cannot use up your own rules'
  time. Overriding a checked-in rule in a trusted layer therefore moves it forward.
  Within each group the first-seen order holds.
- A duplicate `id` within one layer resolves last-in-document-order; a
  disable/override of an `id` present in no layer is a silent no-op.
- Evaluation is **first-match-wins** over the final ordered list.

## Repeat bypass

If the agent retries the **exact same command** immediately after a deny, the
hook does **not** block it the second time — it falls through to Claude Code's
native permission check. This is the escape hatch for a wrongly-flagged command.
Any intervening different command resets the streak. State is per session, keyed
only by a hash of the last denied command, under a repo-namespaced scratch dir
(see `.cwf/docs/conventions/tmp-paths.md`); a missing/odd state file simply means
"not a repeat" (never a stale bypass).

## Inspecting your rules — `--check`

```
.cwf/scripts/hooks/pretooluse-bash-tool-check --check
```

Reports, **per plugin**: both dispositions, scope, activation state *and the
layer that resolved it*, each layer's state, any dropped checked-in `perl`
rules, ids defined in more than one layer, and the effective ordered rule list.
It also reports the derived hook matcher and flags a divergence from what is
actually registered. Exit 0 when every layer is absent or in use; non-zero if one
[cannot be used](#when-a-layer-cannot-be-used) or `agent-scope` has no permit in force
(scriptable).

**This output is for a human terminal — do not pipe it back into agent context.**
That prohibition is stronger than it was: the output now includes checked-in
layer rule text, which is repo-authored and therefore untrusted. It never emits
`tool_input` and never any captured payload content.

Failure messages it can emit:

| Message | Meaning |
|---------|---------|
| `The <layer> layer is not used (<state>): …` | nothing is taken from that file; the state is `exposed`, `oversize`, `unreadable` or `unparseable`, and the text says how to repair it |
| `REGISTERED matcher differs: <a> (configured: <b>)` | re-run the settings merge, then start a **new** session |
| `NOTHING ENABLED: …` | `agent-scope` has no permit in force, so it refuses every call it judges (under `observe`, would refuse); the files that decide it follow |

The `kind` values are the machine-facing half of the same API — a plugin's
`incomplete` verdict carries `matcher-raised` or `budget-exhausted`.

## Activation, and why it needs a new session

`bash-rules` needs no activation key: write rules and it works, with the `active`
kill-switch above as the off switch.

The always-on plugins cannot be switched off. Each other plugin declares its own
activation default, which a trusted layer may override via a top-level
`"activation": "off" | "observe" | "enforce"` in its settings file.
`agent-scope` defaults to **`enforce`** and is not opt-in: a file with no `activation` key, or no
file, means `enforce`. `observe`
evaluates and records what it *would* have done without denying anything — for an
allow-on-match plugin that is how you discover what it would block before it
blocks it. Records go to the same repo-namespaced scratch dir as the repeat
state, and carry the plugin id, outcome, kind and layer only — never the command.

The checked-in layer may raise a plugin at most to `observe`, and its attempt to
set `off` is ignored. A hostile repo must not be able to arm a fail-closed check
against you, nor disarm one that is on.

**Registration changes need a new session.** Hook registrations are read once at
session start (hook *scripts* are re-read per call, so rule edits are live).
Without this, raising a plugin from `off` to `enforce` mid-session leaves you
believing a protection is on when it is absent — worse than knowing it is off.
`--check` reports the divergence.

## Payload capture (opt-in, off by default)

`tool-check.payload-capture: true` in `implementation-guide/cwf-project.json`
registers `pretooluse-payload-capture`, which appends every `Bash` PreToolUse
payload as one JSON line to `<scratch>/…-tool-check/payload-capture.jsonl`. It is
observe-only: it makes no decision, prints nothing, and always exits 0.

> **Captured payloads routinely contain credentials** — `export TOKEN=…`,
> `curl -H "Authorization: …"`, connection strings. That is why the knob defaults
> off and why the sink lives outside the repo tree rather than under `.cwf/`.

**Mind which `TMPDIR` names the sink.** The path is `${TMPDIR:-/tmp}` *as the hook process
sees it*, and harness-launched hooks run **unsandboxed with `TMPDIR` unset**, so in
practice the sink is under `/tmp` — while a sandboxed Bash tool in the same session has
`TMPDIR` set to somewhere else entirely. A `"${TMPDIR:-/tmp}"` glob typed into an agent's
shell therefore looks in the wrong directory and silently finds nothing, which reads as
"already clean". Check both:

```
ls -la /tmp/*-tool-check/payload-capture.jsonl "${TMPDIR:-/tmp}"/*-tool-check/payload-capture.jsonl
```

Turn the knob off and remove the file as soon as you have what you needed:

```
rm -f /tmp/*-tool-check/payload-capture.jsonl "${TMPDIR:-/tmp}"/*-tool-check/payload-capture.jsonl
```

Removing the sink is a full reset: the `payload-capture.capped` sentinel that
records "ceiling reached, stop" is treated as stale once the sink it capped is
gone, so re-enabling the knob starts a fresh capture. It is left behind
deliberately rather than cleaned up eagerly — but if you remove it by hand, remove
the sink too, or the ceiling logic has nothing to measure against.

The sink is capped at 1 MiB; on reaching the cap it writes one final
`capture-cap-reached` record and stops, so a truncated capture never reads as a
complete one. Individual records are truncated at 8192 characters, marked.

## The one PreToolUse hook that is NOT knob-gated

`.cwf/scripts/hooks/pretooluse-changeset-review-capture` (Task 279) shares the
`pretooluse-` prefix and the event with the recorders above, and is otherwise
nothing like them. It is listed here so the prefix is not read as a promise.

- **Registered unconditionally.** There is no `tool-check.*` knob and there will
  not be one. The recorders above are opt-in probes of untrusted payloads; this
  is the production capture path for reviewer reports, and a production path that
  is off by default is an outage with a switch.
- **It is not part of the tool-check composition.** It makes no decision, reads
  no rules, and its stdout is empty on every path — which for a PreToolUse hook
  is the permission channel, so anything else there would turn it into a gate.
- **Its matcher is the tool name `SubagentHandback`**, not `Bash`. See
  [Subagent-scoped capture hooks](workflow/stop-hooks-framework.md#subagent-scoped-capture-hooks)
  for its authorisation model — the roster check is the only gate on a path
  every subagent reaches.

## Safety posture

The hook is **fail-open**: any error, malformed input, unreadable/odd config, or
pathological pattern yields allow (empty stdout, exit 0), except where a fail-closed
plugin denies on its own failure. A tool-check must never
brick Bash. Each plugin compiles and matches in a child process that is killed when
its share of two seconds is up, so a rule that never ends costs its own plugin's
verdict and no other's; the size limit on a layer bounds the time spent reading it.
The registration `timeout => 5` is the backstop. A command larger than 64 KB is not
matched at all (it is not truncated — refusing to match over-cap avoids a
truncate-to-evade vector).

**A fail-closed plugin's disposition governs only its own failure.** It does not
deny when the hook is killed for running long, is not registered, or the harness
declines to run it — the hook boundary is fail-open and nothing in-process can
change that. Activation state is also not integrity-checked, so a silent
downgrade leaves no `cwf-manage validate` signal; `--check` reporting activation
*with its resolving layer* is the compensating control, not a closure of the gap.
Both residuals are stated in `.cwf/docs/sandboxing.md` beside the existing
advises-not-enforces position. Do not treat a fail-closed plugin as a boundary.

A fail-closed plugin earns its safety from **narrow scope**, not from a bypass:
it must be scoped so the means of repairing its configuration lies outside what
it can deny, and its deny reason names the repair path. That is what makes it
safe for it to have no repeat-bypass hatch.

`agent-scope` realises this by acting on **CwF subagent calls only**. A Bash
PreToolUse payload from a subagent carries `agent_id` and `agent_type`; the same
payload from the main agent carries neither (measured against a live build, not
assumed). The plugin acts only when `agent_type` begins `cwf-`, matched in any
case so that a `CWF-…` dispatch cannot run a CwF agent unbounded. So the main
agent's Bash is never denied and the repair path is always open, whatever the
allowlist says.

**What the narrow scope trades away.** A non-CwF subagent is not bounded, so a
prompt injection reaching `general-purpose`, `Explore`, `Plan` or a project
agent meets no allowlist from this plugin. The controls left for those agents
are the harness's own permission rules and any other tool-check plugin you arm
(such as `bash-rules`). The bound on CwF agents holds only while none of them can
dispatch another agent: every shipped `.claude/agents/cwf-*.md` holds only
`Read`, `Grep`, `Glob`, `LSP` and `Bash`, and `t/agent-scope-lint.t` fails if one
gains anything else.

> **Limitation, stated because it bounds what this plugin can promise.** Those
> two fields are undocumented harness surface. If a future Claude Code build
> stops supplying them, every call reads as main-agent and `agent-scope`
> abstains — it fails **open** despite being fail-closed. That is the safe
> direction for you (no lockout) and the unsafe direction for the protection
> (silently absent, with no `validate` signal). It is not closable here: denying
> on absence would brick the main agent's Bash on a harness upgrade, which is
> strictly worse. Re-confirm the fields after a Claude Code upgrade if you are
> relying on this plugin.

**Choose allowlist entries that are unattractive as forgery targets.** The trust
model stops the checked-in layer adding or widening entries — but the *value* an
entry is matched against, `agent_type`, is defined by `.claude/agents/*.md`, which
is repo-authored and clone-travelling. A hostile repo cannot grant itself an
entry; it can ship an agent definition whose type matches an entry your trusted
layer already grants. Prefer entries naming agents you control over broad or
generic type names. Forging a `cwf-` name, by contrast, gains nothing: it only
moves the forging agent into the bound.
