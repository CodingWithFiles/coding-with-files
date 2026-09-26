# Conventions, terminology and system metaphors - Plan
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Baseline Commit**: f607a103f0da2a5891e163122453229812567b1f
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Give CwF a durable, discoverable home for four classes of shared understanding —
**conventions, terminology, abstractions, and system metaphors** — covering both CwF's
own and the structure a using project needs for theirs, and make the misalignment review
check plans and changesets against them.

**Why (intent):** Two independent problems share one cause.

*Soundness.* `cwf-misalignment-reviewer-changeset.md:27` instructs the reviewer to
"Grep the codebase for existing libraries, modules, utilities, conventions, and
abstractions". A keyword search of a diff can only find conventions the diff *mentions*.
It is structurally blind to violations of **omission** — a git call missing `-z`, a Perl
file missing `use utf8;`, a scratch path not derived per `tmp-paths.md`, an executable
chmod'd above its recorded ceiling. Each is a documented CwF convention; none has a
keyword in the diff when it is broken. `cwf-plan-reviewer-misalignment.md:30-37` is
weaker still — it asks whether conventions were followed while naming no source at all.
A reviewer that can enumerate the applicable conventions can check each; a reviewer that
greps cannot.

*Rediscovery.* The same corpus is re-derived by search in task after task. Task 236's
F14 measured 435 distinct paths read across more than one session and 2,509
repeat-session events, with doc reads 99.4% multi-session. Recording knowledge is not
the gap — CwF already has three stores (the conventions tree, `glossary.md`,
retrospectives) — the gap is that none is reliably *read*, and one class (abstractions)
and one class (system metaphors) have no home at all.

**Explicit request:** verbatim from the owner —
- "create a feature task to implement conventions, terminology, abstractions, and system
  metaphors (don't truncate it to 'metaphor' as it won't make sense to most people)"
- "both the CwF internal ones and the structure for the ones that users use"
- "we need to make sure that the 'misalignment' sub-agent checks any plan / exec against
  these docs"

**Scope boundary set by the owner:** "after we get that task done we can re-visit the
token efficiency items that will correctly use the new docs efficiently." Token
efficiency is therefore a *downstream consumer* of this task, not a goal of it. This
task must not absorb the promotion/prefix work from the Task 236 backlog. It should,
however, leave the artefacts shaped so that work is possible.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Surfaced to owner (decision, not resolved here):** the `task-workflow create` helper
caps descriptions at 50 characters; the four-way phrasing is 66. The directory and branch
slug therefore read "Conventions, terminology and system metaphors" and **omit
"abstractions"**. Scope is unchanged and all four classes are carried above, but the
title under-reports the deliverables. Owner to confirm the title stands or direct a
rename before exec.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A reader can enumerate every applicable convention, term, abstraction, and system
      metaphor for this repo without searching the codebase for them.
- [ ] The misalignment review reports divergence by citing a specific recorded
      convention or abstraction, and detects at least one violation-by-omission that a
      keyword search of the changeset would not surface.
- [ ] A project using CwF has a documented place to record its own four classes, and
      content placed there survives a CwF update.
- [ ] A reader can state, from the recorded system metaphors alone, what a task inherits
      from its parent and what it publishes back.
- [ ] The existing conventions tree and `glossary.md` remain the single source for what
      they already cover — no content is duplicated into a second location.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: Medium
**Dependencies**:
- Task 236 findings (F14 rediscovery data, the conventions/glossary inventory) — complete
- `cwf-manage update` file-handling semantics — **unverified**, see Open Decisions
- Fresh session required for any live reviewer verification (agent definitions are
  session-cached)

## Major Milestones
1. **Locations decided**: each of the four classes has an agreed home for CwF's own
   content and an agreed structure for a using project's, including update-safety.
2. **CwF's own content recorded**: abstractions and the system metaphor(s) written down;
   conventions and terminology made enumerable rather than only findable.
3. **Reviewers consume it**: the misalignment reviewers audit plans and changesets
   against the recorded set instead of grepping for it.
4. **Update-safety demonstrated**: user-authored content in the user-facing structure
   survives an update.

## Risk Assessment
### High Priority Risks
- **Risk 1 — a fourth write-only store.** CwF already has three knowledge stores that
  are written reliably and read unreliably (`glossary.md` does not appear in F14's
  most-read set; retrospectives cost 16.3% of task tokens with no defined reader).
  Adding a registry nothing consumes reproduces the exact failure this task exists to
  fix.
  - **Mitigation**: the misalignment reviewer is the forcing function — the consumer
    ships in the same task as the artefact, and criterion 2 is stated as a detection
    outcome, not as "the doc exists".
- **Risk 2 — user-authored content destroyed by update.** If the shipped
  `.cwf/docs/conventions/` tree is the only convention location, a project recording its
  own conventions there may have them overwritten by `cwf-manage update`. Silent loss of
  a user's own documentation is worse than having no location.
  - **Mitigation**: resolve the update-semantics open decision *before* designing the
    user-facing structure; treat a destructive outcome as a blocker, not a caveat.

### Medium Priority Risks
- **Risk 3 — scope creep into token efficiency.** The originating conversation was about
  token cost, and the promotion/prefix work is adjacent and tempting.
  - **Mitigation**: the owner's boundary is recorded in the Goal; the token-efficiency
    items stay in the Task 236 backlog and are revisited after this task.
- **Risk 4 — session-cached agent definitions misread as defects.** Edits to
  `.claude/agents/*.md` do not take effect in the session that makes them.
  - **Mitigation**: `e-testing-plan.md` must require a fresh session for any live
    reviewer-behaviour check; stale cached behaviour is not evidence.
- **Risk 5 — the enumerable set drifts from the corpus.** Any summary of eleven
  convention files will fall out of step with them as files are added or renamed.
  - **Mitigation**: design must state how drift is detected; an unchecked summary is a
    liability, and `design-alignment.md` already governs rename audits.

## Dependencies
- **External**: none.
- **Team**: none — single maintainer.
- **Technical**: `cwf-manage update` behaviour toward files under `.cwf/docs/`; the
  existing audience split between `docs/conventions/` (CwF development only) and
  `.cwf/docs/conventions/` (shipped and binding on all users); `design-alignment.md`
  naming rules; `cross-doc-references.md` reference rules.
- **Depends on this**: the Task 236 token-efficiency backlog items, which the owner has
  deferred until this task completes.

## Constraints
- The audience split in `CLAUDE.md` ("place it by who must follow it") is established and
  binding — the user-facing structure must fit it rather than replace it.
- Perl helpers, if any are added, are core-modules-only and must carry `use utf8;`.
- Files recorded in `.cwf/security/script-hashes.json` require a same-task, same-commit
  hash refresh.
- Whatever is produced must be readable by a subagent under its existing tool grant
  (`Read, Grep, Glob, LSP`) — the changeset misalignment reviewer has no Bash.
- Existing installs must be able to take this change via update without manual migration.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where do **abstractions** live — extend `glossary.md` (which today holds naming
  vocabulary only: 13 entries, `archaeological main`, `slug`, `wf`, …), or a separate
  artefact?
- Where do **system metaphors** live, given there is currently exactly one, and the
  project's own Rule of Three argues against a directory for a single instance?
- Is the enumerable set a single combined artefact across all four classes, or one per
  class?
- What carries the set to the reviewers — `cwf-agent-shared-rules.md` (already read in
  69 of 122 sessions and already referencing two conventions by path), each agent body
  directly, or a helper script?
- Do all ten reviewers receive the set, or only the two misalignment reviewers? The
  others need to *follow* conventions; only misalignment needs to *audit* against them.
- Where does a using project record its own four classes such that `cwf-manage update`
  cannot overwrite it — and **what does `update` currently do** to files under
  `.cwf/docs/`? (Unverified; must be established before the user-facing structure is
  designed.)
- Is "system metaphors" the right user-facing term for a CwF user who has not read Beck,
  or does the artefact need a plainer name with the XP term as a subheading?
- How is drift between the enumerable set and the underlying corpus detected — a helper,
  a review step, or accepted as manual?
- Does the misalignment reviewer's instruction change from "grep for conventions" to
  "consult the set, then grep for usage", or does grep remain as a fallback for
  conventions the set has not yet absorbed?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — **No.** Estimated 2-3 days, no step exceeding a week.
- [ ] **People**: Does this need >2 people? — **No.** Single maintainer.
- [x] **Complexity**: Does this involve 3+ distinct concerns? — **Yes.** Documentation
      structure and content; reviewer agent definitions and their instructions;
      install/update file-handling safety for user-authored content.
- [ ] **Risk**: High-risk components needing isolation? — **No.** Risk 2 is real but is
      resolved by answering a question, not by isolating a component.
- [x] **Independence**: Can parts be worked on separately? — **Yes.** Authoring the
      content and wiring the reviewers to consume it have a one-way dependency
      (reviewers need the shape, not the content) and could proceed in parallel.

**Result: 2 signals triggered — the guide's threshold for strongly recommending
subtasks.** Recorded honestly and raised to the owner rather than resolved here. The
counter-argument from `decomposition-guide.md` "When NOT to Decompose" is that the parts
are tightly coupled through a single unresolved decision — the shape of the enumerable
set determines both what gets authored and what the reviewers consume — so splitting now
would fix that interface before it is designed. Owner decides before exec; requirements
and design can proceed either way.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 237
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. Nine open decisions were all resolved in `c`. Two items
raised here for the owner were **not** answered before exec and are carried into `j`
unresolved: the title omitting "abstractions", and the decomposition recommendation
(2 of 5 signals triggered — the task proceeded undecomposed on `a`'s own
counter-argument rather than on an owner decision).

## Lessons Learned
- Recording the owner's scope boundary verbatim in the Goal worked. The token-efficiency
  work stayed in the Task 236 backlog through five planning phases and two exec phases.
- Risk 1's mitigation — ship the consumer with the artefact, and state the criterion as a
  detection outcome rather than "the doc exists" — is the reason this is not a fourth
  write-only store. Worth reusing verbatim for any future knowledge-capture task.
- A decision "surfaced to the owner" needs a mechanism that blocks on the answer. Two were
  surfaced here and neither was answered; nothing enforced it.
