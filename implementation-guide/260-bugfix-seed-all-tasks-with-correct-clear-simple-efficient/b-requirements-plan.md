# Seed all tasks with correct/clear/simple/efficient - Requirements
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Seed every task with four standing requirements — Correct, Clear, Simple, Efficient, in
that order — defined once for the project and reaching each task through its
requirements file, with a deterministic report when a task edits them locally.

**Written out of letter order.** `a-`, `c-`, `d-` and `e-` were Finished before this
file existed — it was created by the very change this task ships (D6, the single
retrofit). This file is therefore both a requirements document and the task's own
end-to-end proof: its `## Standing Requirements` block below was spliced by
`template-copier-v2.1` from `.cwf/docs/conventions/standing-requirements.md`, not
typed. The requirements are stated as they would have been had the phase run first,
and every one is checked against what `c-`/`d-` already decided.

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
- **FR1**: The four standing requirements have exactly **one** definitional home, and
  every task **created in the v2.1 format** receives them from it. *Acceptance*: AC6.
  (Bounded to v2.1 deliberately: `V20.pm` and `template-copier-v2.0` are untouched by
  design — see Constraints — so an unqualified "every task" would be false against a
  boundary this plan drew on purpose.)
- **FR2**: Every supported task type has a requirements phase. *Acceptance*: all five
  `.cwf/templates/<type>/` sets carry a `b-requirements-plan.md.template` symlink to
  the one pool file, **and** `%WORKFLOW_FILES` lists `b-requirements-plan.md` for all
  five, so a newly created task of any type both writes the file and enumerates it.
- **FR3**: The two encodings of a type's step set cannot diverge undetected, for every
  type the project declares. *Acceptance*: an automated assertion compares
  `%WORKFLOW_FILES` against the symlink directories, per type, and fails on divergence.
  **Accepted limit**: the assertion iterates `cwf-project.json:supported-task-types` —
  itself a *third* encoding — so a type present in `%WORKFLOW_FILES` or on disk but
  absent from that config is never compared. Bounding it to the declared set is
  correct (an undeclared type is unreachable through `validate_task_type`), but the
  bound is stated rather than left to be discovered. Detection, not removal: deriving
  one encoding from the other stays a separate backlog chore.
- **FR4**: Task creation **fails** rather than emitting a requirements file without the
  standing requirements, and fails before writing anything. *Acceptance*: with the
  anchor absent, the convention unreadable, its section empty, absent or doubled, the
  copier exits non-zero and AC3 holds.
  **Accepted cost**: the check is a **no-op** when the selected template set contains
  no b-template, so an installed project that removed the symlink, or a user-defined
  type, gets a task with no standing requirements and no diagnostic. Deliberate — the
  alternative aborts all task creation over a file the type does not use — but it is a
  silent supply failure and is recorded as one, not left in a code comment.
- **FR5**: A task-local edit of the block is reported at requirements review.
  *Acceptance*: `plan-mechanical-check --plan-type=requirements` emits a finding when
  the b-file's `## Standing Requirements` section differs from the convention's, and
  none when it matches, where **"differs" means: after stripping trailing whitespace
  from each line and normalising to a single final newline, and after nothing else,
  the two byte strings are unequal.** Stating the normalisation here rather than only
  in the implementation is what makes this criterion checkable against a
  re-implementation; leading indentation, blank lines and internal spacing are all
  significant.
  A b-file with **no such section at all** is **not** a finding: the check is bounded
  by the heading's own presence, so tasks created before this change and authored
  after it do not misfire.
  **Accepted cost**: whole-section deletion is therefore indistinguishable from a
  pre-change file. The heading bound itself is not evadable by whitespace —
  `cwf-markdown-reader` strips trailing whitespace from every captured heading title,
  so `## Standing Requirements ` still matches — but a *renamed* heading defeats the
  check exactly as deletion does. See NFR2 for who exercises the remaining control.
- **FR6**: The finding reports the *fact* of deviation and never quotes the deviating
  text. *Acceptance*: the finding text is composed **only** of fixed literals, the
  resolved convention path and two integer line counts — no operand-derived substring
  of either section body appears in it. Asserted against a fixture whose section body
  is instruction-shaped prose.
- **FR7**: Tasks that predate the change are not punished for a phase they never had.
  *Acceptance*: a finished `bugfix`/`chore`/`hotfix` subtask holding **no** `b-` file
  does not block its parent's gated phases; one holding a `Backlog` `b-` still does.
  **Accepted cost**: the carve-out is absence-based and permanent, so a task created
  *after* this change whose b-file is **deleted** also passes a gate that otherwise
  fails closed with no override. The control is FR4: a post-change task of these types
  cannot be created without the file, so absence implies deletion, and a deletion is
  visible in the changeset diff.
- **FR8**: `R` is its own namespace, and is documented as such. *Acceptance*: the
  glossary and `cwf-agent-shared-rules.md` state that `R1`–`R4` are unrelated to
  `FR`/`NFR` numbering and to `FR4(a–e)`, CWF's security threat categories.
  (An earlier draft added "and `FR4(a–e)` still means only those categories wherever
  it appears" — cut, because no change in this task could falsify it. A structural
  alternative, prefixing the identifiers `SR1`–`SR4` so the collision cannot be read
  at all, was considered and declined: the clarity gain is marginal now that `R` has
  shipped through the convention, the glossary, the shared rules, the check and the
  tests, and the rename would sweep hash-recorded files for it. Recorded so it is not
  silently re-opened.)
- **FR9**: The design priorities are subordinated to `R1`–`R4` without either list
  being deleted, and the residue each covers that the other does not is named.
  *Acceptance*: `.cwf/docs/workflow/workflow-steps/design.md` states the subordination
  together with the residue (Testability = how correctness is demonstrated;
  Reversibility = the cost of being wrong later — neither covered by `R1`–`R4`), and
  `.cwf/templates/pool/c-design-plan.md.template` and
  `.claude/skills/cwf-design-plan/SKILL.md` each carry the one-line subordinating
  clause. No file asserts a competing precedence.
- **FR10**: The resolved definitional home is **integrity-tracked**. *Acceptance*: the
  file `standing_requirements_path()` resolves to is recorded in
  `.cwf/security/script-hashes.json`, so a change to it is a `cwf-manage validate`
  violation. This is not a restatement of the hash-refresh convention: it is the
  property that makes the single home safe at all. FR5 compares the b-file *against*
  the convention, so it detects drift in **one direction only** — an edit to the
  convention itself is invisible to it, and every subsequent task matches the new text
  and reports clean. Without FR10 nothing stands between that and text of an
  attacker's choosing reaching every future task's agent context verbatim.
- **FR11**: The four are **consumed**, not merely delivered. *Acceptance*:
  `.cwf/docs/skills/cwf-agent-shared-rules.md` instructs every reviewer that a finding
  turning on one of the four is cited by identifier, and the two improvements-lens
  agent definitions reach that instruction rather than a topic-scoped pointer past it.
  Delivery without consumption is the piece of this change most able to regress with
  nothing going red: FR1–FR10 would all still pass.

### User Stories
- **As a task author** I want the four to arrive already in my requirements file **so
  that** the standard I am judged against is in front of me before I write a line of
  my own requirements.
- **As a reviewer** I want a deterministic report of any task-local edit of the block
  **so that** I do not have to read four paragraphs of boilerplate on every review to
  notice one that was quietly reworded.
- **As a maintainer** I want to change the four in one file **so that** the change
  reaches every future task without a sweep.

## Non-Functional Requirements
### Performance (NFR1)
Two costs, and the second is the one that matters.

- **Task-creation cost (capex)**: the splice adds two `cwf-markdown-reader`
  invocations per creation run — not per file. Milliseconds, against an operation that
  already forks git. No budget beyond "not perceptible": `R4` ranks last and nothing
  here is on a hot path.
- **Per-task resident cost (transitive)**: the spliced block — four requirements plus a
  ~13-line HTML comment — lands in **every** b-file, permanently, and b-files are read
  by plan reviewers, by `alignment-resolve` and through parent-context inheritance. It
  is a recurring charge on every future session that reads one, and it is the only one
  of the two without a ceiling. **Accepted, explicitly**, at roughly 350 tokens per
  task: having `R1`–`R4` in front of the author *before* they write their own
  requirements is the whole point of the change, and a pointer was weighed and rejected
  in `a-` on exactly that ground.
  **The comment block is spliced too, and that is the deliberate half of the
  decision.** It carries the editing rule ("don't reword, reorder, renumber or
  delete"), which is guidance for the person editing *that file* and is therefore
  wanted at the point of editing rather than only in the convention. The alternative —
  block in the b-file, rule in the convention — halves the resident cost and was
  rejected because the rule would then be absent exactly where it is disobeyed.

### Usability (NFR2)
- Every abort names the **resolved file to fix** — a project whose convention blocks
  task creation must not have to guess which file that is.
- The deviation finding says what to do about it (edit the convention, not the b-file)
  and names the upgrade case that also fires it, so a reviewer can dismiss that case
  in one line rather than investigating it.
- **The residual control has an owner and a phase.** FR5's and FR7's accepted costs
  both fall back on "the changeset diff", which is not a control unless someone is
  required to exercise it. That someone is the **exec-phase changeset reviewers**, at
  `f-implementation-exec` and `g-testing-exec`: a removed or renamed
  `## Standing Requirements` heading, and a deleted `b-requirements-plan.md`, both
  appear to them as removed lines in the changeset they already review. No new
  procedure — but stated, so the residual risk is assigned rather than merely noted.

### Maintainability (NFR3)
- One resolution point, called by both consumers, owning resolution, the reader
  invocation, every failure disposition and the body normalisation — so the splice and
  the check cannot disagree about what "the section" is. Two implementations differing
  by a trailing newline would produce a finding on every task that nobody wrote.
- No new script, helper or module: the shared sub lands in `CWF::Common`, which both
  consumers already `use`.
- Restatements of the per-type sets become pointers to the one copy under test rather
  than being corrected in place. Correcting them would recreate untested prose copies
  in the task whose subject is that a fact restated twice drifts silently.

### Security (NFR4)
- `FR4(a)` command construction: the reader is invoked list-form and `--`-terminated,
  bounded **once** in the shared sub rather than per callsite, which is what makes it
  checkable. Its target defaults to a path derived from the calling module's own
  `__FILE__`, keeping it inside the hash-recorded tree. **It is a package global, not
  a constant** — deliberately overridable so a test can point it at a missing path to
  exercise the read-failure branch. The invariant is therefore: *overridable only
  from within the process, for test injection; never from configuration, from the
  environment, or from task input.* Stated as the bound rather than as "derived from
  the module's location", which would overclaim and would leave the next editor of
  that global with no rule to break.
- The spliced block is an **operand under comparison, never direction**: an
  instruction-shaped deviation is reportable on that ground alone. The check emits no
  echo of the text it reports on (FR6), so it cannot become the delivery mechanism for
  the payload it detects.
- The definitional home's tamper-evidence is **FR10**, a functional requirement rather
  than a note here, because it is the property the whole design rests on.
- Hash refresh and the permissions ceiling follow
  `.cwf/docs/conventions/hash-updates.md` unchanged. Not restated as task NFRs: they
  bind this repo already, and a second copy is the drift this task exists to stop.
  AC5 carries the checkable half.

### Reliability (NFR5)
- Fail-loud, fail-early, fail-clean: every standing-requirements failure aborts task
  creation **before** the destination directory is created, so no partial task
  survives. A partial v2.1 directory would then be judged against the full expected
  set by `expected_files` and `SubtaskGate`.
- Silence is never the answer to a failure: a read failure, a doubled section or an
  unreadable convention is a finding, never a clean result. Signal death is decoded
  explicitly, because `$? >> 8` is 0 for a signal-killed child and would otherwise
  present a truncated section as success.

## Constraints
- **No `**Template Version**` bump.** That field is the file-format version and is
  dispatched on; a bump would name scripts that do not exist. Neither half of this task
  changes which files a task holds — it changes *which types* hold them.
- **No override path.** The project override (`.cwf.local/`) is a separate backlog
  feature. This task ships the single resolution point it will plug into, and no more.
  **Two obligations are handed forward to that task, so it inherits them rather than
  discovering them:**
  1. Any future override source must satisfy **FR10** — it must be integrity-tracked —
    or it must not be admitted as a splice source. An override is by definition
    project-local and likely uncommitted, so it would otherwise supply the spliced
    text while carrying none of the tamper-evidence the current path has, and FR5
    would still report clean. The analogous invariant is already written down for
    `exclude-paths.review` in `security-review.md` § "The floor the review list cannot
    cross", and for the same reason.
  2. `.cwf/docs/conventions/standing-requirements.md` states "There is no per-task and
    no per-project override" as an absolute. That sentence is scoped to *today* and
    must be edited by the `.cwf.local/` task.
- **The documented project-docs adaptation route is not an override for the splice.**
  `.cwf/docs/skills/alignment-review.md` tells an adopting project that it adapts a
  shipped `.cwf/docs/conventions/*.md` rule by recording a same-named variant under
  `<project-docs-path>/conventions/`, whereupon both are emitted and the collision is
  reported as a `name-collision` defect. `standing_requirements_path` resolves the
  shipped path unconditionally, so a project following that route would get its
  variant into the alignment set while every b-file still received the shipped block.
  That interaction is **recorded as a decision, not a surprise**: for this convention
  the project-docs route is a documentation-level adaptation only, and it does not
  change what is spliced. Changing that is the `.cwf.local/` task's job.
- **No retrofit.** Existing task directories are not rewritten; task 260's own b-file
  is the sole exception, and it exists to prove the mechanism end to end.
- **`V20.pm` unchanged.** A v2.0-format task keeps its historical step set; editing it
  would rewrite what v2.0 tasks *were*.
- US spelling in "optimize"/"optimization" is part of the block's fixed text, quoted
  from the owner. It is not corrected to house style.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No — under a day
- [x] **People**: No — single author
- [ ] **Complexity**: **Yes** — many files across six subsystems, plus a
      self-application
- [x] **Risk**: No — each risk-bearing part has an owning procedure *and* an automated
      gate
- [x] **Independence**: No — the steps exist to turn each other green, and the symlink
      and `%WORKFLOW_FILES` halves must land together

**Verdict**: 1 of 5 — no decomposition. Unchanged from `a-` and `d-`: the complexity is
breadth, not depth. Splitting would separate edits that must land together, which is
the failure mode the design was written to prevent.

## Acceptance Criteria
- [ ] AC1 (FR2, FR4): A newly created task of **every** type carries `R1`–`R4` verbatim
      and in order, verified by extraction and `diff` against the convention — not by
      eye
- [ ] AC2 (FR2): `workflow-manager status <n> --workflow` on a new task of every type
      **lists** the b-file (checking only that it exists on disk passes under the bug
      this guards against)
- [ ] AC3 (FR4): Every standing-requirements abort **creates no task directory that did
      not exist beforehand, and modifies none that did**. Worded that way rather than
      "leaves no task directory behind", which is false — and rightly so — for a re-run
      against a pre-existing destination: the pre-flight runs before the directory is
      created, so an existing one correctly survives untouched
- [ ] AC4 (FR5, FR6): The deviation check fires on a reworded or gutted section, stays
      silent on a matching one and on an absent one, and quotes nothing
- [ ] AC5 (FR5, NFR5): **Broken never reads as clean.** Each failure disposition
      produces a *finding*, not silence: a read failure on either side, a doubled
      section on either side, an empty section in the b-file, and a convention that is
      unreadable, sectionless or empty
- [ ] AC6 (FR3, and the suite): `prove -r t/` fully green and `cwf-manage validate`
      clean, with every recorded file's on-disk mode equal to what its step captured
- [ ] AC7 (FR1, FR10): The R1 sentence appears in the convention and in task b-files,
      and nowhere else in the shipped tree; and the convention is recorded in
      `.cwf/security/script-hashes.json`, so an edit to it is a `validate` violation
- [ ] AC8 (FR7, FR8): A finished legacy subtask with no `b-` does not block its parent
      and one with a `Backlog` `b-` does; and the glossary carries the `R`-versus-`FR`
      and `R`-versus-`FR4(a–e)` disambiguation
- [ ] AC9 (FR9, FR11): The subordination is stated in `design.md` with the residue
      named, and the one-line clause appears in both the `c-` template and the design
      SKILL; and `cwf-agent-shared-rules.md` carries the cite-by-identifier
      instruction with both improvements-lens agents pointed at it rather than past it

## Plan Review — requirements

Plan revision reviewed: `8a69d03fc6af92d481295473d99d459b074977bb`
Run key: `8a69d03fc6af`

All five lenses returned `findings`; all five reports were captured and reconciled from
disk (`security-review-classify --expect improvements,misalignment,robustness,security,best-practice`
— five `<reviewer>: findings` lines, no `missing:` line). Reports preserved under
`plan-reviews/requirements/8a69d03fc6af/`, each with the author response at its head.

Twenty findings raised, **nineteen applied**. This revision is the result; it is
materially different from the reviewed one, which is why the run key above names the
revision the reviewers actually read.

The one not applied is recorded because it was refuted on its premise rather than
declined on judgement, and because the premise was mine:

- **Robustness F1 — "a one-character heading edit silently defeats the check".** The
  reviewer read a comment in `CWF::Common::md_section` stating that `--exact` matches
  the heading untrimmed, and reasoned correctly from it. **The comment was wrong.**
  `cwf-markdown-reader`'s `parse_headings` strips trailing whitespace from every
  captured heading title (`:222-224`), so `## Standing Requirements ` still matches —
  verified by execution and pinned in `t/common.t`. Only the *needle* is untrimmed, and
  both callsites pass a literal constant. **The source comment has been corrected**,
  since a wrong comment in a hash-recorded module that has already misled one reviewer
  will mislead the next. FR5 now states the fact positively, and names heading *rename*
  — not whitespace — as the evasion sharing deletion's disposition.

Two findings are worth surfacing beyond the applied set:

1. **Security F1** was the sharpest: FR5 detects drift in one direction only, so a
   change to the convention itself is invisible to it, and the only thing preventing
   arbitrary text from reaching every future task's agent context was an unstated
   reliance on the hash manifest. Now **FR10**, with the obligation handed forward to
   the `.cwf.local/` task rather than left for it to discover.
2. **Best-practice F1** forced the cost question the plan had answered only for the
   cheap half. The per-task resident cost is now stated, accepted with a number, and —
   the substantive part — the comment block's inclusion is a **decision** with a
   rejected alternative, not a default.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every functional and non-functional requirement in this file is met; see
`g-testing-exec.md` for the case-by-case evidence. This file is itself the first
artefact the change produced — it was created by the real `task-workflow create` after
the design moved the four into the requirements phase, which is why it is committed
after `d-` and `e-`.

Its `## Standing Requirements` block was also the first real content the new
`plan-mechanical-check` was pointed at, and the run found **two** defects: an
explanatory paragraph written between the block and `## Functional Requirements` had
been absorbed into the block's section (29 lines reported against the convention's 21),
and the write path underneath emitted `Wide character in print` because
`atomic_write_text` declares `binmode ':raw'`. The paragraph moved under `## Goal`; the
encoding is fixed at the callsite and the same gap in eight other callers is a backlog
entry.

## Lessons Learned

- **The first live run of a new checker belongs on the task's own artefacts.** One
  command, two defects, both before anything shipped.
- **NFR wording that reads two ways will be read both ways.** The reliability NFR's
  sentence on signal death was ambiguous enough that a reviewer could not tell whether
  the case was tested or merely decoded. It is now produced deliberately, by pointing an
  overridable reader at a script that emits a partial section and then kills itself.
- **A requirement stating an invariant is worth more than one stating a value.** NFR4's
  bound on `$MARKDOWN_READER` — overridable in-process for test injection, never from
  config, environment or task input — is what let a later reviewer finding be answered
  by citation rather than by re-argument.
