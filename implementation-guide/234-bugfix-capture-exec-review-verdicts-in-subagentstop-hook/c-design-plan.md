# Capture exec review verdicts in SubagentStop hook - Design
**Task**: 234 (bugfix)

## Task Reference
- **Task ID**: internal-234
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/234-capture-exec-review-verdicts-in-subagentstop-hook
- **Template Version**: 2.2

## Goal
Design a mechanism by which the exec-phase changeset review obtains each reviewer's
verdict deterministically (no parent shell I/O, no permission prompt) and returns to the
parent only a **disposition + a path to the full report**, never the full report itself.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Surfaced mechanism decision (title vs event)
The task title/slug/branch say "SubagentStop hook" (the working assumption at creation). The
design lands the **return** mechanism on a **PostToolUse** interceptor for the `Agent` tool,
because only PostToolUse carries `updatedToolOutput` — the ability to *replace* the
parent-visible tool result, which is the half of the goal that stops the context flood.
SubagentStop can inject context but cannot redact the returned message. This is a
**mechanism** change, not a goal change (the goal is outcome-shaped). Slug/branch keep their
name for continuity. Flagged so the shift is explicit.

## Key Decisions

### D1 — Architecture: additive PostToolUse redaction layer over a retained fallback
- **Decision**: Add a **PostToolUse interceptor hook** matched on the `Agent` tool, firing
  in the **parent** after each changeset reviewer returns. For the five changeset reviewers
  only (`\Acwf-(.+)-reviewer-changeset\z`) it (1) writes the reviewer's full text verbatim
  to a per-task `.out`, (2) classifies it via the shared classifier, and (3) returns an
  **`Agent`-schema-shaped** `updatedToolOutput` whose `content` is a single text block
  carrying **only** `disposition: <token>` + `report: <abs .out path>`, replacing what the
  parent records. The **existing parent-side classify path (`security-review-classify
  --dir`) is retained as the documented fallback** and is **not** deleted by this task.
- **Rationale**:
  - `updatedToolOutput` (hooks.md:818, 821) is the documented redaction path for inbound
    tool results; the `Agent` output schema is documented (hooks.md:1406-1424), so a
    schema-matching replacement is honoured (hooks.md:1685). Emitting a plain string would
    be **silently ignored** — hence the structured-object contract below.
  - Everything the hook needs is in `tool_input`: `subagent_type` (structured) and the
    `changeset_file` path (fixed prompt template). No new parameter channel.
  - Reuses the single-authority parser; the parent issues **zero** classify/write shell
    commands on the happy path, removing the whole `classify < file` / heredoc / `$(…)`
    prompt class at the source.
- **Trade-offs**: load-bearing on one unverified behaviour — that the `Agent` tool honours a
  schema-matching `updatedToolOutput`. Confirmed by an exec spike (below). Because
  PostToolUse cannot block (hooks.md:662), a hook failure is fail-open toward the *original
  full result*; the SKILL's absent-disposition rule (D5) then records `error`, and the
  retained `--dir` fallback (D2) still delivers goal (1). No regression on failure.

### D2 — Keep `--dir` discovery mode; decouple goal (1) from the unverified hook
Goal (1) (prompt-free classification) is **already** achievable today via
`security-review-classify --dir` (allowlisted, no prompt). Goal (2) (flood suppression) is
the only genuinely new capability, and the only thing that needs the PostToolUse redaction.
Therefore:
- The PostToolUse redaction is an **additive** layer for goal (2); it is not the sole
  guarantor of goal (1).
- **`--dir` discovery mode is retained** as the tested fallback that the SKILL uses if the
  redaction is not in effect. Retiring it is an explicit **follow-up task**, done only once
  the hook path is proven over real runs — never in the same task that first introduces the
  dependency. (Reverses the previous draft's "retire now" recommendation, per review.)

### D3 — Hook-event split (unchanged) + shared classifier module
- **`subagentstop-security-verdict-guard`** keeps the *security re-emit gate* (needs
  `decision: block` at SubagentStop; PostToolUse cannot force a re-emit). Ordering is clean:
  SubagentStop guard (full message) → subagent stops → `Agent` tool returns → PostToolUse
  interceptor redacts. No contention.
- **Shared module**: the fork/pipe/exec classifier-invocation (`run_classifier`, today
  inlined in the guard hook, lines 45-80) is **extracted into a `CWF::` module** (working
  name `CWF::SecurityReview`, `classify_message($text) → $token`) consumed by **both** hooks.
  This matches the codebase convention (`CWF::PlanningGuard`, `CWF::ToolCheck`,
  `CWF::TaskState`) and avoids two hand-maintained copies of security-critical
  `fork`/`exec`/`POSIX::_exit` code. The guard hook is thereby lightly refactored
  (behaviour-preserving) to call the module. The security reviewer is classified twice per
  return (guard + interceptor); accepted — the two calls serve different purposes and the
  shared module makes the second call cheap.

### D4 — Scope guard: plan review and docs coverage untouched
The interceptor's first, unconditional branch is a passthrough for any `Agent` call whose
`subagent_type` does not match `\Acwf-(.+)-reviewer-changeset\z` (the plan reviewers are
`cwf-plan-reviewer-*` — no `-changeset` suffix — and every non-review subagent). No
changeset is skipped for being docs-only. This task changes *how the verdict is returned*,
never *what is reviewed*.

### D5 — Invariant preservation: absent/failed ⇒ error, never a silent pass
The current SKILL guarantees *every launched reviewer's section is always emitted*, and any
absent/failed reviewer is recorded `error` (never `no findings`). The redaction must not
weaken this:
- A failed `Agent` call fires **PostToolUseFailure**, not PostToolUse (hooks.md:1688) — the
  interceptor never sees it. So the guarantee is enforced **at the SKILL/LLM level**, needing
  no shell: for each reviewer the parent launched, it reads the `disposition:` line from that
  reviewer's returned result; **any launched reviewer whose result lacks a `disposition:`
  line — hook not honoured, tool failure, or edge case — is recorded `**State**: error`**,
  never `no findings`, never silently dropped. This is a "surface, never smooth" rule and
  the primary safety net for the unverified mechanism. (Optionally the interceptor is also
  registered on PostToolUseFailure to record `error` structurally; the LLM-level rule is the
  authority either way.)

## System Design

### Component Overview
- **PostToolUse `Agent` interceptor** (new hook): capture → classify → structured redact.
  Fail-open, exit 0, never blocks. First branch = passthrough for non-review subagents.
- **`CWF::SecurityReview`** (new module): shared `classify_message()` (fork/pipe/exec into
  `security-review-classify`, no shell). Consumed by the interceptor and the guard.
- **`security-review-classify`** (reused, unchanged): the parser. stdin mode used by the
  module; **`--dir` mode retained** as the fallback classifier (D2).
- **`subagentstop-security-verdict-guard`** (light refactor): re-emit gate, now calling
  `CWF::SecurityReview`; behaviour unchanged.
- **`cwf-{implementation,testing}-exec` SKILLs** (modified): Step 8 records each reviewer's
  disposition + path from the redacted result; the absent-disposition ⇒ error rule (D5)
  replaces the deleted shell write/classify on the happy path; the `--dir` path remains
  documented as the fallback.
- **Docs** `security-review.md` + `best-practice-review.md` (modified): rewrite the
  §"Classification" contract to the hook-side capture/return model, retaining the `--dir`
  fallback description.
- **`.claude/settings.json`** (regenerated via `cwf-claude-settings-merge` from the new
  hook's `cwf-hook-event: PostToolUse` / `cwf-hook-matcher: Agent` directives) +
  **`script-hashes.json`** (same-commit refresh for every hashed file touched: new hook,
  new module, guard hook, both SKILLs, both docs, settings.json).

### Data Flow
1. Parent runs `security-review-changeset` → per-task `.out` diff + confirmation.
2. Parent launches the reviewer MAP **synchronously** (never `run_in_background` — an async
   `Agent` call returns `status:"async_launched"` with no text, hooks.md:1426).
3. Each reviewer Reads the diff, reasons, ends with its `cwf-review` verdict block.
4. SubagentStop guard (security only): malformed/absent verdict → re-emit; else allow.
5. `Agent` returns → PostToolUse interceptor fires in the parent:
   - passthrough unless `subagent_type` matches the changeset-reviewer pattern;
   - `text = join(content[].text)` from `tool_response`;
   - derive `changeset_file` from `tool_input.prompt`; scratch dir + `<num>` via
     `CWF::Common::scratch_dir`; `reviewer` = capture group; `phase` from the changeset base;
   - write `text` verbatim (UTF-8) → `<scratch>/<reviewer>-review-output-<phase>.out`;
   - `token = CWF::SecurityReview::classify_message(text)`;
   - return `updatedToolOutput` = `Agent`-shaped object, `content:[{type:"text",
     text:"disposition: <token>\nreport: <abs-path>"}]`.
6. Parent records `**State**: <token>` + path per reviewer; applies D5 (absent ⇒ error);
   Reads the `.out` only on demand.

## Interface Design

### PostToolUse `Agent` interceptor contract
```
INPUT  (stdin JSON, parent-context PostToolUse, tool = Agent):
  tool_input.subagent_type : "cwf-<reviewer>-reviewer-changeset"     (structured)
  tool_input.prompt        : fixed template containing "changeset_file: <abs>"
  tool_response.content    : [ {type:"text", text:...}, ... ]        (ARRAY — join, not slurp)
  tool_response.status     : "completed" (else async → no text → passthrough)

DERIVE (all from tool_input / changeset path — NEVER from tool_response):
  reviewer  = \1 of  m{\Acwf-(.+?)-reviewer-changeset\z}a   (else passthrough, first branch)
  changeset = m{changeset_file:\s*(\S+)}a  from prompt
  scratch   = CWF::Common::scratch_dir($num)      # two-level mkdir + lstat symlink guard
  phase     = m{-changeset-(.+?)\.out\z}a  from changeset basename

SIDE EFFECT:
  open '>:encoding(UTF-8)' → <scratch>/<reviewer>-review-output-<phase>.out ; print joined text
  (write TARGET derived only from tool_input; reviewer TEXT is payload only, never steers path)

OUTPUT (stdout JSON — schema-matching or it is ignored, hooks.md:1685):
  { "hookSpecificOutput": { "hookEventName": "PostToolUse",
      "updatedToolOutput": { "status":"completed", "content":[ {"type":"text",
        "text":"disposition: <no findings|findings|error>\nreport: <abs-path>"} ] } } }

FAIL-OPEN: whole body in a guarded eval (core-Perl, no Try::Tiny; $@ captured immediately).
  Any failure, non-reviewer subagent, or non-"completed" status → emit nothing, exit 0.
  The parent then keeps the original result and D5 records error if no disposition surfaces.
```

### Reviewer → token map (established naming, unchanged)
`security`, `best-practice`, `improvements`, `robustness`, `misalignment` — the `.out`
filename scheme `<reviewer>-review-output-<phase>.out` is unchanged, so the parser and the
`--dir` fallback stay compatible.

## Security (FR4)
- **(a) bash injection**: none — list-form spawn, no shell; classifier invoked via
  self-managed pipe.
- **(b) git/`-z`**: no git porcelain parsing in the new hook.
- **(c) prompt injection**: `tool_response` is untrusted (it consumed the untrusted diff). It
  is written **verbatim with no execution** and only *classified*; the deterministic parser
  caps any malformed/adversarial block at `error`, so injected text cannot forge
  `no findings`. The write **target** is derived solely from `tool_input`, never from the
  reviewer text — untrusted text cannot steer the filesystem write.
- **(d) env vars**: the new hook reads **no** new environment variables (paths come from
  `tool_input` and `CWF::Common`). Recorded as a deliberate decision.
- **(e)** not applicable.

## Constraints
- POSIX / core-Perl only; `use utf8;` (source) **and** an explicit `:encoding(UTF-8)` layer
  on the `.out` write handle and the classifier pipe (source pragma ≠ handle encoding).
- Regex hygiene: `\A…\z` anchors (not `^…$`) and the `/a` flag on validator patterns.
- Fail-open + exit-0 invariant; guarded `eval` (no `Try::Tiny` under core-only).
- Scratch writes route through `CWF::Common::scratch_dir` (two-level symlink-attack guard),
  not a bare `mkdir -m 0700` on a `dirname()`.
- Hashed files refreshed same-commit; recorded perms are a ceiling.
- Hook/settings changes are session-cached → live behaviour only observable in a fresh
  session (drives the testing-exec plan).

## Open Decisions (carried to implementation)
- **Does the `Agent` tool honour a schema-matching `updatedToolOutput`?** The one genuinely
  load-bearing unknown (tool name `Agent` and `tool_response.content[].text` are now
  confirmed from hooks.md:1406-1424). Resolved by the exec spike.
- **Register the interceptor on PostToolUseFailure too?** Optional structural belt to D5's
  LLM-level authority — decide during implementation once the happy path is proven.
- **`--dir` retirement** — deferred to a follow-up task by D2; named here so it is not lost.

## The exec spike (highest-priority verification, before SKILL rewrite)
In a fresh session confirm: (a) PostToolUse fires for the `Agent` tool; (b) synchronous
reviewers yield `tool_response.status:"completed"` with `content[].text`; (c) a schema-matching
`updatedToolOutput` **replaces** what the parent records (the parent sees only disposition +
path). If (c) fails, fall back to the retained `--dir` path (D2) — goal (1) still met, goal
(2) forgone — and surface the outcome to the owner.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: rose with review (new module + invariant rules + fallback retention),
      but remains one cohesive contract change, not separable workstreams.
- [ ] **Risk**: the spike is the risk, handled first within exec, not a subtask.
- [ ] **Independence**: both exec SKILLs share the one mechanism; not separable.

**Verdict**: no decomposition — single cohesive task.

## Validation
- [x] Mechanism selected with rationale, structured-output contract, and a retained tested fallback
- [x] Invariant preservation (absent/failed ⇒ error) specified at the SKILL/LLM level (D5)
- [x] Plan-review and docs-coverage non-regression addressed (D4)
- [x] Security re-emit gate preserved; shared module removes security-code duplication (D3)
- [x] FR4 (a)-(e), tmp-paths symlink guard, UTF-8, regex hygiene addressed
- [ ] `Agent` `updatedToolOutput` honoured — pending exec spike

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Design decisions held through exec: PostToolUse `updatedToolOutput` transport + documented
`--dir` fallback; shared `CWF::SecurityReview` classifier; D5 fail-safe direction. One
deviation — matcher `Agent|Task` not bare `Agent` (dev-vs-stock launcher tool name). See
`f-implementation-exec.md` and `j-retrospective.md`.

## Lessons Learned
`updatedToolOutput` must be `Agent`-shaped (a plain string is silently dropped); PostToolUse
matches on the tool name, which is environment-dependent. See `j-retrospective.md`.
