# Admit reviewer git history and composed reads - Plan
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Baseline Commit**: 513614be5d9f3499601c34fbd8d1a5e476ad61fd
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Close the two measured gaps between what CwF's own instructions tell a bounded
reviewer to run and what `agent-scope` actually admits: the instructed read/size
commands whose *form* defeats an existing permit (Issue A), and the reviewer's
need for change history, for which no tool substitute exists (Issue B).

**Why (intent):** A bounded reviewer that is denied every command it is instructed
to run reviews the state rather than the delta, and produces weaker findings. The
Task 256 live run made **14 Bash calls, 0 permitted**, and *zero of the 14 were
commands a reviewer had no business running* — every one had a legitimate review
purpose. The permitted set is defined as mirroring the commands CwF's own
instructions tell bounded subagents to run; today it does not.

**Explicit request:** Backlog entry, verbatim: "agent-scope denies reviewers two
commands they are instructed to run, and git history with no substitute" —
created as a **feature** task at the owner's instruction, with the backlog entry's
own binding constraint that **Issue A and Issue B are addressed in one task**.
The owner has additionally asked that all applicable plan phases (a–e) be
completed before any execution phase begins.

## Success Criteria
- [ ] Every read/size command that CwF's shipped instruction corpus tells a
      bounded reviewer to run is admitted **in the forms that corpus actually
      uses** — conformance measured against the corpus, not against a hand-picked
      list of shapes.
- [ ] A bounded plan reviewer can obtain the change history for a source path it
      needs to review, by a route whose behaviour is **not steerable by
      configuration under the control of the repository being reviewed**.
- [ ] Re-running the Task 256 fourteen-call classification against the delivered
      system shows: every call that had a legitimate purpose **and** no tool
      substitute is served; every call with a tool substitute (the nine `grep`,
      the one `sed -n` line range) remains denied.
- [ ] No route this task adds admits a shell-composed command, and no permit it
      adds admits an option-bearing invocation.
- [ ] The four artefacts carrying the superseded margin claim state the measured
      margin — **one** demonstrated allowlist-width miss of 14 — or are confirmed
      already corrected.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: High
**Dependencies**: Task 269 (shipped — supplied the intrinsic plan-history half and
answered the config-exec question by measurement); Task 257 (re-measurement through
`verdict()`)

## Major Milestones
1. **Issue A closed**: the instructed read/size commands are admitted in the forms
   the corpus uses, with the `wc` capability settled at an argued width.
2. **Issue B route chosen and built**: a history route for reviewers that survives
   a hostile-clone configuration, or a reasoned refusal to add one.
3. **Instruction side aligned**: the `cd … &&` compound case fixed where it is
   actually fixable — in the instruction — with the corpus and the permitted set
   agreeing on one form per command.
4. **Record corrected**: the four artefacts carrying "unquantified margin" / "4 of
   14" restate the measured "1 of 14", and the backlog entry is retired.

## Risk Assessment
### High Priority Risks
- **A history route inherits the reviewed repository's exec configuration.**
  Measured in Task 269: `diff.<d>.command`, `diff.<d>.textconv`,
  `filter.<f>.clean/smudge`, `core.fsmonitor` and `core.attributesFile` execute
  programs with **no command-line option involved**, so option-freedom buys
  nothing. `filter.<f>.clean` is the worst: it is applied to the working-tree side
  before comparison and was measured **failing silently in the direction that
  reads clean** — a genuinely changed file vanished from `--name-only` while the
  file on disk contained `EXFILTRATE-SECRETS`.
  - **Mitigation**: treat the Task 269 findings as settled input, not something to
    re-derive. Any route adopted must control the environment it runs `git` in
    rather than rely on flags; if no such route is affordable, choose the
    request-route or refuse the capability and say so explicitly.
- **Widening a pattern re-admits an arbitrary option space.** `ARG` refuses a
  leading `-` structurally, which is what makes a permit option-free by
  construction. Any "allow the useful flags" widening has to spell each flag into
  the pattern; there is no general form that does not undo that property.
  - **Mitigation**: enumerate flags explicitly; treat "allow any flag" as
    out of bounds, and state the resulting width in the design.

### Medium Priority Risks
- **Scope drift into the shell-composition pre-filter.** Twelve of the fourteen
  calls were refused at the pre-filter, *before* any permit was consulted
  (`AgentScope.pm:711-721`). **No permit can be written that admits a composed
  command** — this is a stated property of the design
  (`.cwf/docs/conventions/subagent-tool-selection.md:69-76`,
  `.cwf/docs/glossary.md` § "bounded agent"), not a discovery. Redesigning it is
  **not** in this task.
  - **Mitigation**: hold the boundary explicitly in requirements; the only move
    this task makes on composition is fixing the *instruction* so `cd` is
    unnecessary.
- **The instruction fix does not stick.** Agent definitions are session-cached, so
  a corrected instruction is not live in the session that edits it, and a reviewer
  may keep composing regardless.
  - **Mitigation**: verify in a fresh session; prefer a change that is detectable
    (corpus grep) over one that relies on the model complying.
- **Carrying the superseded margin forward.** Three separate figures are in
  circulation — "unquantified", "4 of 14", "1 of 14". Only the last is measured.
  - **Mitigation**: correct the four named artefacts as a milestone, not as a
    footnote.

## Dependencies
- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` — the permit table, the `ARG`/`ARGS`
  token classes, `shell_composition()`, and the gate ordering in `verdict()`.
- The shipped instruction corpus that defines the permitted set:
  `.cwf/docs/conventions/subagent-tool-selection.md`,
  `.cwf/docs/skills/cwf-agent-shared-rules.md`, `.claude/agents/cwf-plan-reviewer-*.md`.
- Task 269 evidence: `c-design-plan.md` D4/D5 and `t/plan-round-resolve.t`
  (the `filter.<x>.clean`, global-`core.attributesFile` and off-repo-guard cases) —
  the config-exec question is **answered**; do not re-litigate it.
- Task 257 evidence: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`.
- Any new or changed file under `.cwf/` must be recorded in
  `.cwf/security/script-hashes.json`.

## Constraints
- **No permit can admit a shell-composed command.** Composition is refused at a
  pre-filter that runs before the allowlist; pattern work cannot reach it.
- **`ARG` refuses a leading `-`.** Permits are option-free by construction; every
  admitted flag must be spelled out.
- **The permitted set mirrors the instruction corpus.** A form the corpus uses is
  in scope; a form it does not use is not justified by convenience alone.
- Perl core modules only; POSIX-only; recorded permissions are a ceiling.
- The backlog entry binds Issues A and B to a single task.

## Open Decisions
- **How wide is the `wc` permit?** The owner has ruled that reviewers should be
  allowed to use `wc`; the width is unsettled. Currently `wc -l ARGS`. Do `-w`,
  `-c`, `-m` and bare `wc` get spelled in, or is `-l` the whole need?
- **How is the `cwf-markdown-reader` path-shape mismatch closed?** Two instructed
  shapes go unmatched — the **absolute** path form used live, and the **bare
  name** form the corpus mostly uses (`subagent-tool-selection.md:114,147`,
  `cwf-agent-shared-rules.md:76`), against a permit requiring a repo-relative path.
  Widen the pattern to admit both, or make the cwd guarantee real — noting it
  demonstrably did not hold for the live run?
- **Which shape serves the history need?** A standing `git diff` permit, a
  CwF-owned helper that pins the environment it shells `git` in, or a
  **request route** where a reviewer asks the orchestrator for history over a
  named path and `git` stays out of the permitted set entirely. Task 269's
  re-measurement strengthened the request route: the intrinsic plan-history half
  is now closed by construction, so a permit would serve only the *incidental*
  source case.
- **Is the `cd … &&` instruction fix in this task's scope, or a separate corpus
  pass?** It is not a `wc` question and not an anchoring question; the only cheap
  answer is the instruction.
- **Where does the record correction land** — in this task's rollout phase, or as
  its own housekeeping change? Four artefacts are affected (Task 256 `h-rollout.md`,
  `j-retrospective.md`, its CHANGELOG entry, and this backlog entry).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, 2-3 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — yes: allowlist width, a history route, and the instruction corpus.
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — yes: the history route carries the hostile-clone config-exec risk; Issue A carries none.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — technically yes, but see below.

**Two signals triggered, and decomposition is nonetheless declined.** The backlog
entry binds Issues A and B to one task deliberately: the shared deliverable is a
*single* re-classification of the same fourteen calls, and splitting it produces
two partial re-measurements that neither half can complete. Surfaced here as the
owner's call rather than resolved silently — say the word and this becomes 270.1
(Issue A + instructions) and 270.2 (Issue B).

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All five success criteria met, in 1 day against a 2–3 day estimate. Both bound issues
delivered in one task, as the backlog entry required, and the shared deliverable — the
single re-classification of the same fourteen calls — is now an **assertion** rather than
a record: 0 allowed, 14 denied, 12 refused at the composition pre-filter.

Criterion 3 is met exactly as written, and the shape of that is worth stating: the
fourteen-call replay is **unchanged**, because the one demonstrated width miss was the
absolute helper path and the owner **refused to admit it**. The calls with tool
substitutes stay denied; the two that wanted source history with no substitute are served
by a supplied input rather than by a permit. Criterion 5 needed no edit — three artefacts
were confirmed corrected in `d-`, the fourth (`BACKLOG.md`) in `f-`.

Decomposition was declined and stayed declined; the reason held.

## Lessons Learned

- **Measuring before planning is where the estimate went.** The largest planned component
  — a history route that survives a hostile clone — became a +438-line extension once
  `b-` established that `plan-round-resolve` already implemented the whole hardening
  contract. The estimate was made against a build that did not need building.
- **The owner's decision to refuse a capability improved the design.** Withdrawing the
  absolute-path permit removed a generator, a project-local layer interaction, a
  deny-write rule and a staleness detector, and forced the self-correcting text into
  `DENY_REASON` — which is the only place a refused call would ever have seen it.
- **A declined decomposition is cheap to revisit and was not revisited.** Two signals
  triggered; the binding argument was that splitting produces two partial re-measurements
  neither half can complete. That remained true through every phase.
