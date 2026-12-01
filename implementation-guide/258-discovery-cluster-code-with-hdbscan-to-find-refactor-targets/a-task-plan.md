# Cluster code with HDBSCAN to find refactor targets - Plan
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Baseline Commit**: 07e33e425fdb9b48728bb8beb46933a676fa08a0
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Cluster this repository's own source corpus with HDBSCAN and use the resulting
clusters to identify concrete refactoring targets.

**Why (intent):** CwF has grown to ~180 Perl files and a large body of skill/doc
markdown, accreted one task at a time. Near-duplicate logic and near-duplicate prose
are invisible to per-task review because no phase takes an existing subsystem as its
subject (see `feedback_complexity_accretes_past_simplicity_lenses`). Density-based
clustering over the whole corpus at once is a way to *see* that accretion — a cluster
of mutually similar subs is a duplication candidate, and a cluster of similar comment
blocks marks where an agent has been paraphrasing the same explanation repeatedly.

**Explicit request:** (user's words, preserved)
- "we're going to use HBDSCAN to check for clusters of similar code to help find
  targets for refactoring"
- "since agents are more verbose than humans and like to write long comments in the
  code this can also help us find potential locations, so **make sure we don't filter
  out comments in the source corpus**"
- Chunk unit: "Perl subs + comments" — one unit per sub, including its leading comment
  block and inline comments
- Corpus: "Two separate runs" — the Perl corpus and the markdown corpus clustered
  independently and reported side by side
- "use the sibling project E DB, it has the vectored memories for the chats. then assess which parts
  of the `../<sibling project E>` might be useable and/or coopted for this task. we have a summariser
  on this machine using all-MiniLM-L6-v2 hosted by llama.cpp"

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Every sub in the Perl corpus is represented by exactly one unit whose text
      retains its leading comment block and its inline comments; a spot-check of
      ≥5 subs confirms no comment content was dropped.
- [ ] The Perl corpus and the markdown corpus are clustered independently, and each
      run's outcome is reported without the two being pooled.
- [ ] Each run yields a cluster assignment with an explicit noise class (units that
      belong to no cluster are labelled as such, not forced into one).
- [ ] The output ranks clusters so a reader can go straight to the strongest
      refactoring candidates, and each ranked cluster cites its member locations as
      `file:line` so a maintainer can open them directly.
- [ ] A written assessment records which parts of `../<sibling project E>` were reused, which were
      rejected, and why — with reuse preferred over reimplementation wherever the
      existing component fits.
- [ ] Findings that warrant follow-up work are recorded in `BACKLOG.md` as entries;
      this task produces evidence and candidates, not refactors.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: local embedding service (all-MiniLM-L6-v2 via llama.cpp), `numpy`,
`../<sibling project E>` source tree, its pgvector store

## Major Milestones
1. **Corpus extraction**: two comment-retaining corpora (Perl sub units, markdown
   units) with stable `file:line` provenance per unit.
2. **`../<sibling project E>` assessment**: decide, with reasons, what is reused vs reimplemented —
   chunking, embedding fan-out, vector storage, the chat-memory vectors, summariser.
3. **Vectorisation**: every unit carries a vector, including units longer than the
   embedding model's context window.
4. **Clustering**: HDBSCAN over each corpus independently, with noise preserved.
5. **Report**: ranked refactor candidates per corpus, side by side, with locations.
6. **Backlog**: durable findings recorded as backlog entries.

## Risk Assessment
### High Priority Risks
- **Embedding context window is small (256 tokens)**: a large sub — the very kind most
  worth refactoring — exceeds one embedding input, so naive truncation would bias the
  study *against* its own targets.
  - **Mitigation**: treat over-length units as multi-chunk and combine; make the
    combination rule an explicit design decision, and record which units needed it so
    the bias is visible in the report rather than hidden.
- **Clusters may be dominated by surface form, not duplication**: embeddings of Perl
  reward shared boilerplate (`my ($self) = @_;`, common headers), so the top clusters
  could be an artefact of house style rather than genuine refactor candidates.
  - **Mitigation**: validate against known ground truth — the repo contains subsystems
    already known to overlap; if the run does not surface them, the pipeline is
    measuring the wrong thing and that finding is itself reportable.
- **Analysis-shaped output with no consequence**: a discovery task can end in a report
  nobody acts on.
  - **Mitigation**: the deliverable is not the clustering but the ranked candidate list
    plus backlog entries; the run is only done when candidates are recorded.

### Medium Priority Risks
- **Sandbox network isolation**: the Bash sandbox cannot reach host `localhost` ports,
  so every embedding call needs an explicit unsandboxed invocation.
  - **Mitigation**: batch the whole embedding pass into one long-running unsandboxed
    script rather than per-unit calls.
- **Touching a live database**: `../<sibling project E>`'s store holds real chat memories; a careless
  write would corrupt it.
  - **Mitigation**: read-only against any existing store; if this task needs to persist
    vectors at all, it uses its own scratch storage, never the production store.
- **No clustering library available**: no `sklearn`/`hdbscan` on the machine, and pip
  installs are not being made.
  - **Mitigation**: the corpus is ~2k units, small enough that a dense implementation
    is tractable; if it proves not to be, that is a design-phase decision, not a
    silent scope cut.

## Dependencies
- A running local embedding service exposing all-MiniLM-L6-v2 (six llama.cpp instances
  are up), plus its tokenisation endpoint for exact token counts.
- `numpy` (present); no new package installation is planned.
- `~/repo/<sibling project E>` source and its vector store, read-only.
- The CwF repo itself as the subject corpus — this task reads it, it does not change it.

## Constraints
- **Comments must not be filtered from the source corpus** — user-stated, binding on
  extraction and on every downstream transformation.
- The two corpora are clustered separately; no pooled run.
- Perl helpers follow the repo's rules: core modules only, `use utf8;`,
  `#!/usr/bin/env perl`.
- Any artefact this task adds under `.cwf/` becomes a hash-manifest obligation; whether
  the pipeline ships as a CwF asset at all is an open decision (below).
- This is a discovery task: it produces findings, not refactors.

## Open Decisions
- Where does the pipeline live — a shipped `.cwf/` helper (and so hash-registered and
  binding on all CwF users), or a task-local one-shot artefact retained only as
  evidence under the task directory?
- How is a unit longer than the embedding context turned into a single vector — mean of
  chunk vectors, first chunk, longest chunk, or is the unit represented by multiple
  vectors that cluster independently?
- What defines a markdown "unit" — a whole file, a section, or a fixed token window?
- Which parts of `../<sibling project E>` are co-opted (its chunker, its embedding fan-out client, its
  pgvector repository, the chat-memory vectors themselves, the summariser) and which
  are reimplemented, and on what grounds?
- What role, if any, do the sibling project E chat-memory vectors play — are they a comparison corpus,
  a validation set for the clustering, or out of scope for this run?
- Do vectors need to be persisted between runs at all, and if so, where?
- What is the ranking function that turns a cluster into a refactor-candidate score —
  size, tightness, cross-file spread, comment fraction, or a combination?
- How is the pipeline's own correctness demonstrated, given that clustering has no
  single right answer?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Assessment**: One signal triggered — extraction, vectorisation, clustering and
reporting are distinct concerns. They are not independent, however: each is only
testable once its predecessor produces output, and the whole chain is a single
short-lived pipeline. Decomposition would create subtasks that cannot be worked or
verified separately, so this proceeds as one task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met. Both corpora extracted with comments retained and
`file:line` provenance (Perl 176 files / 54,064 lines / 2,125 units; markdown 100 files
/ 27,544 lines / 3,539 units), clustered independently and reported side by side (153
and 114 clusters, 56.7% and 73.8% noise, noise held as an explicit `-1` class). The
report ranks clusters and cites member locations. The `../<sibling project E>` reuse assessment is
recorded in `evidence/report.md` — fan-out and summariser reused, pgvector repository
rejected, no database client present at all. Two BACKLOG entries added; three existing
entries corroborated.

All six milestones reached. Estimate 1–2 days, actual 2 days.

## Lessons Learned
The risk assessment aimed downstream of where the correctness risk actually lived. Every
high-priority risk concerned the clustering — context window, surface form, output with
no consequence — and all three were manageable. The expensive, defect-bearing stage was
**extraction**, which the plan treated as a given. Four scanner mis-reads, each silently
blanking a contiguous tail of a file, absorbed most of the implementation phase.

The "analysis-shaped output with no consequence" mitigation worked exactly as written:
tying "done" to recorded backlog entries rather than to a finished report is what made
the discovery land.

Eight open decisions were named at planning time and all but two were resolved in the
design phase. Naming them early is what kept them from being settled silently.
