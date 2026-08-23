# Persist plan-review output and register contracts - Maintenance
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Template Version**: 2.1

## Goal
Record what this change needs from whoever maintains it: what degrades quietly, how to tell
a degraded record from a clean one, and what must never be done to make a signal go away.

## Monitoring Requirements

**There is no telemetry, no service, and no runtime.** The template's system-health and
application-metrics sections have no referent here: CwF is instruction documents and a hash
manifest in a checkout. Saying so is more useful than filling them with CPU and memory rows
that nothing emits. What follows is what a maintainer actually inspects, and when.

### What degrades, and how it looks when it does

The design's central property is that a *degraded* record must never be readable as a
*clean* one. Every row below is a way that property can fail.

| Failure | How it presents | How to tell it apart from the healthy case |
|---|---|---|
| The advisory write is skipped | No `plan-reviews/<type>/<key>/` after a plan phase, and no `## Plan Review —` block | The healthy case always writes a block, even when every lens is `no findings`. **No block at all is the signal.** |
| A reviewer ran but its report was lost | `**State**: capture-absent` | Correct behaviour, not a fault. The fault would be `no findings` in its place. |
| Preservation failed for one lens | `<token>: report not preserved (<reason>)`, pointer omitted | A State with a pointer to a file that is not there is the fault; the qualified token is the design working. |
| Capture was unavailable for the run | Every State qualified, **every** pointer omitted, nothing preserved | If files *were* preserved on a run where `plan-mechanical-check` exited 1, they are stale bytes from the previous run — see § Common Issues. |
| The run key is missing from the block | Next phase resolves `predecessor state unknown` on **every** lens | This is the defect pass 2 nearly shipped. On a task with a real v3 predecessor it is unambiguous. |
| A run key collided | A re-run's files inside the *previous* run's directory | Check for a `-2` suffix. Its absence on a second run over unchanged bytes is the fault. |

### Alerting rules
**None, and that is the accepted state.** Nothing fires. The two `Stop` hooks that warn
about uncommitted work select task files by `implementation-guide/*/[a-j]-*.md`, and
`cwf-checkpoint-commit` globs `<letter>-*.md`; a lens filename under `plan-reviews/` matches
neither. So the advisory step's most likely failure — written but never staged — produces no
warning at session stop.

That gap has a BACKLOG entry. Until it lands, the **post-write self-check is the only
control**, it is in-step, and it is advisory like everything around it.

## Maintenance Tasks

### Regular schedule

| When | Task |
|---|---|
| Every plan phase | The two-direction post-write self-check. Forward: every roster reviewer has a State, every pointer resolves. Reverse: every file in **this run's** directory is named by a pointer. |
| Every commit touching the five registered docs | Refresh the digest in the **same commit**. A deferred refresh defeats the check. |
| On any `validate` violation | Triage by class before acting — see § Troubleshooting. |
| Per task | Nothing scheduled. There is no cron, no sweep, no retention job. |

### Preventive maintenance

**Retention is deliberately unmanaged, and this is the open decision.** D6 asks whether
superseded run directories are retained indefinitely (a) or bounded (b). The shipped design
implements (a) — previous run directories are never deleted — **pending the owner's answer**.

The consequence is arithmetic, not risk: 5 files per lens set per run, ~53,781 bytes per
reviewed phase, ~161 KB per feature task at one run per phase, growing with each re-run.
Nothing prunes it. If that becomes a problem the answer is D6(b) plus a documented bound —
**not** an ad-hoc cleanup, which would delete the evidence AC3h exists to keep.

**Do not add a prune step.** v1 of this design had one, and the orphan class it existed to
manage was dissolved by scoping the directory to the run. Reintroducing a prune brings back
the failure it was written for: a reviewer that ran last time but not this time leaving a
stale file under a fresh State.

## Incident Response

### Common Issues

**1. `cwf-manage validate` reports `sha256` on one of the five registered docs**

Either the file was edited without a digest refresh, or it was modified outside the workflow.
Both look identical to the checker, and that is by design.

- **Diagnose first**: `git diff` the file. An intentional edit shows the change; tampering
  shows something nobody wrote.
- **If intentional**: `chmod u+w` → confirm the content → `sha256sum` → update that one entry
  → `fix-security` → `validate`.
- **Never** recompute the whole manifest, and never propose tooling that does. Turning a
  tampering signal into a one-button no-op is the failure mode this manifest exists to
  prevent. **The friction is the feature.**

**2. `cwf-manage validate` reports `permissions`**

Fix on sight: `cwf-manage fix-security`. It clamps to `actual & recorded` and never raises a
bit. Recorded modes are a **ceiling**, not a target — a file at `0400` against a recorded
`0444` is correctly converged, not drifted.

**Do not `chmod` up to satisfy a test.** If a test demands a mode the system cannot produce,
the test is wrong. See the TC-8 entry below.

**3. Every lens resolves `predecessor state unknown`**

Two very different causes:
- **Expected** — the predecessor phase predates this change, or its record is one of the
  superseded `*-review-reports.md` files. Those are orphaned evidence, deliberately not
  migrated, and correctly do not resolve.
- **A defect** — the predecessor *does* have a v3 run directory. Then check the `Run key:`
  line in its block. Missing or malformed, and 0f has no valid source: a 40-character
  revision fails the 12-character bound, and truncating it to 12 silently selects the
  **first, superseded** run.

**4. A preserved report contains absolute paths, or content nobody meant to publish**

Expected and accepted. Reviewers are instructed to give absolute paths, and bytes are copied
without being read — deliberately, because reading them is the cost the capture path exists
to avoid. Verbatim preservation is the integrity property.

**Do not edit a preserved report to fix it.** The Author Response block is where an author's
correction belongs. Amending a reviewer's bytes to correct the reviewer is the smoothing this
design forbids, and it destroys the one property the artefact has.

**5. `prove -r t/` is red on `t/cwf-manage-fix-security.t` TC-8**

Known, pre-existing, and **not** this task's. The test asserts a permissions floor against a
system that implements a ceiling.

- **Do not** `chmod` the five `.claude/agents/*.md` files to `0444` — git tracks only the
  exec bit, so any restrictive umask undoes it on the next checkout.
- **Do not** require a umask. Making the suite green by telling developers to loosen their
  environment fixes the symptom.
- **Do not** close it by recording it more precisely. It is closed by `prove -r t/` being
  green.
- **Open**: pass 1 recorded three failing files, pass 2 measured five. Measure the set before
  assuming the extent is static.

### Troubleshooting guide — triage by class

`validate` reports three classes and they need three different responses. Treating them as
one is how a real signal gets absorbed:

| Class | Response |
|---|---|
| `permissions` | Clamp. Fix on sight. Never raise. |
| `sha256` | **Stop and diagnose.** Never absorb, never batch-recompute. |
| `SectionRefs` | A citation no longer resolves. The remedy is a **return to the edit step** with the full cycle (`chmod u+w` → edit → re-derive that file's digest → `fix-security` → `validate`), not a local fix — correcting a citation is itself a content edit to a registered file. |

**Diagnostics for a missing report**: `.cwf/changeset-review-capture.log`, last few lines.
The hook writes one line per skipped, refused or failed capture, naming the cause. It is the
only record of why a capture did not happen — without it, a degraded run looks identical to a
quiet one.

### Escalation
Single-maintainer project; there is no rota and no on-call. "Escalation" here means: record
it in `BACKLOG.md` immediately rather than carrying it in a session. A finding deferred
because another task is in flight is a finding that evaporates.

## Performance Optimisation

### Where the cost actually is

Measured (TC13), not estimated:

| Cost | Figure | Owner |
|---|---|---|
| Output — preserved bytes | 53,781 per reviewed phase; ~161 KB per task | The deferred `plan-reviews/` changeset-exclusion entry |
| Standing — `plan-review.md` residency | +10,830 bytes (**+25.5%**), read every plan-review run | Accepted; argued in `g-` § TC13 |
| Standing — `cwf-agent-shared-rules.md` | +361 bytes, read by **all ten** reviewer agents per run | Accepted |

**v3 costs more than v2, not less** — 53,781 against 38,994. The per-lens shape was chosen
for retrievability, not size, and the v2 shape that was smaller delivered an empty section to
four of five lenses.

**The two costs have different owners and must not be collapsed.** Excluding preserved
reports from a changeset does nothing about the residency of two instruction files. Filing
both under the exclusion entry leaves the compounding half with no owner — a mistake made
once already in this task and corrected in review.

### Scaling
The only quantity that grows without bound is run directories under D6(a). See § Preventive
Maintenance. Everything else is per-task and constant.

**The optimisation to resist**: shrinking `plan-review.md`'s failure-branch prose to reclaim
the +25.5%. That text is guardrail — the two wrong run-key readings and why each fails, the
`EEXIST`-only rule, the allocation cap, the capture-unavailable hazard — and its whole value
is being resident at the moment the mistake is available to make. This task is the evidence:
the run-key defect survived four plan reviews *because* the contract stated the rule without
stating what breaks it.

## Documentation

### Runbooks
No separate runbook. The procedures live where they bind, which is the point of the design:

- **Write path**: `.cwf/docs/skills/plan-review.md` § 3 — allocation, copy, staging,
  self-check, and the failure branch for each.
- **Read path**: same file § 0f — construction, the run-key bound, the four dispositions.
- **Digest and permission cycle**: `.cwf/docs/conventions/hash-updates.md`.
- **Session boundaries**: `.cwf/docs/conventions/session-hygiene.md` — including the new
  bullet on preserving an unwritten plan-review record across compaction, which is the
  interim control for the advisory write.

A second copy in a runbook would be one more thing to drift. Three copies of the review
reading rules already exist and have already drifted; a BACKLOG entry covers consolidating
them.

### Knowledge base
- `.cwf/docs/glossary.md` — `preserved report` and `run key` are the two terms this task owns.
  A term used across documents without its own entry gets re-defined at each call site; that
  happened to `run key` inside this task and was caught in review.
- The preserved reports themselves are the knowledge base for *why* the plans say what they
  say — three shapes now coexist in this task's directory, deliberately, as evidence of the
  v1 → v2 → v3 progression.

## Success Criteria
- [x] Monitoring requirements recorded — as manual inspection, with the absence of telemetry stated rather than papered over
- [x] Alerting recorded — as **none**, with the pathspec gap that causes it named
- [x] Maintenance schedule defined, including what is deliberately unscheduled
- [x] Common issues documented with resolutions, and with the resolutions that must be refused
- [x] Troubleshooting triage by violation class
- [x] Cost recorded with figures and owners, not adjectives
- [x] Next steps suggested

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None. **D6 is open and is the owner's call** — whether superseded run
directories are retained (a, as shipped) or bounded (b). It affects retention only, not
correctness.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Forward-looking by nature — this phase records what maintenance *will* require, since the
change has not yet merged. Two things in it are already established rather than predicted:

- **The cost figures are measured**, not estimated (TC13).
- **The alerting gap is verified**, not assumed: the `Stop`-hook and `cwf-checkpoint-commit`
  pathspecs were read, and no lens filename matches any of them.

## Lessons Learned

**Writing the maintenance doc around what must be *refused* was the right frame.** Half the
value in § Common Issues is the prohibitions: never batch-recompute digests, never `chmod` up
to satisfy a test, never edit a preserved report to correct the reviewer, never add a prune
step. Each is the fix an agent or a hurried maintainer reaches for first, and each destroys
the property the mechanism exists to provide.

**"Do not add a prune step" needed its history attached.** Without the note that v1 had one
and that run-scoping dissolved the orphan class it managed, a future reader sees unbounded
growth and reintroduces exactly the failure the prune was written for.

**Alerting recorded as *none*, with the cause named, beats alerting left blank.** The
pathspec mismatch — `[a-j]-*.md` matching no lens filename — is a one-line fact that explains
why the most likely failure fires nothing, and it points at the BACKLOG entry that closes it.

**Cost figures need owners, not just values.** Filing standing cost under an entry that can
only act on output cost leaves the compounding half unowned. That mistake was made once in
this task and caught in review; recording the split here is what stops it recurring.
