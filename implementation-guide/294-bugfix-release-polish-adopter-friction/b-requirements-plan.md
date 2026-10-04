# release polish adopter friction - Requirements
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Specify, as observable behaviour, the fixes for the five adopter-visible defects scoped in
`a-task-plan.md`: checkpoint attribution, a false-green template cell, reviewer scratch
discipline, the `atomic_write_text` encoding contract, and the duplicated status lookup.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features

**Item 1 — commit attribution and wrap** (widened at requirements review by owner decision,
2026-10-04, from the checkpoint helper to all shipped commit-message text)
- **FR1**: Every commit message CwF's shipped helpers write, or its shipped instructions
  tell a model to write, credits the AI contributor that did the work, in exactly the
  project's form `Co-developed-by: <AI-Model-Name> <model-id>`
  (`docs/conventions/commit-messages.md` § "AI Attribution"). No other attribution trailer
  is written: never `Co-Authored-By:`, never an AI `Signed-off-by:`. That covers the
  checkpoint commit, the retrospective commit and the squash commit.
- **FR2**: The checkpoint helper refuses to commit when the attribution is absent **or
  invalid** (see NFR4 for the shape). It refuses before any side effect, exits non-zero,
  and its message names what is missing or wrong. This is the owner decision from Task
  289.1, restated because it is a refusal: a checkpoint commit without a valid attribution
  is not permitted.
- **FR3**: No hardcoded model name and no forbidden trailer form remain in shipped
  commit-message text or examples. Known sites:
  - `cwf-checkpoint-commit:137`;
  - `.cwf/docs/skills/checkpoint-commit.md`'s manual procedure (`Claude Opus 4.6`);
  - `.cwf/docs/skills/retrospective-extras.md:93` (`Claude Sonnet 4.6`) and `:167`
    (`Claude Opus 4.6`, the squash commit);
  - `.cwf/lib/CWF/TaskState.pm:3445`, a POD example using `Co-Authored-By:`.

  Design re-derives the full set by grep and does not rely on this list.
- **FR4**: The commit body the helper builds from the why-text has no line wider than 72
  characters, counted in characters, not bytes. The exception is a single unbreakable token
  wider than that. Paragraph breaks in the why-text are kept. The attribution trailer stays
  the sole content of the message's final paragraph. A why-text line shaped like a trailer
  (`Token: value` matching git's trailer grammar) does not reach the final paragraph, so
  git never reads it as a trailer.
- **FR5**: Every shipped instruction that tells a model to run the helper or write one of
  these commits (skills, `.cwf/docs`) tells it how to supply its own attribution, so
  following the documentation produces a valid commit.

**Item 2 — false-green template cell**
- **FR6**: No shipped wf template contains a results-table cell or result field whose
  content is a verdict token before the phase has run. Verdict tokens:
  - the words `PASS` and `FAIL` as the whole cell or field value;
  - the characters `✓`, `✔` and `✅`;
  - a checked box `[x]` in a results table.

  Prose and comments are not results cells. `**Status**: Backlog` is not a verdict. The
  check covers every file in `.cwf/templates/pool/`, found by listing the directory, not a
  hardcoded list of names.

**Item 3 — reviewer scratch discipline**
- **FR7**: Every agent definition, whatever its tool grant, is bound by one stated rule,
  held once in `.cwf/docs/skills/cwf-agent-shared-rules.md` (which every agent body already
  links):
  - an agent creates no file inside the working tree;
  - any file it must create goes only in a directory of its own under the per-task scratch
    directory;
  - it never overwrites or removes a file it did not create there. The scratch directory
    also holds caller-supplied inputs for sibling reviewers, which is why this clause
    exists.
- **FR8**: The rule takes the scratch location from `.cwf/docs/conventions/tmp-paths.md`
  (effective-UID derivation, `CWF::Common::scratch_dir`). It never takes it from `$TMPDIR`
  and does not restate the derivation. An agent never creates the scratch root itself; it
  creates at most its own subdirectory inside a root that already exists.
- **FR8a**: Before relying on prose, design checks whether a configuration control (tool
  grant, permission or sandbox setting) can stop an agent writing into the working tree,
  and records the result. Prose covers only what configuration cannot.
  **Prohibition, restated:** this task changes no agent's `tools:` grant and no
  `permissions.allow` entry. Any widening needed to make the rule followable goes to the
  owner as a decision, never into the diff.

**Item 4 — `atomic_write_text` encoding contract**
- **FR9**: The text-versus-bytes contract of `atomic_write_text` is stated once, at the
  sub, and every caller conforms to it. Design enumerates every caller and maps each to a
  class: passes text, or passes bytes.
- **FR10**: For each caller, content containing non-ASCII characters (paths, task
  descriptions, model-generated report text) is written to disk as correct UTF-8. No
  double encoding, no `Wide character` warning, no mojibake. This includes keeping
  `t/plan-mechanical-check.t`'s existing non-ASCII regression case (Task 260) passing,
  unchanged.

**Item 5 — one status lookup**
- **FR12**: Of the two lookups, `CWF::TaskState::status_percent` (`TaskState.pm:407`) and
  `CWF::WorkflowFiles::status_to_percent` (`WorkflowFiles.pm:780`), exactly one remains. The
  survivor is the one with production callers (`status_percent`) unless design shows a
  reason otherwise. `status_to_percent`'s only caller is `t/workflowfiles.t`.
- **FR13**: The survivor keeps `status_percent`'s current case policy (exact, then
  case-insensitive), now documented, so a status that differs from a configured value only
  in case maps to that value's percentage.
- **FR14**: A caller can tell an unrecognised status from a recognised status worth 0%. An
  undefined or empty status argument is unrecognised and produces no warning.
- **FR15**: Every existing aggregator output (`workflow-manager status`,
  `state_done`/`state_achievable`, the status-aggregator versions) is unchanged for every
  recognised status. **For an unrecognised status, aggregate progress does not rise.** Today
  it scores 0. Making it distinguishable must not let it drop out of a `grep { defined }`
  minimum (`TaskState.pm:291`) and raise a task's completion. The design states the
  aggregate result for an unrecognised status explicitly.

**Backlog housekeeping**
- **FR16**: Each item fixed here is retired to `CHANGELOG.md` through `backlog-manager
  retire`. The stale `Planning` status-mismatch entry is retired as already resolved. The
  Task 219 "Incidental" line is removed, and the group entry records that it was superseded
  by the item 4 audit.

### User Stories
- **As an** adopter **I want** my checkpoint commits to name the model that actually did the
  work **so that** my history is accurate.
- **As an** adopter **I want** a new task's files to contain no pre-filled verdicts **so that**
  neither I nor a summarising model reads an unrun phase as passed.
- **As an** adopter **I want** reviewer agents to leave my worktree untouched **so that** a
  later commit cannot sweep their scaffolding into my history.
- **As an** adopter with non-ASCII paths or task descriptions **I want** CwF's artefacts to
  be written as correct UTF-8 **so that** they are not garbled.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change. Every fix is constant-cost per invocation.

### Usability (NFR2)
- The FR2 refusal tells the user or model exactly which argument to add and in what form,
  in one line.
- Documented invocations stay copy-pasteable and prompt-free under the shell-hygiene
  conventions (single-quoted free text, no substitution).

### Maintainability (NFR3)
- Net code removed for item 5: one lookup implementation and its duplicated config-load
  preamble go away. No new abstraction is introduced.
- Each fix is covered by a test in `t/` that fails before the change and passes after.

### Security (NFR4)
- The attribution value is caller-supplied free text that lands in a commit message. It is
  validated to a bounded length and a single-line shape. It is rejected if it contains any
  C0 control character (CR and LF included), DEL, or a `'`: documented invocations
  single-quote it, so a `'` would break the quoting for a model that copies the command.
  It must not inject further trailers or paragraphs into the commit.
- The item 3 rule is advisory (a prose rule binding a model), and the rule's own text says
  so. It must not be described as prevention.
- Hash-tracked files are refreshed through the documented path. Any sha256 mismatch not
  caused by this task's own edits is surfaced, never smoothed.

### Reliability (NFR5)
- FR2's refusal happens before any side effect: status write, task-stack pop, staging, or
  commit.
- The item 4 change must not alter any byte currently written correctly for ASCII-only
  content. A caller that already passes encoded bytes must not be double-encoded.

## Constraints
- Perl core modules only. `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`, no `-C` shebang.
- Item 1's mechanism (a required attribution argument) is an owner decision (Task 289.1).
  The design chooses its spelling and validation, not whether it exists.
- Scope is fixed by the owner at plan time. Out of scope: the other Task 219 R-items, the
  validator-die isolation, the CRLF item.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people? No
- [x] **Complexity**: 3+ distinct concerns? Yes — five independent fixes
- [ ] **Risk**: High-risk components needing isolation? No
- [x] **Independence**: Can parts be worked on separately? Yes

Two signals triggered. No subtasks, for the reason recorded in `a-task-plan.md`: each item
is small, and one release-polish task was requested.

## Acceptance Criteria
- [ ] AC1 (FR1–FR5, NFR4–NFR5): tests that commit through the helper and check:
      - with a valid attribution: a single `Co-developed-by:` trailer as the sole final
        paragraph, and every body line ≤72 characters;
      - multi-paragraph, non-ASCII and trailer-shaped-line why-texts;
      - missing, multi-line, CR, `'`, trailer-injecting and overlong attributions: each
        exits non-zero with no commit, no status change and an unchanged task stack.

      A grep over shipped files (`.cwf/`, `.claude/skills/`, `.claude/agents/`) for
      `Co-Authored-By:` and for a model name inside a `Co-developed-by:` line finds
      nothing.
- [ ] AC2 (FR6): a test lists `.cwf/templates/pool/` and finds no FR6 verdict token in any
      results-table cell or result field.
- [ ] AC3 (FR7–FR8a): a test asserts that `cwf-agent-shared-rules.md` contains the
      scratch rule, including its no-overwrite and never-`$TMPDIR` clauses. The existing
      `t/reviewer-report-contract.t` assertion that every agent links the shared rules
      keeps passing. `c-design-plan.md` records the FR8a configuration finding. No agent
      `tools:` line or `permissions.allow` entry differs from the baseline.
- [ ] AC4 (FR9–FR10, NFR5): design's caller list maps every caller to a class. For each
      class, a test writes non-ASCII content with `Wide character` warnings made fatal and
      asserts the correct UTF-8 bytes. An ASCII golden-byte case and an already-encoded
      input case are covered. No caller is left unclassified.
- [ ] AC5 (FR12–FR15): one lookup remains, and a case-variant status maps correctly. An
      unknown, undefined or empty status is distinguishable and produces no warning. A task
      with one unrecognised phase status does not report higher progress than before. The
      existing aggregator tests pass.
- [ ] AC6 (FR16): the backlog-manager retire records exist, and `backlog-manager validate`
      passes.
- [ ] AC7: `prove -r t/` passes and `cwf-manage validate` reports OK on the task branch.

## Plan Review — requirements

Plan revision reviewed: `8c50896969a95a82b3112eb8d5aa7fb7075310ad`
Run key: `8c50896969a9-1791117829`

### Security Review

**State**: findings

Summary: the new reviewer scratch rule lets agents reading untrusted content write where sibling reviewers' caller-supplied inputs live, with no no-overwrite rule, no tool-grant freeze and no non-TMPDIR discovery; the attribution check must also reject CR, control characters and single quotes

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/requirements/8c50896969a9-1791117829/security.md`

### Best-Practice Review

**State**: findings

Summary: reviewer scratch discipline is specified only as an advisory prose rule; best practice puts such constraints in agent tool grants or sandbox and permission config first, with prose covering only the remainder

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/requirements/8c50896969a9-1791117829/best-practice.md`

### Improvements Review

**State**: findings

Summary: Requirements are near-minimal, but one requirement re-asserts an existing plan-mechanical-check UTF-8 regression test, the scratch rule should reuse the shared rules, tmp-paths.md and the existing agent-links test, and the uncalled status_to_percent should simply be deleted

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/requirements/8c50896969a9-1791117829/improvements.md`

### Robustness Review

**State**: findings

Summary: unknown-status handling would silently raise aggregate progress, attribution validation and refusal skip the task-stack pop and malformed values, and several acceptance tests (verdict tokens, Bash agents, encoding callers, model grep) are not deterministically defined

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/requirements/8c50896969a9-1791117829/robustness.md`

### Misalignment Review

**State**: findings

Summary: attribution fix scoped to checkpoint commits though retrospective/squash docs also hardcode models; scratch rule should cite the existing tmp-paths convention and scratch_dir; the two duplicate status lookups are unnamed

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/plan-reviews/requirements/8c50896969a9-1791117829/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR met; see `g-testing-exec.md`.

## Lessons Learned
The attribution id grammar was specified too narrowly: real ids carry `[1m]` and `@date`. Specify identifier grammars from observed values, not from one example.
