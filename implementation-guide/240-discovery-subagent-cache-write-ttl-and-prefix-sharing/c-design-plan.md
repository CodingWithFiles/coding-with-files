# Subagent cache-write TTL and prefix sharing - Design
**Task**: 240 (discovery)

## Task Reference
- **Task ID**: internal-240
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/240-subagent-cache-write-ttl-and-prefix-sharing
- **Template Version**: 2.2

## Goal
Design the evidence pipeline that produces the verdicts `b` requires: observation first, and
the single mutating step last and only for a question that survives it.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Priors — checked before designing, carried into exec as pre-tiered input

These are the desk check. Their output is fixed and recorded here, so exec inherits them
rather than re-running a harvest.

**P1 — `ENABLE_PROMPT_CACHING_1H` is settled for the *session*, and silent on *subagents*.**
`implementation-guide/238-feature-apply-anthropic-token-efficiency-recommend/c-design-plan.md:400`
records, in withdrawing an inference, that the variable "brings **API keys** up to an hour,
which subscriptions already have". That closes the API-key-versus-subscription question. It
does **not** touch the subagent cache write, which is this task's premise. By the tiering
rule below, silence yields no tier, so **P1 seeds FR1's `ENABLE_PROMPT_CACHING_1H` clause as
`unverified` — a value `b` FR1 explicitly permits — and FR1 still descends to S2/S3.**
Treating P1 as settling FR1 is the single most likely way this task closes on evidence that
never addressed it.

**P2 — the maintainer's analysis corpus is not an independent witness.** Same file, `:397`:
cache TTLs and cache-key composition "are harness internals asserted by the post alone, and
the corpus is **not** independent confirmation — it traces the same TTL claim to the same
post". Decisive for FR3, and the reason tiering below is structural rather than a footnote.

**P3 — the 236 evidence store may be gone.**
`implementation-guide/236-discovery-increase-cwf-token-efficiency/f-implementation-exec.md:41`
states the store is "outside any git tree and is disposal-bound", and F6 shows the transcript
tree those figures came from "has already been pruned past re-derivation". `08-ttl.sql` is
absent from `git ls-files`. Survival is checked, not assumed — the first action of S2b, and
the one bit reported to the owner regardless, since 236 asked that disposal wait for this
task.

**P4 — new agent definitions are not live in the running session.** Definitions load at
session start and are session-cached (recorded project knowledge, confirmed Task 206). A
newly written definition — scratch-resident or not — cannot be exercised by the session that
wrote it. This reshapes S3 entirely: writing a throwaway definition is *not* the primary
probe path, it is a path that needs a fresh session.

**P5 — the reviewers already diverge at byte one, for half the MAP.** The ten
`.claude/agents/*.md` definitions split 5× `tools: Read, Grep, Glob, LSP` and 5× the same
plus `Bash`; none pins `model:`. Tool definitions sit first in request order, so the
tool-grant divergence breaks any shared prefix at the very front for half the fleet. This is
a lead on FR2's static half, not a verdict — it depends on the request-order claim, which is
itself T3 (see S2a).

## Key Decisions

### Architecture Choice
- **Decision**: A **two-stage evidence pipeline**, traversed **per question**: **S2
  observation** → **S3 induced probe**. A question descends until it holds a T1 or T2
  verdict, or S3 is exhausted; then it is recorded.
- **Rationale**: The priors above are the desk check, already done. What remains is
  observation and, failing that, inducement. Ordering by blast radius puts the only mutating
  step behind the largest filter, which is what makes `b`'s read-only carve-out safe to
  grant. Descent is per question, not per task, so a question settled at S2 is not dragged
  through a probe.
- **Trade-offs**: A cheap answer could close a question that stronger evidence would
  reopen. The tier gate is the whole mitigation — a T3 answer never closes anything, so
  "cheap" and "weak" cannot be confused.

### Decomposing FR2 into a static half and a dynamic half
- **Decision**: Split "do the reviewers share a prefix" into **(i) what the prefixes consist
  of and where they diverge** — enumerable from repo-visible files — and **(ii) whether a
  shared cache entry is in fact hit**, which needs the corpus or a probe.
- **Rationale**: The biggest de-risking move available. Half (i) needs no external store, no
  vendor doc and no probe, so it survives every failure mode in P3 and P4, and it is the
  half that answers "what would CwF have to change" — the actionable part. Enumeration
  (rather than sampling) is what makes it sound: a subagent's context is system prompt,
  tools and `CLAUDE.md`, not the parent conversation, so the prefix has a bounded and
  repo-visible component list.
- **Trade-off**: Identical prefixes are necessary but not sufficient for a shared cache
  entry. The two are recorded as separate verdicts (V3, V4) so they cannot be conflated.

### Source tiering (the mechanism behind FR3)
- **Decision**: Every piece of evidence carries a tier. A **negative** verdict is admissible
  only on T1 or T2.

  | Tier | Source | Admits a negative? |
  |---|---|---|
  | **T1** | Vendor primary, *affirmatively stating* the behaviour, retrieved this task from `docs.anthropic.com`, `docs.claude.com` or `www.anthropic.com` | Yes |
  | **T2** | Observation reproduced this task (corpus query or probe) | Yes |
  | **T3** | Everything else — the maintainer's analysis corpus, in-repo prior findings, recollection | **No** — corroborates only |

- **Mapping to the shipped label**: T1 ≙ `vendor-stated-and-unverified` and T2 ≙
  verified-by-observation, in the sense used by `.cwf/docs/conventions/session-hygiene.md`.
  Stated so 238's shipped label stays single-source instead of acquiring a parallel taxonomy.
- **T1 is constrained by origin, not only by content**: record the full URL and retrieval
  date; a page reached by following a link *from* fetched content is not T1. Without this,
  T1 would be the one tier exempt from the untrusted-input rule the rest of the design
  turns on — and `b` NFR4 exists precisely because an injected "no such setting exists" line
  is otherwise indistinguishable from evidence.
- **Silence produces no tier at all.** A relevant source that simply does not mention
  subagent cache behaviour yields *unresolved*, never a negative.
- **Trade-off**: T1 may not exist for subagent cache behaviour, leaving negatives to T2 or
  the verdict *unresolved*. That is the intended outcome; FR6 makes an unresolved verdict
  carry its own next step.

### The probe targets a plan-reviewer, and inherits the reviewers' grant shape
- **Decision**: S3 probes a `cwf-plan-reviewer-*` agent. Not a `*-reviewer-changeset` one,
  and not a freshly-written definition as the primary path.
- **Rationale**: Two independent constraints converge on the same answer.
  - `.cwf/scripts/hooks/subagentstop-changeset-review-capture:31` matches exactly the five
    `cwf-{best-practice,improvements,misalignment,robustness,security}-reviewer-changeset`
    names. Capture is fail-open and runs above the block gates, so probing one of those five
    would write `<reviewer>-review-output-<phase>.out` into the per-task scratch dir — the
    same path a genuine report uses. This task's own f-phase review runs
    `security-review-classify --dir`, which could not tell a stale probe artefact from a
    real verdict: the task would fabricate a review record for itself. The plan-reviewers
    fall outside the matcher, so the collision cannot arise.
  - P4 means a new definition is inert in the running session, so "write a throwaway
    definition" is not the primary path regardless.
- **Grants**: the probe uses the same grant shape as the `cwf-plan-reviewer-*` agents, per
  `.cwf/docs/conventions/subagent-tool-selection.md` — no `Write`, no `Edit`. A probe with
  an ad-hoc grant set measures a prefix no real CwF reviewer has, which would answer the
  wrong question; and an agent that can act is new attack surface being fed
  transcript-derived material.
- **Reach**: varying an existing agent's *prompt* exercises the conversation segment, not
  the tool-definition segment — the segment P5 identifies as the likely divergence point.
  So this probe **cannot** settle the tool-grant question. That is recorded as *unresolved
  for V4 with a named next step* (a fresh session carrying a purpose-built definition), not
  as a weaker T2. Claiming otherwise would probe the segment already known to match while
  skipping the one that decides the question.
- **Bounds**: a stated cap in probe invocations and wall-clock, recorded before the first
  invocation; on overrun the question is recorded *unresolved* with its next step. Any
  `*-review-output-*.out` written during S3 is deleted before the phase's own review —
  `AC7`'s `git diff` and `cwf-manage validate` do not cover scratch, so this needs its own
  check.
- **Probe budget priority**: if both questions reach S3 (the P3 disposed-store branch makes
  this likely), the budget goes to **V3/V4 (prefix)** — P1 already narrows the TTL question
  and the prefix half is the one with an actionable answer. The other is recorded
  *unresolved* with its next step rather than rushed. Without this rule the disposed-store
  branch collides with the one-day bound.

### Instruments
No product code ships. Observation is plain reads of `.claude/agents/*.md` and of session
transcript JSONL; aggregation is throwaway Perl in the task scratch dir (`b` NFR3). House
Perl rules bind over the corpus's general advice: core modules only for macOS system-perl
portability, and `use utf8;` unconditionally — so the preamble is `use strict; use warnings;`
plus explicit features, **not** a `use v5.36;` version bundle. Corpus (conditional on P3):
the 236 store and `08-ttl.sql`, reused rather than rewritten.

## System Design

### Component Overview
- **S2a — static composition (always available, no external dependency)**: enumerate each
  reviewer's prefix in request order and locate the divergence point. The component list is
  repo-visible and larger than the obvious three: `.claude/agents/*.md` bodies, per-agent
  **tool grants**, `CLAUDE.md`, **`.cwf/docs/skills/cwf-agent-shared-rules.md`** (referenced
  by all ten agents but *linked, not inlined*, so it enters via a Read rather than the system
  prompt — exactly the placement that decides whether a prefix is shared), and **`.claude/rules/`
  plus rules injection** (the `paths:`-scoped auto-load and the `UserPromptSubmit`
  re-injection of `.cwf/rules-inject.txt`, per `.cwf/docs/glossary.md`). Since FR2's
  actionable half is "what would CwF have to change", these last two are levers, not detail.
  S2a also establishes whether **effort level and fast mode** differ between a subagent and
  its parent: the cache key is model *and* effort *and* fast mode, so a divergence there
  breaks sharing regardless of identical text.
- **S2b — corpus observation (conditional on P3)**: re-run `08-ttl.sql` and the agent
  attribution for the TTL mix and reads-per-write. **Confound filter, mandatory before any
  figure carries T2**: `/compact`, `/model`, effort and fast-mode switches, and session
  resume each force a fresh cache write, and a naive aggregation reads every one of them as
  a TTL expiry. Resumed sessions and turns following a compact or a model/effort change are
  excluded or marked. Without this, S2b's numbers cannot distinguish elapsed-time expiry
  from cache-key mismatch — the distinction the whole verdict structure exists to preserve.
- **S3 — induced probe (conditional)**: only for a question still unresolved after S2, under
  the bounds above. Produces a T2 observation where no T1 exists.

### Data Flow
1. **Priors P1–P5** are given, pre-tiered (all T3 except P5's file facts, which are direct
   repo reads). They seed verdicts as provisional; none closes a question.
2. **S2a** (unconditional) → prefix composition, divergence point, effort/fast-mode
   comparison → V3, and the actionable part of V4.
3. **S2b** (if the store survives) → TTL mix and reads-per-write, post-confound-filter → V1,
   V2, and the dynamic part of V4. A disposed store is recorded and reported to the owner,
   not silently skipped.
4. For each question independently: hold a T1/T2 verdict → record and stop. Else → **S3**,
   subject to the budget priority.
5. All verdicts → `f-implementation-exec.md` → **reconciliation** (below).

### Reconciliation targets (FR7's real consumers)
Backlog reconciliation alone is insufficient. The artefact carrying the claims this task
adjudicates is `.cwf/docs/conventions/session-hygiene.md`, whose labelled assertions
`implementation-guide/238-feature-apply-anthropic-token-efficiency-recommend/i-maintenance.md:38`
already schedules for staleness review. A T2 negative that lands only in a backlog row while
a stale shipped label stays in place is the failure mode 238's own maintenance entry names.
So FR7's reconciliation names: `BACKLOG.md:2109` (close/replace), `BACKLOG.md:1622` and
`BACKLOG.md:142` (do not race), **and** the session-hygiene labels (flag for update).

## Interface Design

### The verdict record — four blocks, one per mechanism
Splitting by mechanism is structural rather than a field a writer must remember to fill in
correctly, which is what makes FR1's anti-conflation requirement enforceable:

| ID | Question | Verdict values |
|---|---|---|
| **V1** | Is the subagent cache-write **elapsed-time TTL** settable by CwF? | settable / not settable / unresolved |
| **V2** | Is the subagent **cache-key identity** (model, effort, fast mode) CwF-controlled? | controlled / not controlled / unresolved |
| **V3** | Do the MAP's reviewer prefixes **compose identically**, and where do they diverge? | identical / divergent / unresolved |
| **V4** | Do the reviewers in fact **share a cache entry**, and could CwF make them? | shared / not shared / shareable / not shareable / unresolved |

V4 carries both halves because `b` FR2 requires the observed and the counterfactual answered
separately; `shareable` is the value that expresses "not shared today, but shared if CwF
changes X", which is the actionable outcome.

```
### V<n> — <question, one line>
- **Verdict**: <one value from this block's set>
- **Evidence**: <T1|T2|T3> — <full URL + retrieval date, or repo path, or repro steps>
                — <affirmative quote, where the tier rests on a document>
- **Population / corpus**: <which subagents; corpus bounded by path>
- **Recorded at**: <ISO date> — harness <version, or "range unknown"> — billing <subscription|API key>
- **If positive — sizing**: <magnitude vs the 236 baseline> — <multipliers + citation>
                            — <236's offensive-margin caveat carried> | n/a
- **If unresolved — next admissible step**: <what would settle it, and why not taken here>
```

`V<n>` identifiers exist so a later task can cite these verdicts the way this task cites
236's `F<n>` findings. A heading with no stable ID is not citable.

The `sizing` and `next admissible step` fields are written as `n/a` when inapplicable rather
than omitted, so their absence is visible — otherwise a positive verdict satisfies every
present field and still fails AC4.

**Store-survival note** (P3's one bit, recorded regardless of outcome):
`236 store: present | disposed | unreachable` + the path checked. `unreachable` is distinct
from `disposed` for the same reason a failed fetch is distinct from a silent source:
collapsing them launders a failure into absence-as-evidence.

## Constraints
- No behaviour change lands (`b` Constraints). S3 touches no live agent definition, settings
  file or hook registration; verified by AC7's `git diff` and `cwf-manage validate`, plus the
  scratch-artefact deletion check above.
- Untrusted input (`b` NFR4): transcripts and fetched pages are data. Quantitative claims
  come from scripted aggregation, which is why S2b aggregates rather than reads-and-judges.
- **Scratch retention is a positive allowlist, not a preference**: only
  `cache_creation_input_tokens`, `cache_read_input_tokens`, the TTL field, `agent_type` and
  timestamps are written to scratch. No message `content` at all. Transcript JSONL is the
  likeliest carrier of pasted secrets in this repo, and `.cwf/docs/conventions/tmp-paths.md`
  § "Threat model" bans that content from the scratch dir even under its `0700` guard — which
  is created with the mandatory `mkdir -m 0700 -p`.
- One working day. The tier gate plus the S3 budget priority are what hold it.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one pipeline, four verdicts through it.
- [ ] **Risk**: High-risk components needing isolation? S3 is the only mutating step and is
      bounded by agent choice and grant shape, which is the design's answer rather than a
      reason to split.
- [ ] **Independence**: Separable? The verdicts traverse independently but share S2.

**Result**: 0 signals — no decomposition.

## Validation
- [ ] Design review completed
- [ ] No negative verdict rests on T3
- [ ] S2b's confound filter is applied before any figure is tiered T2
- [ ] No `*-review-output-*.out` from S3 survives into the phase's own review

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design held. Two of its choices carried the task:

- **Observe before perturb** (S1/S2 before S3). Exhausting the existing corpus first produced
  a natural experiment stronger than the planned probe — two same-second MAPs where
  tool-identical siblings read 4074/2407 tokens and the tool-divergent sibling read exactly
  zero, in both families. The probe budget went unspent (0 of 3).
- **Source tiering** (T1 vendor-affirmative / T2 reproduced observation / T3; silence yields
  no tier). This is the mechanism that prevented a fast, wrong "confirmed, nothing to do".

Design prior P1 — do not close a verdict over a lever that was never varied — was violated in
`f` and caught by the improvements/robustness review round, not by the design's own machinery.

## Lessons Learned
Priors stated in the design need a matching mechanism downstream or they do not bind. The
tiering rule bound because it dictated what could be written; P1 was advice, and advice lost.
When `c` records a prior of the form "do not conclude X without Y", `e` should carry a case
that fails when Y is absent.

The observe-before-perturb ordering is worth keeping as a default for discovery tasks: the
cheaper step turned out to also be the more credible one, because it measures real traffic
rather than a contrived one.
