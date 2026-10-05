# free text quoting and backlog manager roundtrip - Plan
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Baseline Commit**: b11b04194bed9f3ad3c7a868050f8a9da27b9e13
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Clear two pre-release brown-paper-bag defects in the shipped surface, in one task:

1. **Free-text quoting.** Shipped skill/doc command templates put free text (task titles,
   summaries, why-messages, descriptions) into shell strings where backticks, `$(...)` or
   apostrophes are executed or mangled, and `cwf-backlog-manager` credits its safety to a
   mechanism the Bash tool does not have.
2. **backlog-manager round-trip.** `backlog-manager` accepts and validates a `BACKLOG.md` that
   its own round-trip test rejects, and `normalise --dry-run` reports changes on a file that
   round-trips byte-identically, contradicting its documented idempotence.

**Why (intent):** a release is imminent. Both defects are hit in normal adopter use: every
retrospective/squash commit and every backlog edit. Following CwF's own documentation must not
execute text or produce a file CwF's own checks disagree about.

**Explicit request:** "create a task to fix 5. and 6. in the same task", where 5 and 6 are:
- 5: "Documented helper invocations interpolate free text into double quotes, and the stated
  mitigation names a mechanism the Bash tool does not have", with "Pass free-text descriptions
  by file, not on the command line" folded in.
- 6: "backlog-manager add accepts a body that breaks the live round-trip test", with
  "backlog-manager validate passes on a BACKLOG.md that fails the round-trip test" folded in.

## Source Backlog Entries
- `BACKLOG.md` "Documented helper invocations interpolate free text into double quotes, …"
  (High, bugfix, Task 259)
- `BACKLOG.md` "Pass free-text descriptions by file, not on the command line" (Medium, Task 282)
- `BACKLOG.md` "backlog-manager add accepts a body that breaks the live round-trip test" (High,
  Task 252)
- `BACKLOG.md` "backlog-manager validate passes on a BACKLOG.md that fails the round-trip test"
  (High, Task 265)
- Related, same root cause: "t/backlog-roundtrip-live.t CHANGELOG round-trip fails" (Medium,
  Task 239/247). Its reframed question (blank line after a `###` heading is an unenforced
  constraint) is this task's defect 2. Whether to retire it here is open (see Open Decisions).

State at the baseline (measured 2026-10-05):
- `retrospective-extras.md:89,166` and `checkpoint-commit.md:175` still template
  `git commit -m "…{free text}…"`.
- `cwf-backlog-manager/SKILL.md:20,88` still state "list-form arguments (separate Bash array
  elements)".
- `checkpoint-commit.md:13` and `cwf-new-task`/`cwf-new-subtask` already single-quote, but the
  model still escapes apostrophes by hand.
- `backlog-manager normalise --dry-run` on the live `BACKLOG.md` reports "would normalise 336
  entries (747061 -> 743938 bytes)". `t/backlog-roundtrip-live.t` passes on the same file.

## Success Criteria
- [ ] Following any shipped CwF command template with free text that contains backticks,
      `$(...)`, `$var` and one or more apostrophes records that text byte-for-byte, and nothing
      is executed. Covers task description, checkpoint why-message, retrospective and squash
      commit messages, and backlog titles and bodies.
- [ ] No shipped skill or doc attributes argument safety to a mechanism the Bash tool lacks.
      The stated rule is the property that actually provides the safety.
- [ ] A backlog entry added through `backlog-manager` can never leave `BACKLOG.md` failing
      `t/backlog-roundtrip-live.t`. Either the entry lands canonical, or `add` refuses it and
      names the offending line.
- [ ] `backlog-manager validate` fails on any `BACKLOG.md`/`CHANGELOG.md` that does not
      round-trip byte-identically, and passes on one that does.
- [ ] `normalise --dry-run` and the round-trip test agree on what canonical means. On a file
      that round-trips, normalise reports no change.
- [ ] `prove -r t/` green, `cwf-manage validate` OK.

## Original Estimate
**Effort** (active hours, see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 2.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 6.1 h
**Complexity**: Medium
**Dependencies**: `CWF::Backlog` (parser/serializer), `backlog-manager`, `task-workflow` /
`template-copier-v2.1`, `cwf-checkpoint-commit`, the shipped skill/doc templates,
`.cwf/security/script-hashes.json`.

## Major Milestones
1. **Root cause of the normalise/round-trip disagreement established**: which of the two
   canonical forms is authoritative, measured rather than assumed.
2. **backlog-manager consistent**: add, validate and normalise all agree with the round-trip.
3. **Free text off the command line or provably literal** at every shipped template site, with
   the wrong-mechanism rule corrected.
4. **Hashes refreshed, suite green, adopter-facing docs consistent.**

## Risk Assessment
### High Priority Risks
- **Fixing the wrong canonical form**: normalise and serialize disagree by ~3 KB. "Fixing" one
  to match the other could reflow hundreds of live entries, or bless a lossy normalisation.
  - **Mitigation**: measure which entries differ and why before choosing. Do not run
    `normalise` to silence the report (backlog entry's own instruction). Any live-file rewrite
    is a separate, reviewed diff.
- **Incomplete site enumeration**: the backlog entry's own line numbers have already drifted,
  and the "cluster-derived entries under-enumerate their call sites" lesson applies.
  - **Mitigation**: enumerate sites mechanically (grep over the installed surface for free-text
    placeholders in shell strings), not from the entry's list.

### Medium Priority Risks
- **Silently rewriting a caller's `--body-file`**: canonicalise-on-add may surprise a caller
  who expects verbatim.
  - **Mitigation**: decide explicitly in design (canonicalise vs refuse); document the result.
- **Hash-tracked surface churn**: skills, docs and helpers are hash-tracked, so each edit needs
  a same-commit `script-hashes.json` refresh and recorded working perms.
  - **Mitigation**: follow `hash-updates.md`; clamp perms with `cwf-manage fix-security` (the
  drift Task 298 left is the worked example).
- **Scope creep into the hook-based guard** ("Guard skill-argument composition with a
  PreToolUse hook"): related, but a separate feature.
  - **Mitigation**: out of scope; not folded in.

## Dependencies
- None external. Relies on in-tree `--body-file` and `git commit -F` precedents.

## Constraints
- Core Perl only; POSIX; `#!/usr/bin/env perl` + `use utf8;`.
- No relaxing of `t/backlog-roundtrip-live.t`.
- Free text routed by file uses the canonical scratch dir (`tmp-paths.md`), never `$TMPDIR`.
- Shipped-surface change: wording must suit adopters, not just this repo.

## Open Decisions
- Which canonical form is authoritative when normalise and serialize disagree, and is the fix
  in normalise, in serialize, or in both?
- On `add`, should a non-canonical body be canonicalised silently or refused with the
  offending line named?
- Should `validate` assert the full parse→serialize round-trip, or a narrower check?
- For each free-text site, route by file (`-F`, `--*-file`) or keep inline under a checked
  quoting rule? Which helpers gain a `--…-file` option (`task-workflow create`,
  `cwf-checkpoint-commit`)?
- Do the human-paste commit templates in `retrospective-extras.md` (squash, retrospective)
  move to `git commit -F <scratch file>`, or does their output remain paste-only?
- Retire "t/backlog-roundtrip-live.t CHANGELOG round-trip fails" with this task, or leave it
  for its "state the constraint where an author meets it" half?

## Decomposition Check
- [ ] **Time**: >1 week? No (~6 h).
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline. Two concerns (quoting; backlog
      round-trip), the second having three faces (add/validate/normalise).
- [ ] **Risk**: high-risk components needing isolation? No. The live-file rewrite risk is
      handled by measuring before changing.
- [x] **Independence**: can parts be worked separately? Yes; the two defects share no code.

Two signals triggered. The owner explicitly asked for both in one task, so no subtasks: the
parts are each small, and splitting would double the review rounds for no benefit.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- All six success criteria met (verified in g-). Free text now reaches every shipped
  helper and commit template through a one-shot scratch file; `validate`, `add` and
  `normalise` share one canonical form, and the live files already satisfy it.
- Active hours 1.1 h against a 6.1 h estimate (see j-).

## Lessons Learned
- The ~3 KB normalise/serialize disagreement was normalise reflowing non-legacy
  entries, not a serializer defect: measuring first (risk 1's mitigation) avoided a
  rewrite of 336 live entries.
