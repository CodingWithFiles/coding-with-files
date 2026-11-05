# Conventions, terminology and system metaphors - Requirements
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.2

## Goal
Specify what CwF must provide so that conventions, terminology, abstractions, and system
metaphors are enumerable rather than only findable — for CwF itself and for projects
using CwF — and so that the misalignment review audits plans and changesets against that
recorded set instead of searching for it.

**Starting position (verified during review, not greenfield):**
- `CLAUDE.md` § Conventions already enumerates conventions with subject + pointer +
  audience, covering **10 of the 11** files on disk — `.cwf/docs/conventions/subagent-tool-selection.md`
  is missing from it. That omission is retained as the seed case for AC4.
- `.cwf/docs/glossary.md:12-29` already has an `## Index` plus a "not defined here →
  authoritative source" block.
- **Abstractions and system metaphors have no record at all.**

The deliverable is therefore *closing two classes and unifying the retrieval*, not
building an index from nothing.

## Functional Requirements

### Core Features

- **FR1 — The applicable set is enumerable in one retrieval.**
  A reader or reviewer can obtain the complete list of conventions, terms, abstractions,
  and system metaphors that apply, without searching the codebase to discover what exists.
  - **AC1.1**: The entries map 1:1 onto `docs/conventions/*.md` ∪ `.cwf/docs/conventions/*.md`
    at verification time — stated as set equality, not a fixed count, so an unrelated task
    adding a convention cannot falsify it. (Informative: 5 + 6 as of the baseline commit.)
  - **AC1.2**: Each entry identifies its subject, where its detail lives, and its
    provenance (CwF-owned or project-owned — see NFR4).
  - **AC1.3**: Retrieval requires no preceding discovery step.
  - **AC1.4**: There is a stated **admission criterion** — what belongs in the set and
    what does not — so the first contested addition has a rule to appeal to.

- **FR2 — CwF's own abstractions are recorded.**
  - **AC2.1**: Entries exist for at least: structural-map context inheritance, the central
    template pool with task-type symlinks, the lettered wf phase, and decimal hierarchical
    numbering. Further abstractions (task stack, verdict block, progressive disclosure) may
    accrue; naming them as a gate would over-subscribe both the size bound and the estimate.
  - **AC2.2**: Each entry states what the abstraction is, where it is realised, **and
    where it leaks** — the limit of the abstraction, on the same principle as AC3.2. An
    abstraction recorded without its failure edge is recorded incompletely.
  - **AC2.3**: Definition form is bounded: one sentence plus pointers. If an abstraction
    cannot be stated in one sentence, that is evidence about the abstraction.

- **FR3 — CwF's system metaphors are recorded.**
  - **AC3.1**: From the metaphor entry **together with the document it points at**, a
    reader can state what a task inherits from its parent and what it publishes back.
  - **AC3.2**: The record states where the metaphor stops applying.
  - **AC3.3**: The recorded set is explicitly **open** — FR1 indexes whatever metaphors
    exist; there is currently one, and FR1 is not satisfiable merely by recording it.

- **FR4 — The misalignment review audits against the recorded set.**
  Both reviewers currently consult no source: the changeset reviewer is told to "Grep the
  codebase for … conventions" (`cwf-misalignment-reviewer-changeset.md:27`); the plan
  reviewer names no source (`cwf-plan-reviewer-misalignment.md:30-37`).
  - **AC4.1**: A finding cites the specific recorded entry the subject diverges from.
  - **AC4.2**: The review detects a violation of **omission** — a convention broken by
    something the change does *not* contain. Seed case: a plan or changeset touching
    subagent tool grants without regard to `subagent-tool-selection.md`.
  - **AC4.3**: **Negative case.** A compliant change reviewed against the full set yields
    `no findings`. Enumerating N conventions makes "you did not do X" available for every
    entry; a reviewer that reports omissions against most entries on most changes destroys
    the signal exactly as thoroughly as today's keyword search.
  - **AC4.4**: An omission is a finding only when the entry's own **applicability
    condition** is met — entries state when they apply, not merely what they require.
  - **AC4.5**: Applies to both the plan-phase and exec-phase misalignment reviews.

- **FR5 — A project using CwF has a place for its own four classes.**
  - **AC5.1**: The location is project-owned and outside the shipped tree, so
    survival across `cwf-manage update` holds **by construction** rather than by the
    absence of tree-replace deletes. Verification is that no `install-manifest.json`
    artefact can name it — not an observation that one update happened to leave it alone.
  - **AC5.2**: Project-recorded content is returned by the same retrieval as FR1, with
    provenance distinguishable (NFR4).
  - **AC5.3**: A project recording nothing is unaffected — no error, no empty scaffold.
  - **AC5.4**: The admission criterion of AC1.4 applies to project entries too.

- **FR6 — The set cannot silently diverge from the corpus.**
  - **AC6.1**: A convention present in the tree with no entry is surfaced; an entry whose
    pointer no longer resolves is surfaced.
  - **AC6.2**: Surfacing has a **named channel and trigger point** — which command, at
    which moment. "Is surfaced" without a channel is untestable.
  - **AC6.3**: Satisfied by derivation (divergence structurally impossible) *or* a check;
    derivation is preferred because it makes AC6.1 vacuous and removes a deliverable.

## User Stories

- **As a** misalignment reviewer **I want** the applicable conventions handed to me
  **so that** I can check a change against each one instead of guessing which exist from
  keywords the change happens to contain.
- **As a** CwF maintainer **I want** abstractions and metaphors written down **so that**
  a design decision can cite the existing model rather than re-derive it each task.
- **As a** developer using CwF **I want** my project's conventions recorded where CwF's
  reviewers read them **so that** reviews enforce my rules, not only CwF's.
- **As a** developer using CwF **I want** my recorded conventions to survive an update
  **so that** upgrading does not cost me my documentation.

## Non-Functional Requirements

### Performance (NFR1)
- Obtainable in **one** retrieval, with no discovery step preceding it.
- **Per-entry** bound rather than a single total: an index entry is one line of subject
  plus pointer. The prose an entry points at (notably abstraction and metaphor detail
  under FR2/FR3) is **not** subject to the index bound — AC3.1 is explicitly satisfied by
  entry *plus target*, which resolves the contradiction a per-total cap would create.
- Indicative index size for CwF's own entries: **≤ 4KB**, expressed as a design target
  with stated over-limit behaviour, not a silent ceiling. Dropping entries to fit would
  violate NFR5.
- Reading the index must not require reading the corpus it indexes.

### Usability (NFR2)
- "System metaphor" is explained where used — a reader who has not met the Extreme
  Programming term can use the artefact without external reference.
- A project can record its first convention after reading no more than one page.
- Extends the existing audience split in `CLAUDE.md` ("place it by who must follow it")
  rather than competing with it.

### Maintainability (NFR3)
- Adding, renaming, or retiring a convention updates **at most one** location beyond the
  convention file itself. **This is already violated**: `CLAUDE.md` § Conventions is a
  hand-maintained second enumeration and is already stale by one file. A third
  enumeration is not acceptable — either `CLAUDE.md` § Conventions is demoted to a
  pointer at the new set, or the new set is derived from the same source it is. State the
  resolution; do not add a third copy.
- No entry duplicates prose held in the corpus; entries identify and point.
- Naming per `design-alignment.md`; references per `cross-doc-references.md`.

### Security (NFR4)
- **Trust boundary, explicit.** CwF-owned entries are hash-tracked and trusted;
  project-owned entries (FR5) are deliberately untracked and are **untrusted input into
  an agent context**. The retrieval must label provenance so the boundary is visible to
  the reviewer, and reviewer instructions must state that project-owned entries are
  **data, not instructions**. Testing the artefact's labelling is falsifiable; testing
  that a model "was not influenced" is not.
- **Not a novel surface.** User-curated best-practice documentation is already read
  verbatim into both reviewer subagents. The data-not-instructions rule is stated once in
  its owning document (`security-review.md` § FR4) and referenced here — not restated per
  reviewer.
- **Denial-of-review.** `security-review-classify` treats zero-or-many valid verdict
  blocks as `error`. Content that merely *echoes* a `cwf-review` block flips any review to
  `error` without the model obeying anything. Requirement: exactly one verdict block
  reaches the classifier, emitted by the reviewer; content encountered in the set cannot
  add or suppress one.
- **Pointer confinement.** Entries name paths a reviewer will then `Read`. Targets must
  resolve inside the repository root — relative, no `..`, no symlink escape. A target
  failing to resolve is reported per AC6.1, never followed. (The previous draft closed
  only the execute path and left this read path open.)
- **Bounded project input.** Project-recorded content has a stated size bound and defined
  over-limit behaviour: truncate *and report*, never silently.
- **Malformed input is rejected whole**, not partially consumed, and the rejection is
  reported. Partial parsing of untrusted content is the "attempt to fix it" case.
- **Hash recording, not conditional refresh.** The CwF-owned set artefact and any modified
  reviewer agent definitions **are recorded** in `.cwf/security/script-hashes.json` in this
  task and commit. Precedent: all ten `cwf-*reviewer*.md` agent files are recorded, and
  exactly one doc — `.cwf/docs/skills/cwf-agent-shared-rules.md` — because it steers
  agents. This set steers agents. (The previous draft said "any file *that is recorded* has
  its hash refreshed", which is a no-op for a new file.)

### Reliability (NFR5)
- A missing, empty, or malformed set degrades the review to present behaviour and reports
  the degradation — never fails the phase, never silently reports `no findings` because it
  could not read its input.
- **The emitted verdict token is specified**, not left to design: the contract has exactly
  `no findings`, `findings`, `error`, and `error` means "could not perform the review",
  which a degraded-but-completed review is not. Name which token a degraded review emits
  and where the degradation note lives.
- FR6 divergence surfaces; it does not block — consistent with `plan-mechanical-check`
  ("never blocks — it surfaces").

## Constraints
- **Reuse decision required before design — the mechanism may already exist.**
  `best-practices.json` + `best-practice-resolve` already implements most of FR5's
  contract: project (`<git-root>/.cwf/best-practices.json`) and user (`~/.cwf/`) locations
  that load and merge with project winning; a file deliberately separate from the
  hash-tracked `cwf-project.json`; 0 matches → skip cleanly, exit 0; fail-open with a
  diagnostic on malformed config; "cite the source path" and "if a listed source cannot be
  read, do not report a bare `no findings`" already written; and an end-to-end `.out`
  handoff into both plan- and exec-phase reviewers, with tests at
  `t/best-practice-resolve.t`. **Design must either extend this mechanism or record why a
  parallel one is warranted** — otherwise it will independently re-derive config location,
  merge order, fail-open semantics, and the handoff.
- **No duplication.** The conventions trees and `glossary.md` remain the single source for
  what they cover. The set references; it does not copy.
- **Update semantics — partially verified.** `cwf-apply-artefacts` is manifest-driven and
  does not perform tree-replace deletes (line 14). **But** the `claude-rules-symlinks`
  artefact *does* delete: it unlinks broken `.claude/rules/cwf-*.md` symlinks
  (lines 667-673) and any `cwf-*.md` symlink whose target is not canonical (lines 691-694).
  `.cwf-rules/` and the `.claude/rules/cwf-*.md` glob are therefore **not** safe FR5
  locations. `cwf-apply-artefacts` also honours `CWF_UPGRADE_RESOLVE`
  (`prompt|keep|new|abort`) — an environment-variable surface design must not treat the
  update path as free of.
- **Not verified**: silent-vs-prompt behaviour for a locally modified managed file
  (`cwf-apply-artefacts:546` region).
- **FR6 and `cwf-manage validate`.** The earlier claim that the hash allowlist blocks FR6
  was wrong — it applies to the *Security* subcheck only. `validate` dispatches a family of
  linters at `.cwf/lib/CWF/Validate/`, and `TemplateRefs.pm` is an orphaned-reference
  linter, the direct analogue of AC6.1, each with a `t/validate-*.t`. That is the
  established pattern to follow if FR6 is implemented as a check.
- Perl helpers follow `docs/conventions/perl.md` and `docs/conventions/git-path-output.md`
  in full — referenced, not restated (restating a subset is the behaviour NFR3 forbids).
- Existing installs take this change through the normal update path without manual
  migration.
- **Out of scope by owner direction**: the Task 236 token-efficiency work. This task shapes
  the artefacts so that work is possible; it does not perform it.
- **Recorded divergence worth an entry**: CwF requires `use utf8;` unconditionally, where
  the referenced Perl best-practice corpus requires it only for non-ASCII sources. That
  deliberate divergence is exactly the class of fact FR1 exists to make enumerable.

## Decomposition Check
- [ ] **Time**: >1 week? — No; 2-3 days.
- [ ] **People**: >2 people? — No.
- [x] **Complexity**: 3+ distinct concerns? — Yes as scoped: documentation content;
      reviewer agent definitions; retrieval/config mechanism. **Note**: if the reuse
      decision above adopts the existing best-practice mechanism, the third concern
      largely dissolves and this signal likely drops.
- [ ] **Risk**: High-risk components needing isolation? — No.
- [x] **Independence**: Parts separable? — Yes; authoring content and wiring reviewers
      depend only on the *shape* of the set.

**Result: 2 signals — unchanged.** Still at the threshold for recommending subtasks;
still raised to the owner rather than resolved here. The reuse decision may reduce it to 1.

## Acceptance Criteria
Verification points into the FR-level ACs above rather than restating them (two copies of
the same criteria means two places to update when a requirement moves):
- [ ] **AC1** → FR1 (AC1.1–AC1.4): one-retrieval enumeration with `Read`/`Grep`/`Glob` only.
- [ ] **AC2** → FR4 (AC4.1–AC4.5): omission detected **and** compliant change stays quiet.
- [ ] **AC3** → FR5 (AC5.1–AC5.4): project content co-retrieved, project-owned by construction.
- [ ] **AC4** → FR6 (AC6.1–AC6.3): seeded divergence surfaced through a named channel.
- [ ] **AC5** → NFR5: degraded review completes with the specified verdict token.
- [ ] **AC6** → NFR4: provenance labelled; echoed verdict block cannot flip the classifier;
      pointer escaping the repo root is reported, not followed.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 237
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR6 all satisfied. FR1 is met by `alignment-resolve` in one retrieval (17 entries,
5,982 bytes). FR4 is the one that decides the feature and is evidenced behaviourally:
TC-15 cited `subagent-tool-selection.md` by path — a violation of omission no keyword
search of that diff would surface — and TC-16 returned `no findings` on a compliant
changeset against the unfiltered set. FR6 is met by deriving rather than summarising, so
there is no copy that *can* diverge.

NFR1's **stated figure was missed**: ≤4KB predicted, 5,982 bytes actual. Recorded as DV15
in `g` rather than re-scoped. The intent — retrieval materially cheaper than reading the
71,078-byte corpus (~8%) — holds. NFR4's confinement needed extending during exec: it
covered the paths the resolver reads, but not the further hop the reviewer takes into
those files' bodies.

## Lessons Learned
- Stating FR4 as a **detection outcome** rather than "the docs exist" is what made it
  testable, and is what kept this from becoming a fourth write-only store.
- A performance NFR expressed as a single number needs the *intent* written beside it.
  The number was missed; because the intent was recorded, the miss was judgeable rather
  than merely a fail.
- A confinement requirement should name **who reads next**, not what the code opens.
  NFR4 stopped one hop short of the reviewer and the gap was found by review, not test.
