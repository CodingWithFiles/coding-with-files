# CWF-managed Claude Code sandboxing

CWF can generate Claude Code sandbox/permission config from a single block in
`implementation-guide/cwf-project.json`. It is **off by default**.

## What it is — and is not

**CWF advises; the OS enforces; the operator overrides.** CWF never sandboxes
anything itself — it writes config into `.claude/settings.json` that *Claude
Code and the operating system* enforce, and that the operator can widen or
switch off. Read every guarantee below in that light: this is advisory config,
not an enforced boundary CWF stands behind.

## Configuration (`cwf-project.json`)

```json
"sandbox": {
  "enabled": false,
  "fail-if-unavailable": true,
  "credential-deny-list": ["~/.ssh", "~/.aws"],
  "violation-logging": false,
  "planning-write-guard": "off"
}
```

`cwf-project.json` is the **single source of truth**. The generated
`.claude/settings.json` region is CWF-owned and rewritten on every
`cwf-claude-settings-merge` run — do not hand-edit it. Put your own overrides in
`.claude/settings.local.json` (higher precedence, never touched by CWF) or in
the knobs above.

- **`enabled`** — master toggle. Off (or absent) ⇒ CWF writes **zero** sandbox
  keys and none of the sandbox's `permissions.deny` entries. Toggling off later
  removes everything the sandbox wrote. One exception: the `Edit`/`Write` denies
  on the privacy trust files (`~/.cwf/privacy/**`, `~/.cwf/settings.json`,
  `**/.privgrep-allow`) are written whatever `enabled` says, because the file
  tools are not sandboxed. There is deliberately no `Read` deny on the ledger:
  Claude Code makes it a sandbox read deny, and a commit made from a session
  could then not vouch for a line the owner accepted. With the sandbox off, the commit check does not trust
  the acceptance ledger, and refuses every new `.privgrep-allow` line.
- **`fail-if-unavailable`** — written to `sandbox.failIfUnavailable`
  authoritatively (the knob value always wins). `true` (default) means Claude
  Code refuses to start when the sandbox cannot initialise — fail-closed.
- **`credential-deny-list`** — paths denied to the agent. Each entry compiles to
  **both** a `sandbox.filesystem.denyRead` entry (the Bash-subprocess path) and
  `Read(<path>)` + `Read(<path>/**)` permission denials (the Read-tool path).
- **`violation-logging`** — opt-in, default off. See *Violation logging* below.
- **`planning-write-guard`** — enum `off` (default) | `observe` | `enforce`,
  even when `enabled` is true. See *Planning-write guard* below.

To **narrow** a shipped default, add an `allowRead` entry (or use
`settings.local.json`) — do **not** delete the deny line, as the next merge
re-adds it.

## Limitations (read before relying on this)

- **The sandbox is Bash-only.** It constrains commands run via the Bash tool.
  The Read / Edit / Write tools do **not** go through the sandbox — that is why
  the credential deny-list is *paired*: `denyRead` for Bash, `Read(...)` denials
  for the Read tool. Neither half alone closes the boundary.
- **The escape hatch is agent-reachable.** A Bash call may carry
  `dangerouslyDisableSandbox`, which bypasses the sandbox. It is advisory unless
  the operator also sets `permissions.allowUnsandboxedCommands: false`. CWF does
  not set that for you.
- **There is no reliable sandbox-violation event.** Claude Code exposes no
  structured "a sandbox rule was hit" signal, so violation logging (below) is a
  best-effort proxy, **not** an audit trail.
- **Fail-closed only while `fail-if-unavailable` stays `true`.** Set it to
  `false` and an unavailable sandbox fails *open* — commands run unsandboxed.
- **`denyRead` does not cover credentials already in the environment.** A secret
  exported as an env var (e.g. `AWS_SECRET_ACCESS_KEY`) is inherited by Bash
  subprocesses regardless of any path deny-list. To strip those, use Claude
  Code's `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` — it is orthogonal to this deny-list
  and CWF does not manage it.
- **A fail-closed PreToolUse check is not a boundary.** A tool-check plugin may
  declare that its own failure denies the call, and that holds for *its* failure
  only. It does not deny when the hook is killed for running long, is not
  registered, or the harness declines to run it — the hook boundary is fail-open,
  and closing this would require the harness to fail closed. Additionally,
  plugin activation state is **not integrity-checked**, so a silent downgrade
  from `enforce` to `off` leaves no `cwf-manage validate` signal; the tool-check
  `--check` diagnostic reports each plugin's activation *with its resolving
  layer*, which surfaces the state but does not protect it. See
  `.cwf/docs/tool-check-rules.md`.
- **Install and update cannot run inside the sandbox.** Claude Code's Bash-tool
  sandbox mounts `.claude/settings.json`, `.claude/skills` and `.claude/agents`
  read-only, whatever
  CwF configures. `install.bash`, `cwf-manage update` and
  `cwf-claude-settings-merge` check this before changing anything and refuse,
  naming the paths. Run them from your own terminal, outside Claude Code.
- **Platform.** The Linux backend needs `bubblewrap` (`bwrap`) and `socat`; CWF
  warns (never blocks) if they are missing while sandboxing is on. macOS uses
  Seatbelt and needs neither. Native Windows / WSL1 have no sandbox — with
  `fail-if-unavailable: true` Claude Code will refuse to start there.

## Violation logging

With `violation-logging: true`, CWF registers a PreToolUse hook
(`pretooluse-sandbox-logging`) that observes Bash calls carrying
`dangerouslyDisableSandbox` and appends a minimal record (timestamp, tool name,
a presence flag — **never the raw command**) to `.cwf/sandbox-violations.log`
(gitignored). It is **observe-only**: it never blocks, relaxes, or silences a
boundary, and a failed log write is swallowed. The log is operator-facing — do
not feed it back into an LLM; treat its contents as untrusted.

## Planning-write guard

With `planning-write-guard` set to `observe` or `enforce` (and `enabled: true`),
CWF registers a PreToolUse hook (`pretooluse-planning-write-guard`) on the
`Edit|Write` tools. It protects CWF's **crown jewels** — anything under `.cwf/`
or `.claude/` (the workflow machinery, helper scripts, hooks, skills, and the
Claude Code config that drives them) — from being rewritten during a planning
phase. Writes to a task's own files, `BACKLOG.md`, scratch files, and anything
outside `.cwf/`/`.claude/` are never touched.

The guard reuses `task-context-inference` to decide the current phase. A
crown-jewel `Edit`/`Write` is permitted **only** when inference positively
resolves (correlated) to a recognised **exec** phase (`implementation-exec`);
during planning phases — or whenever inference is ambiguous — it is blocked.

- **`off`** (default) — the hook is not registered; today's behaviour.
- **`observe`** — would-block writes are permitted but a minimal fixed-key
  record (no raw path) is appended to `.cwf/sandbox-violations.log` (shared with
  violation logging). Use this to dry-run the policy before enforcing.
- **`enforce`** — crown-jewel writes outside an exec phase are **denied**.

**Posture — fail-closed (deliberately the opposite of violation logging).** The
guard denies on *any* ambiguity (inference uncorrelated / no signals / error /
unknown step) rather than allowing. The reason surfaced to the agent is a fixed
token (e.g. `crown-jewel:.cwf|.claude phase:design-plan`) — never the target
path or any tool input. A consequence: editing `.cwf/`/`.claude/` *outside* a
recognised exec phase (ad-hoc maintenance, or during planning) is blocked while
`enforce` is on; drop the knob to `observe`/`off` for that work.

**Still advisory, like the rest of this feature.** `Edit`/`Write` are not
sandboxed by the OS — this is a Claude Code permission/hook gate, not an
enforced boundary. The `dangerouslyDisableSandbox` escape hatch and the
agent-reachability caveats above apply here too.

## The code-review waiver: what authenticates it (nothing)

The over-cap halt (`.cwf/docs/skills/security-review.md` § "The over-cap halt")
lets the owner waive a changeset's review: record that its code will not be
reviewed, and advance the review anchor past it. The owner gives that choice
through [Putting an owner choice](skills/security-review.md#putting-an-owner-choice).
This section records what that waiver is, and is not, because it is a
security-posture statement and belongs where the rest of this feature's honest
limits are.

**An agent can still take the waiver.** There is no separate authority, no
second party, and no credential. Since Task 319 a dialog waiver is verified from
the session transcript, and the owner route is denied to an agent's Bash call by
name; the residuals of both are listed in that section. Neither makes the record
more than a self-certification.

**Nothing authenticates it.** It is a self-certification bound to a digest. The
digest covers the record's own lines, prefixed with the task number and phase
letter taken from the file's path. An edit inside the record, or the record
copied into another task, a subtask or a sibling phase, does not verify; the
closure gate then refuses the phase, and only a fresh halt can be written over
it. An edit elsewhere in the file leaves the record verifying. That is the whole
of what the binding buys. It is not a signature, it proves nothing about *who*
wrote it, and it does not survive as evidence that the risk was ever examined.

**Two things it does not detect**, both accepted residual risks: deletion of the
whole disposition section, and replay of an earlier honest record from the same
file's history. An in-file control cannot close replay; that would need a store
outside the record. What each covers is in
[What the record's binding detects](skills/security-review.md#what-the-records-binding-detects).

**What it does buy is a record**: which route was taken, on what stated reason,
over which measured window (anchor sha, phase, production count), in a file
under version control, surfaced again at the retrospective by
`status-aggregator-v2.1`. That is the difference between an accepted risk and an
unnoticed one, and it is the only claim made for it.

**Detection, not prevention** — the same posture as everything else on this
page. The structural asymmetry is what the design leans on rather than the
guard: reviewing costs nothing extra, waiving costs a distinct command with a
mandatory reason that lands in a file a human reads.

**Owner acceptance (2026-09-09).** The trade-off above is accepted knowingly for
CwF's single-developer scope: a second party to authenticate against does not
exist, so a mechanism that pretended to authenticate would be worse than one
that states plainly that it does not.
