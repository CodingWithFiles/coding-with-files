# Define what belongs in a reviewer changeset - Maintenance
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1
- **Review Anchor**: f2b150e54f44cd4ab51bb6ebc3b3f6c7d7988780

## Goal
Record what this change needs from whoever maintains it: the one thing that degrades
silently, how to tell a degraded run from a healthy one, and the fixes that must be refused.

## Monitoring Requirements

**No telemetry, no service, no runtime.** As at Task 251, the template's uptime, CPU and
error-rate rows have no referent — CwF is instruction documents, helper scripts and a hash
manifest in a checkout. What follows is what a maintainer inspects, and when.

### The one thing to understand about this feature

**Every failure mode is silent, and all but one of them fails wide.** A reviewer given too
much context still reviews the real diff and still reports real findings. Nothing errors,
nothing warns, and no test in the suite fails. The feature simply stops working and looks
exactly like it working.

That is not a hypothetical. During implementation the first freshness-guard phrasing rejected
every carried-forward anchor, the window silently reverted to the task baseline on every
phase, and the first measurement came back **20.2% worse** than before the change. Nothing
caught it except deliberately measuring the window. Nothing would have.

So the maintenance posture is: **check on purpose, or do not expect to find out.**

### What degrades, and how it looks when it does

| Failure | How it presents | How to tell it apart from the healthy case |
|---|---|---|
| The anchor chain is dead | The `# window` record equals `**Baseline Commit**` on every phase | Compare the two. There is no other signal. On a first task after update this is *also* correct — see § Common Issues 1 |
| A too-new anchor was admitted | A wf file of this task lettered **at or after** the current step falls outside the window | The `# excluded` records will not name it; it is simply absent. This is the **narrowing** direction and the dangerous one |
| The anchor is stuck at one sha | Same `- **Review Anchor**:` in every later file | Usually correct — see § "Why the anchor freezes on an over-cap task" below. A defect only if the phases in between were fully reviewed |
| The context block was not emitted | `changeset-context: absent` from `security-review-classify` on a non-empty artefact | The block is **always** emitted on a successful run. `absent` means reviewers read a changeset with no record of what it left out |
| An exclusion rule was dropped | `# dropped-rule` record in the block | Expected for a malformed rule; a rule you wrote appearing there means it failed `$SAFE_RULE` |
| A stale config key | `warning: ... rename it to 'security.review.exclude-paths.cap'` | The deprecated alias working as designed. Migrate the key; do not silence the warning |

### Alerting rules

**None, and that is the accepted state.** Nothing in this feature raises an alarm on its own,
because its failure modes are all "produced a correct answer from a wider window than
necessary". The nearest thing to an alarm is the `# anchor` record's note field —
`anchor-too-new`, `anchor-not-a-checkpoint`, `anchor-unreadable` — which is written into the
artefact and read by nobody unless someone opens it.

That is a real gap and it is stated rather than papered over. There is no cheap fix: a
warning on every fallback would fire on every task's first phase, where the fallback is
correct.

## Maintenance Tasks

### Regular schedule

| When | Task |
|---|---|
| First two tasks after this merges | Compare the `# window` record against `**Baseline Commit**` **deliberately**, on each reviewed phase. This is the only check that distinguishes "working" from "silently doing nothing" |
| Every reviewed phase | Confirm `changeset-context: present` in the classifier output. It is one line and it is already printed |
| Every commit touching a registered script or doc | Refresh the digest in the **same commit** |
| On any `validate` violation | Triage by class before acting — § Troubleshooting |
| Per task | Nothing scheduled. No cron, no sweep, no retention job — this feature stores nothing |

### Why the anchor freezes on an over-cap task, and why that is not a bug

`review_complete` returns false when a phase records `## Changeset Review — Code (Deferred)`,
because that section says in terms that the code was **not reviewed**. The anchor therefore
does not advance past that phase, and every later window still contains it.

This is correct — you cannot narrow past work nobody looked at — and it is also
**self-perpetuating**: an over-cap phase keeps its own content in the next phase's window,
which makes the next phase more likely to go over cap. The reduction is weakest on exactly
the tasks that need it most.

This task is the worked example: `f-` deferred, so the `f-` checkpoint carried `f2b150e`
forward rather than advancing, and `g-`, `h-` and `i-` all still anchor there. The mechanism
fired unprompted on its own author, which is the strongest evidence it works and the clearest
statement of its limit.

**Do not fix this by making a deferred review count as complete.** That is the smoothing:
the code genuinely was not reviewed, and advancing the anchor would drop unreviewed code out
of every later window while the record claims coverage. The `High` BACKLOG entry weighing four
options is the right place for this, and none of the four is "call deferred complete".

### A second, benign freeze

`h-`, `i-` and `j-` run no reviewer MAP, so their files carry no review sections at all.
`review_complete` finds no record shape and returns 0, so the anchor never advances through
the post-exec phases either. This is harmless — no reviewer runs after `g-` — but it means
the recorded anchor at `j-` is not the anchor a hypothetical later reviewer would want.
Recorded here so it is not mistaken for the over-cap freeze above, which has a different
cause and a different remedy.

### Preventive maintenance

Nothing accumulates. This feature writes one line per task file and one block per changeset
artefact; the artefacts are scratch files and are swept with the scratch directory. There is
no retention question and no prune step to add.

## Incident Response

### Common Issues

**1. The window equals the task baseline on every phase**

Two very different causes:
- **Expected** — the task's earlier phases predate this change and recorded no anchor, so the
  fallback chain lands on `**Baseline Commit**`. Every task in flight at merge time looks
  like this, and so does the first phase of every task forever.
- **A defect** — the earlier phases *did* record anchors and the guard is rejecting them.
  Read the `# anchor` record's note: `anchor-too-new` and `anchor-not-a-checkpoint` say which
  half of the two-part guard fired. This is the failure that shipped-and-was-caught during
  implementation.

**2. `changeset-context: absent` on a non-empty artefact**

Reviewers were handed a changeset with no disclosure of what it excluded. Per
`security-review.md` § "When the block is absent", obtain that another way or record it as
unobtained — **never read it as a clean review.** Check the helper's exit code and stderr
first; a block-less artefact usually means the helper did not complete.

**3. A wf file of the current phase is missing from the window**

The floor was breached, or a too-new anchor was admitted. The `--wf-step` file and
`cwf-project.json` are **never excludable** — that is enforced by set membership over git's
per-rule output, specifically because exclude magic beats a positive pathspec and a rule can
otherwise silently win. If either is absent from the window, that enforcement has broken and
it is a rollback trigger.

**4. `cwf-manage validate` reports `sha256`**

Either the file was edited without a digest refresh, or it was modified outside the workflow.
Both look identical to the checker, and that is by design.
- **Diagnose first**: `git diff` the file. An intentional edit shows the change; tampering
  shows something nobody wrote.
- **If intentional**: `chmod u+w` → confirm the content → `sha256sum` → update that one entry
  → `fix-security` → `validate`.
- **Never** recompute the whole manifest, and never propose tooling that does. **The friction
  is the feature.**

**5. `cwf-manage validate` reports `permissions`**

Fix on sight: `cwf-manage fix-security`. It clamps to `actual & recorded` and never raises a
bit. Recorded modes are a **ceiling**, not a target — `0400` against a recorded `0444` is
correctly converged, not drifted. Do not `chmod` up to satisfy a test.

**6. `t/backlog-roundtrip-live.t` fails `byte-identical round-trip`**

Not this feature, but this task hit it and the diagnosis is non-obvious. Someone added a
BACKLOG entry whose body uses a `### Subsection` heading followed by a blank line;
`CWF::Backlog::serialize_tree` emits subsections without that blank, so the live file stopped
round-tripping. Delete the blank line after each such heading. A `Medium` BACKLOG entry covers
making `backlog-manager add` canonicalise or refuse instead of accepting and failing later.

### Troubleshooting guide — triage by class

`validate` reports three classes needing three different responses. Treating them as one is
how a real signal gets absorbed:

| Class | Response |
|---|---|
| `permissions` | Clamp. Fix on sight. Never raise. |
| `sha256` | **Stop and diagnose.** Never absorb, never batch-recompute. |
| `SectionRefs` | A citation no longer resolves. The remedy is a **return to the edit step** with the full cycle (`chmod u+w` → edit → re-derive that file's digest → `fix-security` → `validate`) — correcting a citation is itself a content edit to a registered file. |

### Escalation
Single-maintainer project; no rota, no on-call. "Escalation" means record it in `BACKLOG.md`
immediately rather than carrying it in a session. A finding deferred because another task is
in flight is a finding that evaporates.

## Performance Optimisation

### Where the cost actually is

Measured, not estimated. Benefit is the D7 measurement on this task; standing cost is the
whole-file delta of the instruction documents against the baseline commit:

| | Figure |
|---|---|
| Window, before | 559,527 bytes / 7,783 lines / 51 files |
| Window, after | 319,589 bytes / 5,824 lines / 30 files |
| **Benefit** | **−239,938 bytes, −42.9%** |
| Standing — `security-review.md` | +8,690 bytes, fetched once per phase by the orchestrator |
| Standing — `cwf-agent-shared-rules.md` | +1,645 bytes, read by **every** reviewer agent |
| Standing — `plan-review.md` | +964 bytes, plan phases only |
| **Standing per 5-reviewer exec MAP** | 8,690 + (1,645 × 5) = **16,915 bytes** |
| **Ratio** | **≈ 14.2 : 1 in favour** |

**These figures differ slightly from `g-` § D7, and the reason matters.** `g-` measured the
*sections fetched* and did so before this task's later edits landed, giving 16,429 and 14.6:1.
The table above measures whole files at the final tree. Both are honest; neither is a
correction of the other. Quote whichever you can reproduce, and say which one you used.

**The bytes-per-token constant of 3.6 used in the token framing at `g-` is an assumption, not
a measurement.** It was labelled as such there and is labelled as such here. Do not promote it
to a measured figure by repetition.

### Scaling
Nothing here grows without bound. The window shrinks with the anchor and the anchor advances
with reviewed phases; a task with more phases gets more reduction, not less. The one
counter-scaling case is the over-cap freeze in § Maintenance Tasks — larger tasks get less
benefit, which is backwards, and is the open `High` entry.

### The optimisation to resist

**Shrinking `security-review.md` § "The anchor" to reclaim the +8,690.** Four lines of that
section are the freshness guard stated as a table:

```
format:      \A[0-9a-f]{40}\z
ancestry:    git merge-base --is-ancestor <sha> HEAD
not too new: <sha> touches NO wf file of this task lettered at or after <step>
is a ckpt:   <sha> touches AT LEAST ONE wf file lettered strictly earlier
```

The last two lines are the whole feature's correctness. The first phrasing of the guard was
wrong in a way that disabled the feature; the corrected phrasing was **fail-open** and two
independent reviewers caught it. Both defects were in the *statement* of the rule, not the
code. Compressing that statement to save bytes is compressing the thing that was twice wrong.

## Documentation

### Runbooks
No separate runbook. The procedures live where they bind:

- **The contract**: `.cwf/docs/skills/security-review.md` §§ "The rule", "The anchor",
  "Exclusions", "The changeset context block", "When the block is absent". This is the
  normative surface and it carries the corrected two-part guard.
- **The write path**: `cwf-checkpoint-commit` — records the anchor into the *next* phase's
  file after committing, because a commit cannot contain its own sha.
- **The read path**: `security-review-changeset` — the three-step fallback chain, each step
  strictly wider than the last.
- **Digest and permission cycle**: `.cwf/docs/conventions/hash-updates.md`.

A second copy in a runbook would be one more thing to drift.

### Knowledge base
- `.cwf/docs/glossary.md` — `changeset context` is the term this task owns. The rename from
  `changeset reduction` was made because the block describes *what the window is*, not *how
  much was removed*, and the old name kept inviting the wrong reading.
- **Four checkpointed files still state superseded content**: `c-` § D1.5 and `e-` TC13 carry
  the first guard phrasing; `e-` NFT1 and `d-` § "Validation criteria" carry the withdrawn
  shrink criterion. The normative surface is correct. Whether to write back into the
  checkpointed record is an open owner decision, carried from `g-` § Status.

## Success Criteria
- [x] Monitoring recorded as manual inspection, with the absence of telemetry stated rather than papered over
- [x] Alerting recorded as **none**, with the reason it cannot cheaply be otherwise
- [x] The one check that distinguishes working from silently-not-working named and scheduled
- [x] Both anchor-freeze cases documented and distinguished from each other
- [x] Common issues documented with resolutions, and with the resolutions that must be refused
- [x] Cost recorded with figures, and with the reason two honest measurements disagree
- [x] Next steps suggested

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None. Two owner decisions remain open and are recorded above rather than
resolved: the self-perpetuating over-cap freeze (`High` BACKLOG entry, four options), and
whether the four stale checkpointed files are written back.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Forward-looking by nature — the change has not merged, so this records what maintenance
*will* require. Three things in it are established rather than predicted:

- **The over-cap freeze is observed, not theorised.** It fired on this task: `f-` deferred,
  the checkpoint carried `f2b150e` forward, and `g-`/`h-`/`i-` all still anchor there.
- **The post-exec freeze is verified**, by reading `review_complete` — no review shape in a
  file means no advance, and `h-`/`i-`/`j-` have no review sections.
- **The cost figures are measured** at the final tree, and the discrepancy with `g-`'s
  section-scoped figures is explained rather than reconciled away.

## Lessons Learned

**A feature whose only failure mode is "quietly does nothing" needs a scheduled deliberate
check, not an alert.** Everything here fails wide. Nothing errors. The maintenance schedule
therefore opens with "compare two numbers on purpose for the first two tasks", because there
is no passive signal and pretending otherwise would be worse than admitting it.

**The mechanism demonstrating its own limit is worth more than a section describing it.** The
over-cap freeze fired on its own author's changeset, unprompted. That single observation
states the feature's central weakness more convincingly than any prose about it, and it is
why the § is written around the example rather than the rule.

**Two honest measurements disagreeing is a fact to record, not a discrepancy to resolve.**
`g-` measured fetched sections mid-task; this phase measured whole files at the final tree.
Silently replacing one with the other would have made the record look cleaner and been
exactly the lossy restatement this task filed a backlog entry about.

**Name the optimisation someone will reach for, and say what it costs.** The +8,690 bytes in
`security-review.md` is the obvious thing to trim. Four of those lines are the guard that was
wrong twice — both times in the statement, not the code. Saying so here is cheaper than
discovering it a third time.
