# Multi-check PreToolUse hook plugin architecture - Maintenance
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.1

## Goal
Define what keeps the composed tool-check trustworthy over time. The recurring obligation
this feature creates is narrow and specific: **a plugin's scope is declared once, in its
`SCOPE` constant, and three other things must follow from it** — the hook's `PLUGINS`
list, the `# cwf-hook-matcher:` directive, and the registration in `.claude/settings.json`.
`cwf-manage validate` mechanises the third-to-second comparison. Everything below is
either that obligation or a consequence of the two dispositions the plugins chose.

## Monitoring Requirements

No running service, so the template's uptime/latency/resource axes do not apply. Four
observable surfaces.

### `--check` is the health check
`.cwf/scripts/hooks/pretooluse-bash-tool-check --check` is a human-facing diagnostic,
deliberately outside the hot path. It prints the budget, the derived matcher, and each
plugin's resolved activation and layer status.

| Signal | Healthy | What a departure means |
|---|---|---|
| Derived matcher | `Bash` | A new plugin widened scope. `.claude/settings.json` and the `# cwf-hook-matcher:` directive both need to follow, and the change needs a **fresh session** to take effect (DD12). |
| Empty matcher | never | `--check` exits 1 on this. An empty matcher is the all-tools matcher to the harness — the hook would fire on everything. This is a bug, not a configuration. |
| Per-plugin activation | `bash-rules: enforce`, `agent-scope: off` | `agent-scope` showing anything but `off` on a machine nobody armed means a layer resolved that should not have. |
| Layer status | `ok` per present layer | A layer reporting unreadable/unparseable is a real fault whose *consequence differs per plugin* — see the two dispositions below. |

**`--check` reports checked-in-layer rules that the hot path ignores.** Reading it as
"these rules are active" is wrong for exactly the rules an attacker would plant. The
prohibition on treating `--check` output as the effective rule set is stronger under
composition than it was before, because there are now two plugins to conflate.

### Deny attribution is the composition health signal
Every deny names its plugin. Two things to watch:

- **A deny with no plugin id** — the fold is leaking a verdict that no plugin produced.
- **A deny attributed to `agent-scope` on an unarmed install** — a fail-closed plugin
  escaping its `off` default. This is the highest-severity signal in this file, because
  fail-closed plus unexpected-activation denies subagent Bash calls wholesale.

### The two dispositions produce opposite silences
This is the thing to internalise before diagnosing anything here:

- `bash-rules` is **fail-open** (`FAILURE_DISPOSITION => 'open'`) — a tool-check must
  never brick Bash. Its failure mode is **silent non-enforcement**: a broken rules file
  means rules stop applying and nothing says so on the hot path. Only `--check` shows it.
- `agent-scope` is **fail-closed** — its failure mode is **loud over-denial**. FR3 exists
  to stop a load error being read as "completed, no match", which under a fail-closed
  plugin is deny-becomes-allow.

A support report of "my rules stopped working" is a `bash-rules` question; "everything is
denied" is an `agent-scope` question. They do not diagnose alike.

### Payload capture, if anyone enables it
Off by default. When on, watch `<scratch>/…-tool-check/payload-capture.jsonl` against
`CAPTURE_FILE_MAX_BYTES` (1 MiB) and `CAPTURE_RECORD_MAX_CHARS` (8 KiB). A
`payload-capture.capped` sentinel appearing routinely means the cap is mis-sized for the
session length — it does not mean the cap should be raised without asking why. Captured
payloads contain whatever was typed into Bash; treat the sink as sensitive.

## Maintenance Tasks

### On adding a plugin — the four-place checklist
Scope is declared once and followed three times. Miss any of the last three and the
plugin is present, hash-recorded, and never consulted:

1. **`SCOPE` constant** in the new `.cwf/lib/CWF/ToolCheck/Plugin/<Name>.pm` — the
   single declaration.
2. **`PLUGINS` constant** in the hook. This is the authoritative membership list;
   `derive_plugin_matcher` follows it deliberately, so a `.pm` sitting in the directory
   unlisted contributes nothing (that is the defence against a dropped-in `Evil.pm`
   widening the matcher).
3. **`# cwf-hook-matcher:` directive** in the hook's leading comment block. `validate`
   fails if it disagrees with the derived union.
4. **Re-run `.cwf/scripts/command-helpers/cwf-claude-settings-merge`** and **restart the
   session**. Registration is read at session start (DD12) — a mid-session raise leaves a
   protection believed active and absent, which is worse than one known to be off.

Also record the file in `.cwf/security/script-hashes.json`. Plugin `.pm` files are `use`d
libraries: **no `permissions` key**, mode like their siblings — not the `0500` that hook
scripts carry.

### On editing a plugin or the hook
Refresh the hash in the same changeset per `.cwf/docs/conventions/hash-updates.md`. A
stale hash is a sha256 violation — surface it, never smooth it. After editing a hook
script, chmod back to its **recorded** mode (`0500`), not a bumped `0700`; recorded
permissions are a ceiling.

### On writing rules
The three-layer trust model is the part users get wrong. `perl` rules in the **checked-in**
layer (`{root}/.cwf/tool-check/<plugin>/settings.json`) are **dropped silently** — that
file travels with a clone and is untrusted by construction. Put executable rules in the
user-global or project-local layer. TC-S3 pins this per plugin, because `AgentScope`
compiles on its own path rather than only through the shared loader.

### No periodic schedule
Deliberately none, for the reason `237` gave: a cadence nobody keeps is worse than none.
The triggers above are change-driven. The existing dead-code audit
(`.cwf/docs/dead-code-audit.md`) covers the periodic sweep the template is really asking for.

### Ceilings
`BUDGET_TOTAL` is 2 s, shared equally across applicable plugins, and `PLUGIN_MAX` bounds
plugin count. Both are runaway bounds, not budgets. The share shrinks as plugins are
added — at some plugin count the per-plugin share stops being enough for an honest regex
set, and the response then is to ask whether these belong in one process at all, not to
raise the constant.

## Incident Response

### Common issues

**Bash calls denied with no rule that matches.**
Highest severity. `bash-rules` is fail-open by design, so this should be impossible from a
rules fault; it points at the fold or at `agent-scope` activating unexpectedly.
Diagnosis: read the deny's plugin attribution, then `--check`. Resolution: if
`agent-scope` is the source, find the layer that armed it. The composition is designed so
`abstain` is identity and `deny` absorbing — a deny always has exactly one author.

**Rules silently stopped applying.**
Diagnosis: `--check` layer status. A fail-open plugin swallows a load error on the hot
path by design, so the hot path will never tell you. Resolution: fix the JSON. Note this
asymmetry is intentional and is the price of never bricking Bash.

**A `perl` rule does nothing.**
Almost always the checked-in layer. See "On writing rules". Not a bug.

**`cwf-claude-settings-merge` fails `EBUSY` under the sandbox.**
`.claude/settings.json` is a bind mount in a sandboxed Bash-tool session, and `rename(2)`
onto a mountpoint fails. This is the **single sanctioned writer for hook registrations**,
so a sandboxed session cannot register or de-register any CWF hook — including the
security-relevant ones. Recorded in `BACKLOG.md` as **High**. Today's only remedy is
re-running with the sandbox disabled, which is precisely the reflex CwF discourages; that
is why it is a backlog item rather than a documented procedure.

**`cwf-manage validate` reports a `HOOKS` matcher disagreement.**
The declared directive and the derived union differ. Either a plugin's `SCOPE` changed
without the directive following, or a plugin file appeared. Resolution is in the
violation's own `fix` line. Do not "fix" it by widening the directive without first
looking at *why* the derivation widened — the check exists partly to make an unexpected
file in the plugin directory visible, and `cwf-manage validate` is allowlist-based, so
nothing else would report one.

### Known open issues

**The question this whole architecture rests on is still unasked.** How the harness merges
deny decisions from multiple PreToolUse hooks on the same tool is unknown. If it is
any-deny-wins, then `fold_verdicts` reimplements the harness and a second registered hook
script — the house pattern, used by `Stop` and `UserPromptSubmit` in
`.claude/settings.json`, and chosen by this task's own DD9 for the payload capture — would
have done the job. Two throwaway hook scripts settle it. Recorded in the **Very High**
backlog item about the simplicity reviewer; noted here because it is a maintenance fact,
not only a process one: whoever next extends this should ask it before adding a third plugin.

**Reviewer `.out` files are unprotected against post-stop overwrite** (`BACKLOG.md`,
**High**). Observed three times during this task, once pre-emptively at a path before the
reviewer had finished. Both controls held every time, and detection was a hash comparison
prompted by a suspicious mtime — which is not a control. Relevant here because the
exec-phase reviews of *this* code were the target.

## Follow-up Work
- **Backlogged in this task**: the `cwf-claude-settings-merge` sandbox `EBUSY` bug
  (bugfix, **High**); reviewer `.out` overwrite (bugfix, **High**); the simplicity
  reviewer never questioning the premise (bugfix, **Very High**).
- **Referred to the maintainer, unactioned**: two `g`-phase security findings that edit
  `f-implementation-exec.md` — narrowing the deferred-review `**State**` prose, and
  defanging the quoted hostile payload while retaining its sha256.
- **Suggested, not filed**: settle the multi-hook deny-merge question empirically before
  any further plugin is added.
- **Suggested, not filed**: plan-review reviewer output is never persisted, while
  exec-phase reviews are captured to hash-verifiable `.out` files. There is therefore no
  artefact of what any plan reviewer actually said — only the author's synthesis of it.

## Success Criteria
- [x] Health signal defined and interpretable — `--check` fields, with what a departure means
- [x] The recurring obligation named as a four-place checklist, with the failure of each place stated
- [x] The two failure dispositions contrasted, since they produce opposite symptoms
- [x] Common issues documented with diagnosis and resolution
- [x] Known open issues recorded, including the unresolved premise question
- [x] Follow-up work either backlogged or explicitly named as unfiled
- [x] No periodic schedule invented for its own sake

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 241
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance here reduces to one habit — declare scope once, follow it in three places, and
restart the session — plus knowing which of two opposite silences you are looking at. The
`validate` check mechanises one of the three follow-ups; the other two are still human
discipline, and the checklist above exists because writing them down was cheaper than
mechanising them.

## Lessons Learned
- **Mixed failure dispositions in one process need a diagnostic table, not prose.** A
  fail-open and a fail-closed plugin behind one hook produce symptoms that point in
  opposite directions from identical faults. Anyone debugging without knowing which
  plugin they are in will reach the wrong conclusion confidently.
- **A shared budget is a coupling that grows with the plugin count.** `BUDGET_TOTAL`
  partitioned across plugins means adding a plugin silently tightens every existing
  plugin's deadline. Two of this task's own tests (TC-17, TC-20) defend hazards that exist
  only because the checks share a process — separate hook scripts would get separate
  timeouts and neither hazard would arise. That is worth remembering as the argument
  *against* the third plugin, whenever it is proposed.
- **"Which list is authoritative?" must be answered in code, not convention.** Two
  membership lists existed (the `PLUGINS` constant and the directory contents), and until
  the derivation was made to follow `PLUGINS`, a dropped-in file could widen the matcher
  and `validate` would present the widening as the operator's stale directive.
