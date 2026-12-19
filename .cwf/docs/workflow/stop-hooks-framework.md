# Stop Hooks Framework for CWF

A framework for evaluating whether a Stop event hook improves CWF quality enough to justify its context cost. CWF also ships subagent-scoped hooks (event-scoped, matcher-based) — the **PreToolUse** hand-back capture hook that is the primary review-capture path since Task 279, a **SubagentStop** capture hook retained behind it as the matcher-miss fallback, their **SubagentStart** counterpart, which records which review run launched each reviewer, plus an opt-in, default-off **SubagentStop** payload recorder (`subagentstop-payload-capture`, Task 279) that is registered only while `tool-check.subagentstop-payload-capture` is true — see [tool-check-rules](../tool-check-rules.md). Their mechanics and registration differ from Stop and are documented in § "Subagent-scoped capture hooks" and § "SubagentStop hooks" below.

## Stop Hook Mechanics

**Trigger**: Stop hooks fire every time the agent stops — task completion, `/clear`, resume, compact, and natural conversation pauses. They are not scoped to "task finished."

**Input**: JSON on stdin with `session_id`. No tool name or tool input (Stop has no matcher).

**Output**: JSON with optional `systemMessage` (shown to user), `decision: "block"` (prevent stop), or `hookSpecificOutput.additionalContext` (injected into model context on next turn).

**Context cost**: Hook stdout becomes a system reminder on the next turn. Every token in the output is paid on every subsequent turn until compaction. A 50-token reminder costs ~50 tokens/turn * N turns. A verbose hook that emits 500 tokens on every stop is expensive.

**Existing checks**: `cwf-manage validate` (structural integrity — hashes, permissions, config schema), `cwf-status` (progress tracking), UserPromptSubmit rules injection hook (re-injects critical rules per turn). A Stop hook must not duplicate these.

## Taxonomy

### 1. Consistency — Status fields match actual state

**Definition**: The agent updated content but left status fields stale (e.g., wrote implementation but status still says "Backlog").

**Signal**: Compare wf file content (non-empty sections beyond template) against its `**Status**:` field.

**CWF example**: Tasks 47, 48, 46, 49 all had stale "In Progress" or "Backlog" statuses on completed phases. Task 65 fixed two, Task 67 fixed two more. Task 102 had d- and e-phases left at "Backlog" after modification. This is the most frequently recurring error in CWF history — at least 6 occurrences across 4 separate cleanup tasks.

### 2. Completeness — Agent finished what it started

**Definition**: The agent stopped mid-workflow without completing the current phase or without committing staged work.

**Signal**: Check for uncommitted changes to wf files, or wf files with "In Progress" status at stop time.

**CWF example**: Task 98 jumped from testing-exec (g) to creating Task 99 without completing rollout (h), maintenance (i), or retrospective (j). Task 84 skipped workflow skills entirely, backfilling retrospectively. Both required correction.

### 3. Structural correctness — Output conforms to schema

**Definition**: The agent wrote content that violates CWF conventions (invalid status values, missing required sections, malformed commit messages).

**Signal**: Run `cwf-manage validate` and check exit code.

**CWF example**: Task 84 used "Implemented" as a status value — not in the allowed set. Caught by `cwf-manage validate` but only during retrospective, not at write time. However, this category is **already covered** by the existing validate tool. A Stop hook here would duplicate `cwf-manage validate`.

### 4. Waste detection — Unnecessary or circular work

**Definition**: The agent modified files then reverted them, made circular edits, or performed work outside the task scope.

**Signal**: Compare `git diff` at stop time against expected task scope; flag empty diffs after edits.

**CWF example**: No clear observed occurrences in CWF history. Planning over-engineering (Tasks 101, 102 needed `/simplify` to cut scope) is a planning issue, not a stop-time issue. **Insufficient evidence to justify a hook.**

## Evaluation Checklist

For any candidate Stop hook, answer these questions:

1. **What error does this catch?** (cite at least one observed occurrence)
2. **How often has this error occurred?** (count from retrospectives/memory)
3. **What does the hook cost?** (estimate tokens per stop event)
4. **What's the alternative?** (manual review, existing tool, process change)
5. **Does this duplicate an existing check?** (validate, cwf-status, rules injection)
6. **Verdict**: build / defer / skip

A hook earns "build" when: frequency >= 3 occurrences, no existing tool covers it, and estimated cost < 100 tokens per stop.

## Candidate Evaluation

### Candidate A: Stale Status Detector

1. **Error**: Wf files modified but status field still at "Backlog" or "In Progress"
2. **Frequency**: 6+ occurrences (Tasks 46-49 via Tasks 65/67, Task 102 d/e phases, Task 84). Most recurring error in CWF.
3. **Cost**: ~40-60 tokens. Hook runs `git diff --name-only` filtered to `implementation-guide/`, reads status field of changed wf files, emits one-line warning per stale file.
4. **Alternative**: Pre-retrospective status sweep (MEMORY.md instruction). Works but relies on agent remembering — and the whole point is that agents skip optional work.
5. **Duplicates**: No. `cwf-manage validate` checks structural schema, not semantic consistency between content and status.
6. **Verdict**: **Build**. High frequency, low cost, no existing coverage.

### Candidate B: Uncommitted Changes Warning

1. **Error**: Agent stops with staged or unstaged changes to wf files that weren't committed
2. **Frequency**: ~2-3 occurrences (Task 81 missed c-design-plan.md staging; Task 85 retrospective didn't stage all files). Moderate but not the highest frequency error.
3. **Cost**: ~20-30 tokens. Hook runs `git status --porcelain` filtered to `implementation-guide/`, emits warning if dirty wf files found.
4. **Alternative**: "Always `git status` before committing" (MEMORY.md instruction). Same problem — agents skip optional work.
5. **Duplicates**: No existing tool checks for uncommitted wf file changes at stop time.
6. **Verdict**: **Build**. Moderate frequency, very low cost, complements Candidate A.

### Candidate C: Validate-on-Stop

1. **Error**: Structural violations (bad status values, wrong permissions, hash mismatches) not caught until retrospective
2. **Frequency**: ~2 occurrences (Task 84 "Implemented" status, Task 101 permissions mismatch)
3. **Cost**: ~100-200 tokens if validate finds issues; ~20 tokens if clean. But `cwf-manage validate` already takes 1-2 seconds to run.
4. **Alternative**: `cwf-manage validate` is already baked into checkpoint commits (Task 102). Runs after every phase commit.
5. **Duplicates**: **Yes** — directly duplicates checkpoint commit's built-in validate call.
6. **Verdict**: **Skip**. Already covered by checkpoint commit workflow.

## Recommendations

**Build first**: Candidate A (Stale Status Detector). Highest frequency, clearest signal, low cost. Implementation: a shell script that reads `git diff --name-only`, filters for `*/[a-j]-*.md`, extracts `**Status**:` from each, warns if content differs from template but status is still "Backlog".

**Build second**: Candidate B (Uncommitted Changes Warning). Trivially cheap, complements A, and catches a different failure mode.

**Skip**: Candidate C. Already covered by checkpoint commits.

**Future consideration**: If `/simplify` reviews keep catching over-engineered plans, a planning-phase-specific PostToolUse hook might be worth exploring — but that's a PostToolUse pattern, not a Stop hook, and needs its own evaluation.

## SubagentStop hooks

A **SubagentStop** hook fires when a subagent (an `Agent` tool call) finishes,
distinct from the conversation-level Stop event. Unlike Stop, SubagentStop
supports a **matcher** that scopes the hook to a single subagent by its
`agent_type` — the `name` field from the agent definition's frontmatter
(`.claude/agents/<name>.md`). The hook's stdin JSON carries
`last_assistant_message` (the subagent's final message) and `stop_hook_active`
(true when the stop was itself produced by a prior block decision — the
harness's loop guard, capped at a small number of consecutive blocks).

## Subagent-scoped capture hooks

### The hand-back capture hook (PreToolUse) — the primary path since Task 279

`.cwf/scripts/hooks/pretooluse-changeset-review-capture` fires on the reviewer's
**`SubagentHandback`** tool call, before the tool runs, and writes
`tool_input.message` verbatim to
`<scratch>/<reviewer>-review-output-<phase>.out`. That field **is** the report —
measured at 6928, 8536 and 8713 bytes across three reviewers, with `message` the
tool input's only key — so there is no selection rule to get wrong.

Three consequences of its shape, none of them cosmetic:

- **Its matcher is a TOOL NAME, not an `agent_type`.** Every subagent's hand-back
  reaches it. The roster check inside `CWF::ReviewCapture::capture_report` is
  therefore the only authorisation on the path, and on **every path where
  `agent_type` is obtainable** nothing is read, logged or written before it; a
  non-reviewer is refused **silently**, because a diagnostic per unrelated
  hand-back would make the capture log useless. Three causes necessarily precede
  the gate — empty stdin, a non-object payload, and an internal error — because
  on those paths there is no decoded payload to take an `agent_type` from. They
  are kept deliberately: a silent decode failure would otherwise be misdiagnosed
  as `handback-capture-missing`, which names registration drift.
- **Its stdout is empty unconditionally.** For a PreToolUse hook stdout is the
  permission channel (`hookSpecificOutput.permissionDecision`), so anything
  JSON-shaped there would turn an observe-only recorder into a tool gate.
- **It is registered unconditionally**, with no `tool-check.*` knob despite the
  `pretooluse-` prefix. The knob-gated siblings are opt-in observe-only probes;
  this is the production capture path.

Every abstention names its own cause — `handback-no-tool-input`,
`handback-no-message`, `handback-message-not-text`, `handback-message-empty`,
`handback-no-agent-id` — on stderr and in `.cwf/changeset-review-capture.log`.
Fail-open, but never fail-silent.

### The SubagentStop capture hook — retained as the matcher-miss fallback

CWF ships this hook at
`.cwf/scripts/hooks/subagentstop-changeset-review-capture`, matched against all
**twelve** reviewers — the six `cwf-*-reviewer-changeset` and the six
`cwf-plan-reviewer-*` (plan reviewers since Task 243, the privacy pair since Task
317). It does two jobs, in this order:

1. **Capture (all twelve reviewers)** — writes `last_assistant_message` verbatim
   to `<scratch>/<reviewer>-review-output-<phase>.out`. **This was the primary
   capture path until Task 279 and is now the fallback**: `last_assistant_message`
   is whatever the model said *last*, and since Task 243 asks reviewers to
   acknowledge after handing back, that was usually the acknowledgement —
   measured in 22 instances where the stored artefact was 17–358 bytes against a
   7–9 KB report. Neither hook is PostToolUse, because this build launches every
   reviewer asynchronously and Task 234's interceptor fired on the launch stub
   rather than the report; Task 243 retired it. The scratch dir and phase come
   from a **run marker** — one per family, written by `security-review-changeset`
   and `plan-mechanical-check` respectively — never from the reviewer's text.
   A write **here** now means the hand-back capture did not happen, and says so
   as `handback-capture-missing`; that signal is why the hook is retained.
2. **Re-emit (changeset family only, Task 162 + Task 243)** — after a
   successful capture, on the first stop, the hook returns
   `{"decision":"block","reason":…}` once. A report with no valid `cwf-review`
   block gets a correction request; a report with one gets an acknowledgement
   request, so the parent's tool result is a line rather than the whole report.
   It reuses the deterministic `security-review-classify` parser rather than
   reimplementing block detection, so there is one parse authority.

**Capture is monotonic, and runs above every block gate.** Attempting the write
first is what lets a re-emit be judged at all: a corrected report is accepted as
an upgrade over a verdict-less one, and a short or malformed re-emit is refused
rather than allowed to destroy a complete report. The previous "last stop wins"
rule had no such refusal, and lost exactly the reports the guard exists to
protect. Both hooks share that gate through `CWF::ReviewCapture`, **whose header
owns the two-hook bound** — at most two writes per reviewer per round across
both hooks, exclusive on the initial write only. Adding the second hook did not
add a second block chain. Do not restate the derivation here; it was previously
carried in five places and the copies disagreed.

**The re-emit is reachable only on the fallback path.** The block fires behind a
*stop-time* write, and on the primary path the hand-back hook already holds the
slot — so neither instruction is sent. Keeping the code path is not the same as
keeping the capability: the Task 162 correction request no longer fires on the
primary path, and moving that trigger is an open decision rather than an
oversight.

**The block is gated on the capture having written.** The acknowledgement names
the report's path, so blocking after a failed capture would tell a reviewer to
acknowledge a file that does not exist.

The hook was renamed from `subagentstop-security-verdict-guard` in Task 239;
the old name registers nothing and is superseded on the next
`cwf-claude-settings-merge` run.

### Fail-open discipline (security-critical)

A SubagentStop guard must never trap the subagent. The whole body runs in
`eval`; it **blocks only** when the capture actually wrote, the reviewer is in
the changeset family, and `stop_hook_active` is false. In every other case — an
already-looping stop, a refused or failed capture, an unusable run marker,
malformed stdin JSON, or any exception — it **allows the stop** (empty stdout,
exit 0). It never blocks on its own failure.

The `reason` it emits is built via `JSON::PP->encode`, and the **only**
interpolated value is the report path — itself composed entirely of
hook-derived parts (the EUID-derived scratch base, a marker-validated task
number, a closed-roster reviewer name, a per-family phase enum). No field of
the stop payload reaches harness-visible output, and the composed path is
rejected if it contains a newline. The hook always exits 0; a non-zero
exit would surface as an error to the user.

### Registration: header directives + settings shape

`cwf-claude-settings-merge` discovers hooks by walking the integrity manifest
(`.cwf/security/script-hashes.json`) for paths under `.cwf/scripts/hooks/`. A
hook defaults to the **Stop** event with **no matcher**. To register under a
different event or with a matcher, a hook declares directives in its first 15
header-comment lines:

```
# cwf-hook-event: SubagentStop
# cwf-hook-matcher: cwf-security-reviewer-changeset|cwf-improvements-reviewer-changeset
```

The merge helper validates both values before they reach a settings key —
`event` must be exactly one of `Stop`, `SubagentStart`, `SubagentStop`,
`PreToolUse`, `PostToolUse`, `UserPromptSubmit` or `SessionStart` (the last used by
`sessionstart-hooks-check`, Task 283.2, with no matcher so every source runs it);
`matcher` must match
`^[A-Za-z0-9_-]+(?:\|[A-Za-z0-9_-]+)*$`, i.e. one token or a `|`-alternation
of them. An invalid or absent directive falls back to the
Stop / no-matcher default, so an unvalidated parsed string is never written
into `.claude/settings.json`. The directive read refuses symlinks and
non-regular files (`-f && !-l`).

**An unsupported event falls back *loudly*** (Task 273). A hook declaring an
event this allowlist does not carry lands on `Stop` **with its own matcher
intact** — so it never fires, and nothing reports that: not registration, not
`cwf-manage validate`, not run time. The only symptom is the hook's effect
quietly missing. That is exactly what would have happened to
`subagentstart-changeset-review-ledger`, whose event had to be added here in the
same change that introduced it. The helper therefore emits a
`[CWF] WARNING: … declares unsupported cwf-hook-event '<v>'; falling back to
'Stop'` line. **When you add a hook on a new event, widen the allowlist in the
same change** — the warning makes forgetting survivable, not free.

The resulting `.claude/settings.json` shape is a `{matcher, hooks}` group under
`hooks.SubagentStop`:

```json
"SubagentStop": [
  {
    "matcher": "cwf-best-practice-reviewer-changeset|cwf-improvements-reviewer-changeset|cwf-misalignment-reviewer-changeset|cwf-privacy-reviewer-changeset|cwf-robustness-reviewer-changeset|cwf-security-reviewer-changeset|cwf-plan-reviewer-best-practice|cwf-plan-reviewer-improvements|cwf-plan-reviewer-misalignment|cwf-plan-reviewer-privacy|cwf-plan-reviewer-robustness|cwf-plan-reviewer-security",
    "hooks": [
      { "type": "command",
        "command": "${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/subagentstop-changeset-review-capture",
        "timeout": 5 }
    ]
  }
]
```

A second `{matcher, hooks}` group appears alongside it — same event, its own
matcher — while `tool-check.subagentstop-payload-capture` is true. It is
observe-only and never blocks; the knob is documented in
[SubagentStop payload capture](../tool-check-rules.md#subagentstop-payload-capture-opt-in-off-by-default).

**Widening a matcher supersedes the old registration.** The merge keys a
registration on `(command, matcher)`, so changing a hook's matcher would
otherwise leave the previous group in place and fire the hook twice. The helper
therefore evicts any earlier registration of the same command under a different
matcher, and prunes entries — in `hooks` and in `permissions.allow` — whose
`.cwf/scripts/hooks/` command no longer exists on disk, which is how a *renamed*
hook's stale registration is cleared. Third-party entries and CWF entries whose
script still exists are never touched.

Matcher-less Stop hooks keep their existing shape — a `{hooks: […]}` group under
`hooks.Stop` with no `matcher` key — registered byte-for-byte as before.

### Silent-failure risk

The matcher is exact-matched against the subagent's `agent_type`. A wrong
matcher value means the hook **never fires** — and because the hook fails open,
a never-firing hook is indistinguishable from an allow at runtime, silently
disabling the backstop. This is why the merge helper's matcher registration is
covered by a regression test (`t/cwf-claude-settings-merge.t`): the failure
mode is invisible in normal operation, so it must be caught at the
registration boundary. If the agent is ever renamed, the matcher directive in
the hook header must be updated in the same change (see
`docs/conventions/design-alignment.md`).
