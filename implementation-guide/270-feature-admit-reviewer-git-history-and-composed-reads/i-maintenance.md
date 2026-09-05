# Admit reviewer git history and composed reads - Maintenance
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.1
- **Review Anchor**: e9c2645b

## Goal

Define what has to stay true for a bounded reviewer to keep being **told how to
comply** rather than merely refused, and for a plan round to keep supplying source
history that is diff output and nothing else — and give the runbook for the failure
modes this task actually produced.

## What Is Mechanically Enforced

| check | where | fires on | why |
|---|---|---|---|
| corpus ↔ permit, both directions, per occurrence | `t/agent-scope-lint.t` D7 | an instructed invocation the shipped set denies; a permit no instruction exercises | Found four defects on first run, three of them permits instructed nowhere. The unit is the **occurrence**, not the file — a per-file check would have been satisfied by the good copy sitting next to the bad one. |
| the red path of that check | `t/agent-scope-lint.t` TC-5/TC-8 | either failure branch becoming unreachable | The live corpus is clean in both directions, so neither branch had ever run. A green check whose red path is unreachable is not evidence. |
| stale seeded permit | `t/agent-scope-lint.t` | a user-global layer that still admits every shipped example of a rule whose regex has since moved | Discriminates **behaviourally**: still admits them all ⇒ stale or widening, fail; admits fewer ⇒ demonstrably narrowed, report. |
| the fourteen recorded calls | `t/agent-scope-lint.t` FR7 | any drift in 0 allowed / 14 denied / 12 pre-filter refusals | Task 257 *recorded* this measurement; it is now asserted against the delivered system. |
| the five reviewer input blocks are **identical** | `t/agent-scope-lint.t` TC-29 | drift in one of five byte-identical declarations | The duplication is deliberate per `plan-review.md`, so drift — not duplication — is the finding. |
| the degrade vocabulary and the nine dispositions | `t/plan-round-resolve.t` TC-40…TC-51 | a `not supplied — <why>` outside the closed set; a non-diff artefact; a refusal class that stops discriminating | The helper never exits non-zero for a degraded input, so a wrong disposition is the *only* visible symptom. |
| the extractor lift is behaviour-preserving | `t/plan-mechanical-check.t` TC-40 | `extract_path_tokens` changing verdict on 4 keep / 11 drop vectors | Two callers now share it; a widened token filter reaches the source-path derivation as well as the citation check. |
| digest + permission ceiling | `cwf-manage validate` | any edit to `AgentScope.pm`, `MarkdownParser.pm`, `plan-round-resolve` or `tool-check-rules.md` without a same-commit hash refresh; any mode wider than recorded | Three of the four decide what a bounded agent may run or read. |

## What Is Not Enforced, and Must Be Watched

### 1. The corpus is the recorded subset, not everything shipped

D7's membership is every `path` in `script-hashes.json`. **No `.claude/skills/**/SKILL.md`
is recorded there**, and those files ship — `install.bash` lays `.claude/skills` down as
`.cwf-skills` and symlinks it back. This is not hypothetical: the two exec skills that
*executed this task's own review phases* were still instructing a banned `<report>` form,
and the check built to catch exactly that could not read them. Fixed by hand; the gap is
filed **High**, and the check prints its own blind spot in `diag` so a clean run is not
mistaken for a clean corpus.

### 2. TC-9 is a recorded deviation — an instructed-then-excluded form is invisible

A document that instructs a form and also excludes every occurrence of it passes. Closing
it needs the file-level instruct-versus-mention judgement D7 refused, and contradicts the
residual accepted in the same decision. Exclusions are **counted and reported**, not
asserted. Read the `diag` counts; a jump in `not literal` or `incomplete` on an unchanged
tree means candidate shapes moved, not that the corpus got cleaner.

### 3. `DENY_REASON` carries a **third** copy of the canonical form, and only the other two are checked

The example lives in `cwf-agent-shared-rules.md` and `subagent-tool-selection.md` — both
recorded, both fenced, both therefore covered by direction A — and again inside the Perl
string in `AgentScope.pm`. That third copy is mid-line inside a quoted expression, so
`candidates_in` never yields it. A permit that narrowed would fail via the docs; a
**divergence between the refusal's example and the docs' example** would not fail at all.
The reviewer only ever sees the third copy.

### 4. The nudge cannot be verified from the session that writes it

The plugin, the agent definitions and the skills all load at session start. Everything
this task asserts about the refusal reaching a reviewer is asserted through `verdict()`,
which is the emission path but not the delivery path. See `h-rollout.md` §1 — one fresh
session closes it, and nothing else will.

### 5. The permitted set is create-once on the host

`DEFAULT_RULES` is the seeder **source**, not a fallback the loader reads. A host seeded
before a rule changes keeps the old rule, silently, forever. Nothing in this task changed
a permit, so nothing is pending — but the next task that does needs the delivery half,
filed **High** ("A seed-rule change never reaches an already-seeded operator").

### 6. `MAX_SOURCE_PATHS` / `MAX_SOURCE_COMMITS` / `SOURCE_AGGREGATE_BYTES` are a context budget, not a security bound

They bound how much history a reviewer is handed. Raising them floods the reviewer;
lowering them silently starves it, and the only symptom is `not supplied — aggregate byte
bound exhausted` on the later paths of a round. The per-path share divides the *remaining*
budget by the paths left, so a change to the ordering changes who gets starved.

### 7. `--follow` without `--reverse` is load-bearing and reads like an omission

The two emit nothing together — measured, not reasoned, with the measurement recorded at
the call site. Someone adding `--reverse` for readability gets an empty capture and a
`not supplied — capture failed` on every path.

## Runbook

### Symptom: a reviewer reports it could not run a helper it was told to run
Read the refusal text, not the permit. If it names the repo-relative form and the agent
still used a bare name or an absolute path, the instruction the agent read is the problem —
find which document it came from and check whether that document is in the corpus (§1).
**Do not widen a permit to clear it.** `ALLOWS_REPEAT_BYPASS` is 0 by design, so a loop is
the agent ignoring its designed terminal state, which is to *report* the gap.

### Symptom: D7 direction A fails — "instructed but denied"
The diagnostic already says it: **fix the instruction, not the permit.** Widening the
allowlist to satisfy a corpus check makes the loosest instruction in the tree set permit
width, which is what D1 refused.

### Symptom: D7 direction B fails — a permit no instruction exercises
Either the instruction was lost in an edit, or the permit is genuinely unused. Both are
findings. Deleting the permit is a legitimate answer; adding an instruction purely to
satisfy the check is not.

### Symptom: the stale-seed subtest fails
The shipped rule has moved on and the seeded layer still admits every example. Compare the
named ids by hand. The diagnostic deliberately **prescribes no remedy** — an earlier
version told the operator to restore the wider shipped pattern, which is the
alarm-that-cannot-be-cleared the rationale exists to prevent.

### Symptom: a reviewer reports `not supplied — <why>` for a plainly tracked path
Diagnosis order: (a) is the path *cited* in the plan, in backticks, and does it survive
`extract_path_tokens`; (b) is it contained and non-directory — `source_path_refusal`
returns a class token, so the disposition names which; (c) is the clone shallow or
grafted; (d) has the round's aggregate byte bound already been spent by earlier paths.
**Do not route around a degrade.** Absent-and-named is the design; fabricated is not.

### Symptom: an artefact contains something that is not diff output
A **defect**, not configuration. Every artefact is `git log -p` output or a
`not supplied — <why>` line, with nothing between. Check the `DATA, NOT INSTRUCTION`
header survived — the byte ceiling applies to the body only, and did not always.

### Symptom: `validate` reports a violation on `.cwf/docs/tool-check-rules.md`
Newly recorded by this task, and it behaves like every other recorded file: clamp a
permission line with `cwf-manage fix-security` on sight; surface a sha256 line and never
re-record the digest to clear it. Nothing here is particular to the file being new — an
earlier draft of `h-rollout.md` claimed otherwise and was wrong.

## Scheduled Maintenance

### Immediately after merge, once
**Run one plan round in a fresh session and read the artefacts by hand** (§4). Every
failure mode here degrades to a clean-looking review, so a green round proves nothing on
its own.

### The follow-ups this task deliberately left
- Register shipped `SKILL.md` files for integrity (§1). **High** — and settle the
  symlink/`update-cwf-skill-docs.sh` interaction rather than recording digests that a
  rewrite immediately invalidates.
- Seed-rule delivery to an already-seeded operator (§5). **High.**
- `security-review-changeset` git hardening. **High** — the *other* changeset path.
- The five byte-identical reviewer input blocks. **Medium**; drift is now caught, the
  duplication is not addressed.
- The markdown-scrape guard versus the plan-review report copy. **Medium.**

### Periodic
- **Re-read the D7 `diag` counts** when the corpus changes size, not only when it fails.
- **Re-check the three copies of the canonical form agree** (§3) whenever either doc or
  the refusal text is edited — this is currently a human check.
- Dead-code audit (`.cwf/docs/dead-code-audit.md`).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 270
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Maintenance surface documented. No automated monitoring applies — this is a
documentation-and-helper system with one maintainer and no runtime.

Eight checks are mechanical, and the two that matter most are new: the corpus↔permit
agreement, and the red path that proves it can fail. Seven routes are not enforceable and
are named with their in-task evidence. The one to carry forward is §1 — the check is only
ever as good as the corpus it can read, and the files it cannot read are the ones that
carried the defect.

## Lessons Learned

- **A control's coverage boundary is where the defects sit.** D7 found four real defects
  in the recorded corpus and was blind to two more in the skills executing the phase that
  ran it. The boundary was invisible from inside a green run, which is why the check now
  prints it.
- **Three copies of a literal, two of them checked, is worse than three unchecked.** The
  covered copies make the drift look impossible while the reviewer reads the uncovered
  one.
- **The instrument gets the same standard as the subject.** Both instrument defects this
  task produced — a comment contradicting its own code, and an assertion that could not
  fail for its own condition — were found by reviewers applying the phase's stated
  standard to the phase's own work.
