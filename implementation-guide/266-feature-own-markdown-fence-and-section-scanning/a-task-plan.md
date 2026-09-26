# Own markdown fence and section scanning - Plan
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Baseline Commit**: 6a981088bcf65626857f7167e8e45c72b4723cb8
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Give CwF **one** correct markdown fence-and-section walk, and make every scanner that
needs fence state a caller of it.

**Why (intent):** `CWF::MarkdownParser` toggles fence state on any `/^```/` (lines 33,
64). It tracks neither the fence character nor the fence length, so a nested
four-backtick block desynchronises the scan. Measured in Task 247 against a fixture
holding an *example* status block inside a nested fence: `has_section(## Status) = 1`,
`extract_field(Status) = Decoy`. `find_field_line` is the same scan and is used for
**writes** as well as reads, and it is reached by `cwf-set-status`,
`cwf-checkpoint-commit`, `alignment-resolve`, `CWF::TaskState` and
`reviewers_launched_get` — so a wf file documenting a status block or a
`**Reviewers launched**` roster inside a nested fence can have that field read, or
written, at the wrong line. That includes the input to the review-anchor decision. The
defect is latent (no such tracked file exists today), and a CwF-documenting-CwF repo is
exactly the population that writes one. Twelve fence scans exist across the tree
implementing three different rules; one of them is correct.

**Explicit request:** "create a feature task for `CWF::MarkdownParser mis-parses nested
fences`; make an effort to find a cuspy solution, efficient, clean, simple. text parsing
has existent for aeons we're not reinventing the wheel here."

The last clause is a binding design constraint, not colour. The correct scanner already
exists in this tree — `.cwf/scripts/command-helpers/cwf-markdown-reader`'s
`parse_headings` (char *and* length, indent bounded `[ ]{0,3}`, tildes, frontmatter
skipped, `/a` on every pattern, `\z` anchors, CRLF normalised at the single read choke
point), covered by `t/cwf-markdown-reader.t`. **Port it; do not re-derive it.** Core-Perl
only rules out a CommonMark distribution, so the wheel being reused is our own tested
one.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A wf file whose nested fence contains an example `**Status**:` (or
      `**Reviewers launched**:`) block reports the **real** field, on reads and on
      writes. The Task 247 `Decoy` fixture is committed as a test, and it fails before
      the fix.
- [ ] The fence rule — nested fences, tilde fences, opening indent ≤ 3 spaces, CRLF,
      unclosed-to-EOF — is decided in exactly one place, and every scanner listed in the
      backlog entry's disposition table either uses it or carries a recorded reason for
      not using it.
- [ ] A read-then-write round trip through the status/roster path leaves every
      unmodified line byte-identical, including files with CRLF or non-ASCII content.
- [ ] Every behavioural delta between the old and new scanners across all tracked `.md`
      files is enumerated and classified as intended-fix or regression before the change
      lands; no delta is unexplained.
- [ ] `prove -r t/` passes and `cwf-manage validate` is clean.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: Medium
**Dependencies**: `cwf-markdown-reader::parse_headings` as the rule source; the Task 247
`Decoy` fixture; Task 265's freshly-rewritten `CWF::TaskState` (six of the nine naive
scans live there).

## Major Milestones
1. **Failing fixture**: the `Decoy` case committed as a failing test on `extract_field`,
   before any production change.
2. **One walk, one rule**: the correct fence rule and section state resolved in a single
   place with a per-line yield, reachable from both an already-slurped line list and a
   path.
3. **Callers converge**: the nine naive scans (and, subject to the open decision below,
   the three fence-unaware `ContextInheritance` sites) become callers; the
   `security-review-classify` carve-out is left alone with its reason recorded beside it.
4. **Differential sweep signed off**: old vs new over every tracked `.md` — `extract_field`
   for `**Status**`/`**Task**`/`**Branch**`, `has_section` for the index-entry regex, and
   the heading set — every delta classified.
5. **Scaffolding removed**: whatever legacy-behaviour switch the sweep needed is deleted
   in the same task.

## Risk Assessment
### High Priority Risks
- **This is a behaviour change, not a strict improvement.** CommonMark opens a fence at
  indent ≤ 3; the current scanner only at column 0. **120 tracked `.md` files** contain
  an indented fence — each a region parsed as prose today that a corrected scanner parses
  as code.
  - **Mitigation**: the differential sweep is the acceptance gate, not a checkbox. No
    delta lands unclassified.
- **Two consumers fail *quiet*.** `alignment-resolve:229-244` pushes a doc onto
  `@skipped` when `has_section` is false — a convention doc with a newly-recognised fence
  before its `## Index Entry` silently drops out of the alignment review set, and
  `has_section` cannot distinguish "no section" from "unopenable" from "swallowed by a
  fence". `CWF::Validate::Consistency.pm:148` / `CWF::TaskState.pm:331` return `Unknown`,
  feeding the status read **and write** path.
  - **Mitigation**: sweep both signals explicitly (alignment doc set before/after; the
    `Unknown` count before/after) rather than relying on test failures to surface them.
- **An unclosed-fence-to-EOF rule is hazardous here specifically.** `## Status` is the
  last section of every wf file, so a dangling fence swallows it and `cwf-set-status`
  reports "No **Status**: field found" for a file that works today. Not live — no tracked
  `.md` has an odd count of column-0 fence lines — but it becomes reachable the moment
  indented fences start counting.
  - **Mitigation**: treat the unclosed-fence rule as an open decision (below), decided on
    measured evidence, not inherited from CommonMark by default.

### Medium Priority Risks
- **Byte-identity is part of a signature and easy to lose.** `find_field_line` returns
  `@all_lines` layer-less by contract (`alignment-resolve:351`: "decoding is the caller's
  job") and `CWF::TaskState` writes that list back to disk. A shared scanner must not
  impose an encoding or newline layer on that path.
  - **Mitigation**: the read-for-analysis and read-for-rewrite paths must not share a
    newline default; assert byte-identity in a round-trip test on CRLF and non-ASCII
    fixtures.
- **A consolidation can grow a flag matrix.** Making fence strictness selectable would
  let a caller opt back into the decoy defect.
  - **Mitigation**: one fence rule, no strictness knob; the real variation is the
    per-line action, which is a caller's callback, and section scoping is composition,
    not a mode.
- **Six of the nine naive scans are in `CWF::TaskState.pm`, rewritten in Task 265.**
  Churn on a just-changed module.
  - **Mitigation**: Task 265's tests are the regression net; run them before and after
    each site converts.

## Dependencies
- **External**: none. Perl core modules only (macOS system-Perl portability), so no
  CommonMark distribution.
- **Internal**: `cwf-markdown-reader::parse_headings` + `t/cwf-markdown-reader.t` (rule
  source and its existing coverage); `CWF::Backlog::_build_fence_map` (correct *shape*,
  naive *rule*); the Task 247 measurement fixture; Task 258 clustering evidence at
  `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/evidence/report.md`.
- **Depends on this**: nothing blocked; the two `Unknown`-returning consumers and the
  alignment review set change behaviour when it lands.

## Constraints
- Perl **core modules only**; `use utf8;` in every `.cwf` Perl file; `#!/usr/bin/env perl`
  with `PERL5OPT=-CDSLA` (never a `-C` shebang). Input is decoded text, so fence and
  heading patterns need `/a` and `\z` anchors — a U+00A0 after a fence must not close it.
- **Do not re-derive the fence rule.** Port from `cwf-markdown-reader::parse_headings`.
  The backlog entry's earlier pointer at `security-review-classify:192-214` is explicitly
  **wrong**: it implements only the length half.
- **`security-review-classify:192-214` is carved out and stays unchanged** — it is a
  verifier at a trust boundary, where independent implementation is a feature. Record the
  reason beside it so the next consolidation pass does not "finish the job". This is a
  prohibition, not a preference.
- **Fence strictness must not become a flag.** In eight of the nine naive sites the naive
  rule is simply a bug.
- **Out of scope, explicitly**: Layer 3, the duplicated review-record reader
  (`security-review-changeset::read_verdicts`) — its own backlog entry, "Two independent
  readers of the same wf review record". Also out of scope: the
  `CWF::TaskState::status_percent` vs `CWF::WorkflowFiles::status_to_percent` divergent
  case handling — same file, different subject, separate entry. Do not fold either in.
- Any migration scaffold introduced for the differential sweep is deleted within this
  task; a scaffold that ships permanently is how this entry gets written a second time.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where does the one walk live — a new module, an extension of `CWF::MarkdownParser`, or
  a promotion of `CWF::Backlog::_build_fence_map`'s shape? (The backlog entry rules out a
  path-only interface; it does not choose the home.)
- What is the caller-facing surface: an iterator/callback yielding `($index, $text,
  $state)`, or a set of named queries over a precomputed state list? Both satisfy "no
  flag matrix"; they differ in cost and in how section scoping composes.
- Does an **unclosed fence** run to EOF (CommonMark) or terminate at the file's end
  without swallowing preceding sections? Given `## Status` is always last, this is a
  correctness decision, not a conformance one.
- Does the `cwf-markdown-reader` script itself converge onto the shared walk, or stay a
  standalone copy? It is the rule *source*, which does not settle whether it becomes a
  consumer.
- Are the three fence-unaware `ContextInheritance` sites (`Core.pm:40,79` plus the two
  script copies) in this task, or a follow-up? They gain awareness they never had, so
  their delta is larger and less like a bug fix.
- How is the differential sweep run and evidenced — a committed harness, a one-off script
  under the task's scratch/evidence dir, or a test? This decides whether the
  legacy-behaviour switch touches production code at all.
- Where is the `security-review-classify` carve-out reason recorded — beside the code, in
  a convention doc, or both?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — **No.** 2-3 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — **No.** Single worker.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — **Yes, marginally.** The fence rule, the lines-taking section walk, and the twelve-site migration are three concerns; they are, however, sequential rather than separable — the migration has no meaning before the walk exists.
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — **Yes.** The 120-file indent-≤3 behaviour change and the two quiet-failing consumers are the risk, and it is concentrated in the sweep.
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition — **Yes, for one part.** The three `ContextInheritance` sites are independent of the `MarkdownParser`/`TaskState` core.

**Three signals trigger, so decomposition must be surfaced — but the natural split is
one cut, not three.** The Complexity signal is sequential, not parallel: splitting it
would create artificial coupling (a subtask that builds a walk nothing calls, and a
subtask that migrates callers to a walk it cannot see). The Risk signal is inseparable
from the change that causes it. Only the Independence signal names a genuine boundary:
the `ContextInheritance` trio.

**Owner decision required** (not resolved here): keep the `ContextInheritance` sites in
this task, or split them into a subtask / follow-up entry? They differ in kind from the
other nine — those have a wrong rule, these have **no** rule, so their behavioural delta
is larger and their sweep is a different question. Recommendation: split them out, which
leaves this task a clean "one rule, one walk, nine callers converge" change and keeps the
differential sweep to a single class of delta. The Open Decisions list carries the same
question; recording it here as a decomposition outcome rather than pre-empting it.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. The estimate (2–3 days, Medium) was right about
the planned work and blind to what the planned work would uncover: the
differential sweep that criterion 4 required found **twelve live broken
documents**, and repairing them was a scope addition larger than any planned
step. Delivered in one dense day across 27 checkpoint commits, two exec passes
and a manually-discharged nine-reviewer round.

Milestone 3 landed with a recorded exception set rather than in full: the four
context-inheritance sites were split to a follow-up on three reviews'
recommendation, and `security-review-classify` keeps its carve-out. Milestone 5
had nothing to remove — the sweep needed no legacy-behaviour switch, because the
comparison harness runs both scanners side by side rather than flipping one.

## Lessons Learned
- **The goal's binding constraint did the most work of anything in this file.**
  "Text parsing has existed for aeons, we're not reinventing the wheel" pointed
  at `cwf-markdown-reader::parse_headings` as the rule source. Every property
  that survived — fence char and length, `[ ]{0,3}` indent, tildes, `/a`, `\z` —
  came across because it was copied from a tested scanner rather than reasoned
  out a second time.
- **A criterion written as diligence turned out to be the detector.** Criterion 4
  (enumerate every delta before landing) reads like a box to tick. It is the only
  mechanism that could have found the twelve documents; a source review of the
  fence rule would have concluded, correctly, that the rule was right.
- **The task was chartered against a latent defect and shipped fixing live
  ones.** "No such tracked file exists today" was true of the decoy shape and
  false of the class. Worth remembering when a plan justifies work as
  pre-emptive.
