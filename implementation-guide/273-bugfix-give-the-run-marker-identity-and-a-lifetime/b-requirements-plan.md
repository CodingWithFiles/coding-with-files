# Give the run marker identity and a lifetime - Requirements
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for giving the review run
marker a run identity and a lifetime bound.

**Owner decision taken since `a-task-plan.md`** (Open Decision 1, resolved by the
owner, not by this phase): the task covers **both marker families** —
`changeset-review-run` and `plan-review-run`. One contract, one reader, no second
copy left to lag.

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

### The refusal vocabulary
One canonical list, defined here once. FR4 and FR6 refer to it rather than
restating it, and NFR2 governs how it is emitted. Each token is the reason a
capture did not happen:

| token | meaning |
|---|---|
| `absent` | no marker at the family's path |
| `malformed` | the marker exists but does not parse: truncated, a repeated key, a field failing its charset, a missing required key other than identity |
| `legacy` | the marker parses but carries no identity field — written by a pre-change run boundary |
| `expired` | the marker's recorded run start is outside the lifetime bound, unparseable, or in the future |
| `foreign-run` | attribution would place this report under a run other than the one the artefact belongs to |

`expired` and `absent` produce the **same behaviour** (fail-open no-op) and
**different reason text**. That distinction is the whole point of the list: a
maintainer at the closure gate reading `.cwf/changeset-review-capture.log` must
be able to tell a marker that was never written from one that timed out.

### Core Features

- **FR1 — One definition of the marker contract.** The marker's path, its on-disk
  grammar, and the phase set each family admits have exactly one definition in the
  tree. Both writers (`security-review-changeset`, `plan-mechanical-check`) and the
  reader (`subagentstop-changeset-review-capture`) obtain all three from that
  definition; none restates a marker filename, a key name, or a phase pattern of
  its own.
  - The grammar is stated, not left to the parser: keys are matched whole-string
    anchored; an **unrecognised key is ignored** (this is today's behaviour and is
    the safe direction — see FR6's skew note); a **repeated key is `malformed`**,
    never a last-wins update. Appending a second identity line to a file at a
    predictable path under world-writable `/tmp` is the cheapest in-place identity
    swap available, and last-wins would honour it.
  - *Acceptance*: a test asserts writer and reader agree on the path and the
    admitted phase set for every family **without either naming them** — the
    contract is enforced behaviourally, through the shared accessor, exactly as
    `review_report_path` is enforced today.
  - *Not a literal-string census*: the first draft asked for a grep finding each
    marker name in exactly one file. Cut. It is simultaneously too strict (the
    helpers' header contract blocks and the hook's `%FAMILY` prose legitimately
    name the marker, so the census needs an exclusion list to stay quiet) and too
    narrow (it scopes to `.cwf/lib` and `.cwf/scripts`, which is where the drift
    it would catch is *not*). A second spelling no code path consumes is harmless;
    a second spelling in a document a reader trusts is FR8's business.

- **FR2 — A run carries an identity.** Each run-boundary invocation mints a run
  identity, records it in the marker, and that identity is recoverable from a
  captured report without reading the report's prose.
  - **Relationship to the existing `run key`** (`.cwf/docs/glossary.md`): CwF
    already names one review run — `<rev12>`, `<rev12>-2`, … — recorded as the
    `Run key:` line in a plan file's `## Plan Review —` block and consumed by
    `plan-round-resolve` as `previous_run_key`. The design **must state** whether
    the marker identity *is* that key, is derived from it, or is deliberately
    distinct, and if distinct, why. Landing a second "which run is this" token
    without saying how it relates to the first is what this requirement forbids.
    The sequencing looks awkward — `plan-mechanical-check` writes the marker at
    step 0b while `plan-review.md` makes 0e the sole producer of the run key, and
    the ordinal is only settled at preservation — but that is an argument to
    record, not a reason to skip the question.
  - **Provenance prohibition, stated in full because it is a prohibition**: no
    field of the subagent stop payload — `last_assistant_message` included — may
    supply or influence the run identity used for the attribution decision. The
    identity comes from the marker, never from the reviewer's text. A reviewer is
    a model consuming untrusted plan and diff content; an identity taken from its
    output is attacker-influenceable, and FR3 would then be defeated by exactly
    the input it exists to guard against.
  - *Acceptance*: a deterministic reader, given only the report artefact and an
    expected identity, returns match / no-match. Identities do not repeat within a
    session — a `$$`-plus-whole-second construction is core-only and cheap but
    collides on PID reuse inside one second, so that is the floor to beat, not a
    candidate.

- **FR3 — A report from a foreign run is not counted as this run's.** A reviewer
  that stops while a marker naming a *different* run is current does not have its
  report accepted as the current run's artefact. This is the Task 239 sequential
  scenario: a reviewer from run N stopping during a re-run of the same phase.
  - **Both doors, not one.** Attribution is checked at **write** time (the capture
    hook) *and* at **read** time (the reconcile/discovery scan in
    `security-review-classify`). The sweep is best-effort by design — it skips
    symlinks and tolerates a failed `unlink` — so a surviving prior-run report is
    still matched by the `-review-output-<phase>.out` infix, which knows nothing
    about run identity. Closing only the write path leaves the same
    mis-attribution arriving through the other door.
  - *Acceptance*: (a) a test reproduces the sequential scenario, is red before the
    change for the stated reason (the run-N report is read as run N+1's result),
    and green after; (b) a foreign-identity report planted in the scratch dir is
    not classified as this run's result.
  - *Prohibition restated, not cited*: the existing monotonic gate must not be
    weakened to achieve this. "Cannot tell" still refuses to overwrite; only
    "definitely absent" licenses a write, and a verdict-less report may still be
    upgraded to one carrying a verdict.

- **FR4 — A marker has a bounded lifetime.** A marker that has outlived its run is
  not usable as if current. Expiry is a refusal, never a guessed default.
  - **The residual it closes, named** (the improvements reviewer was right to
    demand this rather than accept "both are required"): run identity discriminates
    run N from run N+1, so it needs a **successor** to bite. A marker left behind
    when a phase ends and *never superseded* still names a live-looking identity —
    an ad-hoc reviewer launched days later against a completed task captures under
    it, and every identity check passes because there is no newer run to disagree
    with. That is the `a-task-plan.md` robustness path ("a reviewer launched before
    that task's `security-review-changeset` has run"), and identity alone does not
    reach it. The bound does.
  - **Clock and stored value**: the bound is computed from a run-start value
    recorded *in the marker* by the run boundary, compared against the reader's
    wall clock. Not `mtime`: any same-uid process can set it with `utime`, and the
    value must travel with the atomic write that makes the marker whole or absent.
    The recorded value is untrusted input like every other field.
  - **Fail toward refusal**: an unparseable, absent, or **future-dated** run-start
    is `expired`. A well-formed far-future value would otherwise pass any digit
    check and disable the bound permanently.
  - **The bound's floor is an invariant, not a taste**: it must exceed the
    worst-case wall time of a legitimate five-reviewer MAP, and the design records
    the observed figure it was set from. A bound below that turns every capture
    into a fail-open no-op — which is an evidence-free round, indistinguishable in
    effect from the bug this task exists to fix. The bound fails in the direction
    of losing evidence, so it is calibrated against measurement, not guessed.
  - *Acceptance*: **both** sides of the edge. (a) a marker beyond the bound
    refuses, reason `expired`, hook exits without dying; (b) a marker still within
    the bound at realistic MAP duration is **accepted**; (c) a future-dated marker
    refuses.

- **FR5 — Writer and reader cannot disagree about the phase a marker records.**
  The set of phase values a run boundary may **record in the marker** equals the
  set the reader admits, per family.
  - **Which side converges, and what stays put.** The changeset helper's ten-value
    `%WF_STEP` is **CLI-argument** validation: the value becomes a component of the
    changeset output filename, and `t/security-review-changeset.t` covers
    `--wf-step=design-plan` accepted with the step in the filename. That allowlist
    **stays**, and the helper stays invocable for all ten steps. What must converge
    is the marker-writing path: a non-run-boundary step writes no marker and leaves
    a diagnostic, rather than writing one the reader will silently discard.
  - **The narrow reader enum is deliberate and is not the thing to widen.** Both
    families write into the same scratch directory through the same
    `review_report_path` shape, so a changeset marker with phase `implementation`
    and a plan marker with phase `implementation` form the identical filename. The
    hook's own comment states this is why the enum is per-family.
  - *Acceptance*: the admitted set is defined once per family; a test asserts the
    equality above without restating either list, **and** asserts the two families'
    report-path sets are disjoint by construction.
  - *Kept, not folded into FR1*: the improvements reviewer proposed deleting FR5 as
    entailed. Rejected — FR1 makes the sets shared, FR5 states *which* set is
    shared (the recorded value, not the CLI allowlist) and asserts the disjointness
    that keeps the two families apart. That is the clause whose absence caused the
    divergence in the first place.

- **FR6 — Every existing refusal path survives, and the new ones join it.** The
  capture hook remains fail-open: no input causes it to die, and each refusal
  leaves one diagnostic line in `.cwf/changeset-review-capture.log`. The classes
  are the refusal vocabulary above — `absent`, `malformed`, `legacy`, `expired`,
  `foreign-run`.
  - **`legacy` is guaranteed to occur, not hypothetical.** Hooks load at session
    start, so a marker written by a pre-change run boundary will be read by a
    post-change hook. It is a *missing* field, not a corrupt one, and "cannot tell"
    refuses rather than guesses.
  - **The reverse skew is the safe direction, and is recorded as a deliberate
    property**: the reader ignores unrecognised keys, so an old hook reading a new
    marker degrades to today's behaviour rather than failing.
  - *Acceptance*: a table-driven test drives each class through the capture path
    and asserts no exception, no write, and one diagnostic each — including the
    identity-charset rejections (trailing newline, empty string, non-ASCII digit,
    path separator) required by NFR4.

- **FR7 — The sweep and the reconcile still see what they swept.** Every site that
  forms a report path — the start-of-run sweep in both run-boundary helpers, the
  capture hook, and `security-review-classify`'s discovery scan — continues to form
  and match the same paths after the change. No site is left forming the old shape.
  - *Acceptance*: a swept run leaves no readable prior-run artefact, and discovery
    classification finds exactly the current run's reports.
  - *Note for design, not a requirement*: the report filename shape
    `<reviewer>-review-output-<phase>.out` is spelled in `CWF::Common`, two sweep
    regexes, `security-review-classify` (two sites), the capture hook's own header
    comment, **four** `.cwf/docs` files (`plan-review.md`, `security-review.md`,
    `best-practice-review.md`, `workflow/stop-hooks-framework.md`) and two shipped
    `.claude/skills/**/SKILL.md` files. There are **three** carriers to weigh, not
    two: in the filename (widest radius); beside or inside the artefact; or a
    run-scoped subdirectory under the task scratch leaf, which leaves the filename
    literally unchanged everywhere it is spelled and makes the sweep fall out for
    free, at the cost of a directory lifecycle and of moving the question to what
    `<scratch>` denotes. None is recommended here; design chooses, and re-derives
    the site list with the `docs/conventions/design-alignment.md` § 3 checklist
    rather than by hand — the count above was short by two on its first pass, and
    an undercounted blast radius is what makes the wrong carrier look cheap.

- **FR8 — The documents that define the marker are updated with it.** Adding an
  identity field and a lifetime makes the existing prose definitions wrong.
  `.cwf/docs/glossary.md` § "run marker" spells both marker filenames *and* their
  field content ("with the task number and the exec phase");
  `.cwf/docs/skills/plan-review.md` names `plan-review-run` and its role at step
  0b. Both are hash-recorded.
  - *Acceptance*: the `docs/conventions/design-alignment.md` § 3 audit is run for
    the marker's name and grammar, every hit outside `implementation-guide/` is
    walked, and the hashed entries are refreshed **in the same commit** as the code
    change.

### User Stories
- **As a reviewer-orchestrating phase** I want each captured report attributable to
  the run that asked for it **so that** a re-run's synthesis cannot silently include
  a previous round's verdict.
- **As a CwF maintainer re-running one review round** I want a stale marker to
  refuse rather than retarget **so that** an ad-hoc reviewer launch cannot overwrite
  a completed phase's evidence.
- **As the reviewer of this repo's own review machinery** I want the marker's name,
  grammar and phase set in one place **so that** one site cannot be widened while
  the others lag.

## Non-Functional Requirements
### Performance (NFR1)
- The marker is read once per subagent stop and written once per run boundary. The
  change adds no additional filesystem round-trip on the capture path beyond the
  single marker read that already happens.

### Usability (NFR2)
- Every refusal names, in the diagnostic line, **which token** from the refusal
  vocabulary fired and **for which reviewer** — and nothing else.
- **No marker-derived field value is echoed into the log.** `append_diagnostic`
  only `chomp`s a trailing newline, so an embedded `\n` in interpolated text forges
  additional log lines, and that log is read by an agent at the closure gate. Name
  the field and the class; never quote the line. This is the shape
  `security-review.md` already settled for the `**Reviewers launched**` diagnostic.
- The closure gate's existing instruction — read the diagnostics log, then re-run or
  ask the owner, and never self-certify — is unaffected and unweakened.

### Maintainability (NFR3)
- The marker contract is testable without invoking a run-boundary helper against the
  live scratch parent. A test that invoked `security-review-changeset` destroyed five
  reviewer reports during Task 272; no test added here may reach the live scratch
  tree.
- **A test seam is a live surface.** If the marker path becomes injectable so tests
  can avoid the live scratch parent, that seam is itself a way to retarget capture
  in a real run and carries the same untrusted-input stance as the marker's fields.
- No new module: the contract belongs beside `review_report_path` in `CWF::Common`,
  which is where the entry says it belongs and where the reader already looks.

### Security (NFR4)
- The marker sits at a predictable path under world-writable `/tmp`. Every field
  stays untrusted input and is validated before use.
- **The identity's character class is closed, and "closed" is specified**:
  whole-string anchored with `\A`/`\z` (never `^`/`$`, which admit a trailing
  newline), ASCII-only under `/a` (since 5.14 `\d`/`\w` are Unicode by default, so
  a `\w` class is not closed at all), and explicitly enumerated. It is interpolated
  into a path only after passing that class. The rejected inputs are tested, not
  asserted — see FR6.
- Reads use `O_NOFOLLOW`, **and that guards only the final path component**. The
  hook composes the marker path from `scratch_parent()`, which does no filesystem
  work — no `mkdir 0700`, no lstat re-check of the base or the per-project level —
  so a symlinked intermediate level redirects the read while every field-level
  check still passes. The design either extends the reader to apply the same
  parent-level re-check `scratch_dir()` performs, or records the residual
  explicitly. What it may not do is leave "reads remain `O_NOFOLLOW`" standing as a
  completeness claim it does not support — this task makes that read carry *more*
  trust, not less.
- Writes remain atomic same-dir-temp + rename at mode 0600; no check-then-use gap
  is introduced.
- The run identity is an anti-confusion token, not a secret. It is not a capability:
  possessing it must not grant a write that validation would otherwise refuse.
- FR4(a–e) threat categories: (a) and (b) are not engaged — nothing here spawns a
  process or parses git output. (c) injection into the diagnostics channel is
  covered by NFR2, and into the identity by FR2's provenance prohibition. (d) is
  already closed: `scratch_parent` deliberately does not read `$TMPDIR`. (e) is the
  `O_NOFOLLOW` scope above.

### Reliability (NFR5)
- Fail-open is preserved on the capture path and fail-closed on the run-boundary
  path: a marker that cannot be written still exits non-zero at the run boundary
  (silently disabling capture for a whole MAP is the failure that behaviour
  prevents), while a marker that cannot be read is a no-op capture with a
  diagnostic.
- A partially-written marker is unobservable: the marker appears whole or not at
  all.

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf/` Perl file.
- Recorded permissions are a ceiling: an edited hashed script is chmodded back to
  its recorded mode (0500 for these helpers, 0400 for docs) and
  `script-hashes.json` updated through the sanctioned path. A sha256 violation is
  surfaced, never smoothed.
- Hooks, agent definitions and skills load at session start, so the producing
  session cannot verify the live capture path end to end. Anything requiring a
  fresh session is recorded as a gate on the merge, not as a phase pass. This is
  also why FR6's `legacy` class is guaranteed rather than defensive.
- The two shipped `.claude/skills/**/SKILL.md` files that name the report path are
  outside every hash-derived corpus check (a known open backlog item). If the
  report path shape changes, they must be updated by hand, and the fact that no
  check would have caught it recorded.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No — 1-2 days, unchanged from `a-task-plan.md`.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No. Widening to both families (owner
      decision above) adds one call site, not a concern: it is the same contract.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? No — FR1, FR2 and FR5 all land on one
      definition in `CWF::Common`.

**0 of 5 signals — no decomposition.** Reviewability (not yet a signal, per the open
backlog entry): the round added FR8 and a read-time check to FR3, so the estimate
moves up but stays well under the 1000-line changeset cap.

## Acceptance Criteria
- [ ] AC1: FR1 — writer and reader agree on path and phase set through the shared
      accessor, asserted without either naming them; repeated key is `malformed`.
- [ ] AC2: FR2 — a deterministic reader, given a report artefact and an expected
      identity, returns match / no-match; identities do not repeat within a session;
      no stop-payload field influences the identity.
- [ ] AC3: FR3 — the Task 239 sequential re-run scenario is reproduced, seen red for
      the stated reason, and green after; a planted foreign-identity report is not
      classified as this run's; the monotonic gate is unweakened.
- [ ] AC4: FR4 — beyond the bound refuses as `expired`; **within** the bound at
      realistic MAP duration is accepted; a future-dated marker refuses.
- [ ] AC5: FR5 — marker-recorded phase sets are equal per family, asserted without
      restating either list; the two families' report paths are disjoint; the
      ten-step CLI allowlist still passes its existing tests.
- [ ] AC6: FR6 — every refusal token drives no exception, no write, and one
      diagnostic; identity-charset rejections included; no marker-derived value
      appears in any diagnostic line.
- [ ] AC7: FR7 — sweep, capture and discovery classification all form matching
      paths; no site left on the old shape.
- [ ] AC8: FR8 — the design-alignment § 3 audit is run, the glossary and
      `plan-review.md` definitions match the new grammar, hashes refreshed in the
      same commit.
- [ ] AC9: `prove -r t/` green and `cwf-manage validate` clean; no test writes into
      the live scratch parent.

## Plan Review — requirements

Plan revision reviewed: `95721691205830c87477a3148c8908792e280f29`
Run key: `957216912058`

### Security Review

**State**: findings

Summary: run identity could legitimately be sourced from the reviewer's own model output, reversing the "never from the reviewer's text" capture invariant; expiry names no clock or fail-toward-expired rule; richer refusal diagnostics can forge lines in an agent-read log

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/requirements/957216912058/security.md`

### Best-Practice Review

**State**: findings

Summary: refusal-reason list is specified twice with different counts so the negative tests are unwritable; expiry bound has no value or clock-skew rule; identity validation says "closed character class" without anchoring or ASCII semantics; a marker missing the new identity field has no defined behaviour

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/requirements/957216912058/best-practice.md`

### Improvements Review

**State**: findings

Summary: the expiry bound is asserted as necessary without naming a failure that run identity does not already close, and it buys a new tunable plus a lose-the-evidence refusal path; the grep-census acceptance builds brittle new machinery that a single shared accessor plus the agreement test already covers

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/requirements/957216912058/improvements.md`

### Robustness Review

**State**: findings

Summary: phase-set requirement doesn't say which side converges and the obvious fix collides two families' report paths; run-identity is enforced only when writing a report, not when the classifier reads one; the marker lifetime has no stated bound, clock source or acceptance test for the still-valid side

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/requirements/957216912058/robustness.md`

### Misalignment Review

**State**: findings

Summary: requirements mint a fresh run-identity token although a "run key" already names one review run in the glossary and helpers, and the writer/reader phase-set equality demand would break the tested ten-step changeset CLI allowlist

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/requirements/957216912058/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All functional requirements are implemented and covered. Two are worth naming
because their acceptance turned on a distinction rather than on a feature:

- The requirement that "cannot tell" is never spent as "absent" held across four
  separate sites — the marker reader's refusal tokens, `belongs_to_run`'s refusal
  only on positive evidence of mismatch, the classifier's `ledger-absent` versus
  `ledger-unavailable` split, and a launched reviewer appearing in neither list
  being recorded `error` rather than `no findings`.
- The requirement that no marker field is trusted without validation is what made
  the run-id and `agent_id` charsets anchored `/aa` patterns rather than
  free-text comparisons.

## Lessons Learned
Writing the fail-open posture into the requirements rather than discovering it at
design time is what kept it from being argued away later: an unreadable marker
falls open because discarding the round would let an adversary who can only
*delete* the marker destroy a whole round's evidence. That residual is stated at
every site that inherits it.
