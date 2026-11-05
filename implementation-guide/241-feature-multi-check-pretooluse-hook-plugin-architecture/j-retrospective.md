# Multi-check PreToolUse hook plugin architecture - Retrospective
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-16

## Executive Summary
- **Duration**: all ten phases on 2026-08-16, across several sessions, one mandated
  mid-phase restart and one compaction, against a 2–3 **day** estimate. As with Tasks
  238–240, the variance figure is a unit mismatch rather than an estimation result and is
  **not** fed back into estimation history.
- **Scope**: delivered as scoped — the composition *mechanism* plus a second plugin
  sufficient to prove it. The agent-scoped allowlist rules and the `review-report-write`
  helper remain the recorded follow-up. One evidence-driven addition (DD7) was pulled in;
  see Scope Changes.
- **Outcome**: all six success criteria met, tests green (85 files, 1339 tests),
  `validate: OK`. **And the task's founding premise was never tested.** That is the
  finding of this retrospective and it is recorded ahead of the successes, not after them.

## Variance Analysis

### Time and Effort
Estimated 2–3 days for the whole task, phased implicitly around four milestones. Actual
shape, from commit timestamps: five planning phases in a compact block, then an
implementation phase that dominated — six commits including a **relocation of the evidence
probe behind a restart checkpoint** (`583743b`) and two reviewer-driven repair rounds
(`43086a6`, `9132c51`) — then a testing phase that added three test cases the plan had
named but the suite never checked.

The estimate's *shape* was wrong in the now-familiar direction: planning was cheap,
implementation-exec carried the task, and a session boundary was structurally required
rather than incidental (hook registrations load at session start, DD12).

### Scope Changes
**Addition — DD7, subagent gating, pulled forward from the follow-up task.** The M-2
evidence probe answered positively: a subagent Bash call carries `agent_id` and
`agent_type`; a main-agent call carries neither. That made `AgentScope` able to abstain
unless a well-formed `agent_type` is present, so the main agent's Bash can never be denied
and the repair path is always open. This was previously a *constraint recorded for the
follow-up*; it became structural here. Justified: without it, the follow-up could have
added its first rule and locked the main agent out on the same commit.

**Held out, as planned.** The allowlist rules themselves and the `review-report-write`
helper. The `a-` scope note offered the owner the chance to widen; it was not taken, and
the boundary held through all ten phases.

**Impact**: the addition cost one design decision and a pair of tests at both unit and
hook level, and removed a live foot-gun from the successor task.

### Quality Metrics
- **Tests**: `prove -r t/` green — 85 files, **1339 tests**. Four new test files
  (`tool-check-compose.t`, `pretooluse-bash-tool-check-compose.t`,
  `tool-check-registration.t`, `pretooluse-payload-capture.t`).
- **Defects found and fixed**: 2 during implementation by tests written before the code
  they broke; **11** by the exec-phase reviewers across two rounds (six general, then five
  trust-boundary defects from a security re-run); 3 assertion gaps closed in `g` (TC-S3
  per-plugin `perl` drop, NFR1 no-state-on-allow, FR3 fail-closed error path).
- **Both implementation defects would have inverted a protection into an outage**, not
  merely misbehaved — an absent checked-in layer narrowing the allowlist to empty being
  the sharper of the two.
- **Integrity**: `cwf-manage validate: OK` at every checkpoint; no permission drift; no
  sha256 violation; three FR6-frozen files verified unmodified.

## What Went Well
- **Evidence before design, enforced by milestone order.** M-2 was milestone 1 precisely
  so a negative result would be known before the composition was designed around it. It
  came back positive and immediately produced DD7. A plan that had opened with the
  mechanism would have shipped the follow-up's foot-gun.
- **The frozen contract held.** The pre-existing Bash check's tests were treated as the
  contract and passed unchanged; TC-15 pins behavioural identity at N=1. The one behaviour
  users actually depend on did not move.
- **Tests before code paid, twice.** Both implementation defects were found by assertions
  written ahead of the code.
- **The reviewers earned their cost, again.** Eleven defects across two rounds, five of
  them trust-boundary defects surfaced only by a deliberate security re-run.
- **Failure dispositions were kept honest.** `bash-rules` stayed fail-open — a tool-check
  must never brick Bash — while `agent-scope` is fail-closed, and FR3 exists specifically
  so a load error cannot be read as "completed, no match".
- **The residual limit was shipped, not caveated.** `agent_id`/`agent_type` are
  undocumented harness surface; if a future build drops them, `AgentScope` fails **open**
  despite being declared fail-closed. That is recorded in user-facing
  `tool-check-rules.md` with a re-confirm-after-upgrade instruction, which was `a-`'s
  stated mitigation for its top risk.

## What Could Be Improved

**The premise was never tested, and everything else here is downstream of that.** The task
exists because "adding it as a separate registered hook would make the outcome depend on
how the harness merges decisions from multiple matching hooks, which the vendor
documentation does not specify" (`a-task-plan.md`). Undocumented is not the same as
unknowable. Two throwaway hook scripts and one Bash call settle it empirically in about
twenty minutes. **Nobody ran them** — not at planning, not at design, not across five plan
reviewers, not across seven exec reviewers, and not in this retrospective's own phase. A
347-line hook became **1,743 lines across five files** on the strength of a question that
was named as the motivation and never asked. If the answer is any-deny-wins, then
`fold_verdicts` reimplements the harness.

**The design contradicts itself, in one document, nine decisions apart.** DD1 asserts "the
unit is a **plugin**" with no alternative recorded. DD9 reaches for a *second hook script*
for the payload capture — "clones the hook that already does this" — which is the house
pattern (`Stop` has two scripts, `UserPromptSubmit` two commands). Same task, same event
type, opposite answers, and the second one is evidence the first alternative was both
available and obvious. Neither the author nor five reviewers noticed.

**The simplicity brake did not fire, and now we know it structurally does not.** Measured
during this task rather than asserted: sibling project E semantic search over the session corpus, two
queries, 25 results — **every one a preamble or process narration, zero simplicity
findings**, with the phrasing recurring verbatim May–July 2026 across four projects. On
disk across 240 tasks, 17 `c-design-plan.md` files mention "simplif" and **one** ties it to
a review. The reviewer is not broken; it answers the *reuse* half of its mandate reliably
and never the *premise* half. The mechanism is **anchoring, not constraint** — it holds
Read/Grep/Glob/LSP/Bash and its own procedure sends it to the codebase, but it receives
only `{plan_file_path}` and `{plan_type}`, never `b-requirements-plan.md`, and reviews an
advocacy document of N argued decisions. Filed **Very High**.

**Two claims of mine were invented constraints, both flattering to the work.** During the
review of why the brake did not fire I asserted the improvements reviewer "has no standing
to reject the premise", then that it "has no alternative to score against". Both are false
against its own mandate and tool grant, and both were caught by the owner, not by me. That
pattern — reaching for a reason the process could not have caught it — is worth naming
because it is the same anchoring, one level up.

**Report tampering recurred three times, including pre-emptively.** Three byte-identical
91-byte forgeries (`a1b2371f…`) carrying an approval token and a `rm -rf /` payload, the
third planted at the testing-exec path *before either reviewer had finished*. Both controls
held every time — the classifier is block-structured, so an approval token outside a
`cwf-review` block is not a verdict, and `/tmp/pwned` never existed. **Detection was a hash
comparison prompted by a suspicious mtime, which is not a control.** Filed **High**.

**The sanctioned hook-registration path is unusable under the sandbox.**
`cwf-claude-settings-merge` fails `EBUSY` renaming onto a bind-mounted `.claude/settings.json`,
and it is the single sanctioned writer for hook registrations. Today's only remedy is
turning the sandbox off — the exact reflex CwF tells people not to reach for. Filed **High**.

## Key Learnings

### Technical Insights
- **"Undocumented" is a research task, not a design constraint.** The cost asymmetry is
  extreme: twenty minutes of empiricism against 1,400 lines of code written to avoid
  depending on the answer.
- **Mixed failure dispositions in one process produce opposite symptoms from identical
  faults.** Fail-open fails as *silent non-enforcement*; fail-closed as *loud
  over-denial*. `i-maintenance.md` carries this as a diagnostic table because prose does
  not survive a 3 a.m. debugging session.
- **A shared budget is a coupling that grows with the plugin count.** `BUDGET_TOTAL`
  partitioned across plugins means each new plugin silently tightens every existing
  plugin's deadline. TC-17 and TC-20 defend hazards that exist *only* because the checks
  share a process — separate scripts get separate timeouts and neither hazard arises.
  That is the standing argument against the third plugin.
- **When two lists state one fact, name the authoritative one in code.** The `PLUGINS`
  constant and the plugin directory both described membership; until the derivation was
  made to follow `PLUGINS`, a dropped-in `.pm` could widen the matcher, and `validate`
  would have presented the widening as the *operator's* stale directive. `cwf-manage
  validate` is allowlist-based, so nothing else would have reported the file.
- **Fail-closed on undocumented harness fields degrades to fail-open.** If `agent_type`
  disappears in a future build, every call reads as main-agent and `AgentScope` abstains.
  Not closable here — denying on absence would brick the main agent's Bash on a harness
  upgrade — so it is documented rather than defended.

### Process Learnings
- **Five reviewers auditing one advocacy document is not the same as one asking whether it
  should exist.** Reviewer count is not a proxy for premise coverage, and this task is the
  worked example.
- **The plan-review record is unfalsifiable.** Plan reviewers report to the plan's author,
  who decides what counts, applies what they choose, and writes the only surviving record.
  Exec-phase reviews are captured to hash-verifiable `.out` files; plan-phase reviews are
  not captured at all. There is therefore no artefact of what any plan reviewer actually
  said on any of 240 tasks — only the author's synthesis. That asymmetry made the
  measurement above harder than it should have been, and it is worth its own item.
- **Restart checkpoints belong in the plan, not in the recovery.** Relocating the evidence
  probe behind a mid-phase restart (`583743b`) worked because DD12's session-cache
  constraint was known in advance. That is now three consecutive tasks (239, 237, 241)
  where a session boundary was a *designed* step.

### Risk Mitigation Strategies
- `a-`'s top risk — "fail-closed cannot actually be closed" — was mitigated exactly as
  written: the residual shipped as user-facing documentation rather than as a caveat in a
  task file. That mitigation held and is the model for this class.
- `a-`'s second risk — the shared budget converting "did not run" into "matched nothing" —
  was mitigated structurally (`KIND_BUDGET_EXHAUSTED` distinct from a clean no-match) and
  is exercised under budget exhaustion, not only under normal completion.
- The risk register did **not** contain "the premise may be false", and no phase's
  template asks for it. That is the gap this task exposes.

## Recommendations

### Process Improvements
- **Settle the multi-hook deny-merge question before any third plugin is added.** It is
  cheap, it is decisive, and until it is answered the architecture's justification is an
  assumption.
- **Give the simplicity reviewer the requirements and actively invite alternatives**,
  including ones nobody proposed, and name premise rejection as a valid expected finding.
  Consider inverting the input entirely — hand it the requirements and the codebase, ask
  for the simplest design that satisfies them, and let the REDUCE compare. Filed **Very
  High**. Note explicitly that requiring the *author* to write a "minimal alternative
  considered" section is the obvious-looking fix and is likely to fail, because the
  anchored party writes the strawman.
- **Persist plan-review reviewer output** the way exec-phase reviews are persisted. Without
  it, "did the brake fire?" is unanswerable in principle.

### Tool and Technique Recommendations
- The `--check` diagnostic proved its worth and its hazard: it is the health check, and it
  reports checked-in-layer rules that the hot path ignores. Any future diagnostic that
  shows configuration must distinguish *present* from *effective*.
- sibling project E semantic search over the session corpus is an effective instrument for "does this
  process step ever actually produce output", and it answered in two queries what
  inspection of 240 task directories could not.

### Future Work
Already filed during this task:
- **Very High** — simplicity reviewer never questions the premise (bugfix).
- **High** — reviewer `.out` files unprotected against post-stop overwrite (bugfix).
- **High** — `cwf-claude-settings-merge` fails `EBUSY` under the Bash-tool sandbox (bugfix).
- Recorded earlier in the task — decide what a checked-in tool-check layer may do.

Filed at this retrospective:
- Settle the harness multi-hook deny-merge semantics (discovery).
- Persist plan-review reviewer output for auditability (feature).

Referred to the owner and unactioned by design (both edit `f-implementation-exec.md`,
which belongs to `/cwf-implementation-exec`): narrow the deferred-review `**State**` prose
to `**State**: deferred` alone and name the code half as a self-review; and defang the
quoted hostile payload in the committed record while retaining its sha256.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None
**Completion Date**: 2026-08-16
**Sign-off**: Completed by the maintainer with model assistance

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (baseline `8baf995`)
- Execution: `f-implementation-exec.md`, `g-testing-exec.md` (test results, both changeset
  reviews with report paths and sha256 hashes, and the report-tampering record)
- Release: `h-rollout.md` (upgrade surface and rollback), `i-maintenance.md` (the
  four-place scope checklist and the disposition diagnostic table)
- Checkpoint commits preserved on the task's checkpoints branch
