# Admit reviewer git history and composed reads - Requirements
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Admit reviewer git history and composed reads.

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

<!-- `FR4(a-e)` elsewhere in CWF names the five security threat categories. That is a
     different namespace from this task's own FR numbering, which starts at FR1 as the
     convention requires. -->

**What the review round changed, stated once so the design phase inherits settled
positions rather than re-costing them.** Three claims were checked against the tree,
not taken from a report:

1. `.cwf/scripts/command-helpers/plan-round-resolve` **already implements** the git
   hardening FR5 asks for — an environment scrub, `--no-ext-diff --no-textconv`, and
   `-c core.attributesFile=/dev/null` with `GIT_ATTR_NOSYSTEM=1`, applied in a forked
   child before exec. The history capability is therefore a **reuse**, not a build.
2. `.cwf/scripts/command-helpers/tool-check-seed` publishes the user-global layer with
   `link()`, so seeding is **create-once by filesystem property**. Editing the seed
   rules reaches no operator who has already seeded. This was previously unstated and
   is now FR9.
3. The one demonstrated width miss was the **helper-path token**, not the file
   argument: `ARG` already admits a token beginning `/`. `MDR` is a repo-relative
   literal inside an `\A…\z` wrapper, so an absolute *helper* path fails to match.

### Core Features

- **FR1 — The corpus writes one canonical invocation form per command; the permitted
  set is not widened, and the denial teaches the canonical form.**

  <!-- OWNER DECISION, taken after the implementation-plan review round. An earlier
       draft admitted the absolute helper path via a generated project-local rule.
       That is withdrawn: the form is never admitted. Both halves below are
       prohibitions, not deferrals. -->

  - The canonical form is the repo-relative helper path. Corpus sites that write the
    helper by **bare name** are corrected to it. A bare-name permit is **refused**:
    bare-name resolution goes through `PATH`, so such a permit would admit any
    executable of that name — an arbitrary program behind a permit that promises a
    read-only helper.
  - The **absolute helper path is also refused**. Admitting it cannot be done in the
    user-global layer (one file, shared across every project on the host, so it cannot
    carry a project root) and a suffix-matching pattern would admit the same-named
    script in a sibling checkout or a hostile clone. The only remaining home was the
    project-local layer — gitignored, highest-precedence, author-trusted, able to
    disarm the plugin, and producing **no reviewable diff** when widened. The permit is
    not worth electing that surface as a feature's home.
  - **The denial is made self-correcting instead.** A bounded reviewer whose command is
    refused must be told, in the refusal, what the instructed invocation *is* — so the
    next attempt is the permitted form rather than a repeat of the same denial.
  - **AC**: no corpus site instructs the helper by bare name, and no permit admits the
    bare-name or absolute-path form.
  - **AC**: the refusal a bounded reviewer receives names the canonical invocation
    shape, and reaches the reviewer on the path a **no-match** denial actually takes.
  - **AC**: the refusal still names no writable layer file and no value that disarms
    the plugin — remediation stays on operator-invoked surfaces.

  **The mechanism is constrained by how denials are emitted, and this is stated because
  getting it wrong is invisible.** `agent-scope` is allow-on-match, and
  `CWF::ToolCheck` § "THE ALGEBRA (DD2)" fixes the two dispositions: `deny-on-match`
  yields `deny(guidance)`, `allow-on-match` yields `deny(token)`. A refused
  absolute-path call matches **no** rule, so per-rule `guidance` is never emitted for
  it — guidance is an audit and operator artefact here, not something a denied reviewer
  sees. The self-correcting text therefore belongs in the plugin's fixed deny token,
  not in any rule's `guidance`.

- **FR2 — Corpus-to-permit agreement is checked by extending the instrument that
  already exists, and the check is bounded on both sides.** `t/agent-scope-lint.t`
  already runs each rule's `examples` through the plugin's decision path; what is
  missing is the corpus direction. A prose note is not a control — the absolute-path
  residual was documented in the source and still shipped as a live denial.
  - **Subject**: the **effective** set as `load()` resolves it, not `DEFAULT_RULES`
    alone. A check that reads only the seed passes green while deployed reviewers stay
    denied, which is this task's own defect one level up.
  - **Corpus membership** is derived, not hand-listed: the instruction files recorded
    in `.cwf/security/script-hashes.json`. A new instruction document is picked up
    without editing the checker, and an unregistered or planted document cannot enrol
    a form.
  - **Bound**: the corpus deliberately quotes commands reviewers are told *not* to run
    — the whole left column of the anti-pattern tables in
    `.cwf/docs/conventions/subagent-tool-selection.md` § "Anti-patterns" and
    `.cwf/docs/skills/cwf-agent-shared-rules.md`. Those occurrences are excluded by an
    **explicit marker**, never by a heuristic.
  - **AC**: an instructed canonical form with no matching permit fails the check.
  - **AC**: a permit with no corresponding instructed form is **also** reported — the
    mirror has two sides, and a permit left behind after its instruction is deleted is
    silent width.
  - **AC**: seed and effective layer disagreeing on an instructed form fails the check.
  - **AC**: the check passes against the corpus as delivered, and adding an instruction
    file requires no edit to the checker.

- **FR3 — The size-check permit stays `wc -l ARGS`, unwidened, and the exclusion is
  recorded.** The owner ruled that reviewers may use `wc`; that ruling is **already
  satisfied** — `wc-lines` ships in the rule table, `*.md` is a valid `ARG`, and the
  corpus instructs `-l` and nothing else. The only `wc` call among the fourteen was
  `cd <dir> && wc -l *.md`, refused at the composition pre-filter, so what makes the
  capability reachable is FR6's instruction fix, not a pattern change. **This is not a
  de-scope of the owner's ruling**: the ruling is met by the delivered system.
  - **AC**: the permit is unchanged, and `-w`, `-c`, `-m` and bare `wc` are recorded as
    excluded at the point of derivation, with the reason (each flag must be spelled
    individually because `ARG` refuses a leading `-`, and none is instructed).

- **FR4 — Change history for a named source path is delivered to the reviewer as a
  caller-supplied input, produced by the existing hardened capture. No `git` permit
  is added.** The reviewer's need is real and, after Task 269, **incidental** — the
  intrinsic plan-file half is closed by construction, leaving source paths nobody can
  pre-supply. CwF's shipped answer to "a bounded reviewer needs something no tool can
  produce" is the resolve pattern: the SKILL runs a helper, the reviewer `Read`s the
  `.out`. `.cwf/docs/skills/best-practice-review.md` § "Why these agents have no Bash"
  states the standing prohibition against restoring Bash so an agent can run the
  helper itself, and that prohibition is **restated here rather than cited**: do not
  grant the reviewer `git`.
  - **No pattern-based `git` permit** is added. A pattern cannot scrub an environment,
    and `ARG` refuses a leading `-`, so the hardening flags are unreachable from a
    permit by construction. This closes `a-task-plan.md` § "Open Decisions" question 3.
  - **The route transports a validated path, never reviewer-composed command text.**
    `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Report contract" already forbids an
    orchestrator auto-running reviewer-composed command text; a request route that
    ignored that would re-open the composition boundary FR6 holds, one level up.
  - **The named path is bounded**: repo-contained, no `..`, no absolute escape, no
    symlink out of the tree — the off-repo guard Task 269 already built and tested.
  - **AC**: a reviewer needing history over a named source path receives it as a
    declared input, and holds no `git` capability.
  - **AC**: a path escaping the repository is refused, loudly, and the refusal is
    distinguishable from an empty history.
  - **AC**: the route is exercised end-to-end, not merely specified.

- **FR5 — Property: no configuration, attribute file or environment the route does not
  itself control may cause program execution or alter the content the reviewer
  receives.** This is stated as a property because an enumeration is a denylist over a
  surface that grows — a git version adding a tenth knob must not pass by silence. The
  vectors Task 269 measured are the **test set**, not the definition:
  `diff.external`, `GIT_EXTERNAL_DIFF`, `diff.<d>.command`, `diff.<d>.textconv`,
  `filter.<f>.clean`, `filter.<f>.smudge`, `core.fsmonitor`, `core.attributesFile`
  (including the **global** one, which binds from outside the repo), and
  `GIT_CONFIG_COUNT`/`_KEY`/`_VALUE`. Add to the test set two vectors the measurement
  did not cover: `core.pager`/`GIT_PAGER`, and `include.path`/`includeIf` in the
  repository's own `.git/config`, which is the indirection by which a clone supplies
  any of the others.
  - **AC**: one acceptance test per vector **class** — exec-capable, silent-rewrite,
    environment-injected — not one assertion for the whole list.
  - **AC**: a `filter.<f>.clean` that rewrites content cannot change the output the
    reviewer receives.
  - **AC**: a normalising `filter.<f>.clean` cannot make a genuinely changed file read
    as unchanged. The measured failure mode is **silence in the direction that reads
    clean**, and it is the one this property exists for.
  - **AC**: no delivered instruction prescribes `-c diff.external=`, which is fatal on
    a clean host (exit 128).

- **FR6 — The composition boundary is preserved, and closed on the instruction side.**
  No permit or route added here may admit a shell-composed command; the pre-filter,
  which refuses before any permit is consulted, is not modified. The `cd <dir> && …`
  case is fixed where it is fixable — in the instruction.
  - **AC**: `shell_composition()` and the gate order are unchanged.
  - **AC**: the reviewer-facing instruction **references**
    `.cwf/docs/conventions/shell-hygiene.md` § "Launch subagents from the project root"
    rather than restating the cwd guarantee. A second copy is a drift source.
  <!-- The former AC "every composed form among the fourteen remains denied" is
       deleted, not dropped: FR7's per-call record carries it exactly once. -->

- **FR7 — The fourteen calls are re-classified against the delivered system, by the
  plugin's own decision path.** The Task 256 call set is the acceptance instrument, not
  background. The known way to get this wrong is recorded: a classifier matching at the
  pattern level and skipping the composition pre-filter **fails open**, and that is what
  produced the retracted "4 of 14".
  - **AC**: each of the fourteen is recorded as permitted or denied, with the deciding
    gate named.
  - **AC**: classification runs the plugin's own `load()`/`verdict()`, never a
    re-implementation.
  - **AC**: the counts reconcile in band — fourteen in, fourteen classified; an empty or
    unparsed command string is an error, not a silent omission.
  - **AC**: the ten calls with a tool substitute (nine `grep`, one `sed -n` line range)
    remain denied.

- **FR8 — The superseded margin claim is corrected wherever it is recorded.** Three
  figures are in circulation — "unquantified", "4 of 14", "1 of 14" — and only the last
  is measured.
  - **Mechanism**: two of the four are Task 256's finished `h-rollout.md` and
    `j-retrospective.md`, and `.claude/rules/cwf-workflow-files.md` forbids editing a wf
    step file directly. The correction to those two goes through the owning skill, or is
    recorded as an explicit exception — implementation may not simply `Edit` them.
  - **AC**: each of the four **asserts** the measured margin, or is confirmed already
    corrected. Stated as *asserts*, not *contains*: the backlog entry deliberately
    quotes the retracted figure while retracting it, and a string-contains check would
    force deletion of the very sentence that records the error.

- **FR9 — Withdrawn as untriggered, and the standing gap is recorded rather than
  carried.**

  <!-- OWNER DECISION, taken with FR1's. FR9 required a delivery route to
       already-seeded operators. FR1's withdrawal removed the thing that needed
       delivering. -->

  FR9 existed because seeding is create-once by filesystem property, so a changed
  **seed rule** is inert for every existing installation. That premise is true and
  unchanged — it is simply **not exercised by this task**. After FR1's withdrawal this
  task changes no rule in the permitted set at all: the corpus fix is documentation,
  and the self-correcting refusal is a **plugin constant**, which ships with the code
  and therefore reaches every operator on upgrade without passing through the
  create-once seed file. There is nothing here for a staleness detector to detect.

  Not silently dropped: the create-once delivery gap is real for any future task that
  edits a seed rule, and is recorded in `BACKLOG.md` so it is not rediscovered.

  **What survives, and where**: FR2 keeps its "seed and effective layer disagreeing on
  an instructed form fails the check" acceptance criterion. That is the same concern
  met at *check* time rather than at delivery time, and it still catches an operator
  whose layer predates a past seed change.

### Dropped requirements, and why

Recorded so an absence is not read as an oversight:

- **Widening the permitted set to cover `grep`/`sed`/`find`.** Ten of the fourteen calls
  had a tool substitute (`Grep`, `Read`). Serving them would undo the tool-selection
  ladder deliberately. Not a requirement.
- **Redesigning the shell-composition pre-filter.** Twelve of the fourteen were refused
  there, and *no permit can be written that admits a composed command* — a stated
  property of the design (`.cwf/docs/conventions/subagent-tool-selection.md` § "Convention",
  `.cwf/docs/glossary.md` § "bounded agent"), not a defect. **Out of scope, and this is
  a prohibition, not a deferral.**
- **Re-deriving whether git can be steered to exec by repository configuration.** Task
  269 measured it. FR5 consumes that answer as settled input and extends the test set
  by two vectors.
- **A standing `git` permit for reviewers.** Refused under FR4, on the ground that a
  pattern cannot scrub an environment.
- **A new history helper.** Refused as a second copy of hardening that already exists;
  the failure mode is that only one copy gets fixed next time.

### Owner decisions

Neither is resolved here:

1. **FR8's two finished wf files.** Correcting Task 256's `h-rollout.md` and
   `j-retrospective.md` makes a historical record state a measurement that postdates it,
   on a repo whose methodology preserves per-phase checkpoints. The cheaper option is to
   correct only the two live artefacts (the CHANGELOG entry and the backlog entry) and
   let this task's record carry the supersession. The four are named in
   `a-task-plan.md` § "Success Criteria", so this is **surfaced, not cut**.
2. **FR9's delivery route.** Whether an already-seeded operator is expected to re-seed by
   hand (with detection making the stale state visible) or the update is delivered some
   other way, is a design choice with a security property attached.

### User Stories
- **As a** bounded plan reviewer **I want** the read and size commands I am instructed
  to run to actually be permitted **so that** my report reflects what I reviewed rather
  than a list of denials.
- **As a** bounded plan reviewer **I want** to be handed what changed in a source path
  **so that** I review the delta and not just the state — which is how the Task 256 run
  produced its most valuable finding.
- **As the** maintainer **I want** the permitted set checked against the instruction
  corpus **so that** a mismatch is found by a check rather than by a reviewer failing in
  production.
- **As the** maintainer **I want** the history route to keep `git` out of the reviewer
  **so that** granting history does not import the reviewed repository's configuration
  as trusted input.
- **As an** operator who installed CwF months ago **I want** a stale permitted set to
  announce itself **so that** a fix I pulled is not silently inert.

## Non-Functional Requirements
### Performance (NFR1)
- The permit decision stays inside the existing alarmed region of the fail-closed
  plugin; no added pattern may introduce an unbounded quantifier (L6) or otherwise make
  the matcher's cost input-dependent.
- **The history artefact is bounded in bytes, and a bound that fires says so.** Command
  output becomes permanent context for the rest of a reviewer's run, and a silently
  truncated history reads exactly like a short one — the same clean-reading silence FR5
  guards against on the configuration side. Reuse the existing `bounded at <n> bytes`
  marker rather than inventing a second vocabulary.
- Any history route completes within the reviewer's normal turn budget: no worse than
  the existing `plan-round-resolve` input-preparation step.

### Usability (NFR2)
- A denial the reviewer *should* have been allowed must not read as reviewer
  misbehaviour: the deny reason names the gate that refused, so a width miss is
  distinguishable from a composition refusal without re-deriving it. Task 257 exists
  because that distinction was got wrong once.
  - **AC**: a composition refusal and an allowlist miss produce distinguishable deny
    reasons.
- **One form per command across the instruction corpus.** This binds the corpus only.
  The permitted set deliberately keeps both quoting branches of `section` — a
  single-quote-only permit would deny CwF's own documented interface — and NFR2 does not
  license collapsing them.

### Maintainability (NFR3)
- Every added pattern conforms to the existing lint rules L2-L6 and carries a `guidance`
  string stating the read-only argument.
- Every exclusion decided here is recorded **at the point of derivation** with its
  reason, in the style already used by the rule table, so a later reader does not read an
  absence as an oversight.
- Prefer extending an existing instrument to adding a parallel one: FR2 extends
  `t/agent-scope-lint.t`, FR4 extends the capture in `plan-round-resolve`.
- Perl core modules only; POSIX only.

### Security (NFR4)
- **No added route executes a program named or supplied by the reviewed repository.**
  Every program a route does execute is a fixed, project-owned one, invoked in list
  form. (Stated this way because the absolute reading — "nothing added may exec" — is
  false of the deliverable: the history capture execs `git`, and the permitted helper
  execs a Perl script. An NFR that is false of its own deliverable constrains nothing.)
- Nothing added may write or perform network I/O, across the whole option space of any
  admitted program.
- Content from the repository under review — git configuration, `.gitattributes`, and
  **the history output itself**: commit messages, author fields and diff bodies are
  attacker-authorable in a hostile clone. It is untrusted input on both counts: it may
  not influence what is executed, and per FR5 it may not silently alter what the
  reviewer is shown.
  - **AC**: history delivered to a reviewer is framed as **data, not instruction**,
    on the same terms as the caller-supplied change records Task 269 ships, and the
    reviewer reports embedded directive text as a finding rather than acting on it.
- The generated harness grant, the seeded `permissions.allow` corpus and the
  `agent-scope` permitted set are separate, non-coupled surfaces — see
  `.cwf/docs/conventions/shell-hygiene.md` § "The read-only command allowlist seed",
  which owns the three-way statement. Cited rather than restated: a third home for it is
  a third thing to keep in step.
- Any new or changed file under `.cwf/` is recorded in
  `.cwf/security/script-hashes.json`; recorded permissions are a ceiling, owner bits
  only.

### Reliability (NFR5)
- Fail closed: any error in the added paths denies rather than permits. A route that
  cannot establish the environment FR5 requires must **refuse, not degrade**.
  - **AC**: a route that cannot establish its environment exits non-zero with a named
    reason, and the caller records the failure rather than an empty result.
- A refusal is **loud**, and every degenerate history case is explicitly distinguishable:
  path untracked at HEAD, path renamed, shallow or grafted clone, empty history,
  truncated output.
  - **AC**: absence of history is never rendered as absence of change.

## Constraints
- **No permit can admit a shell-composed command** — the pre-filter runs before the
  allowlist (gate 5 versus gate 7).
- **`ARG` refuses a leading `-` structurally**, which is what makes permits option-free.
  Every admitted flag must be spelled out; the `--` pathspec separator is therefore
  unavailable to any pattern-based permit, and so are all of git's hardening flags.
- `DEFAULT_RULES` is the **seed source**, not the effective set; the user-global layer
  file is what `load()` reads, and seeding is create-once (FR9).
- The permitted set mirrors what CwF's own instructions tell bounded subagents to run —
  convenience alone does not justify a permit, and an instruction file is not a
  self-service route to widening it (FR2's membership rule and the human-in-the-loop
  fix direction are what hold that).
- Agent definitions, skills and settings hooks are **session-cached**: a corrected
  instruction is not live in the session that edits it, so live verification needs a
  fresh session.
- Issues A and B are bound to a single task by the backlog entry.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 2-3 days.
- [ ] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns — allowlist width, a history input, the instruction corpus.
- [x] **Risk**: The history route carries the hostile-clone config risk; Issue A carries none.
- [ ] **Independence**: Separable in principle, but FR7 is one shared instrument over both halves.

Unchanged from `a-task-plan.md`: two signals fire, decomposition is declined because the
backlog entry binds Issues A and B to one task and FR7 re-classifies the same fourteen
calls once. Surfaced as the owner's call, not resolved silently.

## Acceptance Criteria
- [ ] AC1 (FR1): No corpus site or permit uses the bare-name or absolute-path form, and
      the refusal a bounded reviewer receives on a no-match denial names the canonical
      invocation shape without naming any writable layer or disarming value.
- [ ] AC2 (FR2, FR3): The corpus check runs against the effective loaded set, reports
      both directions, excludes anti-pattern occurrences by explicit marker, and passes
      as delivered; the `wc` permit is unchanged with its exclusions recorded.
- [ ] AC3 (FR4, FR5): A reviewer holding no `git` capability receives history for a
      named source path; a path escaping the repository is refused loudly; and one test
      per vector class shows configuration and environment can neither steer execution
      nor alter — or silence — what the reviewer receives.
- [ ] AC4 (FR6, NFR2): The pre-filter and gate order are unchanged, the reviewer-facing
      instruction references the cwd guarantee rather than restating it, and a
      composition refusal is distinguishable from an allowlist miss.
- [ ] AC5 (FR7): The fourteen calls are re-classified by the plugin's own decision path,
      each with the deciding gate named, counts reconciled, and the ten with tool
      substitutes still denied.
- [ ] AC6 (FR8): The four artefacts assert the measured margin. (FR9's half of this
      criterion is withdrawn with FR9.)
- [ ] AC7 (NFR1, NFR4, NFR5): History is bounded with truncation stated and framed as
      data-not-instruction; every degenerate case is distinguishable; `prove -r t/`
      passes; `cwf-manage validate` is clean; every new or changed `.cwf/` file is
      recorded in `script-hashes.json`.

## Plan Review — requirements

Plan revision reviewed: `99de18c90d2166ef99c07f852830b26f7bb7ce53`
Run key: `99de18c90d21`

### Security Review

**State**: findings

Summary: widening the helper permit to bare-name and absolute path forms drops the pinning to the project's own hash-verified script, and the history route names no repo-containment check, no size bound, and no untrusted-data framing for what it returns

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/requirements/99de18c90d21/security.md`

### Robustness Review

**State**: findings

Summary: widening the seed rules does not reach an operator whose user-global allowlist file already exists (seeding is create-once), so the fix can pass its own tests while live reviewers stay denied; plus one-directional corpus check, nine untested config/env vectors, and no bound or marker on empty/truncated history

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/requirements/99de18c90d21/robustness.md`

### Improvements Review

**State**: findings

Summary: the size-check requirement asks for a permit the system already ships and the corpus never asks to widen; the history requirement re-specifies a hardened git capture that already exists in a shipped helper rather than reusing it; letting prose shorthand set permit width would admit any same-named binary on PATH; and the corpus-conformance check is unbounded over documents that deliberately quote forbidden commands

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/requirements/99de18c90d21/improvements.md`

### Misalignment Review

**State**: findings

Summary: requirements re-specify an already-shipped wc permit and an already-written cwd guarantee, mislocate the demonstrated allowlist miss to the file argument rather than the helper-path token, and propose a reviewer-side history route without addressing the shipped SKILL-runs-the-helper prohibition

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/requirements/99de18c90d21/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: the corpus-versus-permits check does not say whether it reads the seed rules or the layer actually loaded, so it could pass while reviewers stay denied; the new history channel has no output-size bound and no data-not-instruction framing

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/requirements/99de18c90d21/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every FR delivered except **FR9, which dissolved** — `DENY_REASON` is a plugin constant
shipped with the code, so nothing this task delivers travels the create-once seed channel
a staleness detector would watch. The gap is real for a future task and is recorded in
`BACKLOG.md`, filed High. FR1's owner decision (the absolute helper path is never
admitted; the bare-name permit is refused because bare-name resolution goes through
`PATH`) held through implementation without amendment.

The three facts recorded in "Measured before planning" all survived the build. The first
of them set the task's cost.

## Lessons Learned

- **"Measured before planning" paid for itself three times.** Reuse of the existing
  hardening, `link()`-based create-once seeding, and the width miss being the *helper-path
  token* rather than the file argument — each changed a requirement, and none came from a
  review report.
- **A requirement can be dissolved rather than met or deferred.** FR9 stopped applying
  when the design it was written against was withdrawn. Recording that as a dissolution
  with the residual filed is materially different from carrying it as unmet.
- **Prohibitions belong in the requirements, not the design.** FR1's two refusals — no
  bare-name permit, no absolute-path permit — are the reason no later phase re-opened the
  question under time pressure.
