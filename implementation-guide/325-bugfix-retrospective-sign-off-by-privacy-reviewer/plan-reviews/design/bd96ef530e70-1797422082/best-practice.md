<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 325
     Window start: bd96ef530e7000e3739b98328b82ddda9470833d   Run key: bd96ef530e70-1797422082
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — important; same fix as security-2 (Correct)
- best-practice-2: applied — minor; one `Seal` function (Correct)
- best-practice-3: applied — minor; `Versioning.pm` gains the key sub, listed under Existing code (Correct)

## Best-practice review: Task 325 design plan

Plan reviewed: ./implementation-guide/325-bugfix-retrospective-sign-off-by-privacy-reviewer/c-design-plan.md

Sources I read in full:
- software-design: decisions, interfaces, design-for-change, simplicity, existing-systems, validation, decomposition, data, abstraction, traceability, driving-requirements
- perl: subroutines, modules, error-handling
- claude-code: workflow-patterns-design

I listed every directory in the source list and could read all of them. I did not review against these, because none of them covers what this design touches:
- golang, postgres and agentic-saas: there is no Go or Postgres in this design.
- requirements and product-development: they cover the requirements phase and process, not design.

The changeset contains only `b-` and `c-` phase-file diffs. There is no code in it to apply a rubric to.

The plan mostly follows the sources:
- It reuses the existing round, seal and closure path instead of adding a separate chain (existing-systems.md).
- It records the rejected alternatives and which standing requirement each trade-off favours (decisions.md).
- It uses core `JSON::PP` (perl/modules.md 227).
- An unparseable `cwf-project.json` fails the seal instead of being let through (interfaces.md, "Be strict at an interface").

I checked `keeps_rounds`' callers in `.cwf/lib/CWF/TaskState.pm` and `.cwf/lib/CWF/Seal.pm`. That check produced finding 1.

## Findings

1. **The optional `$num` on `keeps_rounds` lets j's finding and round-limit gates pass when a caller omits it**
   - What the plan says: D7 makes `keeps_rounds($version, $letter [, $num])` treat j as "not kept" whenever `$num` is absent. It names `round_family`, `round_letter`, `Seal::closure` and the migration as the callers to update.
   - Other direct callers it misses, all in `.cwf/lib/CWF/TaskState.pm`:
     - `resolves_findings` (line ~1180). `Seal::closure` relies on it (Seal.pm line ~295) to decide whether to apply `finding_resolution_refusal`.
     - `_at_limit` (line ~3348), which `limit_decision` uses. That is the function D6 depends on.
     - `stem_round` (line ~1170), which is how a phase stem such as `retrospective` resolves to its round.
     - `third_round_refusal` (line ~3268), which uses the call only to throw for an unknown version, so it is harmless.
   - Effect as designed: for a task numbered 325 or later, j's finding gate is skipped and `limit_decision` always reads "not at limit". So an unresolved privacy finding would not stop j from closing, and D6 never takes effect for j. The Validation section's integration list misses these callers too.
   - Sources:
     - interfaces.md "Be Strict at an Interface From the First Release": a security gate should not fail open because an argument was forgotten.
     - data.md "Keep One Source of Truth": the task number would be worked out separately at each call site.
   - Fix: don't make the cutover an optional positional argument. Work the task number out in one place from the path that every path-taking caller already passes to `detect_format`, for example a path-based `keeps_rounds_at($path, $letter)` that the four path-based helpers call. Make the bare `keeps_rounds($version, $letter)` (migration only) croak for a letter in `%ROUNDS_FROM`, rather than quietly answering "not kept". Then add `resolves_findings`, `_at_limit` and `stem_round` to the integration list.

   Grade: Correct, important

2. **D3 and D4 risk two copies of the "bookkeeping only" rule**
   - What the plan says: D2 defines the pathspec once. But two checks also each need the rule that the only allowed change to `cwf-project.json` is `versioning.last_released`:
     - D3's early refusal in the producer
     - D4's pass check in `Seal::records`
   - D3 only points at D4 ("or a non-version `cwf-project.json` change, D4"). It does not say the producer calls the same code.
   - Effect: if two implementations drift apart, the producer can let through a window that the seal then fails, which wastes a reviewer round. Or it can refuse a window the seal would pass.
   - Sources:
     - data.md "Keep One Source of Truth, and Derive the Rest"
     - perl/modules.md 220 "When not": centralise security- or correctness-critical logic on its second use.
   - Fix: state one `Seal` function, for example "range is bookkeeping-only: (from, to) → list of offending paths". The producer (D3), `records` (D4) and j's closure comparison should all call it.

   Grade: Correct, minor

3. **D4 says `CWF::Versioning` already provides the version key name, but it does not**
   - What the plan says: D4 says the key name "comes from `CWF::Versioning`, so there is no second copy of it".
   - What the code does: `.cwf/lib/CWF/Versioning.pm` writes `{versioning}{last_released}` inline (lines ~426, ~444, ~449). It exposes no name or accessor that `Seal` could reuse.
   - Effect: as written, D4 either adds a third inline copy or quietly changes `Versioning.pm`, which "Existing code" does not list.
   - Sources: data.md "Keep One Source of Truth"; perl/modules.md 225 (expose a fact through a sub, not by having callers know the internal structure).
   - Fix: add `Versioning.pm` to "Existing code" as a change, for example an exported sub naming the key path or a `cfg_without_version($cfg)` helper. Point D4 at that, and count it in the ~90-line estimate.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
security: 1
summary: making the task-number cutover an optional argument skips j's finding and round-limit gates in the callers the design does not update; bookkeeping-only rule and version key risk duplicate copies
```