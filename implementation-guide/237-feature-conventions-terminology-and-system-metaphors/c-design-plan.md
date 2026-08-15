# Conventions, terminology and system metaphors - Design
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.1

## Goal
Define the architecture for an enumerable, derived set of conventions, terminology,
abstractions, and system metaphors — CwF-owned and project-owned — and for the
misalignment reviewers' consumption of it.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Derive the index; never maintain a copy
- **Decision**: The index is **generated at read time** from the files it indexes. There
  is no stored index artefact.
- **Rationale**: AC6.3 prefers derivation. It makes **both** AC6.1 clauses vacuous —
  every emitted `path` is the file the entry was globbed from, so it resolves by
  construction — and NFR3's "at most one location" holds because the source file *is*
  the only location. The reviewers' central objection (a fourth write-only store) cannot
  occur if there is no store.
- **Trade-offs**: A helper invocation per consumption rather than a static read.
  Accepted: staleness is a worse failure than a derivation step.
- **Consequence**: **FR6 needs no checker.** The proposed `CWF::Validate::ContextRefs` is
  deleted from this design — it could only ever report zero. AC6.2's named channel is the
  resolver's own `.out` header and stderr at invocation time (see D8). A general
  cross-document link checker for convention *bodies* is a different feature and is
  explicitly **deferred, not implied**.

### D2 — The project-owned location already exists: `docs/conventions/`
- **Decision**: FR5 requires **no new location**. `docs/conventions/` (the D10 default)
  is project-owned,
  outside `.cwf/`, and named by no `install-manifest.json` artefact (verified: the
  manifest's only non-`.cwf/` destinations are `.gitignore` lines, `.claude/rules/` →
  `.cwf-rules/`, and the `CLAUDE.md` preamble block). `.cwf/docs/conventions/` remains
  the shipped set.
- **Rationale**: Exactly the audience split `CLAUDE.md` already documents. AC5.1 holds by
  construction; provenance falls out of which directory a file came from; AC5.3 needs no
  handling because an absent directory globs to zero.
- **Consequence**: the update path leaves scope entirely — **no new environment-variable
  reads**, and `CWF_UPGRADE_RESOLVE` is not a surface this task touches.
- **Avoided**: `.cwf-rules/` and `.claude/rules/cwf-*.md`, where `cwf-apply-artefacts`
  actively unlinks symlinks (lines 667-673, 691-694).

### D3 — Reuse the best-practice *plumbing*, not `best-practices.json`
- **Decision**: A new resolver follows the established helper → per-task `.out` →
  agent-input contract. It does **not** extend `best-practices.json`.
- **Rationale**: three semantic reasons, not stylistic ones —
  1. **Selection semantics invert.** `best-practices.json` answers "which of the user's
     docs apply to *this task*?" (tag-matched subset). Conventions are always-applicable
     and complete; tag matching is unwanted.
  2. **Security posture conflicts.** `best-practice-review.md` § Limitations declares
     paths **deliberately unconfined**. NFR4 requires confinement. One config carrying
     two opposing posture rules is how a confinement bug gets written.
  3. **Advisory vs binding.** Best-practice findings are advisory; convention divergence
     is a misalignment finding against a rule the project adopted.
- **Named reuse** (so implementation cannot drift into copy-paste):
  `CWF::Common qw(check_perl5opt find_git_root scratch_dir scratch_fail_hint)`,
  `CWF::TaskPath qw(resolve_arg validate)`,
  `CWF::ArtefactHelpers qw(atomic_write_text)`, and `CWF::Options::parse` for argument
  handling. `scratch_dir`/`scratch_fail_hint` carry the `mkdir 0700` two-level guard and
  parent-symlink reject required by `tmp-paths.md` — they are reused, never reimplemented.
- **Divergence recorded**: the sibling hand-rolls its `@ARGV` loop; this helper uses
  `CWF::Options::parse`, which already serves `workflow-manager.d/*` and
  `status-aggregator`. Reuse beats sibling-symmetry here.

### D4 — Index fields ride the existing `**Key**: Value` idiom — no new parser
- **Decision**: **Corrected from the previous draft, which was factually wrong.**
  `CWF::MarkdownParser` exports only `extract_field` and `find_field_line`, which locate
  a `**Key**: Value` line inside a named `##` section. It has no YAML frontmatter support
  and no section enumeration.
- **Decision**: Therefore each indexed source carries a fixed `## Index Entry` section
  holding `**Name**:`, `**Summary**:`, `**Applies-when**:` — read by `extract_field` with
  **zero new parsing code**.
- **Rationale**: This is the repo's own idiom (every wf file uses it), it removes a
  hand-written YAML parser applied to untrusted project files — the parsing attack
  surface NFR4 exists to close, made worse by core-modules-only forbidding `YAML::Tiny` —
  and it collapses the previous draft's admitted "two index-unit shapes" into one.
- **`Applies-when` is mandatory**, and is the mechanism for **AC4.4**. The reviewers'
  sharpest finding was that enumerating N conventions makes "you did not do X" available
  against every entry and destroys the signal; an entry stating its own trigger lets the
  reviewer discriminate.
- **Missing `Applies-when`**: the entry is **still listed**, with `applies-when: unstated`,
  and is counted in the `.out` header's `defects:` tally. It is *not* silently defaulted
  to `always` (which would reinstate the noise D4 exists to prevent) and *not* dropped
  (which would lose a real convention). Surface, never smooth.

### D5 — One file, one entry, uniformly; the glossary is the principled exception
- **Corrected after review.** The first draft made conventions a directory (because one
  already existed) but abstractions and metaphors single sectioned files (invoking the
  Rule of Three against "four new directories"). That asymmetry was an accident of
  history, and combined with DV1's one-record-per-file rule it was a **functional
  defect**: all four abstractions would have shared a single `Applies-to` and a single
  `Applies-when`, so the reviewer would see one entry reading `abstractions: always`.
  That is zero discrimination for an entire class — precisely the noise D4 and D9 exist
  to prevent, reintroduced by what looked like a cosmetic choice. It also falsified the
  claim that sections "scale to files later without changing the retrieval contract":
  file→directory changes both the glob and the index granularity.
- **Decision — the uniform rule is `one file = one entry`:**
  ```
  .cwf/docs/conventions/*.md        <P>/conventions/*.md
  .cwf/docs/abstractions/*.md       <P>/abstractions/*.md
  .cwf/docs/system-metaphors/*.md   <P>/system-metaphors/*.md
  .cwf/docs/glossary.md             <P>/glossary.md
  ```
  Each file carries the D4 `## Index Entry` block. Growth is additive — drop in a file —
  rather than a rename.
- **Decision — the glossary remains a single file indexed as one entry**, and this is
  principled rather than leftover: a term definition has **no applicability condition**.
  "What does *wf* mean" is not something a changeset can violate, so there is nothing for
  `Applies-when` to discriminate on. The rule is therefore *a directory for classes with
  per-item applicability; one file for the term list, which has none.* Per-term indexing
  would additionally put ~14 definitions in every reviewer's context and force a
  meaningless `applies-when: always` on each.
- **On the Rule of Three**: it governs premature *abstraction*, not directory count. A
  directory holding one file is a namespace with room, not a speculative layer — and
  `.cwf/docs/` already mixes both shapes (`context/`, `skills/`, `workflow/` alongside
  `glossary.md`, `migration.md`, `sandboxing.md`). The real choice was never "less
  structure"; it was "a different structure that breaks per-item metadata".

### D6 — `CLAUDE.md` § Conventions is demoted to a pointer
- **Decision**: The hand-maintained enumeration is replaced by a pointer naming **the two
  directories** (`docs/conventions/`, `.cwf/docs/conventions/`) plus the two new files.
- **Rationale**: NFR3 is already violated — that section is a second enumeration, already
  stale by one file (`subagent-tool-selection.md` absent). Its staleness is the seed case
  for AC4.2. Pointing at directories rather than at the helper keeps the enumeration
  usable by a human browsing the repo outside a review run, who cannot invoke a
  scratch-writing helper.

### D7 — Positive containment assertion
- **Decision**: For every source path, resolve with `Cwd::realpath` **before opening** and
  assert it is a descendant of `find_git_root()`. Failure is **reported, not followed**.
- **Rationale**: Stated as a whitelist (one positive containment check) rather than a
  reject-list of `..`/symlink cases, so it does not depend on having enumerated every
  escape. Paths originate from the resolver's own globs, so the live vector is narrow: a
  **symlink planted inside `docs/conventions/`** (project-owned, untracked) whose target
  escapes the root.
- **Scope honesty**: this is a containment assertion, not a path-resolution layer — the
  previous draft's framing oversold it.
- **Divergence recorded**: `best-practice-review.md` deliberately leaves its paths
  unconfined because they are the user's own reading list, commonly under `~`.
  Conventions are rules the repo binds itself to and have no legitimate reason to sit
  outside it. An unexplained inconsistency between adjacent helpers would itself be a
  misalignment.
- **Accepted**: the resolver→reviewer TOCTOU window (same repo, unprivileged, no
  privilege boundary crossed).

### D8 — The `.out` reports its own completeness
- **Decision**: The `.out` opens with a header record: `sources:`, `entries:`,
  `dropped:`, `defects:`, followed by the dropped source paths.
- **Rationale**: The fail-open rule sends `warning:` to stderr, which only the **SKILL**
  sees. The reviewer reads only the `.out`, so without this it reviews a truncated corpus
  and confidently emits `no findings` — precisely what NFR5 forbids. Errors must be
  composed in the recipient's dialect, and the recipient here is a program.
- **Reviewer rule**: state the degradation whenever `dropped > 0` or `defects > 0`. A
  zero-entry result is distinguishable from "no conventions exist" via `sources: 0`.

### D9 — Deterministic path pre-filter ahead of the semantic condition
- **Decision**: sources may carry an optional `**Applies-to**` glob list. In the exec
  phase the resolver takes the changeset, derives the changed-file list, and **omits
  non-matching entries from the `.out` entirely**. `**Applies-when**` remains, evaluated
  by the reviewer over whatever survives.
- **Rationale**: `Applies-when` is prose an LLM judges, so it mitigates the
  false-positive risk without eliminating it — and that risk is what decides this
  feature (AC4.3/TC-16). A glob intersection is deterministic and unfakeable: an entry
  the reviewer never sees is an entry it cannot fire on. This shrinks the judged set to
  the semantic residue rather than asking for judgement 14 times.
- **Two filters, not one**: `Applies-to` handles path-shaped conventions
  (`git-path-output`, `perl`, `tmp-paths`); `Applies-when` handles the semantic residue
  that no glob expresses (`design-alignment`, `cross-doc-references`). Neither replaces
  the other.
- **Git does both hard parts; this helper does neither.** Corrected after review —
  the first draft hand-rolled a diff-header parser and a glob→regex engine, and both
  were wrong to write.
  - **Path list**: `git apply --numstat <changeset>` against the changeset artefact.
    This preserves artefact-as-truth (so the over-cap **deferred-docs** case still
    filters against what is actually reviewed) while handling renames, deletions,
    binary files, mode-only changes and `core.quotePath` C-quoted non-ASCII paths that a
    `+++ b/` scan silently drops. It also cannot ingest phantom paths from diff *bodies*
    — a changed file whose content contains a line beginning `++ b/` renders as a
    header-shaped line at column 0, and this repo genuinely diffs such files.
  - **Glob matching**: `git diff --name-only <anchor> -- ':(glob)<pat>'`, intersected
    with the numstat list. This is the established sibling's own design property —
    `security-review-changeset` states "the helper does NO path matching itself" and
    passes `:(glob)`/`:(glob,exclude)` pathspecs (`:601-627`, `:656-688`, `:731-746`).
    Inheriting git's fnmatch semantics removes the anchoring question, the `**`
    zero-segment question, and the ReDoS surface of translating untrusted globs to
    regexes — none of which the first draft had settled.
- **Plan phase does not filter.** No changeset exists, and a plan's applicability is
  inherently semantic. All entries are emitted; `Applies-when` alone applies.
- **Fail-open toward inclusion — on BOTH sides.** The first draft's fail-open rules
  covered only the glob side. The **path side fails closed**: a missing path yields fewer
  matches, which *removes* entries. That is the silent, permanent failure this decision
  exists to prevent, so it needs its own rules.
  - *Glob side*: no `Applies-to` → never filtered; malformed or over-cap glob → entry
    **kept**, `defects:` incremented.
  - *Path side*: no `--changeset` → no filtering. `--changeset` unreadable, or rejected
    by the scratch-path guard, or `git apply --numstat` failing, or **a non-empty
    changeset yielding zero paths** → **filtering disabled entirely** plus `defects:`.
    Never a silent full filter, which would empty the set and read as "no convention
    applies here".
  A filter that hides a convention is a worse failure than one that shows a spare, because
  the hidden case is silent and permanent.
- **Withholding is surfaced, never silent**: the header carries `filtered: K` and lists
  the withheld entry **names** (not their records, which would negate the saving). A
  mis-scoped glob must be visible, not quietly disable a convention for good.
- **`--changeset` is exempt from D7 containment** — it lives in the shared `/tmp` scratch
  tree, outside the git root by construction. Applying D7 to it would reject it every
  time and degrade every exec run to zero filtering. It gets the `tmp-paths.md` guard
  instead: reject a parent-symlinked path or a non-regular file, behaving as
  "no filtering + `defects:`".
- **Restores the phase suffix, reversing D3's "no `--phase`".** That decision rested on
  the output being task-invariant. Under D9 it no longer is — a plan run is unfiltered
  and an exec run is filtered — so an un-suffixed file means each overwrites the other.
  The output is `alignment-set-<phase>.out`, matching the sibling.
- **An entry count of zero still launches the reviewer.** Copying the best-practice
  "count 0 → `no findings`, no agent" branch would suppress the whole misalignment lens
  whenever no convention glob matched — and that lens also checks reuse, overlap and
  abstractions, none of which depend on the set. Suppressing it would be strictly worse
  than today. Zero entries is a valid input, distinguishable from failure via `sources:`.
- **Trade-offs**: `Applies-to` is a second field to author and can be mis-scoped. The
  fail-open rules and `filtered:` disclosure bound the damage; TC-16 remains the arbiter.
  The cost of delegating to git is one `git diff --name-only` per glob-bearing entry
  (~14 here) in a prep helper that already runs several git commands.

### D10 — The project docs root is one configurable key, defaulting to `docs`
- **Decision**: `cwf-project.json` gains `alignment.project-docs-path`, default `docs`.
  The project-owned locations are **derived** from it, in the same shape as the `.cwf/docs/`
  side (D5): `<root>/conventions/*.md`, `<root>/abstractions/*.md`,
  `<root>/system-metaphors/*.md`, `<root>/glossary.md`.
- **Rationale**: D2 reused `docs/conventions/` because it already exists *here*. In an
  arbitrary consumer repo it very likely does not, and a hardcoded path would leave the
  entire project-owned half of FR5 inert unless the project adopted our directory name —
  FR5 satisfied in principle and useless in practice. Convention over configuration, with
  an escape hatch for projects whose layout differs.
- **One key, three derived paths**, not three keys. A project that moves its docs moves
  all of them together; three independently settable paths would be configuration surface
  nobody needs and three ways to get it half-right.
- **Precedent**: `cwf-project.json` already carries `directory-structure.base-path` and
  `security.review.max-lines-exclude-paths` — the latter using `t/**` glob syntax, the
  same pathspec shape D9 uses for `Applies-to`. This is an established pattern, not a new
  configuration axis.
- **Validation**: the value is repo-relative and must satisfy D7 containment. Absent,
  empty, or failing containment → **fall back to the default** with a `warning:` and a
  `defects:` increment. Never abort: a bad path setting must not take the whole alignment
  set down with it.
- **CwF itself leaves it unset** and gets `docs/`, which is already where CwF-development
  conventions live. The default path is exercised by this repo rather than only by
  consumers — the same dogfooding argument as DV4.
- **Trade-offs**: one more key to document, one more validator branch, and a template
  update. Accepted; the alternative is a feature half of whose requirement never fires.

## System Design

### Component Overview
- **`alignment-resolve`** (new helper, `.cwf/scripts/command-helpers/`) — globs the source
  locations, extracts index fields via `extract_field`, applies D7 containment, writes
  `alignment-set.out`, prints one confirmation line.
  **Named `alignment-`, not `cwf-context-`**: "context" is already this repo's word for
  parent-task context inheritance (`context-inheritance-v2.1`, `context-manager`,
  `.cwf/docs/context/`), and the sibling `best-practice-resolve` is unprefixed.
- **`CWF::MarkdownParser`** (existing, reused **as it actually is**) — `extract_field`
  only. No new parser, because D4 removed the need for one.
- **Misalignment agent definitions** (2, modified) — consume the `.out`; the changeset
  reviewer's "Grep the codebase for … conventions" (`cwf-misalignment-reviewer-changeset.md:27`)
  becomes "consult the resolved set, then Grep for *usage*".
- **`cwf-agent-shared-rules.md`** (modified) — carries the trust-boundary statement once
  (clears that file's own two-role inclusion bar: plan reviewer + exec reviewer).
- **Integration points** (were missing from the previous draft):
  - `.cwf/docs/skills/plan-review.md` — § "0. Pre-MAP resolvers" says "**Two**
    deterministic helpers"; this makes three. The § 1 core prompt template is **shared by
    four columns**, so misalignment takes its extra input the way best-practice does —
    via its own template — leaving the shared one untouched.
  - `.claude/skills/cwf-implementation-exec/SKILL.md:97` — the changeset misalignment
    launch line.
  - `.claude/skills/cwf-testing-exec/SKILL.md` — **out of scope**; it keeps its narrower
    two-reviewer MAP. Stated so the omission is a decision, not a gap.

### Data Flow
1. Calling SKILL runs `alignment-resolve --task-num=N` (plan phase) or
   `alignment-resolve --task-num=N --changeset=<abs-path>` (exec phase, passing the same
   `{changeset_file}` the reviewers receive).
2. Helper resolves `<P>` = `alignment.project-docs-path` (default `docs`, per D10), then
   globs the **same three subdirectories plus one file under each of the two roots**
   (`.cwf/docs/` and `<P>/`): `conventions/*.md`, `abstractions/*.md`,
   `system-metaphors/*.md`, `glossary.md`. Identical shape on both sides — the only
   difference is the root, which is also what sets `provenance` (`cwf` vs `project`).
3. Per source: D7 containment → `extract_field` for the three fields → single-line
   normalisation → record.
3b. **D9 path filter** (exec phase only): `git apply --numstat` the changeset for the path
   list; per glob-bearing entry, `git diff --name-only <anchor> -- ':(glob)<pat>'` and
   intersect. Drop entries matching nothing; record the count and withheld **names** in
   the header. Any path-side failure disables filtering wholesale rather than narrowing
   it.
4. `atomic_write_text` writes `<scratch>/task-N/alignment-set.out` (temp + checked close
   + rename, so "present" implies "complete"); stdout prints
   `alignment-resolve: wrote <N> entries to <abs-path>`.
5. SKILL passes `<abs-path>` to the misalignment reviewers as `{alignment_set_file}`.
6. Reviewer Reads the `.out` (one retrieval, no Bash — AC1.3 and the tool grant), checks
   the subject against each entry **whose `applies-when` is met** (AC4.4), and cites the
   entry path in any finding (AC4.1).

### Interface Design

**Helper CLI**:
```
alignment-resolve --task-num=NUM --phase=PHASE [--changeset=PATH] [--help]
→ writes <scratch>/task-N/alignment-set-<phase>.out
→ stdout: alignment-resolve: wrote <N> entries to <abs-path>
→ exit 0 normal (including 0 entries); exit 1 resolution failure
→ malformed source: drop that source, stderr `warning:`, record in .out header, exit 0
→ --changeset absent (plan phase): no path filtering (D9)
→ any path-side failure: filtering disabled wholesale, `defects:` incremented
```
**`--phase` restored** (see D9): the output is no longer task-invariant, so a plan run and
an exec run must not overwrite each other.
*(Superseded by D9: the no-`--phase` decision assumed task-invariant output. It isn't,
once the exec phase filters and the plan phase does not.)*

**Record format** — line-oriented, one record per source:
```
sources: 14  entries: 11  dropped: 1  defects: 0  filtered: 2
dropped: docs/conventions/broken.md (containment)
filtered: git-path-output, worktree-process
- provenance: cwf | project
  applies-when: <condition | unstated>
  summary: <one line>
  path: <repo-relative>
```

**Serialisation invariants** (these carry the NFR4 defence, and the previous draft
asserted the outcome without specifying them):
- Every emitted value is **forced to a single line**; `\n`, `\r` and control characters
  are stripped. No rendered line can therefore begin a ` ```cwf-review ` fence, which
  `security-review-classify` matches as a whole line — closing the denial-of-review
  vector by construction rather than by escaping one token.
- `provenance` and `path` are set by the resolver **from the glob root**, never derived
  from file content — so a forged `provenance: cwf` or a forged `path` is impossible.
- One source file (or `##` section) yields **exactly one** record.
- `summary` capped at 200 characters, truncated with a visible marker; truncation counts
  toward `defects:`.
- Entry-count ceiling: over-limit is **report and keep**, never silent drop.
- All source reads and the `.out` write use `:encoding(UTF-8)` explicitly —
  `PERL5OPT=-CDSLA` covers the standard streams and `@ARGV`, not opened handles.

**Source index-entry block** (conventions, abstractions, metaphors alike):
```markdown
## Index Entry
- **Summary**: <one line>
- **Applies-to**: <comma-separated repo-relative globs>   (optional; D9)
- **Applies-when**: <condition, or "always">
```

**Glob grammar** (D9). Semantics are **git's `:(glob)` pathspec**, not a bespoke grammar
— so `**` zero-segment behaviour, anchoring, and segment-crossing are whatever git already
does, and are documented by git rather than by us. No glob is ever translated to a regex,
so there is no injection or backtracking surface to reason about.
- Globs are passed to git as pathspec **arguments** (list-form `system`/`capture`, never
  a shell string), so metacharacters cannot escape into a shell.
- Sanity caps only: per-glob length and per-entry glob count. Breaching either keeps the
  entry unfiltered and increments `defects:`.
- A `defects:` line names the **entry and a reason code only — never the offending glob
  text**. `Applies-to` is a third content-derived field, and echoing it unnormalised
  would reopen the fence-injection vector the other two fields close.

### Degradation contract (NFR5)
Aligned with the established sibling rule rather than diverging from it — the previous
draft inverted it without justification, which D7 itself calls a misalignment:
- **Resolver exit 1** → the calling SKILL records `error` and **does not launch** the
  reviewer, matching the existing exit-1 branch in both exec SKILLs.
- **`.out` listed but unreadable by the agent** → exec reviewer emits `error`; plan
  reviewer notes it in prose. Per `best-practice-review.md:55-58`, "broken must never
  read as clean".
- **`.out` readable with `dropped > 0` or `defects > 0`** → the review proceeds and
  **must** state the degradation (D8). This is the partial case the sibling does not
  have, because its `.out` is a path list and ours is derived content.

## Constraints
- Changeset misalignment reviewer has no `Bash` — the resolver runs from the **SKILL**,
  never the agent.
- **Hash recording — decided, not deferred.** Today exactly one doc under `.cwf/docs/` is
  in `script-hashes.json` (`cwf-agent-shared-rules.md`), because it steers agents. After
  this task the six `.cwf/docs/conventions/*.md` plus the two new `.cwf/docs/` files also
  steer agents, so **they are recorded in this task and commit**, along with the new
  resolver. The two modified agent definitions are already recorded and are **refreshed**.
  Cost accepted: eight new entries, permission clamping, and permanent edit friction —
  the alternative is marking untracked content `provenance: cwf`.
- `provenance` therefore means *location plus hash-tracking* for `cwf`, and
  *location only, untrusted* for `project`.
- Perl: core modules only, `use utf8;`, `PERL5OPT=-CDSLA`, NUL-separated git paths, per
  `docs/conventions/perl.md` and `docs/conventions/git-path-output.md`.
- Agent definitions are session-cached — see `e-testing-plan.md`.

## Decomposition Check
- [ ] **Time**: >1 week? — No.
- [ ] **People**: >2? — No.
- [ ] **Complexity**: 3+ concerns? — **No.** D1 removes the FR6 checker, D2 removes the
      install/update concern, D4 removes the new parser. What remains: one resolver, ~13
      edited/created doc files, two agent edits, three integration-point edits.
- [ ] **Risk**: Isolation needed? — No.
- [x] **Independence**: Separable? — Yes, but the coupling is trivial.

**Result: 1 signal — below the threshold. Recommendation: do not decompose.** Design
resolved the complexity signal rather than deferring it, as `b` anticipated.

## Validation
- [x] Design review completed (5-reviewer MAP; blocking parser error caught and corrected)
- [ ] Architecture approved by owner
- [x] Integration points identified and enumerated

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 237
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1–D10 all implemented as designed; none was reversed during exec. D9 (the deterministic
pre-filter) and D10 (one configurable project docs root) were added *after* this phase was
first marked Finished, along with D5's uniform one-file-one-entry storage and D9's
delegation of glob matching to git. Four design commits across three days.

The phase was stamped Finished three times before it was. Downstream d and e were rewritten
behind each revision — real cost, correctly paid here rather than after implementation, but
the status field was inaccurate for two days.

## Lessons Learned
- **Derive, never summarise.** D1 removed Risk 5 (drift) rather than mitigating it, and
  let `CLAUDE.md`'s hand-maintained list — already a file behind — be demoted to a pointer.
- **Delegating to git removed a surface rather than defending one.** D9's revision to pass
  globs as pathspec *arguments* means no regex translation and no shell interpolation, so
  there is no injection or backtracking vector left to test.
- **One file, one entry (D5).** A single combined abstractions file would have forced all
  four abstractions to share one applicability condition — a storage choice silently
  constraining semantics.
- **A phase absorbing structural change is In Progress, whatever the file says.** Where a
  task opens with nine open decisions, expect design churn and do not stamp Finished until
  the mechanism is settled.
