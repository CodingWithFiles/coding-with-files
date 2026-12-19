# Session Hygiene

## Index Entry
- **Summary**: When to `/clear` versus `/compact`, what survives either, what a session loads and the settings it starts with, and re-deriving workflow state from on-disk task files.
- **Applies-when**: a change alters session-lifecycle guidance, what a session loads or preserves across a context boundary, its start-up model/effort/env settings, or how a resume re-derives the current phase.

No `Applies-to` glob: this convention binds an operating practice, so its violation
surface is a session rather than a set of paths.

## Convention
Sessions accumulate context, drift from standing instructions, and lose
durable state across boundaries (`/clear`, `/compact`, resume). Treat
session boundaries as load-bearing — decide deliberately when to cross
them and what to preserve. This convention captures observed deviation
patterns (P1–P5 in the Task 150 audit) and the defender-side response.

## When to `/clear`
- When the next sub-task is unrelated to current context AND no in-flight
  workflow state would be lost (addresses P1 — agent does not reload
  memories at session start, so a clean session forces a fresh read).
- When session-specific drift (off-topic tangents, abandoned approaches)
  outweighs the cost of reloading project memories and the current phase
  (addresses P4 — Stop-hook context cost is paid each turn until the
  next compaction).
- When a long debugging arc has produced churn that does not inform the
  next task — capture the conclusion in a memory entry or task doc
  first, then `/clear`.
- Do NOT `/clear` to escape a stuck security gate, hash mismatch, or
  failing validator. Surface the issue; never smooth it.

## When to `/compact` + what to preserve
- `/compact` is operator-initiated; auto-compaction is harness-initiated
  when context fills. Either way, the *conversation* is summarised — but
  the CLAUDE.md preamble and project memories are reloaded fresh on each
  turn, independent of the summary.
- Preserve across the boundary:
  - **Standing security rules** from CLAUDE.md `## Critical Rules` and
    MEMORY.md (addresses P2 — summarisation silently drops standing
    instructions).
  - **In-flight workflow state**: current task path, current phase, any
    decisions not yet committed.
  - **Active correction context**: anything the user just said that
    should become a memory entry but is not yet written.
  - **An unpreserved review round, plan OR exec**: a review MAP whose
    reports have not yet been preserved — in a v2.2 task, preserve writes the
    round file and seals the round; in a v2.1 task, the review block is also
    still to be written (`## Plan Review —` in a b/c/d file, the
    `## <Lens> Review` sections in an f/g file). *Invoking* the preserve
    step is advisory ([Stated limits](../skills/plan-review.md#stated-limits);
    [Preserving the reports](../skills/security-review.md#preserving-the-reports)) and
    the pending write lives only in this session's context, so a compaction
    that drops it destroys the review outright — the reviewers ran, and
    nothing records what they said. The exec side has carried this exposure
    since Task 274 gave it the same step; it is not plan-only.
- Do not propose: `recompute-hashes`, `validate --fix`,
  `validate --ignore`, `/clear`-as-gate-bypass, or accepting
  compaction-induced rule loss as the working state. The friction is
  the feature — surface security signals; never smooth them. The same
  principle is inlined in `.cwf/docs/conventions/hash-updates.md`
  `## What NOT to build`, applied here to session boundaries.

## Timing a `/compact`
*Mixed provenance, marked per bullet. The bullets on `/compact` ordering and on the
cache clock resetting are vendor-stated and unverified: they come from Anthropic's
published guidance, not from measurement in this repo. The habits are cheap and the
reasoning is consistent, but no CwF test demonstrates them. The bullet on cache
lifetimes **has** been measured — see its own citation.*

- `/compact` **before** stepping away, not after coming back. A session's prompt prefix is
  cached; summarising while it is still cached is far cheaper than summarising after the
  cache has expired, because expiry forces the whole conversation to be re-sent at full
  price first.
- The cache clock **resets on every turn**, so an active session stays cached indefinitely.
  What costs is the gap — a long break, then a `/compact` as the first action back.
- Cache lifetime turns on **two** axes, not one. Billing mode is the familiar one — an
  hour on subscription plans, five minutes on API-key auth. The second is main-loop
  versus subagent: **subagents get the five-minute TTL even on a subscription whose main
  conversation gets the hour.** So do not read "these subagent writes are five-minute"
  as evidence an API key was in use. Measured by CwF Task 240; the figures, the sample
  size, and the one clause left unverified are in
  `.cwf/docs/fork-prompt-cache.md` § "What it means" — stated there once rather than
  copied here, so the two cannot drift apart.

## What a session has loaded
*Vendor-stated and unverified, as above: attachment and MCP-loading semantics are
harness behaviour asserted by the vendor, not measured here. `/context` is the one
item you can check for yourself, which is why it comes first.*

Efficiency here is not "use fewer tokens". It is that the tokens you spend go towards the
thing you asked for — under-reading a file to save context usually costs more than it saves.
The target is what is loaded *without* being asked for.

- Run **`/context` once in a fresh session, before typing anything**. It reports what is
  actually in context — memory files, rules, MCP tool definitions, system prompt — which is
  the only way to tell "this rules file exists" from "this rules file is loaded right now".
  Reading files on disk cannot answer that question.
- Prefer **`@`-mentioning** a file to describing it and letting the agent search for it.
  Mention it **once**: re-mentioning generally attaches a second full copy rather than
  reusing the first, so a large file mentioned twice is likely to be carried twice.
- Turn off MCP servers this project does not use (**`/mcp`**). Their tool definitions load
  every turn whether or not a tool is ever called.
- Run `/loop` from its own fresh session rather than appending it to a working one.

## Settings chosen at session start
- Choose **model and effort deliberately at the start** and leave them alone. Both persist
  between sessions, so a setting raised for one hard task silently applies to everything
  after it — and a mid-session change re-sends the conversation at full price rather than
  cached. If a change is needed, session start or immediately after `/clear` is the cheap
  moment. *Vendor-stated and unverified.* Note that `opusplan` switches model on **every**
  entry to and exit from plan mode.
- Do **not** tune these down on sessions running `implementation-exec` or `testing-exec`:
  - `MAX_THINKING_TOKENS` lowers reviewer reasoning, and the review MAP is a quality gate.
  - `BASH_MAX_OUTPUT_LENGTH` does **not** truncate: past the threshold, output is written
    to a file and a preview plus the path enters the conversation. The failure mode is
    spill-and-not-followed — an agent reads the preview, never opens the path, and reports
    a `cwf-manage validate` or `prove -r t/` run as clean on partial evidence.
  - *Vendor-stated and unverified*; the gate consequences are this project's reasoning.
- **Question timeout** (`askUserQuestionTimeout`: `60s`, `5m`, `10m` or the default
  `never`). Claude Code reads it from user settings (`/config`), never from a project's.
  On a timeout it tells the model to carry on, so set one only with CwF's question-stop
  hook registered (`cwf-claude-settings-merge`). While Remote Control is on, a question
  never times out whatever the setting. *Measured on Claude Code 2.1.302 (Task 303.2).*

## Hooks, agents and skills load at session start

**A change to `.claude/settings.json` hook registrations, `.claude/agents/*.md`, or a
skill file does not take effect in the session that made it.** They are read once, at
session start. This is not a caching quirk to work around; it is a hard boundary, and
several kinds of work run into it:

- **A hook or agent edit cannot be live-tested by the session that wrote it.** Its
  observed behaviour is the *old* definition's. Reading that output as a defect in the
  new code is a specific, repeated mistake — confirmed on the settings-hook case in
  Task 206.
- **A new hook's first round is always its degraded round.** Anything already running
  when the hook was registered never fired it. A design whose new hook must fail *open*
  usually does so for this reason, not a hypothetical one — Task 273's launch ledger is
  the worked example: every reviewer of the first post-change round is unledgered by
  construction, so refusing on a missing record would discard a whole real round.
- **A gate that needs the live path is a gate on the MERGE, not on the phase.** Record it
  in `f-implementation-exec.md` with the evidence it still needs, rather than marking it
  passed on a component test. A green suite cannot close it, and a phase that claims
  otherwise has recorded something untrue.

The practical consequence: plan the evidence run into a **fresh session**, and say in the
task record what that run must show and what follows from each outcome.

## Session boundaries: memory + workflow-state on resume
- Read MEMORY.md at session start (addresses P1 — entries exist but go
  unread). When the user corrects an approach, confirm-then-write:
  check whether a memory entry already exists; if not, write it; if
  yes, update or note why the entry was not applied (addresses P3 —
  cross-session principle leaks).
- On session-resume, re-derive the current phase from on-disk task
  files (`a-task-plan.md` through `j-retrospective.md` Status fields) —
  do not trust the resumed conversation's claim about "what step we're
  on" (P5 residue; the on-disk state is authoritative).

## Claims about disk or git come from a command run that turn
Advisory. When a phase file, a commit message or a reply says what exists on disk
or in git — a file is preserved, a directory is committed, a run is named, a
branch holds a commit — that claim comes from a command run in the same turn, not
from recollection or from an earlier turn's output. A session that summarises its
own earlier work states what it remembers, and what it remembers can be wrong
(Task 302.2 recorded two review directories as "not preserved" while they sat
untracked on disk).

The mechanical half is in code: `checkpoints-branch-manager create`, `sweep` and
`verify` refuse while anything under the task directory is not committed (Task
302.3), and the squash refuses while the task's chain does not close. This rule covers
what no check can: the prose.

## See also
- `.cwf/docs/workflow/stop-hooks-framework.md` — `/clear`, `/compact`, resume Stop-hook semantics and context cost
- `.cwf/docs/conventions/hash-updates.md` `## What NOT to build` — sibling residence of the "surface, never smooth" principle
- MEMORY.md "Recurring Process Errors" — workflow-process residue category
- CLAUDE.md `## Critical Rules` — standing rules referenced in the preservation list
