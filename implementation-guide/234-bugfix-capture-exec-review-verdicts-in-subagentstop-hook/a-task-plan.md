# Capture exec review verdicts in SubagentStop hook - Plan
**Task**: 234 (bugfix)

## Task Reference
- **Task ID**: internal-234
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/234-capture-exec-review-verdicts-in-subagentstop-hook
- **Baseline Commit**: 2bd6acdfb57d6641408580ede93bd552d723857c
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make the exec-phase changeset-review step obtain each reviewer's verdict without the
parent agent doing shell I/O, and without flooding the parent's context with the full
reviewer reports.

**Why (intent):** Across every CwF-using project the exec-phase parent examines the
review subagents' output to determine whether there are findings, and the way it does
this — writing each verbatim report to a `.out` file and classifying it — keeps tripping
**blocking permission prompts** (18+ `security-review-classify < file` stdin-redirect
blocks plus heredoc-write blocks recorded in `~/.cpd/perm-blocks.jsonl` across six
projects), because those shell forms (`< "$D/…"`, `$(…)`, `for` loops, `cat >…<<EOF`)
are exactly what the harness fails closed on. It also spends tokens: five full reviewer
reports are pulled into the parent context and re-emitted into files. Both are recurring
friction on the review feature, which otherwise does heavy, valued lifting.

**Explicit request:** A way to examine review-subagent output to determine findings that
(1) "reduces LLM calls (and hence token usage)", and (2) "doesn't trigger permissions
checks". Specifically, for **each reviewer that runs**, return to the parent: (1) the
**findings disposition**, and (2) the **path to the file that contains the complete
`.out` report** — leaving the parent to decide whether it needs the full report context.
Constraints the owner stated verbatim: do **not** filter out docs-only changesets (plan
review before code is run is high-value and must stay); do **not** shorten the reviewer
report (downstream needs the full context — relocate it to a file, don't truncate it).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Running the exec-phase changeset review (both implementation-exec and testing-exec)
      to obtain and record every reviewer's verdict raises **zero blocking permission
      prompts**.
- [ ] For each reviewer launched, the parent obtains exactly two things — the reviewer's
      **findings disposition** and a **path to a file holding that reviewer's complete
      report** — and the full report is **not** placed in the parent's context by default.
- [ ] Each reviewer's complete verbatim report is **retrievable on demand** from the
      referenced file (nothing is lost or truncated).
- [ ] Verdict classification stays **single-authority and deterministic** (one parser),
      and a missing or malformed security verdict still forces a re-emit (the security
      gate does not regress).
- [ ] The plan-review flow and the docs-inclusive coverage of exec review are
      **unchanged** — docs are still reviewed; no changeset is skipped for being docs-only.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium-High (hinges on an unverified harness hook capability)
**Dependencies**: Claude Code hook behaviour (see Dependencies); existing classifier and
guard hook

## Major Milestones
1. **Mechanism confirmed**: a design-phase spike establishes which hook event(s) can both
   capture a reviewer's complete output and control what the parent sees, and selects the
   transport (or the documented fallback).
2. **Hook implements capture + classify + return**: the chosen hook writes the full report
   to a file, classifies it via the existing parser, and returns disposition + path.
3. **Exec SKILLs and docs consume the new contract**: both exec SKILLs (and their
   referenced docs) drop the shell write/classify plumbing and read disposition + path;
   the security re-emit gate is preserved.
4. **Verified end-to-end in a fresh session**: no prompts, lean parent context, full
   reports retrievable, security gate intact; hashes refreshed in the same commit.

## Risk Assessment
### High Priority Risks
- **Mechanism may not exist**: the harness may not let a hook suppress/replace the
  subagent's returned message (e.g. no `updatedToolOutput` on the `Task` tool, or
  `additionalContext` routes to the stopped subagent rather than the parent). Without it,
  the "don't flood the parent" half of the goal cannot be fully met.
  - **Mitigation**: run the capability spike **first** in design, before any SKILL edits.
    Documented fallback (hook writes the `.out`; parent reads a **convention-derived**
    path) still removes the permission prompts even if the token-flood reduction is only
    partial. Surface the outcome to the owner if the flood cannot be suppressed.
- **Security-gate regression**: a refactor that lets a verdict-less or malformed review
  pass as "clean" would silently weaken the security review.
  - **Mitigation**: keep `security-review-classify` as the sole parse authority and the
    re-emit gate intact; add tests for missing/malformed/duplicate verdict blocks.

### Medium Priority Risks
- **Session-cached definitions**: hook/settings/agent changes are loaded at session start,
  so live behaviour is only observable in a fresh session (per project memory).
  - **Mitigation**: make a fresh-session smoke test an explicit testing-exec step.
- **Hash drift**: the hook, classifier, and SKILLs are hash-tracked; editing without a
  same-commit refresh breaks `cwf-manage validate`.
  - **Mitigation**: follow the hash-updates convention; refresh in the exec commit.
- **Concurrent reviewers / shared scratch**: up to five reviewers finish concurrently and
  write into one per-task scratch dir.
  - **Mitigation**: per-reviewer filenames keyed on reviewer identity; tmp-paths
    first-use `mkdir -m 0700` guard.

## Dependencies
- **Claude Code hook capabilities** (external, version-dependent): SubagentStop
  (`agent_type`, `last_assistant_message`, `additionalContext`) and/or PostToolUse on the
  `Task` tool (`updatedToolOutput`). Confirmed present in the on-disk hash-pinned docs; the
  parent-vs-subagent routing of the returned context is the unverified part.
- **Existing artefacts**: `security-review-classify` (reused as the parser),
  `subagentstop-security-verdict-guard` (extended or joined by a sibling hook), the two
  exec SKILLs and their `security-review`/`best-practice-review` docs. The plan-review
  flow is **not** a dependency and is out of scope.

## Constraints
- POSIX / core-Perl only; `use utf8;`; `PERL5OPT=-CDSLA` already in env.
- Hashed-file rules: same-commit hash refresh; recorded perms are a ceiling.
- Dog-fooding: no direct wf-file edits; all changes flow through the CWF workflow.
- Must not weaken the security review or reduce docs review coverage.

## Open Decisions
List every surface/mechanism/constraint choice not yet made, each as a question to resolve
in design. Naming ≠ choosing.
- **Which hook event(s)** carry the mechanism — PostToolUse on `Task` (with
  `updatedToolOutput` to replace the parent-visible result), SubagentStop (with
  `additionalContext`), or a split where SubagentStop keeps the security re-emit gate and
  PostToolUse does capture+return?
- **Can the parent-visible `Task` result actually be replaced** (full report suppressed)
  in this harness/version? If not, what is the exact fallback contract?
- **How does the parent learn the `.out` path** — injected by the hook, or derived by a
  deterministic convention the parent already computes (forced in the fallback, since that
  variant's trigger is the return channel being unavailable)?
- **Scratch path + filename scheme**: per-reviewer, per-phase naming under the tmp-paths
  per-task dir; how is implementation-exec vs testing-exec disambiguated?
- **Is `security-review-classify` discovery (`--dir`) mode retired** once the parent no
  longer classifies, or kept for other callers?
- **Does the disposition+path contract apply uniformly to all reviewers**, including the
  conditional best-practice reviewer and (impl-exec only) the three lens reviewers?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 1-2 days.
- [ ] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline — hook mechanism, two SKILL/doc
      rewrites, classifier, tests. But they are one cohesive change around a single
      contract (verdict return), not separable concerns.
- [ ] **Risk**: High-risk components needing isolation? The mechanism spike is high-risk
      but is the core of the task, not a separable component — it is handled as the first
      design step, not a subtask.
- [ ] **Independence**: Can parts be worked separately? No — impl-exec and testing-exec
      share one mechanism; splitting would duplicate it.

**Verdict**: 1 (borderline) signal. Keep as a single task — the work is one contract
change touching several files, not independent workstreams.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met at the design/build level; goal-1 (zero permission prompts)
demonstrated this session via the `--dir` fallback; goal-2 (flood suppression via
`disposition:`+`report:` redaction) is built, hash-refreshed, and unit/integration-tested,
with its live end-to-end confirmation deferred to a fresh session (session-cache constraint).
Effort within the 1–2 day estimate. See `j-retrospective.md` for full variance analysis.

## Lessons Learned
The top a-plan risk ("mechanism may not exist") was neutralised by the promised mitigation:
spike-first design + a documented fallback, so the fallback removes the prompts even if the
harness never honours the redaction. The session-cache verification lag is structural — the
final live spike (TC-S) is a separate session's work. See `j-retrospective.md`.
