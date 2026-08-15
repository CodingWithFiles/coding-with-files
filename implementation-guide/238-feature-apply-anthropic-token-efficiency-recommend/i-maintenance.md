# Apply Anthropic token-efficiency recommendations - Maintenance
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.1

## Goal
Keep the two things this task created that decay: a byte budget that regresses silently,
and a set of claims about vendor behaviour that were true when written.

## Monitoring Requirements

There is no service, so "monitoring" here means *what to re-measure, and when*. The
template's uptime/latency/resource sections do not apply and are not filled in with
invented numbers.

### The per-turn budget

The single number worth tracking: **bytes re-sent unconditionally every turn**.
Post-task it is 7,358 B (8,261 B if the `paths:` scoping never binds), down from 8,788 B.

- **What it covers**: `CLAUDE.md` + `.claude/rules/*` without a `paths:` key +
  `.cwf/rules-inject.txt`.
- **Why it drifts upward**: every future task has a local reason to add one more line to
  `CLAUDE.md` or one more rule. Each is individually cheap and collectively is exactly
  how the budget got to 8,788 B in the first place.
- **How to re-measure**: the method is recorded in `.cwf/docs/conventions/session-hygiene.md`
  under `## What a session has loaded`. It is a byte count, not a token estimate, so it is
  reproducible without a model in the loop.
- **When**: any task that touches `CLAUDE.md`, `.claude/rules/`, or `rules-inject.txt`.

### The vendor claims

`session-hygiene.md` carries four assertions labelled `vendor-stated-and-unverified`.
They are labelled rather than asserted precisely because they can rot without notice —
Claude Code ships independently of CwF and nothing here would fail if a claim stopped
holding.

- **Re-check trigger**: a Claude Code release that changes rules, context, or compaction
  behaviour.
- **Resolution path**: either verify and drop the label, or delete the claim. Leaving a
  stale `vendor-stated-and-unverified` line indefinitely is the failure mode — the label
  is a debt marker, not a permanent disclaimer.
- **The one that matters most**: `paths:` is the scoping key. If Claude Code renames it,
  `cwf-workflow-files.md` silently stops loading and the rule it enforces stops being
  enforced. See `## Common Issues` below.

### Alerting

The only automated signals are the workflow's own gates, and they are the right ones:

- **Critical** — `cwf-manage validate` red. Integrity failure. Fix on sight; never
  smooth it away with a recompute.
- **Critical** — `prove -r t/` failing. 1,195 tests, including the three added here.
- **Warning** — `alignment-resolve` reporting `defects: > 0`. Usually an over-long Index
  Entry, which is what it caught during this task.
- **Info** — `backlog-manager validate`. Structural only.

There is no on-call, no escalation ladder, and no SLA. Inventing one would be filling in
a template rather than describing how this project is actually maintained.

## Maintenance Tasks

### Recurring
- **On any per-turn-surface edit**: re-measure the byte budget (above). This is the one
  genuinely recurring obligation this task creates.
- **On any Claude Code release with context/rules changes**: re-check the four vendor
  claims.
- **On any `.claude/rules/` edit**: remember the file ships downstream via
  `install-manifest.json`, and the manifest is itself hash-recorded. Three refreshes, not
  one. This is the mistake this task made and had to be caught by a failing test.
- **Dead-code audit** (see `.cwf/docs/dead-code-audit.md`) — periodic sweep using the
  documented methodology. `task-workflow.d/next-num` is new surface area; if
  `cwf-new-task` ever stops calling it, it should be removed rather than left orphaned.

### Preventive
- **Sweep for the `glob()` class of bug.** The critical defect found in this task was
  Perl's `glob()` applying csh word-splitting, so any path containing a space enumerated
  as fragments and `next_task_num` silently returned 1. That is a *class*, not an
  instance: any other helper using `glob()` for directory enumeration has the same
  latent failure. Worth a deliberate pass across `.cwf/scripts/` and `.cwf/lib/`.
- **Watch for the ceiling-with-no-floor gap.** Recorded permissions in
  `script-hashes.json` are an upper bound — `validate` flags over-permissive only, and
  `fix-security` clamps down only. Under-permissive drift is structurally invisible, and
  a 0400-where-0444-was-recorded file sat undetected until it broke a test in this task.
  Any future permission work should treat this as known, not rediscover it.

## Incident Response

### Common Issues

**Issue 1 — the workflow-files rule stops binding.**
*Symptom*: a workflow step file gets edited directly with Edit/Write and nothing objects.
*Diagnosis*: the `paths:` pattern in `.claude/rules/cwf-workflow-files.md` no longer
matches. Two causes: the task tree was relocated via `directory-structure.base-path`
(the pattern is anchored on `<num>-<type>-<slug>/` precisely to survive this, but a
sufficiently unusual layout could still miss), or Claude Code changed the key name.
*Resolution*: confirm the key against current Claude Code documentation, then widen or
re-anchor the pattern. Do not "fix" it by removing `paths:` — that returns the rule to
unconditional loading and gives back the bytes this task saved.
*Note*: this failure is **silent by construction**. There is no error, only an absence.

**Issue 2 — a wrong task number is allocated.**
*Symptom*: `cwf-new-task` produces a branch name or tag component that collides with
history.
*Diagnosis*: run `task-workflow next-num` directly and check its exit code. Exit 2 means
it refused to guess, which is correct behaviour. Exit 0 with an implausible number (1, on
a repo with 238 tasks) means an enumeration failure — check the checkout path for spaces
or other shell-significant characters.
*Resolution*: the fail-closed path added in this task should make exit-0-with-a-bad-number
unreachable. If it recurs, the enumeration is broken again, not the arithmetic.
*Why it matters*: this number becomes a branch name **and** a release-tag component. It
is not cosmetic.

**Issue 3 — `cwf-manage validate` red immediately after an edit.**
*Symptom*: sha256 mismatch on a file just changed.
*Diagnosis*: an in-task hash refresh was missed. Check whether the file also appears in
`install-manifest.json`.
*Resolution*: refresh in the same commit, per `.cwf/docs/conventions/hash-updates.md`.
Never defer to "the next task" — that defeats the check. Never propose a blanket
recompute; the friction is the feature.

### Escalation
Single maintainer, no tiers. What stands in for escalation is the rule that after three
failed attempts at the same problem, stop and reassess rather than dig deeper.

## Handed Forward

Seven backlog entries came out of this task. The one that most affects maintenance of the
workflow itself:

- **`BACKLOG.md` — "Changeset-review capture hook does not fire for async reviewers"**
  (bugfix, **High**). The PostToolUse capture hook did not fire for any of the seven
  reviewers in this task's two MAPs, so there was no `.out` audit artefact, no redaction
  (roughly 597k subagent tokens went straight into context), and the classifier was
  unusable. Dispositions had to be read from each reviewer's own verdict block. Directly
  undermines the token efficiency this task was about, and must be validated in a fresh
  session because hook registrations load at session start.

The remaining six are recorded in `BACKLOG.md` and were committed with the exec phases,
so they persist independently of this file.

## Success Criteria
- [x] The recurring obligations are named and each has a trigger, not just a cadence
- [x] The vendor claims are marked with an explicit re-check trigger and resolution path
- [x] Common issues are the ones actually encountered, with real diagnoses
- [x] The silent-failure mode (rule stops binding) is called out as silent
- [x] Follow-up work is in `BACKLOG.md`, not only in this file
- [ ] Inapplicable template sections filled in — **deliberately not done**; see below

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Several template sections were left out rather than filled in: uptime and resource
targets, business KPIs, database and caching optimisation, scaling strategy, on-call
escalation, and SLA-based response times. None of them exist for a documentation-and-Perl
system with no runtime, and inventing plausible numbers would make this file *look*
maintained while making it useless.

What replaced them is a short list of things that genuinely decay: one byte budget with a
recorded measurement method, four vendor claims with an explicit re-check trigger, two
bug classes worth sweeping for, and three failure modes with real diagnoses.

## Lessons Learned

**A budget with no owner regresses.** The per-turn surface reached 8,788 B one reasonable
line at a time, and nothing in the workflow would have noticed. The fix that survives is
not the trim — it is recording the measurement method in a convention file so the next
task can check the number instead of re-deriving how to count it.

**Label unverified vendor claims, then treat the label as debt.** Four claims here could
not be verified from inside a running session. Marking them was right; the risk is that
the label becomes permanent camouflage. Giving each one a re-check trigger and a
resolution path — verify and drop, or delete — is what keeps it a debt marker.

**Bugs found in review are usually instances of a class.** The `glob()` word-splitting
defect was fixed in one function, but the same pattern is a latent failure anywhere else
it appears. Recording the class in maintenance is cheap; rediscovering it in two years
via another silently-wrong task number is not.
