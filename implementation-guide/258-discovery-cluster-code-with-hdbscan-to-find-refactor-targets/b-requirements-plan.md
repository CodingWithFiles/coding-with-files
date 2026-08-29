# Cluster code with HDBSCAN to find refactor targets - Requirements
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define what the clustering study must produce, and how well, so the design phase can
choose mechanisms against a fixed target. The deliverable is a ranked set of
refactoring candidates for this repository — evidence, not refactors.

## Functional Requirements
### Core Features
- **FR1 — Comment-retaining extraction**: The Perl corpus is decomposed into one unit
  per sub, and each unit's text includes the sub's leading comment block and every
  comment inside its body. No stage removes or rewrites comment text.
  - *Acceptance*: for a sub carrying a leading block, inline comments and at least one
    non-ASCII character, the extracted unit text contains every comment line verbatim,
    byte for byte. Extraction is additionally checked against the constructs that break
    naive `sub` scanning — POD blocks, heredoc bodies containing `#`, `__END__`/`__DATA__`
    sections, `#` inside regexes and quoted strings, and anonymous or nested subs —
    with the observed behaviour on each stated in the report.
  - *Acceptance*: the extracted unit count is reconciled against an independently
    derived sub count over the same file set; a discrepancy is explained, not absorbed.

- **FR2 — Provenance**: Every unit carries the file path and the start line it came
  from, and a name identifying it.
  - *Acceptance*: any unit in the output can be opened directly from its reported
    `file:line`, landing on the unit it names.

- **FR3 — Two independent runs over defined corpora**: The Perl corpus and the markdown
  corpus are extracted, vectorised and clustered separately; no run mixes units from
  both. Each corpus's membership is defined and stated:
  - **Perl corpus**: tracked Perl files (~202 files, ~1001 subs).
  - **Markdown corpus**: the living documentation — skills, `.cwf/docs/`, conventions,
    repo-root docs. **`implementation-guide/**` is excluded**: ~2100 of the repo's
    ~2200 tracked markdown files are per-task workflow files stamped from
    `.cwf/templates/pool/`, so clustering them yields template boilerplate rather than
    the agent-written repetition this study targets. The exclusion and its reason are
    stated in the report.
  - **Markdown unit**: the design phase chooses it (file, heading section, or token
    window), but whichever it chooses gets its own extraction acceptance criterion —
    the markdown half is not shipped on FR1's Perl-only evidence.
  - *Acceptance*: each run reports its own unit count, cluster count and noise count;
    no cluster contains units from both corpora; the corpus membership rule and the
    exclusion appear in the report.

- **FR4 — Full-text vectorisation**: Every unit is represented from its whole text,
  including units longer than the embedding model's context window.
  - *Acceptance*: no unit's text is silently truncated. The count of over-length units,
    and the rule used to represent them, are stated in the report.
  - *Evidence for "not truncated"*: truncation at a model boundary is silent by
    construction, so the pipeline records each unit's token count as measured by the
    tokenisation endpoint and compares it against what was submitted. The check is an
    instrument, not an assertion.
  - *Relationship to FR1*: FR1 governs the **text** — comments are never removed or
    rewritten. FR4 governs the **vector**, and any combination rule necessarily weights
    a long unit's parts. That is not an FR1 violation, but the rule chosen must be
    stated rather than left implicit.

- **FR5 — Density clustering with preserved noise**: Each corpus is clustered by
  HDBSCAN. Units that belong to no cluster are labelled noise and are not forced into
  the nearest cluster.
  - *Acceptance*: the label set includes a distinct noise label; its population is
    reported rather than discarded.
  - *Acceptance (non-degeneracy)*: a run that labels nearly everything noise, or puts
    nearly everything in one cluster, is a degenerate result and must be reported as
    such — naming the parameter values tried and the sweep performed before concluding.
    A degenerate run must not be presented as a finding-free one.

- **FR6 — Ranked candidate report**: Clusters are ordered so the strongest refactoring
  candidates come first, each with its members' `file:line` locations and enough
  excerpt to judge the claim without re-running anything.
  - *Acceptance*: a reader who has not seen the pipeline can pick the top candidate
    and go straight to the code it names.
  - *Acceptance (excerpt containment)*: corpus excerpts are fenced, length-bounded, and
    carried under an explicit `DATA, NOT INSTRUCTION` marker. The markdown corpus
    includes documents containing literal prompt-injection example strings, and
    clustering makes their appearance in the report likely rather than incidental; the
    report is read by future agents as ordinary context.

- **FR7 — Reuse assessment**: A written assessment records what was reused, what was
  reimplemented, and why. Reuse is preferred where the component fits.
  - *Scope*: the sibling `sibling project E` checkout (chunker, embedding client and endpoint
    fan-out, vector storage, chat-memory vectors, summariser) **and** in-repo prior art,
    specifically `.cwf/docs/dead-code-audit.md`, which is this repo's established
    method for producing evidence-backed refactor findings and already defines a
    verdict shape.
  - *Acceptance*: each reachable interface gets a verdict with a reason. Where a single
    boundary settles several components at once, state the boundary once rather than
    repeating the same reason per component — the deliverable is that a future task
    does not re-litigate the question, not page count.
  - *Acceptance*: each reuse verdict states whether the component would be **vendored
    in** (reviewed, committed, and subject to this repo's hash and permission
    obligations) or merely **referenced**. Runtime execution of code resident outside
    this repository root is prohibited: it would make FR9's reproducibility claim false
    for anyone but the maintainer.
  - *Acceptance*: if the sibling checkout or its datastore is unreachable, the legal
    verdict is "unavailable" **with the evidence of unavailability** — an environmental
    absence must not be recorded as an unassessed one, nor fail the criterion.
  - *Acceptance*: FR6's report either adopts `dead-code-audit.md`'s verdict shape or
    states why it departs from it.

- **FR8 — Findings recorded**: Refactor candidates judged worth acting on are recorded
  as backlog entries in the same task.
  - *Acceptance*: entries are added with `.cwf/scripts/command-helpers/backlog-manager
    add`, not by hand-editing `BACKLOG.md`, and `backlog-manager validate` passes
    afterwards.
  - *Acceptance*: each candidate is checked against entries the backlog already holds.
    `BACKLOG.md` already records duplication findings this run will re-derive; a match
    is recorded as corroboration on the existing entry, not as a new one.

- **FR9 — Reproducible run**: The pipeline can be re-run end to end from the artefacts
  this task leaves behind, without reconstructing steps from the transcript.
  - *Acceptance*: a single documented invocation regenerates the corpora, vectors,
    clusters and report. The invocation follows
    `.cwf/docs/conventions/shell-hygiene.md` — a written, executable script, not a
    heredoc or an inline `perl -e`/`python -c`.
  - *Acceptance*: the artefacts are separated into **committed** (the scripts and the
    documented invocation) and **regenerated** (corpora, vectors, cluster labels), so
    the requirement does not depend on disposable scratch content surviving.
  - *Acceptance (what "reproduces" means)*: given the same corpora and the same vectors,
    a re-run produces the same cluster labels. Variance introduced upstream of that —
    embedding batch ordering, service-side non-determinism — is measured once and
    stated, not assumed absent.

- **FR10 — Independent validation of the clustering**: The top-ranked candidates are
  checked against a duplicate signal derived independently of the embedding pipeline.
  - *Rationale*: the plan phase records the risk that clusters are dominated by house
    style — shared boilerplate rather than genuine duplication. A second, independent
    signal is the cheapest defence, and also answers the plan's open question of how the
    pipeline's own correctness is demonstrated when clustering has no single right answer.
  - *Acceptance*: the report states, for the top candidates, whether the independent
    signal agrees; disagreement is reported, not filtered out. The mechanism of that
    second signal is a design decision, not fixed here.

### User Stories
- **As a** CwF maintainer **I want** the repo's near-duplicate subs surfaced as a ranked
  list **so that** I can consolidate them instead of discovering the duplication years
  later during unrelated work.
- **As a** CwF maintainer **I want** clusters of near-identical comment prose surfaced
  **so that** I can find where an agent has re-explained the same thing in many places
  and replace the repetition with one canonical statement.
- **As a** future task owner **I want** the reuse assessment written down **so that**
  the next task needing embeddings does not re-litigate the same question.

## Non-Functional Requirements
### Performance (NFR1)
- The full pipeline (extract → embed → cluster → report) completes in a single sitting
  — target under 15 minutes wall-clock for the whole repo. The Perl corpus is ~1001
  subs across ~202 files, which is small enough that this needs no incremental caching.
- Embedding calls are batched, not one round-trip per unit.

### Usability (NFR2)
- The report is readable on its own: a maintainer needs no knowledge of HDBSCAN's
  internals to act on it. Any parameter that materially shapes the output is stated
  alongside the results.
- Failures name what failed and what to do — a dead embedding endpoint must not present
  as an empty cluster set, and a degenerate clustering must not present as a clean one.
- Cluster ranking is explained in one paragraph, so a reader can disagree with it.

### Maintainability (NFR3)
- The pipeline is built from stages with file boundaries between them.
- **Whether the pipeline ships is an open decision** (recorded in the plan phase). If it
  is placed under `.cwf/`, `docs/conventions/perl.md` binds it (core modules only,
  `use utf8;`, `#!/usr/bin/env perl`), tests under `t/` are required, and the
  hash-manifest and permission obligations apply. If it stays a task-local one-shot
  artefact, those are house style rather than obligations — and the plan must say which,
  so the design phase does not park a study under `.cwf/` merely to satisfy a rule that
  would not otherwise reach it.
- Text handles that read the corpus or write artefacts declare `:encoding(UTF-8)`
  explicitly. `use utf8;` governs literals in the source, not the handles; a handle
  without an encoding layer moves raw bytes, and multi-byte characters in comments and
  in markdown prose corrupt silently — which is precisely the failure FR1's verbatim
  criterion claims to gate.
- Path handling uses `git ... -z` per `docs/conventions/git-path-output.md`.

### Security (NFR4)
- **Corpus membership is tracked files only** (`git ls-files -z`), with any exclusions
  named. An untracked or ignored working-tree file — a local `.env`, a stray config,
  `.cwf/security/` material — must not be swept into a corpus, sent to the embedding
  service, or surfaced as a report excerpt.
- **The embedding endpoint is validated as loopback** (`127.0.0.1`, `::1`, `localhost`)
  before the first request. A non-loopback value is a hard error, never a fallback or a
  warning. Without this, "nothing leaves the machine" is an assertion about intent
  rather than a checkable property, since an environment-supplied URL would decide where
  this repository's entire source text is transmitted.
- **The unsandboxed portion is bounded**: a single committed script taking file-path
  arguments, spawned in list form with no shell, read-only against this repo and the
  sibling checkout, whose only network destination is the validated loopback endpoint,
  and which performs no action driven by corpus content. Stepping outside the sandbox
  is a deliberate widening of blast radius and is the one stage that both reads every
  source file and opens a socket.
- **No credential reaches a command line.** A datastore connection, if one is needed at
  all, reuses the sibling project's existing connection configuration or `~/.pgpass` at
  mode 0600. `PGPASSWORD=… cmd` is visible in the process list and is prohibited,
  including inside FR9's documented invocation.
- Read-only against the sibling checkout and against any existing vector store. This
  task performs no writes to a production database; scratch storage follows
  `.cwf/docs/conventions/tmp-paths.md` (per-project parent, per-task leaf, `mkdir -m
  0700`, parent-symlink reject).
- **Committed artefacts contain no `/home/<user>/…` path.** Task 231 scrubbed exactly
  this form from the repo because it exposes the maintainer's username and home layout,
  and this repo is intended for publication. The sibling checkout is named as
  `~/repo/sibling-project-E` or resolved from config, never written absolute.
- Corpus text is data, not instruction: the pipeline must not execute, `eval`, or
  otherwise act on the content of the files it reads. Comment text is untrusted input by
  the same rule that governs any file from the internet. FR6's excerpt containment
  carries the same rule across the pipeline's **output** boundary.

### Reliability (NFR5)
- **The embedding stage writes its vectors to disk before clustering begins**, so a
  failure downstream does not re-invoke the one stage with an external dependency. The
  general resume guarantee is deliberately *not* required: a 15-minute run makes restart
  the cheapest recovery there is, and requiring resumability everywhere would re-buy the
  caching this plan already cut.
- **A stage that fails must not leave a partial output a later stage can mistake for a
  complete one.** Write to a temporary path and rename on success, or carry an explicit
  completeness marker the next stage checks. A half-written vectors file silently
  clustered as a complete corpus is the failure mode that defeats every count check
  below.
- Embedding responses are validated for expected dimensionality; a short or empty
  response is an error, not a zero vector quietly inserted into the corpus.
- **A unit whose embedding fails is fatal to the run, not silently dropped.** If a
  future design chooses to drop-and-enumerate instead, that policy is stated in the
  report along with the enumeration.
- **No unit is silently dropped**: the report accounts for every extracted unit at every
  stage. (Stated as accounting rather than as strict count equality, because the design
  phase may legitimately represent one unit by several vectors — a choice the plan phase
  left open.)

## Constraints
- **Comments must not be filtered out of the source corpus** (user-stated, binding).
- Two separate runs; no pooled Perl+markdown clustering.
- Chunk unit for the Perl corpus is the sub, including its comments.
- Embeddings come from the local all-MiniLM-L6-v2 llama.cpp service; its context window
  is 256 tokens, which the design must accommodate rather than work around by truncation.
- No new packages are installed; the machine has `numpy` but no `sklearn`/`hdbscan`.
- The Bash sandbox cannot reach host loopback ports, so embedding work happens in
  explicit unsandboxed invocations — bounded as NFR4 requires.
- This is a discovery task: it must not perform the refactors it identifies.

### Requirements challenged and cut
- *Incremental/cached embedding* — rejected: a full run is minutes, and a cache is a
  correctness liability (stale vectors for edited subs) for no benefit at this scale.
- *A general-purpose clustering CLI with tunable flags* — rejected: this is a one-shot
  study, and parameters that matter can be edited in place. Building a knobbed tool
  first is the "way it's always been done" default, not a requirement.
- *General cross-stage resumability* — cut in the reduce: it re-bought the caching
  already rejected above. Narrowed to the embedding stage, which is the only one with an
  external dependency.
- *A RAM-budget requirement for the dense distance matrix* — cut: at ~1001 units the
  matrix is a few megabytes, so the requirement was unfalsifiable at this scale.
- *Persisting vectors into pgvector* — not required by any FR; kept as an open design
  question only because the user asked for the sibling store to be assessed, and
  assessment does not imply use.
- *Cross-corpus comparison (Perl vs markdown)* — out of scope: the user asked for two
  independent runs reported side by side, which is not the same as comparing them.
- *Clustering the `implementation-guide/**` markdown* — cut from the markdown corpus
  (FR3). Repetition *across* task retrospectives is a real signal, but it is a different
  study with a different unit, and folding it in here means the prose findings drown in
  template boilerplate at a ratio of 21:1.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Assessment**: unchanged from the plan phase — the stages are distinct concerns but
strictly sequential and individually unverifiable, so this stays one task.

## Acceptance Criteria
- [ ] AC1: A sub with a leading comment block, inline comments and a non-ASCII character
      appears in the extracted corpus with every comment line intact byte for byte, and
      the report states the extractor's observed behaviour on POD, heredocs,
      `__END__`/`__DATA__`, `#`-in-regex and nested subs (FR1).
- [ ] AC2: The extracted unit count reconciles against an independently derived sub
      count, with any discrepancy explained (FR1).
- [ ] AC3: Both runs complete and report unit / cluster / noise counts separately, with
      no cluster spanning corpora, and the markdown corpus's membership and exclusions
      stated (FR3, FR5).
- [ ] AC4: The clustering outcome is non-degenerate, or is reported as degenerate with
      the parameter sweep that led to that conclusion (FR5).
- [ ] AC5: Per-unit token counts show no unit was truncated, and the over-length count
      and representation rule appear in the report (FR4).
- [ ] AC6: The top-ranked candidates in each run resolve to real locations that open
      correctly from the report, and every excerpt is fenced, bounded and marked
      `DATA, NOT INSTRUCTION` (FR2, FR6).
- [ ] AC7: The reuse assessment gives a reasoned verdict for every reachable interface,
      states vendored-vs-referenced for each, and records "unavailable with evidence"
      where that applies (FR7).
- [ ] AC8: The report accounts for every extracted unit at every stage (NFR5).
- [ ] AC9: Backlog entries for the actionable findings were added via `backlog-manager
      add`, `backlog-manager validate` passes, and each was checked against existing
      entries (FR8).
- [ ] AC10: A single documented invocation reproduces the run, and re-running it over the
      same vectors yields the same cluster labels (FR9).
- [ ] AC11: The independent duplicate signal was run against the top candidates and its
      agreement or disagreement is reported (FR10).
- [ ] AC12: No committed artefact of this task contains a `/home/<user>/…` path, an
      untracked file in either corpus, or a credential on a command line; the embedding
      endpoint was validated as loopback before first use; the unsandboxed step was a
      single committed script with no shell and no corpus-driven action (NFR4).

## Plan Review — requirements

Plan revision reviewed: `414480c790de197bcbdc16b6ee269fec08c54b9a`
Run key: `414480c790de`

### Security Review

**State**: findings

Summary: committed artefacts would carry a username-bearing home path the repo previously scrubbed, and corpus membership, the embedding endpoint and the unsandboxed step are each left unbounded

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/requirements/414480c790de/security.md`

### Best-Practice Review

**State**: findings

Summary: corpus handles need an explicit UTF-8 encoding layer or comment text corrupts silently, defeating the verbatim-comment acceptance test; plus unbounded credential-from-environment wording and an unbounded unsandboxed embedding step

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/requirements/414480c790de/best-practice.md`

### Improvements Review

**State**: findings

Summary: Markdown corpus is unscoped and 95% template-generated task files (2100 of 2200) so its clusters will be boilerplate; NFR5's resume guarantee and RAM clause re-buy the caching the plan already cut and one clause forecloses a design option a-plan left open; FR7's five sibling project E verdicts collapse to one because sibling project E is Go; FR1's "down-weights" acceptance is unverifiable; corpus is 1001 subs not ~2k.

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/requirements/414480c790de/improvements.md`

### Robustness Review

**State**: findings

Summary: a run that labels everything noise, drops units on embedding failure, or mis-parses heredocs and POD would pass every acceptance criterion as written; security and markdown-corpus requirements have no criteria at all

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/requirements/414480c790de/robustness.md`

### Misalignment Review

**State**: findings

Summary: FR8 bypasses the existing backlog-manager helper and has no de-dup against duplication findings already in BACKLOG.md; FR7 assesses only ../sibling-project-E and ignores in-repo dead-code-audit prior art; scratch, shell-hygiene and external-path conventions uncited.

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/requirements/414480c790de/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every functional requirement satisfied and every acceptance criterion exercised by a
committed harness rather than by inspection. AC12 (loopback-only, path containment) is
now enforced in `embed.py` rather than being true by construction — an explicit
`assert_loopback` / `assert_inside` pair plus a redirect-refusing opener.

NFR1: ~41 s end to end against the 15-minute target. NFR4: the leak sweep runs against
the rendered text *before* the artefact is written, so a violation refuses publication;
seeded with six distinct violations, it failed on all six and then passed the artefact
as published.

FR7's guarantee came out stronger than specified: the pipeline holds no database client
of any kind, so the sibling project E store cannot be read or written, let alone polluted.

## Lessons Learned
"Read-only against any existing vector store" was the wrong shape of requirement. It
describes a discipline, which has to be checked; "opens no database connection" describes
a structure, which can be seen. The implementation satisfies the stronger form, and the
requirement should have been written that way — this is recorded as an open decision.

An acceptance criterion that is true by construction still needs an assertion. AC12 was
satisfied by the code as written, but nothing would have caught a later edit that
introduced a non-loopback URL; the check exists now for that reason.
