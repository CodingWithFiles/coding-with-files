# Verify owner review decisions from transcript - Requirements
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Define functional and non-functional specifications for Verify owner review decisions from transcript.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
<!-- See `requirements.md`, "Trade-off statement". -->
**Useful over Simple, about 10×.** Reading the harness transcript for a gate adds code that
depends on an undocumented format, plus a second recording path. In return, every owner
decision loses its copy-paste round trip. Reading a transcript is not new: `CWF::ActiveHours`
(Task 280) already locates, streams and shape-checks transcripts, so the cost is extending a
reader, not writing one. **Correct (security) is not traded:** every case the transcript
cannot prove refuses and sends the owner to the owner route. The residual that remains
(NFR4) is stated, not claimed away. **Efficient is in play:** a long session's transcript
is about 80 MB, so NFR1 constrains how the transcript is read.

## Feasibility Evidence
Established by experiment in this phase, in this session (owner answered the probe):
- **The harness ignores model-supplied answers.** The question call was sent with its
  `answers` input pre-filled as `Model-filled`. The harness still showed the owner the
  dialog (the first probe timed out waiting for them). The result recorded the owner's
  choice, `I saw the dialog`, under `toolUseResult.answers`, not the pre-fill.
- **The call's input is recorded too.** The pre-filled `answers` appear on the
  `tool_use` block, so a pre-fill is detectable.
- **The question text recurs in unrelated records.** Bash output that printed the probe
  is stored in the same transcript, as tool output. Only a record that is the result of
  a question call, matched by its tool-use id, carries the owner's answer.
- **The session's transcript is locatable.** Bash receives the session id
  (`CLAUDE_CODE_SESSION_ID`). The transcript is `<session-id>.jsonl` in the project's
  directory under the Claude config directory (`CLAUDE_CONFIG_DIR`, else `~/.claude`), as
  `CWF::ActiveHours` already resolves it. A long session's transcript is about 80 MB. The
  session id and the config directory both come from the environment, which the model
  controls (FR8).
- **An existing hook already sees the answer.** `posttooluse-owner-question-stop`, on the
  question tool, reads `tool_response.answers` from its hook payload. That is a second
  source of the same answer, given when the owner answers, and design weighs it against the
  transcript (c- open decision). The explicit request names the transcript ("the claude code
  json logs"), so the transcript stays the requirement's source unless the owner says
  otherwise.
- **Writing the transcript.** Sandboxed Bash cannot write the transcript directory (the
  sandbox's write deny list). Edit/Write to it go through a permission prompt, which an
  auto-mode classifier can approve. NFR4 therefore requires a control that does not rest on
  a prompt.

## Scope
"re-review / waive / etc" is read as **every owner choice the workflow now records through
`cwf-record-code-review-disposition`**: the per-round waive and re-review (b/c/d plan
rounds, f/g changeset rounds, closure gate, third-round stop, round limit), and the
over-cap waive and defer. The fail-safe `--halt` and the `--clear` discharge are not owner
choices and keep their current form.

**Out of scope (owner decision, round 2):** the other human-only commands
(`cwf-privacy-accept`, `cwf-manage approve-phase-set`, `cwf-review-round-discard`). They
stay owner-terminal commands.

**Terms.** The "user only script override" the owner asked for is the existing glossary
term **owner route**: the decision recorded through a path only the owner can complete.
This task keeps that term and coins none.

## Functional Requirements
### Core Features
- **FR1 — Dialog-verified decision**: when the owner picks an offered option in the
  question dialog, the owner decision it names is recorded with nothing typed or pasted
  by the owner.
- **FR2 — What counts as the owner's choice**: a decision records only when all hold:
  - (a) the answer comes from the **result** of a question call in **this session's**
    transcript, matched to that call by tool-use id, read as structured records. Text
    anywhere else (tool output, model text, a subagent's records) never counts.
  - (b) the question call carries **exactly one question, single-select**, and its text
    and option labels are **byte for byte the ones CwF produced** for this decision (FR9).
    The model does not word the question the owner sees.
  - (c) the answer **equals one of those option labels exactly**, and that label names the
    decision being recorded.
  - (d) the question is **bound to one decision**: a round decision to its task, phase and
    run key; an over-cap (window) decision to its task, phase and window start and end
    tree. An answer bound to anything else, including an earlier round or another window,
    does not count.
  - (e) the question call's input carried **no model-supplied answer**. The harness
    ignores one today (see Feasibility Evidence). Refusing it costs nothing and holds if
    a later harness honours it.
- **FR3 — Free text is not a decision**: an "Other" answer, or any answer that is not an
  offered label, records nothing. The refusal says so and names the owner route.
- **FR4 — Owner route**: the owner can record any in-scope decision through a path only
  they can complete (NFR4 says how strongly). It is the fallback for FR3 and FR6, and it
  is available at any time.
- **FR5 — The record says how it was verified**: each owner decision record states its
  path (dialog or owner route). A dialog record names the session and the question call,
  so it can be audited. Verification happens once, when the decision is recorded; closure
  does not re-read the transcript (owner decision, round 3: a re-check makes forgery no
  harder while the owner-route and pre-task record shapes pass on their digest, and it
  refuses falsely once the harness deletes an old transcript). A record with no path field
  (one written before this task) is held to exactly the checks today's records get.
- **FR6 — Fail closed on what the match depends on**: the cases that refuse are: no
  session id, a missing or unreadable transcript, no matching question, a question
  result that names no offered label (timed out, errored, or declined by the owner), and a
  question or result record whose relied-on fields are missing or of the wrong type. A
  refusal never records, and it names the cause and the owner route. A decline and an
  errored result are one outcome, so nothing has to tell them apart: a **decline is an
  answer** (`.claude/rules/cwf-owner-questions.md`) that names no decision, and in both
  cases nothing records and the skill stops. Records the match does not use, and a partly written final line, are
  skipped rather than refused, so a harness adding record types does not stop every
  decision.
- **FR7 — Which answer counts**: only answers on the transcript's **active chain** count,
  so an answer the owner rewound away does not. The chain is the one that ends at the
  record of the call running the verifier, not the last line in file order (that line
  can sit on an abandoned branch). When the same bound question was asked
  more than once (a re-ask after a timeout, or a change of mind), the latest ask decides.
  If that latest ask has no label answer (timed out, errored, free text), nothing records,
  even when an earlier ask was answered.
- **FR8 — This session, proven**: the transcript location's inputs come from the
  environment, which the model controls. The session id must be a well-formed session id.
  The transcript directory is anchored on the **user's home directory from the password
  database**, not on `HOME` or `CLAUDE_CONFIG_DIR`. A `CLAUDE_CONFIG_DIR` that resolves
  anywhere else refuses, so an owner with a non-default config directory uses the owner
  route. The file must be a regular file owned by the user and not a symlink, checked on
  the opened handle, not on the path before opening. Anything else refuses.
- **FR9 — Every field has an owner-visible source**: CwF, not the model, produces the
  question and its labels for each in-scope decision. Any field the record needs (a
  waiver's reason, an over-cap window) is either in the question text the owner saw, or
  taken from the artefact as it is today, or is fixed text. A reason the model wrote is
  never attributed to the owner unless the owner saw it in the question.
- **FR10 — Skills use the dialog**: each skill that puts an in-scope decision to the owner
  asks it with the FR9 question. On a "no matching question" refusal (for example after
  `/clear` started a new session) it asks again once. On any other refusal, it tells the
  owner the owner route and stops (`.claude/rules/cwf-owner-questions.md`).

### User Stories
- **As the** owner on a phone **I want** to answer waive / re-review by tapping an option
  **so that** I'm not copying a command between apps.
- **As the** owner **I want** a decision the model made for me to be refused **so that**
  the owner gate means what it says.
- **As the** owner **I want** an owner route **so that** I can still decide when the
  dialog can't prove it (free text, cloud session, harness format change).

## Non-Functional Requirements
### Performance (NFR1)
- Verifying one decision against a 100 MB transcript takes under 3 s on the dev machine.
  This target is for this task's design, measured once in g-, not a gate in the test
  suite.

### Usability (NFR2)
- Each refusal is one plain line that names the cause and the owner route, uses no CwF
  internals, and goes to stderr with a non-zero exit. Success is one line on stdout,
  exit 0.
- The question the owner sees reads as an ordinary question; its binding is visible but
  short.

### Maintainability (NFR3)
- A change to any transcript field relied on fails a test rather than passing silently.
  This covers every CwF reader of the question result, including the existing
  `posttooluse-owner-question-stop` hook.
- Every FR2/FR3/FR6/FR8 refusal has a fixture-transcript test. This full set is the
  gate; the AC lists name the cases known now.

### Security (NFR4)
- **FR2 and FR8 are the boundary for the dialog path; AC2 tests each case.**
- **The transcript is protected from every file-writing tool the model has, by a control
  that does not rest on a permission prompt.** That means Edit, Write, NotebookEdit, and
  sandboxed Bash, which the sandbox's write deny list already blocks. The project already
  has this pattern (Task 317): `CWF::Privacy`'s `@TRUST_FILE_DENIES`, seeded and owned by
  `cwf-claude-settings-merge`, plus `acceptance_ledger_trusted`, which refuses unless the
  sandbox is on and the denies are present. Design adds the transcript to that seeded set
  and reuses or generalises the check, or justifies a separate one. Verification refuses
  when the control is absent **or does not cover the resolved transcript path**. Its blind
  spots (managed policy, user layer, command-line flags) carry into the residuals. The
  claim that the dialog path cannot be forged holds only with this control in place.
  **Bash run outside the sandbox** goes through a permission prompt that auto mode can
  approve, and once outside the sandbox it can write the transcript. Task 317 has a
  control for this too: the always-on Bash hook `CWF::ToolCheck::Plugin::TrustFiles`,
  which denies any agent Bash call naming a trust file, sandboxed or not. Design extends
  it to the transcript location (owner decision, round 3) and carries over its stated
  limits (`security-review.md`, "Privacy: what the controls cover, and what they do
  not"). What remains, a Bash call that hides the path from that name match, is a named
  residual (owner decision, round 2); the dialog path does not refuse for it.
- **The owner route's strength is named, and its evidence is a tested property, not "it
  runs under a permission prompt"** (an auto-mode classifier can approve a prompt; Task
  303.4). The existing owner routes are gated by a terminal check that the code itself
  calls friction, not a control (`script(1)` supplies a terminal). The owner asked for a
  "user only" route. Design either meets that with a property the model cannot supply,
  or names the residual and puts it to the owner. Candidates: evidence in the transcript
  that the owner, not the model, ran the command; or the Task 317 trusted-file pattern,
  whose rationale already rejects a terminal prompt as a control.
- **Residuals are stated** in `security-review.md`, "What the record's binding detects".
  An owner-route record can still be hand-written by an agent with Edit and a sha256 tool,
  as today, and the same agent can hand-write a dialog record (closure does not re-check
  it, FR5). A Bash command the model runs outside the sandbox, once its prompt is approved
  and if it evades the TrustFiles name match, can append a forged question and answer to
  the transcript; the owner accepted this residual rather than refusing whenever
  unsandboxed commands are allowed. A model that points the session id at
  another real session of this project can use only an owner answer to the same bound
  question.
- **No transcript text leaves the verifier.** Its output and every committed record carry
  only fixed tokens, the decision, the session id and the call id. They never carry a
  free-text answer or any other transcript content, because the transcript holds
  untrusted text (prompt injection) and private text.

### Reliability (NFR5)
- Existing owner records (written before this task) still verify and still clear their
  gates. They are recognised by having no path field (FR5).
- A refused verification leaves the phase file and records unchanged.

## Constraints
- Perl core modules only.
- The transcript format is the harness's and undocumented. Rely on the fewest fields.
- Extend or share `CWF::ActiveHours`'s location, streaming and shape-check logic, or
  justify a second reader. That module is advisory today ("never a gate"), so making a
  gate depend on it is a design decision, not a free reuse.
- Local sessions only. A session with no local transcript uses the owner route.
- CwF is single-developer: no multi-owner or multi-session reconciliation.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: verification, its
  fallback, and the skill text that calls it.
- [x] **Risk**: Are there high-risk components that need isolation? Forgery. Retired in
  part by the probe; the rest is covered by NFR4 tests.
- [ ] **Independence**: Can parts be worked on separately? No.

One signal: no decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1, FR2): a fixture transcript where the owner picked the bound option records
  the decision with its dialog evidence. A live check in g-: the owner taps waive or
  re-review in a real dialog, on the task branch, and the record lands.
- [ ] AC2 (FR2, FR7, FR8, NFR4): each case refuses and records nothing, one test each:
  pre-filled input; answer in tool output only; subagent record; other round's answer;
  other window's answer; other task's answer; question text or labels not the ones CwF
  produced; two questions in one call; multi-select; label mismatch; a malformed session
  id; a session id with path traversal; a `HOME` or `CLAUDE_CONFIG_DIR` redirected away
  from the password-database home; a symlinked transcript; a transcript that is not a
  regular file; a transcript not owned by the user.
- [ ] AC3 (FR3, NFR4): a free-text answer refuses, names the owner route, and the output
  does not contain the free text.
- [ ] AC4 (FR4, NFR4): the owner route records a decision when the owner runs it. Each of
  these refuses, one test each: a run by the model's Bash; a run under a pseudo-terminal
  the model supplies (`script(1)`); and whatever other attempt the property chosen in
  design is meant to stop. If design names a residual instead, the test proves the
  residual is exactly the one named.
- [ ] AC5 (FR6, NFR3): each refuses: missing session id; missing transcript; unreadable
  transcript; no matching question; a timed-out question result; an errored result; a
  declined question; a question record with a renamed relied-on field; one with a
  relied-on field of the wrong type. An unrelated unknown record type and a truncated
  final line do not refuse.
- [ ] AC6 (FR5, NFR5): a dialog record states its path and names the session and the
  call; an owner-route record states its path. A dialog record still clears its gate after
  its transcript is deleted. A record written before this task still verifies and clears
  its gate.
- [ ] AC7 (FR7): a re-asked question uses the latest ask; an answer on a rewound branch
  does not count; an answered ask followed by a timed-out re-ask records nothing; an
  answer whose branch is not the one ending at the verifier's own call does not count.
- [ ] AC8 (NFR4): verification refuses with the transcript write control absent, and with
  a control present that does not cover the resolved transcript path. An agent Bash call
  naming the transcript path is denied, sandboxed or not.
- [ ] AC9 (FR10): every in-scope skill asks with the FR9 question, re-asks once on "no
  matching question", and names the owner route on any other refusal.
- [ ] AC10 (NFR1): a one-off measurement in g- against a 100 MB transcript (a real long
  session or a generated file) runs in under 3 s, recorded in g-.

## Review: requirements

Run key: `30ef539c138e-1796732522`

### Security Review

**State**: no findings

Summary: both earlier security gaps are closed: the transcript directory is anchored on the password-database home, and Bash outside the sandbox is a residual the owner accepted; the write control covers every file-writing tool and is tested

### Best-Practice Review

**State**: findings

Summary: a declined question has no acceptance test and nothing says how it is told apart from an errored result, though the two lead to different skill behaviour

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/requirements/30ef539c138e-1796732522/best-practice.md`

### Improvements Review

**State**: findings

Summary: re-checking dialog records against the transcript at closure adds a second verification pass and an owner ratify path, yet a forger can still pass by writing an owner-route or pre-task-shaped record, so the check makes forgery no harder

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/requirements/30ef539c138e-1796732522/improvements.md`

### Robustness Review

**State**: findings

Summary: the reference point for which dialog answer counts is undefined both when a decision is recorded and when closure re-checks it, so a later rewind or re-ask can wrongly pass or refuse a record; several fail-closed cases have no acceptance test

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/requirements/30ef539c138e-1796732522/robustness.md`

### Misalignment Review

**State**: findings

Summary: the accepted residual that unsandboxed Bash can forge the transcript ignores the existing always-on Bash deny plugin built for exactly that case on the privacy trust files, so design may re-build it or skip it and the owner decided without it

Report: `implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/plan-reviews/requirements/30ef539c138e-1796732522/misalignment.md`

### Privacy Review

**State**: no findings

Summary: requirements plan and its window hold only placeholders, public harness identifiers, project-own names and test probe labels; nothing names the owner, a host, an account or an internal service

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every AC met in g- (TC-1 to TC-12, AC10 after the g- fix); the residuals named here are listed in security-review.md as owner-accepted.

## Lessons Learned
Naming each residual as an owner decision in b- kept later review rounds from reopening them.

## Review: Owner Choice (Re-review)

**State**: re-review

owner chose re-review after round 2

```text
round 784319216bdb-1796725736 digest-of-round 72b32f5e6065
digest 054ab9c8086a
```
