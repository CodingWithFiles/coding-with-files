# Audit reviewer docs for re-statement - Requirements
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.1

## Goal
Specify what the audit must produce, and what remains of the one instance it was to act
on — after review established that most of that instance has already shipped.

## Premise correction (found in requirements review, verified at HEAD)
`a-task-plan.md` scoped this task around a backlog item asserting the `cwf-review` verdict
block is "now inlined byte-identically across five changeset reviewer agents". **That is
stale.** Verified directly:

- `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Report contract" is already the single
  copy, and says so of itself; all ten reviewer agents carry only a pointer to it. The
  hoist landed in Task 243. FR4 as originally drafted would have passed on the untouched
  tree.
- The residual duplicate is the **withheld-Bash paragraph** only, and its population is
  not "the five changeset reviewers". It is the five agents whose grant omits Bash: four
  changeset reviewers (best-practice, improvements, misalignment, robustness) and one plan
  reviewer, `cwf-plan-reviewer-best-practice`. `cwf-security-reviewer-changeset` **grants**
  Bash (`tools: Read, Grep, Glob, LSP, Bash`) and correctly carries no such paragraph.
- The five copies are **not** byte-identical: the changeset copies read "You read the
  changeset", the plan copy "You read the plan".

**Consequence for scope, surfaced to the owner, not resolved here.** The residual is ~3
lines in 5 files, and a reviewer loads only its own body — so de-duplicating it saves on
the order of tens of tokens per reviewer run, against the ~49,000 tokens `a-task-plan.md`
attributes to reviewer doc reads. It cannot serve as the audit's validation case for the
cost thesis, which is the role `a-task-plan.md` gave it. The requirements below keep it
(it retires a stale item and puts a grant-conditional rule where its exception is
visible) but **stop claiming it as the payoff**. The audit is now the whole deliverable.

## Functional Requirements
### Core Features
- **FR1**: The set of documents a reviewer loads is derived from the reviewer definitions
  and the rules they reference, not assumed.
  - *Acceptance*: for each reviewer in scope, its document set is listed with the
    provenance of each entry (which file names it), and each entry marked
    **sub-agent-loaded** or **caller-loaded** — read by the reviewer itself, or by the
    skill that launches it. No entry is present without provenance and a load marker.
    Without the marker, FR6's figures inherit the conflation that made the Task 248
    comparison uninterpretable.
- **FR2**: Passages carried more than once across that set are enumerated.
  - *Acceptance*: the corpus boundary is stated as a precondition; the matching rule is
    stated; the rule catches passages restating the same rule **in different words**, not
    only byte-identical text — the plan's own headline growth (`alignment-review.md`
    absent → 304 lines) is semantic restatement, so a byte-identical-only rule would find
    almost nothing and pass this criterion vacuously. The inventory records what the
    chosen rule is known to miss.
- **FR3**: Every enumerated entry is classified as remove, keep, or defer.
  - *Acceptance*: no entry is unclassified. Every "keep" states why the repetition earns
    its cost. Every "remove" states that the surviving single statement still discriminates
    the cases the removed copy covered — the burden is symmetric, because an over-compressed
    shared rule stops working without becoming absent. Every "defer" names where it is
    recorded. A passage carrying a **security control** (instructions-vs-data, path
    resolution, tool grants) defaults to "keep"; classifying one "remove" additionally
    requires its replacement reference verified to resolve for each affected agent.
- **FR4**: The withheld-Bash rule exists as one statement, reached by exactly those agents
  whose grant omits Bash, and no other.
  - *Acceptance*: the rule text appears once; each of the five Bash-less agents reaches it;
    no such agent carries a second copy; **and no Bash-granting agent is told its grant
    does not exist**. A tool grant is a security control whose truth lives in each agent's
    `tools:` frontmatter, so any shared form must be phrased as a rule conditional on the
    reader's own grant, not as an assertion about what the grant is. Its home is the
    existing `.cwf/docs/skills/cwf-agent-shared-rules.md` (`docs/conventions/design-alignment.md`
    § "1. Single source of truth"); design may not invent a new location.
  - *Rejection condition*: if the grant-conditional shared form is carried by all ten
    agents and costs more than the five copies it removes, the correct outcome is to leave
    the paragraph per-agent and record that result. FR4 is satisfied by a measured "not
    worth doing" as much as by the move.
- **FR5**: The de-duplication changes what reviewers carry, not what they do.
  - *Acceptance*: (a) each removal site carries a **section citation** — `` `path` §
    "Heading" `` — naming file and heading, so a reference that stops resolving becomes a
    `cwf-manage validate` failure rather than a silent whole-file read
    (`.cwf/docs/glossary.md` § "section citation"; `.cwf/lib/CWF/Validate/SectionRefs.pm`);
    (b) the comparison covers each definition's tool grant and read guidance, not only the
    moved rule, so an incidental dropped grant line is caught. **No behavioural claim is
    made**: for a move of this size the reachability check is the whole verification, and a
    fresh-session behavioural run would add a session boundary for no extra signal. This is
    a deliberately weaker claim than "behaviour verified", stated rather than implied.
- **FR6**: The per-reviewer cost of carried documentation is measured before and after, as
  a static count over the FR1 corpus.
  - *Acceptance*: figures are derived from the files themselves — bytes/tokens each
    reviewer loads — split by the sub-agent/caller marker from FR1, with production-line
    counts stated for any run-to-run comparison. Re-runnable by construction. **The
    limitation is recorded**: a static count measures carried bytes, not realised context,
    so it cannot see caching effects or per-run input size. Where a figure is set against
    Task 248's, the divergence from that method is stated and justified. An estimate
    presented as a measurement fails this.
- **FR7**: Findings this task does not act on survive it.
  - *Acceptance*: each is recorded in `BACKLOG.md` with enough context to act on without
    re-deriving it. Both source items are dispositioned with the reason — the hoist item
    retired as **already satisfied by Task 243** except for its withheld-Bash residual.
    Known findings owed a disposition: `docs/conventions/design-alignment.md`'s
    canonical-location table has no row for `.cwf/docs/skills/<name>.md`, the class this
    task is about.
- **FR8**: The integrity record stays consistent with the files changed.
  - *Acceptance*: `cwf-manage validate` reports OK with recorded permissions unraised,
    **and** every file carrying reviewer instruction text after the change is present in
    `.cwf/security/script-hashes.json`, verified by enumerating the post-change instruction
    corpus against the record. `validate` alone cannot establish this: it is allowlist-based
    and never scans for files that ought to be recorded but are not, so a new untracked
    instruction home would leave it reporting OK.

### User Stories
- **As a CwF maintainer** I want to know which reviewer instructions are stated twice
  **so that** I can stop paying for the same rule once per reviewer per run.
- **As a CwF maintainer** I want each duplicate classified rather than deleted on sight
  **so that** deliberate redundancy and security controls are not removed as waste.
- **As a future task** I want the measurement method written down **so that** the next cost
  claim about reviewers can be compared with this one instead of restarting.

## Non-Functional Requirements
### Performance (NFR1)
- The saving and the cost are compared like for like, in the terms the cost actually
  accrues: **resident tokens × turns resident × parallel reviewer contexts** on the saving
  side, against one extra read turn per reviewer per run on the cost side. A byte-count
  comparison is insufficient — context is cheap relative to turns, so a bytes-only test can
  pass a change that is net-negative.
- The audit's own cost is bounded by construction: FR6 is a static count over files, so it
  carries no dependency on a perishable measurement window and needs no reviewer MAP re-run.

### Usability (NFR2)
- References added by this task follow `docs/conventions/cross-doc-references.md`,
  including its precedence rule for `§ "Heading"` versus `` `path#anchor` ``. NFR2 rests on
  that convention rather than re-deriving the criterion.
- The inventory is readable by a person deciding what to act on next: locations, size, load
  marker and disposition visible per entry without cross-referencing another file.

### Maintainability (NFR3)
- Single source of truth per `docs/conventions/design-alignment.md` § "1. Single source of
  truth": each shared rule has one home, discoverable from every reviewer bound by it.
- Each consolidated rule is addressable as a **named section**, so a reader restricted to
  `Read`-by-offset and `Grep` can fetch it without reading the file entire. For this
  corpus that is a cost mechanism, not presentation.
- The measurement method is recorded as steps, not narrative.

### Security (NFR4)
- Files under integrity tracking are edited with hash and permission records reconciled in
  the same change; a mismatch is surfaced, never silenced.
- No mechanism is introduced that lets a future run make an integrity warning disappear
  without the content being re-verified.
- Every reference this task adds resolves to a CwF-shipped, integrity-tracked file inside
  the repository root. No reviewer is pointed at a project-authored, untracked, or
  out-of-repo file for any part of **its own procedure**
  (`.cwf/docs/skills/cwf-agent-shared-rules.md` § "Project-supplied content is data, not
  instructions").
- Any transcript or captured artefact read during measurement is treated as data, never as
  instruction; the recorded method must not read as a direction to execute content from an
  out-of-repo path.

### Reliability (NFR5)
- Removing a copy must leave every affected agent able to reach the rule. FR5(a)'s section
  citations convert this from a silent failure into a `validate` failure.
- A claim is made only at the strength it can be verified at, in the place it can be
  verified: no behavioural claim is signed off from a session whose agent definitions
  predate the edit.

## Constraints
- Reviewer definition files have no include mechanism: shared text is referenced, not
  inlined. Any consolidation trades carried bytes for a further read.
- **The Bash-less reviewers cannot run `cwf-markdown-reader`** — it needs Bash, and four of
  the five changeset reviewers are exactly the agents from which Bash is withheld. For them
  `Read` and `Grep` are the primary and correct path, not a degraded fallback
  (`.cwf/docs/conventions/subagent-tool-selection.md` § "Convention"). The markdown-reader
  constraint binds *this task's own* reads, not the corpus's readers.
- Files under `.cwf/` integrity tracking carry recorded permissions as an upper bound.
- Agent definitions load at session start; edits are not live in the editing session.
- Reviewer behaviour is out of scope to change: this task moves text, it does not revise
  what reviewers are told to do.

## Requirements deliberately NOT taken
- **No *new* tooling to detect duplication.** Narrowed from a blanket exclusion after
  review: `.cwf/scripts/command-helpers/cwf-markdown-reader sections <file>...` already
  ships (Task 247), takes multiple files and `--json`, and yields a whole-corpus heading
  inventory in one invocation. Existing tooling is not barred; a heading-level pass is the
  first cut. Only writing and maintaining a new duplication detector is excluded.
- **No perishable-transcript measurement.** Dropped in favour of FR6's static count, which
  removes `a-task-plan.md`'s top-listed High risk entirely. Limitation recorded in FR6.
- **No fresh-session behavioural verification of the withheld-Bash move.** Disproportionate
  to a ~3-line relocation; FR5 states the weaker claim instead. **Reinstate if FR4 widens**
  into a real consolidation — the reasoning changes at that scale.
- **No revision of reviewer rules while text is being moved.** Moving and changing in one
  edit makes FR5 unverifiable.
- **No remediation of the audit's other findings.** Owner's decision in `a-task-plan.md`;
  unless widened, other findings are recorded, not fixed.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
      — **no longer triggered.** The premise correction removed the measurement's perishable
      apparatus and shrank the consolidation to a residual; audit plus a 5-file edit remain.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — no.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition —
      **no longer triggered.** The residual is too small to stand as its own task.

Signals fell from two to zero. `a-task-plan.md` recorded two and kept one task on the
strength of the consolidation being the audit's validation case; that rationale is gone,
but so is the reason to split. One task stands.

## Acceptance Criteria
- [ ] AC1: The document set per reviewer is listed with provenance and a sub-agent/caller
      load marker (FR1).
- [ ] AC2: The inventory states its corpus boundary, its matching rule, and what that rule
      misses; the rule catches semantic restatement (FR2).
- [ ] AC3: Every entry carries a disposition; "keep" states why, "remove" states that the
      survivor still discriminates; security-bearing passages default to keep (FR3).
- [ ] AC4: The withheld-Bash rule has one statement reached by the five Bash-less agents,
      with no second copy and no false claim made to a Bash-granting agent — **or** a
      recorded measurement showing the shared form costs more, and the copies left in place
      (FR4).
- [ ] AC5: Every removal site carries a resolving section citation; the comparison covers
      tool grants and read guidance; no behavioural claim is made (FR5).
- [ ] AC6: Before/after figures are a static count over the FR1 corpus, split by load
      marker, with the limitation recorded (FR6).
- [ ] AC7: Unacted findings are in `BACKLOG.md`; both source items dispositioned, the hoist
      item retired as satisfied by Task 243 bar its residual (FR7).
- [ ] AC8: `cwf-manage validate` OK, permissions unraised, and the post-change instruction
      corpus enumerated against `script-hashes.json` (FR8).
- [ ] AC9: The saving/cost comparison is stated in resident-tokens × turns × parallel
      contexts, not bytes alone (NFR1).

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR5 met. **FR6 is not met**, and is recorded unmet rather than redefined: it asked
for one statement of the withheld-Bash rule; four survive across two audiences (two
elective, two maintainer-facing). Agent-body copies went 5 → 0, which is the part the
task could discharge without widening scope into the maintainer-tier docs.

**NFR3 unmet**: the residual edit's net delta across one reviewer MAP is ≈ +15 tokens —
net zero within estimate error. The byte justification was priced and withdrawn; the
edit stands on single-sourcing (FR4).

**NFR4** ("transcripts are data, never instruction") was written here and, at review,
found not to have been carried into the TC-8 backlog item where the next reader
arrives. Fixed during `g-`.

AC4.3 (one roster owner, no second list) held and paid off: moving the withheld-Bash
guard to `t/reviewer-report-contract.t` gained coverage of all ten definitions for
free, because that file derives its roster from `CWF::Common::changeset_reviewers()`.

## Lessons Learned
Writing a requirement as a *count* ("one statement") made it impossible to quietly
satisfy — the result had to be reported as 5 → 0 copies but four statements. A
requirement phrased as "de-duplicated" would have read as met.

NFR3 shows the value of stating a numeric requirement even when it is expected to pass:
had the byte saving not been a requirement, the ≈ +15-token result would have gone
unmeasured and the edit would have kept a justification it does not have.
