# Make the exec skills own report preservation - Maintenance
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Template Version**: 2.2
- **Review Anchor**: 0f1c6db559372857f36af610b02b96cdd01245ff

## Goal

Define what has to stay true for a reviewer's report to keep surviving the scratch
sweep, for the closure gate to keep telling a preserved round apart from a claimed one,
and for preserved reports to keep being withheld from the next round's reviewers — and
give the runbook for the failure modes this task actually produced.

## What Is Mechanically Enforced

| check | where | fires on | why |
|---|---|---|---|
| the run cannot be faked | `t/review-report-preserve.t` "the run is required and cannot be faked", "a marker with no rev cannot name a round" | a missing, malformed, task-mismatched or `rev`-less marker naming a round | The run key **is** the marker's identity. A helper that invents one on a bad marker would write a directory no gate can scope. |
| bytes survive exactly | same file, "byte-identical", "non-ASCII and invalid UTF-8 alike" | any transcoding, truncation or size drift between source and destination | Reports are evidence. A report that is *mostly* the reviewer's words is worse than an absent one. |
| never overwrite, but a re-run works | same file, "a same-run re-invocation reuses the directory", "a re-run after a staging failure re-stages", "a re-run AFTER the checkpoint commit still reports preserved", "a DIFFERENT occupant is still refused" | an identical occupant being refused; a different occupant being overwritten | These four pull against each other, and the last is the invariant. The third is the case that proved `git status --porcelain` is the wrong index oracle. |
| staging is verified, not assumed | same file, "staging is verified, not assumed", "a failed `git add` is stage-failed, not not-staged" | a `git add` failure read as success; a failure attributed to the wrong cause | An unstaged report is invisible to the gate, so an unverified stage is a silent stall. |
| partial rounds behave | same file, "preserve what can be, refuse the rest", "a report predating the run is not preserved" | one bad lens taking the good ones down with it | The first cut short-circuited and deleted good bytes. |
| one code path serves both families | same file, "one code path serves both families" | `plan` and `changeset` diverging | `@REVIEW_FAMILIES` is the single list; a second spelling is how the two drift. |
| the exec shape is vintage-scoped | `t/checkpoint-anchor.t` TC9b | a pre-cutover phase being required to corroborate | Files written before the step existed cannot have preserved anything. |
| a pointer must be **scoped**, not merely resolvable | TC9c | a `Report:` naming another task's preserved report | Resolvable-somewhere is not evidence about *this* round. |
| the cutover is overridable | TC9d | `workflow.closure.preserve-cutover-task` ceasing to be honoured | The lever is the whole mitigation for the number being CwF's own (see §1). |
| a check that could not run is not corroboration | TC9e | a failed `git ls-files` being read as "not tracked" | Fail-closed. The discriminator is `GIT_CEILING_DIRECTORIES`. |
| the built-in exclusion, with and without config | `t/security-review-changeset.t` TC-274, TC-274b | preserved reports reaching a reviewer; the prefix not following a configured `base-path` | Both directions, because a literal prefix would pass the first and fail the second silently. |
| digest + permission ceiling | `cwf-manage validate` | any edit to `review-report-preserve`, `Common.pm`, `SecurityReview.pm`, `TaskState.pm` or `security-review-changeset` without a same-commit hash refresh; any mode wider than `0500` | The helper writes into the repository and stages what it writes. |

## What Is Not Enforced, and Must Be Watched

### 1. The cutover is CwF's task number, and the gate fails **off**

`REVIEW_PRESERVE_CUTOVER => 274` is compared against the wf file's own task number, and
task numbering is per-project. A host adopting this version below its own task 274 reads
every phase as pre-cutover and runs with the gate disabled. **Nothing prints.** TC9d
proves the override is honoured; nothing proves an operator set it.

This is the one item on this page that is a **deployer action**, not merely a watch:
set `workflow.closure.preserve-cutover-task` at adoption. Filed **High** — the fix is a
CwF version stamped into the wf file at MAP launch, which is a format change.

### 2. `stage-unverified` and `not-staged` are unreachable from the test suite

Annotated in the test file with the levers tried. Every break that fails the `ls-files`
probe also fails the `add` (both 128); every break that spares one spares the other. So
two of thirteen causes ship with their *emission* proven by inspection only. If either
appears in the wild, the annotation names what was ruled out — start there rather than
re-deriving it.

### 3. The helper stages; nothing checks it stages **only** what it wrote

`git add` is called with an explicit path list, and the `ls-files` probe confirms those
paths are in the index. It does not confirm the index gained nothing else. In practice
the checkpoint commit that follows stages the wf file explicitly, so a stray addition
would land in a phase commit. Reviewed and accepted; named because the failure would look
like an unrelated file appearing in a checkpoint.

### 4. The single `git add` retry is calibrated for one environment

One retry, one second, gated on a stderr match with `LC_ALL=C` pinned. That is tuned for
a background git process holding `index.lock` briefly. It is **not** a general
concurrency strategy, and deliberately not: a sleep on every git call would make every
phase slower to buy nothing on the common path. A host that sees `stage-failed`
regularly has a different contention profile, and the answer is to look at what else is
holding the lock — not to raise the retry count.

### 5. Preserved reports accumulate with no retention policy

Nothing prunes `<base-path>/<task-dir>/{plan,changeset}-reviews/`. This task alone
committed 22 files. That is the intended behaviour — they are the evidence the gate
reads — but it is unbounded, and no one has yet had to live with a year of it.

### 6. The built-in exclusion protects the changeset, not the reviewer's reading

Preserved reports are withheld from the **diff**. Nothing stops a reviewer that has Read
and Grep from opening one directly, and the lens agents legitimately need those tools.
The exclusion is a scope control, not a sandbox; a reviewer that goes looking for a prior
round's verdict can find it.

### 7. The docs are now single-source, so an edit reaches two skills at once

§ "Preserving the reports" in `security-review.md` is pointed at by both exec `SKILL.md`
files. That is the point — the two hand-written copies it replaced had already drifted —
but it means a careless edit changes both exec phases simultaneously, and neither has a
test that reads the prose.

## Runbook

### Symptom: a phase reads **unreviewed** with reports plainly on disk
Diagnosis order: (a) is the `Report:` line standing alone and ending at the closing
backtick — a trailing parenthetical voids it silently; (b) does the `**State**:` line end
at the token — anything appended voids it; (c) is the report **tracked** at that path
(`git ls-files -z -- <path>`), not merely present; (d) does the path's run key belong to
*this* task (TC9c). All four failures read as less-reviewed than reality, which is the
safe direction and still wrong.

### Symptom: `destination-exists`
The re-run found **different** bytes at a path it was about to write. This is the
invariant working. Do not delete the occupant to clear it — compare the two first. The
usual cause is a re-run after the reports were regenerated, in which case the round
genuinely produced new evidence and needs a new run key, i.e. a new marker.

### Symptom: `stage-failed`
The reports are on disk and intact; only the index operation failed. Re-run the helper —
an identical occupant re-stages. If it recurs, find what holds `index.lock` (§4). **Do
not** delete the reports and start over; that trades good bytes for a tidier error.

### Symptom: `task-unresolved`
The helper could not resolve the task number under the task tree. Check
`directory-structure.base-path` — this cause fired on every round of a configured project
in an earlier draft, because the tree name was hardcoded twice in the file arguing
against hardcoding it.

### Symptom: `size-mismatch`
The only cause that unlinks, and the unlink is checked. A report failed its own integrity
assert between copy and verify. This is a defect or a filesystem problem, not
configuration — do not retry until the cause is known.

### Symptom: the changeset context block shows no `builtin-review` line
On a task tree that holds preserved reports, this means the derived prefix is not
matching and **reviewers are being handed prior rounds' verdicts as changeset content**.
Check `base-path`; the fallback is `implementation-guide`. A zero-count rule emits no
line by design (TC20), so absence on a tree with no reports yet is correct.

### Symptom: `validate` reports a violation on `review-report-preserve`
It behaves like every other recorded file: clamp a permission line with `cwf-manage
fix-security` on sight; surface a sha256 line and **never** re-record the digest to clear
it. Recorded at `0500`; nothing about it being new changes this.

## Scheduled Maintenance

### Immediately after merge, once
**Run one exec phase in a fresh session** and read the recorded `Report:` paths by hand
(`h-rollout.md` §2). Skills are session-cached, so nothing in the producing session proves
the skill text invokes the helper.

### At adoption, per project
**Set `workflow.closure.preserve-cutover-task`** (§1). This is the only item here that a
consumer must do rather than watch.

### The follow-ups this task deliberately left
- The CwF version stamp for the vintage discriminator (§1). **High** — a wf-file format
  addition; settle the migration story for files that lack the field rather than bolting
  it on.
- Three second spellings around the helper: a shared tracked-path predicate,
  `docs_artefact_path`, and `O_CREAT|O_EXCL` write-once by construction. **Medium** — the
  third would make "never overwrite" structural rather than checked.

### Periodic
- **Re-read the annotation on the two untested causes** (§2) when the staging path
  changes. A lever that does not exist today may exist after a refactor.
- **Watch the size of `*-reviews/`** (§5) as tasks accumulate. No action defined; the
  first person to want one should file it with numbers.
- Dead-code audit (`.cwf/docs/dead-code-audit.md`).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 274
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Maintenance surface documented. No automated monitoring applies — this is a
documentation-and-helper system with one maintainer and no runtime.

Twelve checks are mechanical, and the four that matter most are the ones holding
"never overwrite" and "a re-run works" together, because those two requirements pull
against each other and the first implementation satisfied neither. Seven routes are not
enforceable and are named with their in-task evidence. The one to carry forward is §1 —
the gate is correct, tested, overridable, and off by default on every host that is not
this one.

## Lessons Learned

- **A gate that fails off needs a louder default than a config key.** The override is a
  working lever and the right mitigation for this task, but it only helps an operator who
  already knows the hazard exists. Silence is the failure mode, and a lever does not
  break silence.
- **Two of thirteen causes being untestable is a fact to record, not a gap to paper
  over.** The draft that shipped an always-skipping test was strictly worse: it reported
  as coverage. An annotation naming the levers tried is the honest artefact and is also
  the more useful one when the cause fires.
- **Single-sourcing prose removes a drift risk and adds a blast radius.** Two copies had
  already diverged, so the change was right — but nothing tests prose, and now one edit
  reaches both exec phases.
