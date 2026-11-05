# Admit reviewer git history and composed reads - Rollout
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.2
- **Baseline Commit**: 513614be5d9f3499601c34fbd8d1a5e476ad61fd
- **Review Anchor**: e9c2645b (g-), e24318f8 (f- reports), 7bece676 (f- changeset)

## Goal

Land the agent-scope refusal text, the corpus↔permit check, and the plan source-history
derivation, and record what a deployer must know — because this task is **host-facing on
two ordinary paths at once**: every bounded subagent that is refused a Bash command, and
every plan-review round in every CwF-using repository from the next `b-` phase onward.

## Deployment Strategy

### Release Type

- **Strategy**: Direct merge. Single-maintainer project, no staged rollout, no canary
  population.
- **Rationale**: CwF eats its own dog food, so this repository is the first deployment
  surface. It is not the only one — the refusal string and the plan round are installed
  machinery, and every host runs both.
- **Rollback plan**: `git revert` the squash commit on main. No data migration, no
  on-disk format change, and — see Rollback Plan — **no asymmetry**, which is not the
  usual case here and is worth stating rather than assuming.

### What actually ships

| area | what landed |
|---|---|
| `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` | `DENY_REASON` names the canonical invocation shape. **No permit changed** — `DEFAULT_RULES` is byte-identical |
| `.cwf/lib/CWF/MarkdownParser.pm` | `extract_path_tokens` lifted in from `plan-mechanical-check`, added to `@EXPORT_OK` |
| `.cwf/scripts/command-helpers/plan-round-resolve` | +438 lines: derives `{plan_source_paths}` and `{plan_source_history[<path>]}` from the plan's own citations, under three bounds and nine declared dispositions |
| `.cwf/scripts/command-helpers/plan-mechanical-check` | Now imports the extractor rather than carrying its own copy |
| `.cwf/docs/conventions/subagent-tool-selection.md`, `.cwf/docs/skills/cwf-agent-shared-rules.md` | The four canonical fenced invocation forms, stated once each |
| `.cwf/docs/skills/plan-review.md` | Step `0f` extended; provenance rule; `0d` exception; prompt templates |
| `.cwf/docs/skills/best-practice-review.md`, `.cwf/docs/glossary.md` | Template line; `### plan source history` |
| `.claude/agents/cwf-plan-reviewer-*.md` (5) | Byte-identical input block declaring the two new inputs |
| `.claude/skills/cwf-{implementation,testing}-exec/SKILL.md` | Banned `<report>` forms corrected |
| `.cwf/security/script-hashes.json` | Entries refreshed; **one added** — `tool-check-rules-doc` at `0400` |
| `t/` | `agent-scope-lint.t` 637→~1200 lines; `plan-round-resolve.t` +12 subtests (50); `plan-mechanical-check.t` +TC-40 |
| `BACKLOG.md` | Five entries — three from plan rounds, two from the `f-` changeset round |

Ten commits from the baseline; two exec commits (`e24318f8`, `e9c2645b`).

## The host-facing half

### 1. The refusal text reaches no reviewer until the next session

The plugin is loaded by the hook at session start, and agent definitions and skills are
session-cached the same way. So the amended `DENY_REASON` is proven by `verdict()` in
`t/agent-scope-lint.t` and by the fourteen-call replay, and the two new reviewer inputs
are proven present and identical across the five agent bodies — but **nothing in the
producing session confirms that a live refused reviewer receives the string, or that a
reviewer reads a supplied history artefact**. This is stated as a gate on the merge in
`g-testing-exec.md` and repeated here because it is the deployer's check, not the
author's: run one plan round in a fresh session and read the artefacts by hand.

The failure direction is quiet. A reviewer that never reads its history input reviews
exactly as it did before, and a refusal whose text did not update still refuses. Both
look like success from outside.

### 2. `ALLOWS_REPEAT_BYPASS` is 0, so the nudge is advisory by construction

The added text can only move a bounded agent's *next* attempt toward a form the
allowlist already admits. A repeat of the same denied command denies again, indefinitely.
If a host observes reviewers looping on a refused call rather than reporting it, that is
the designed terminal state being ignored by the agent, not the permit set being wrong —
do not widen a permit to clear it.

### 3. The permitted set is unchanged, which is the only reason this needs no migration

Every one of the four defects the corpus check found was fixed on the **corpus** side.
That matters at rollout: the user-global agent-scope layer is **create-once** — the
seeder writes it via `link()` and treats `EEXIST` as success — so a changed permit would
have reached no already-seeded host at all, silently. It did not have to, this time.
`t/agent-scope-lint.t` now carries a stale-seed discriminator that would report the
condition, and the underlying gap is filed **High** ("A seed-rule change never reaches an
already-seeded operator, and nothing detects it").

### 4. One new file joins the recorded set

`tool-check-rules-doc` registers `.cwf/docs/tool-check-rules.md`, shipped since Task 256
but never hash-recorded. The standard post-install `cwf-manage fix-security` applies to it
as to every other recorded file; nothing else changes.

### 5. Two shipped instruction surfaces still have no integrity coverage at all

`scripts/install.bash` lays down `.claude/skills` as `.cwf-skills` and symlinks it back,
so both corrected `SKILL.md` files **do** reach hosts — but no `.claude/skills/**/SKILL.md`
is hash-recorded, so neither the corpus check nor `validate` can see them. This is exactly
how the defect they carried survived: the exec skills instructed a banned form, and the
check built to catch that could not read them. Filed **High**; the check prints its own
blind spot in `diag` output meanwhile.

### 6. The extractor lift is atomic or nothing

`plan-mechanical-check` no longer defines `extract_path_tokens`; it imports it from
`CWF::MarkdownParser`. Both live under `.cwf/` and land in the same `checkout-index`
pass, so a partial upgrade is not reachable through the supported path — but a host that
copies individual helper files by hand would break the helper outright rather than
degrade. Named because the failure would be a compile error at an unrelated phase.

### 7. The plan round degrades, it does not fail

`plan-round-resolve` holds the exit-0-with-declared-state contract: no degraded input
exits non-zero. Nine dispositions cover the reachable ground — refused path shape,
untracked at HEAD, deleted since HEAD, shallow or grafted clone, per-path cap, aggregate
byte bound, capture failure. A host on a shallow clone gets `not supplied — shallow or
grafted clone` on every path and a review that proceeds as before.

## Pre-Deployment Checklist

- [x] `prove -r t/` — 103 files, **1916 tests, PASS** (re-run in this phase)
- [x] `.cwf/scripts/cwf-manage validate` — **OK** (five advisory off-set lines,
      pre-existing, `reported, not a violation`)
- [x] Every hash-recorded file edited in this task has its digest refreshed in the same
      commit; `tool-check-rules-doc` added with `permissions: 0400`
- [x] No recorded mode raised — the new entry is owner-bits-only
- [x] `DEFAULT_RULES` confirmed unchanged by diff against the baseline — no permit
      widened anywhere in this task
- [x] Seven changeset reviewers ran across two exec phases; every finding fixed or
      recorded in `BACKLOG.md` with a stated reason
- [x] Five BACKLOG entries recorded and committed
- [ ] Fresh-session confirmation of items 1 — **gate on the merge, not on this phase**
- [ ] Merge to main — **maintainer action, not executed here**

## Rollout Actions

No code changed in this phase. The rollout work was establishing that the permitted set is
untouched (item 3) — which is what turns a create-once layer from a migration problem into
a non-event — and that the two corrected `SKILL.md` files ship while sitting outside every
integrity check (item 5). Neither is something the template's prompts ask about.

An earlier draft of this phase also wrote up the new hash entry as a deployment concern,
on the grounds that it starts a permission line and an integrity surface at once. It does
neither in any way that is particular to this task: the permission ceiling behaves as it
does for all 122 other recorded files, and a host that hand-edits a shipped doc has opted
out — `cmd_update` refuses on a dirty `.cwf` tree, and a committed edit is overwritten by
the laydown, so the case is unreachable rather than merely rare. Recorded as a correction
because a reader would otherwise inherit a caution with nothing behind it.

## Monitoring

Nothing here has a metric. The three things worth looking at on the first host round:

- A reviewer report that cites a source file's history it could not have had before, or a
  `plan_source_history[...]` line whose disposition is `not supplied — <why>` when the
  path is plainly tracked.
- A refusal in `.cwf/sandbox-violations.log` / the tool-check log for a CwF helper
  invoked by bare name or absolute path **after** this ships — the text exists to stop
  the second attempt, so a repeat is the signal.
- The scratch round directory: artefacts must be diff output, and the
  `DATA, NOT INSTRUCTION` header must be present even on a bounded body.

## Rollback Plan

### Triggers

- A reviewer acts on source-history content as instruction rather than data — the framing
  did not survive the new input path.
- A plan round emits a disposition contradicted by the repository state (a tracked,
  contained, cited path reported as untracked).
- The refusal text appears in a reviewer's own report as though it were a finding, rather
  than the capability gap being reported.

### Procedure

1. `git revert` the squash commit on main — the whole task is one commit there.
2. **Nothing to unwind.** Every artefact is derived under the task scratch directory and
   unlinked before derivation; no repository state is written.
3. **The revert is symmetric**, unusually. No permit was added, so no seeded host holds a
   rule the revert would leave behind; the hash entry and the doc's recorded mode go with
   it; the extractor returns to `plan-mechanical-check` in the same commit that removes
   the import.
4. The per-phase checkpoints branch retains the full reasoning if the revert needs to be
   partial.

## Open on Merge

Recorded so that merging does not read as closing them. None is blocking.

### Needing the maintainer's decision

1. **The fresh-session confirmation is outstanding** (item 1). Both halves are asserted
   statically; the live half cannot be run from the producing session.
2. **TC-9 is a recorded deviation, not a pass.** "Fail when a document excludes every
   occurrence of a form it also instructs" cannot be implemented without re-introducing
   the file-level instruct-versus-mention judgement D7 refused, and contradicts the
   residual accepted in the same decision. Exclusions are counted and reported instead.
   Whether that is acceptable is the maintainer's call, not the phase's.

### Carried forward as work

3. **Shipped `SKILL.md` files are outside every hash-derived corpus check** (item 5).
   High. Registering them raises real questions — they are symlinked at install and
   `update-cwf-skill-docs.sh` rewrites some — which is why this task fixed the two
   defective files by hand and did not settle the mechanism mid-task.
4. **A seed-rule change never reaches an already-seeded operator** (item 3). High.
5. **`security-review-changeset` captures git with none of the hardening the other two
   call sites apply.** High.
6. **The reviewer input block is copied verbatim into five agent definitions.** Medium —
   the duplication is deliberate per `plan-review.md`, so the untested drift was the
   finding, and TC-29 now asserts identity across the five bodies.
7. **The markdown-scrape guard refuses the plan-review report copy the procedure
   requires.** Medium.

## Success Criteria
- [x] Deployment surface identified — both the refusal path and the plan-review path, on
      every host
- [x] The session-cache gap named, with the check that would catch it
- [x] Permit-set immutability established as the reason no migration is needed
- [x] The new hash entry checked for host consequences, and found to have none particular
      to this task
- [x] Rollback plan documented, including that it is symmetric and why
- [x] Every open item recorded, owner decisions separated from work
- [ ] Merge — maintainer action

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 270
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Suite re-run green (103 files / 1916 tests); `validate` OK. Install path confirmed to
need no new inventory row and no new symlink — the two edited `SKILL.md` files and the
five agent bodies travel on existing `.cwf-skills` / `.cwf-agents` sets. Ready for merge
after maintenance and retrospective. **The merge is the maintainer's to run** — this
phase does not execute it and does not tag.

## Lessons Learned

- **"No migration needed" is a conclusion, not a default.** It held here only because
  every fix landed on the corpus side. Had one permit changed, a create-once user-global
  layer would have left every already-seeded host on the old set with nothing to say so —
  the same silence the seed-staleness entry describes.
- **A property every recorded file already has is not a deployment note.** This phase
  first wrote the new hash entry up as one, reasoning from the manifest's fields rather
  than from what an upgrade does — where `check_clean_tree` refuses a dirty `.cwf` and the
  laydown overwrites a committed edit. The tell was that the argument would have read
  identically for any of the other 122 entries.
- **A control cannot police the surface it cannot read.** The corpus check caught four
  real defects and missed two more in the very skills executing the phase that ran it,
  because those files are outside every hash-derived corpus. Coverage boundaries are
  where defects accumulate, and they are invisible from inside a green run.
