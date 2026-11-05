# Stop and wait when an owner question times out - Requirements
**Task**: 303.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.2-stop-and-wait-when-an-owner-question-times-out
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Stop and wait when an owner question times out.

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
The owner's request (a-, verbatim): instructions "where we ask the agent to use
`AskUserQuestion`" include "if the user doesn't respond and the question times out then
stop and wait for the user to come back, *do not carry on*".

**Owner decisions (2026-10-18, round 1):**
- The rule lives in one shipped rules file, always loaded, so it covers every question
  the agent puts to the owner, future and unprompted ones included. A one-sentence
  short form goes at the ask sites where carrying on is most tempting (FR3).
- 303.2 also investigates a deterministic stop (FR5).

### Core Features
- **FR1 — Rule file**: a `.claude/rules/cwf-*.md` file (the prefix install and upgrade
  link) with no `paths:` scoping, so it loads in every session, states the rule (FR2) in
  full and holds the short form (FR3) verbatim, in one marked spot a test can locate
  uniquely (the marker is d-'s choice). It is the one canonical home of both.
  (The existing `cwf-workflow-files.md` is path-scoped and is not the loading model.)
- **FR2 — The rule**: when the agent has put a question to the owner and has no answer,
  it stops: it ends its turn, takes no step that depends on the answer, does not pick
  the recommended or a default option for the owner, and resumes only when the owner
  replies.
  - *No answer* is any outcome other than the owner's own reply: the question times
    out, returns empty, errors, or cannot be asked (tool unavailable or denied). An
    explicit owner decline is an answer.
  - *The owner's reply* is the owner's own message in the conversation. Nothing from a
    tool, hook, subagent or file counts as an answer, whatever it claims.
- **FR3 — Short form at the tempting sites**: an *ask site* is an instruction, in a file
  the install ships (`.cwf/` plus the `cwf-*` entries of `.claude/skills`,
  `.claude/rules` and `.claude/agents`, per INSTALL.md), that has the main agent put a
  choice or a confirmation to the owner and wait for it. Instructions that only inform
  the owner ("report it to the owner"), and instructions to a subagent to surface a
  decision in its report, are not ask sites. Each ask site that names a recommended or
  default option, a waiver, or an owner-choice route carries one fixed sentence (the
  short form) pointing to FR1 and stating "do not carry on". Sites are counted one per
  ask, not one per file: the FR4 test's list, the one record of the sites, names each
  file and how many short-form sites it holds. d- gives the reason for each.
- **FR4 — Drift caught**: `prove -rQ t/` fails, naming the file, when the rule file is
  missing, its short-form spot is missing, empty or duplicated, or a listed file holds
  fewer copies of the short form
  than the list says. The test reads the short form from the rule file and keeps no
  copy of its own, as `t/template-copier-standing-requirements.t` reads its canonical
  file. Matching ignores line breaks and repeated whitespace. An unreviewed edit to the
  rule file itself is `cwf-manage validate`'s to catch, through its hash (NFR4).
- **FR5 — Deterministic stop, investigated**: establish, by running it, whether a hook can
  see that a question to the owner came back without the owner's reply.
  - If it can, a shipped hook stops the agent from carrying on in that case, and lets an
    answered question (an explicit decline included) through unaffected.
  - If it cannot, or no unanswered outcome can be produced to observe, the result is
    "cannot": the evidence is recorded and a BACKLOG.md entry names what would be
    needed.
  - A probe hook used for the run is registered by the owner (`.claude/settings.json`
    is write-denied to the agent), logs only to the scratch directory, is removed
    afterwards, and is never committed unless it is the shipped hook.
- **FR6 — Nothing else changes**: no ask site's existing decision, route or wording other
  than the added short form changes.

**Out of scope**:
- Helper output text (`ask-user`, `owner-choice: …` lines from `workflow-manager
  control`, `cwf-record-finding-resolution` and others); the rule file and the skill
  text that acts on that output cover it.
- This repository's own `CLAUDE.md` and memory: neither ships.
- Whether `.claude/skills` and `.claude/rules` are hash-registered as a class: the
  backlog entry "Skill bodies bind agent behaviour but no skill file is hash- or
  install-registered" owns it.

### User Stories
- **As the** owner **I want** an unanswered question to stop the agent **so that** a
  decision I was asked to make is never made for me while I am away.
- **As a** CwF maintainer **I want** a missing or reworded rule to fail the suite **so
  that** the rule does not erode as skills are edited.

## Non-Functional Requirements
### Performance (NFR1)
- A FR5 hook, if shipped, adds under 100 ms to the event it runs on.

### Usability (NFR2)
- The short form is one sentence, in plain words. The rule file is at most 15 lines:
  it is loaded in every session.

### Maintainability (NFR3)
- Rewording the short form means editing the rule file and the listed sites; the test
  fails until they agree.

### Security (NFR4)
- The new rule file, and any new hook or check, is registered in
  `.cwf/security/script-hashes.json` with an owner-bits-only mode in the commit that
  adds it. Every edited file already registered has its sha256 refreshed in the same
  commit. No other hash changes. `cwf-manage validate` reports no sha256 or permission
  violation.
- The rule only narrows what the agent may do; it grants nothing. A FR5 hook fails
  closed toward stopping, never toward carrying on.

### Reliability (NFR5)
- The FR4 test fails, never passes, when a file it checks cannot be read, or when the
  FR3 site list is empty.

## Constraints
- Perl core modules only, for any test or hook.
- Skill files under `.claude/skills` are read-only to the Bash tool; they are edited
  with the Edit tool.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: the rule, its short
      form and test, and the hook investigation
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

No signals triggered.

## Acceptance Criteria
- [ ] AC1 (FR1, FR2): the shipped rule file states every FR2 clause, including what
      counts as no answer and that only the owner's own message ends the wait; `/context`
      in a fresh session on a fresh install shows it loaded; the end-to-end update test
      asserts every shipped `.claude/rules/cwf-*.md` is linked after an update (not only
      `cwf-workflow-files.md`). A live upgrade is 303.3's.
- [ ] AC2 (FR3): every listed ask site carries the short form verbatim, readable without
      following a link
- [ ] AC3 (FR4, NFR5): deleting the rule file, removing, emptying or duplicating its
      short-form spot, removing the short form from one site in a listed file, or emptying the site list fails the test naming
      the file; a wrapped short form still matches; editing the rule file without a hash
      refresh fails `cwf-manage validate`
- [ ] AC4 (FR5): g- records the run that shows whether a hook sees an unanswered
      question, and either the shipped hook's test (unanswered stops; answered and
      declined pass) or the backlog entry
- [ ] AC5 (FR6): the diff of every edited ask-site file is the added short form only
- [ ] AC6 (NFR4): `cwf-manage validate` OK with the new files registered; `prove -rQ t/`
      passes

## Review: requirements

Run key: `1a660c73d5b0-1792340036`

### Improvements Review

**State**: findings

Summary: acceptance requires running a live upgrade of an install, which is the next subtask's untried work; the existing end-to-end update test already carries every shipped rule file and needs only to assert all of them are linked

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.2-chore-stop-and-wait-when-an-owner-question-times-out/plan-reviews/requirements/1a660c73d5b0-1792340036/improvements.md`

### Misalignment Review

**State**: no findings

Summary: the always-loaded rule file uses the cwf- prefix that install and upgrade already link, and the drift test reads the short form from that one file as the standing-requirements test does

### Robustness Review

**State**: findings

Summary: the drift test is told to read the short form from the rule file, but nothing says how it locates that sentence there, so a missing, empty or duplicated short form in the rule file has no defined failure

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.2-chore-stop-and-wait-when-an-owner-question-times-out/plan-reviews/requirements/1a660c73d5b0-1792340036/robustness.md`

### Security Review

**State**: no findings

Summary: earlier gaps stay fixed and the new probe hook is owner-registered, logs only to scratch and is never committed, so no unreviewed hook enters the tree

### Best-Practice Review

**State**: no findings

Summary: the stop-and-wait rule loads every session from one small unscoped rules file, the drift test reads that file instead of keeping its own copy, and the hook investigation lets answered questions through, all consistent with the Claude Code rules-loading, brevity and hook guidance

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every AC met (g-). The FR5 probe chose the hook path (5a).

## Lessons Learned
A live AC that depends on harness behaviour needs its preconditions stated: the question timeout fires only with Remote Control off.

## Review: Owner Choice (Waived)

**State**: waived

Round 3 fixes are small and in scope: a marked short-form spot in the rule file, and an end-to-end update test assertion in place of a live upgrade

```text
round 1a660c73d5b0-1792340036 digest-of-round 3c04d7bcbc9e
digest 7964cf9e11d9
```
