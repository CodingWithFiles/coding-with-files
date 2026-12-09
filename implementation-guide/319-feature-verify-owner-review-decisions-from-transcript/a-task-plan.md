# Verify owner review decisions from transcript - Plan
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Baseline Commit**: 8eeff521637d14ea6ffcff51152bf328e1fd45af
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Verify owner review decisions from transcript

**Why (intent):** an owner's review decision (re-review, waive, or any other choice the
workflow reserves for the owner) is meant to be the owner's act. Today that rests on the
recorder's permission prompt, and in auto mode the classifier can approve that prompt
silently (Task 303.4 found the same gap). So the model writes a scratch script and the
owner copy-pastes `! sh <path>` to run it. That is slow, and on mobile copy-paste breaks
easily. The owner already answers these choices in the question dialog, and the session
transcript records the answer. Checking the transcript proves the owner chose, with no
copy-paste.
**Explicit request:** "can't we get the re-review check to check the claude code json logs
to confirm that it was in fact the user who selected the re-review / waive / etc and not the
model itself that selected that option"; "if the user types in a 'free text' answer then it
shouldn't count as a 'defined' answer, so at that point we **might** need to fallback to a
script or other handling"; "we should still support the option of a user only script
'override' to record a verified response".
<!-- Useful? and Existing code touched: see `planning.md`, "Objectives prompt".
     Leave the Explicit request line as written; answer each item below it. -->
**Useful?** Yes. Each owner decision now costs a write-and-paste round trip, and on mobile
it often fails. The alternative is to keep that cost, or to trust the classifier's silent
approval, which makes the owner gate decorative. Cost of the feature: a dependency on an
undocumented harness file format, which must fail closed when it changes.
- "check the claude code json logs to confirm … the user who selected": the core
  deliverable. It removes the paste in the common case.
- "free text … shouldn't count as a 'defined' answer … fallback": cheap, and needed. An
  "Other" answer is not one of the offered options, so it must not record one.
- "user only script 'override' to record a verified response": keeps a path for when the
  transcript cannot prove the choice (free text, unreadable transcript, a cloud session),
  and for the owner acting at will.
**Existing code touched:** `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`
(`--waive|--re-review --round`, plus whichever other routes are in scope), the skills that
put the choice to the owner (`cwf-requirements-plan`, `cwf-design-plan`,
`cwf-implementation-plan`, `cwf-implementation-exec`, `cwf-testing-exec`), and
`.cwf/docs/skills/plan-review.md`, `checkpoint-commit.md` and `security-review.md` (the
"binding detects" section). Possibly `cwf-record-finding-resolution` and
`cwf-claude-settings-merge` (allow/deny seeding), depending on scope.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] When the owner picks an offered option in the question dialog, the owner decision is
  recorded with no copy-paste or command typed by the owner.
- [ ] A decision is recorded only when the session's own transcript shows the owner chose
  that exact offered option, for that task, phase and round. The model choosing,
  pre-filling the answer, replaying an earlier answer, or a forged or missing transcript
  record all leave nothing recorded and say why.
- [ ] A free-text ("Other") answer records no decision. The owner is told the fallback.
- [ ] The owner can still record a decision through an owner-only override that the model
  cannot complete on its own, and the record says which path verified it.
- [ ] A change in the transcript's format makes verification refuse rather than pass.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1.5 h · h Rollout: 0.25 h
- i Maintenance: 0.25 h · j Retrospective: 0.5 h · **Total**: 10 h
**Complexity**: Medium
**Dependencies**: Claude Code session transcript (JSONL) format; the session id exposed to
Bash (`CLAUDE_CODE_SESSION_ID`); the existing round records the recorder binds to.

## Major Milestones
1. **Feasibility confirmed**: whether the harness honours a model-supplied answer, and
   what the transcript records when it does, are established by experiment.
2. **Verified decision recording**: an owner choice in the dialog records with transcript
   evidence; free text and every forgery case refuse.
3. **Override path**: the owner-only path records a decision the model cannot complete.
4. **Skills updated**: every skill that puts a reserved choice to the owner uses the
   dialog path, falling back to the override.

## Risk Assessment
### High Priority Risks
- **Model-supplied answers**: the question tool accepts an `answers` input. If the harness
  returns those without asking, the transcript would show a "selection" the owner never
  made.
  - **Mitigation**: test it in requirements. Verification checks the matching question
    call's input and refuses any that carried answers, whatever the experiment shows.
- **Model-written transcript**: if the model can write to the transcript file, any check
  of it is theatre. Bash is sandbox-blocked there; Edit/Write go through a permission
  prompt that the classifier could approve.
  - **Mitigation**: decide in design whether to seed a deny rule for that path, and state
    the residual risk as the security review's "binding detects" section does.
- **Undocumented format**: the harness can change the transcript layout in any release.
  - **Mitigation**: fail closed to the override. A test pins the fields relied on.

### Medium Priority Risks
- **Replay or mis-binding**: a stale answer (earlier round, other task) satisfies a new
  decision.
  - **Mitigation**: bind the question to task, phase and round, and require it to match.
- **Transcript not present**: cloud and other sessions with no local transcript, or the
  session id missing.
  - **Mitigation**: refuse with a message naming the override.

## Dependencies
- Owner availability to answer the feasibility experiment's dialog in requirements.
- Builds on Task 302.4's per-round owner records and Task 303.4's transcript finding.

## Constraints
- Perl core modules only (JSON::PP available).
- Single developer, local sessions (CwF scope); no multi-writer handling.
- Never smooth a security signal: an unverifiable choice is refused, never assumed.

## Open Decisions
- Scope: which owner-reserved choices are covered? Only `--waive`/`--re-review --round`,
  or also halt/defer/clear, finding resolutions, privacy-ask judgements, and the
  round-limit choices in b/c/d?
- Where does verification run: inside the recorder, a separate verifier the recorder
  calls, or at checkpoint/closure time?
- How is a question bound to its decision (task/phase/round in the question text, the
  option label, or both), and how strict is the match?
- What evidence does the record keep (session id, tool-use id, a digest of the answer
  line) so it remains auditable after the transcript is gone?
- What makes the override owner-only: a TTY guard (like `approve-phase-set`), a
  `user_*` permission-decision source, a deny rule, or a combination?
- Does an Edit/Write deny rule for the transcript directory get seeded?
- Does the recorder stay a permission prompt once transcript verification exists, or
  join the allowlist?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about 10 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. One concern (proving an
  owner choice) with a fallback; skill text follows from it.
- [x] **Risk**: Are there high-risk components that need isolation? Yes, forgery of the
  evidence. Isolated as milestone 1 rather than a subtask.
- [ ] **Independence**: Can parts be worked on separately? Not usefully. The override and
  the verifier share the record format.

One signal: no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All three milestones met: feasibility proven by experiment, verified dialog decisions recording (live in f-), and the owner route kept for what the transcript cannot prove.

## Lessons Learned
Proving the harness behaviour by experiment first (what the transcript records for an answer, a timeout, free text) settled the feasibility question before any design.
