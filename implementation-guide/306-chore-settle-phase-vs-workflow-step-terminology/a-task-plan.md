# Settle phase vs workflow step terminology - Plan
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Baseline Commit**: 8e4fbaac81a0683710c686a95af193da8611dbeb
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
CwF names one concept — a lettered a–j unit of a task (letter, file, skill) — with two
vocabularies, "phase" and "workflow step" / "wf step". Settle on the industry norm and make
the glossary, docs and code agree, before the next public release.

**Why (intent):** an adopter (or agent) meeting two names for one concept has to work out
that they are the same thing, and the inconsistency lands in every surface they read:
skills, docs, flags, config keys and output fields. SDLC literature (ISO/IEC 12207, IEEE,
ISTQB) calls the lifecycle's structural divisions **phases**; "workflow" names a sequence of
actions at any granularity. So **phase** for the unit, **workflow** for the sequence of
phases, "workflow step" retired as a name for the unit. The owner raised this to Very High:
finish before the next release.

**Explicit request:**
- Backlog item "Settle "phase" vs "workflow step" terminology on the industry norm
  (glossary, docs, code)" (UID `dicXNNS3FFCte1EPER0dyA`), its remaining scope 1–4:
  1. Glossary: the phase-*family* term.
  2. Installed docs, skills, agents, templates, top-level docs: prose to "phase" /
     "workflow", including the rubric's `## Step Semantics` and `## Always-Required Steps`
     headings and `workflow-overview.md`'s "Ten Workflow Steps".
  3. Code comments, messages and internal identifiers.
  4. Public surfaces: `--wf-step`, `--current-step`, `wf_step_config`, `workflow_step`, the
     `workflow-steps/` path.
- Owner decisions, 2026-11-12:
  - "keep the old names as aliases that warn" — "we need to keep the flags for the commands
    as an alias for the new correct commands".
  - "with the `workflow-steps/` dir, can we use a symlink here?" — yes: the directory is
    renamed and the old path kept as a symlink, with a validate check that the link exists
    and targets the renamed directory (validate is allowlist-based, so it would otherwise
    not see a retargeted link — and the files behind it bind agent behaviour).
- **Excluded (restated from the backlog item):** `implementation-guide/` task history is
  **not** rewritten (~5.7k historical mentions); it records what was said at the time.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The glossary names "phase" as canonical for the a–j unit, "workflow" for the sequence,
      and gives the phase-family concept a distinct name.
- [ ] A re-run of the Task 285 census (tracked files, word-bounded) finds "workflow step" /
      "wf step" only in deprecated-alias handling and `implementation-guide/` task history.
- [ ] Every caller that used an old public name — command flag, config key, output field,
      doc path — still works unchanged, and is told (plainly, once per invocation) which new
      name to use.
- [ ] Repointing or removing the old doc-path link makes `cwf-manage validate` fail.
- [ ] `prove -rQ t/` and `cwf-manage validate` green; hash entries refreshed for every
      edited recorded file.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: n/a · d Implementation plan: 1.5 h
- e Testing plan: 1 h · f Implementation: 5 h · g Testing: 1.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 11 h
**Complexity**: Medium — wide (≈80 files of prose, ≈360 identifier lines, 5 public surfaces)
but shallow; the compatibility shims and the link check are the only new behaviour.
**Dependencies**: none outside the repo.

## Major Milestones
1. **Vocabulary settled**: glossary entries final, including the phase-family term, and every
   new public name chosen.
2. **Public surfaces renamed with compatibility**: new names canonical, old names accepted
   with a deprecation warning, old doc path kept as a validated link.
3. **Prose and identifiers converted**: docs, skills, agents, templates, top-level docs, code
   comments, messages and internal identifiers.
4. **Gates green**: census re-run clean, tests and validate green, hashes refreshed.

## Risk Assessment
### High Priority Risks
- **Silent breakage of an adopter's setup**: an installed skill, hook, config file or
  external doc link still uses an old name after upgrade and stops working.
  - **Mitigation**: every old name stays accepted (owner decision); tests drive each old
    name and assert it still works and warns.
- **The old-path link becomes an injection surface**: files behind it instruct agents, and
  validate checks only recorded paths, so a retargeted link would go unseen.
  - **Mitigation**: the validate check is a requirement, not an option; it fails, it does
    not warn (integrity signal — surface, never smooth).

### Medium Priority Risks
- **Wide mechanical edit introduces a meaning change**: "step" also means a numbered
  procedure step ("Step 5: Read …") and "phase" already has other senses (rollout "Phase 1",
  phase family). A blanket replace corrupts these.
  - **Mitigation**: convert by sense, not by string; the census distinguishes the senses.
- **Hash and permission drift across many recorded files**: dozens of edits to files in
  `script-hashes.json`.
  - **Mitigation**: refresh each entry through the project's hash-update procedure; validate
    in g-.
- **Tests pin old strings** (`t/task-type-inference-rubric.t` pins rubric headings; others
  assert flag names and output fields).
  - **Mitigation**: update pins to the new names and add alias tests; never disable.

## Dependencies
- The project's hash-update procedure (`.cwf/docs/conventions/hash-updates.md`).
- `.claude/skills/` is write-denied to sandboxed Bash; skill edits go through the Edit tool.

## Constraints
- `implementation-guide/` task history is not rewritten (restated exclusion above).
- No old public name may stop working in this release.
- Perl core modules only; British spelling in prose.
- Deprecation messages are plain user-facing text (no CwF-internal jargon) and must not turn
  a successful run into an error exit.

## Open Decisions
- What is the new name for each public surface (`--wf-step`, `--current-step`,
  `wf_step_config`, `workflow_step`, `.cwf/docs/workflow/workflow-steps/`), and does the
  index file `.cwf/docs/workflow/workflow-steps.md` (linked as `#status-values` from many
  files) move too, and if so does it get a link as well?
- What is the phase-family term (`alignment-resolve`'s `plan` / `implementation-exec` /
  `testing-exec`; `plan` covers b–d)?
- `--phase` takes a letter in `workflow-manager gate` but a stem elsewhere: one value
  domain, or both documented?
- For the `workflow_step` output field: emit both keys for a release, or only the new key?
  (Readers parse it, so a rename without the old key breaks them.)
- How is a deprecated name reported (stream, once per invocation, wording), and is a removal
  release named in the warning?
- Rollout template "Phase 1: Limited Release": leave as a different sense, or rename to
  "stage"?
- How long do the aliases and the link live, and where is their removal recorded?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — ≈11 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — (1) prose conversion
      across docs/skills/templates, (2) internal identifiers and messages, (3) public-surface
      compatibility shims plus the validated link.
- [ ] **Risk**: Are there high-risk components that need isolation? Borderline — the link
      check is a security control, but small.
- [x] **Independence**: Can parts be worked on separately? Yes — the compatibility shims
      are separable from the prose sweep.

**Two signals triggered** (Complexity, Independence), so the guide recommends subtasks.
Counter-weight: the concerns share one vocabulary decision and one census gate, the
total is ≈11 h, and each subtask would add its own plan and review rounds.

**Owner decision (2026-11-12):** keep as one task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
