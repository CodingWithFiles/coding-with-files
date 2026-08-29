# Cluster code with HDBSCAN to find refactor targets - Design
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.1
- **Review Anchor**: 211c3ac6845645f7c64a5f496bd747ae82ae9905
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Choose the mechanisms that satisfy the requirements: how units are extracted with their
comments intact, how they become vectors despite a 256-token window, how HDBSCAN is
obtained without installing anything, and how the result is ranked and validated.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — The pipeline is task-local evidence, not a shipped CwF asset
- **Decision**: the scripts live in
  `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/evidence/`
  and are committed there. Nothing is added under `.cwf/`.
- **Rationale**: this is a one-shot study, not a capability CwF users need. Placing it
  under `.cwf/` would incur hash-manifest registration, permission recording, and the
  implicit promise of ongoing support, for a script that has one job and then becomes
  evidence. `evidence/` rather than `pipeline/` follows the in-repo precedent — task 257
  committed its one-shot scripts under `evidence/` — so a reader looking for a past
  task's throwaway tooling finds this one where the others are.
- **Trade-offs**: `docs/conventions/perl.md` no longer *binds* the Perl components. They
  follow it anyway (`use utf8;`, `#!/usr/bin/env perl`, `git ls-files -z`) because
  consistency is free here. If a later task decides the pipeline should ship, moving it
  is a `git mv` plus a manifest entry — the reversibility cost is low, which is the point
  of deciding *not* to ship now.

### D2 — Two languages, split at a UTF-8 file boundary
- **Decision**: Perl does extraction (both corpora); Python 3 + numpy does embedding
  transport, clustering and ranking. They meet at JSONL files on disk, never in process.
  **Every text boundary declares its encoding explicitly**: Perl handles are opened
  `:encoding(UTF-8)`, Python opens with `encoding='utf-8'`, and `json.dump` is called with
  `ensure_ascii=False`.
- **Rationale**: extraction is text and path work, where the repo's conventions and
  helpers already live. Clustering is dense linear algebra, and numpy is the only such
  tool on the machine. A file boundary gives NFR3's re-runnable stages for free.
  The encoding rule is an interface property of that boundary, not an implementation
  detail: `use utf8;` governs source literals only, Python's `open()` otherwise defaults
  to the locale encoding, and `ensure_ascii=True` would change the bytes that reach
  `/tokenize` — which would silently corrupt the token counts D5 treats as an instrument.
  Comment text is where the non-ASCII lives, so an encoding slip lands precisely on FR1's
  byte-for-byte criterion.
- **Trade-offs**: two languages in one small pipeline is a cost a reader pays. It buys
  using each language where it is strong. JSON handling is `JSON::PP` (core) on the Perl
  side and the stdlib `json` module on the Python side.

### D3 — Perl sub extraction: a stateful scanner, with its limits measured and reported
- **Decision**: a hand-written line-oriented scanner with explicit state for POD blocks
  (`^=\w` … `^=cut`), `__END__`/`__DATA__`, and heredoc bodies; brace-depth counting over
  a *shadow* copy of each line with quoted strings, regex literals and comments masked
  out. The unit text emitted is the **original** lines, unmasked — masking exists only so
  a `}` inside a string does not close a sub.
- **Rationale — and a correction.** An earlier draft of this decision rejected PPI on the
  ground that it is not a core module and therefore unavailable. That was wrong, and the
  review caught it: **PPI 1.277 is installed system-wide** on this machine, and using it
  would install nothing. PPI would delete most of this decision — the masking, the POD
  and heredoc states, the `__END__` handling, and the anonymous/nested-sub special cases
  all become parser facts rather than enumerated heuristics.

  **PPI is nonetheless rejected, on the correct ground**: the maintainer's standing rule
  is core Perl modules only, explicitly including one-off helpers, because macOS
  system-Perl portability is treated as a hard constraint. A module that happens to be
  present on this Linux box does not satisfy a rule about what may be *depended on*. A
  script that runs here and dies on a stock macOS perl is exactly the outcome the rule
  exists to prevent, and "it is only evidence" does not exempt it — the rule names one-off
  helpers.

  **This is worth the owner's attention**, because the review's counter-argument is a good
  one and the trade-off is real, not rhetorical: a scanner's errors are silent and
  *shaped*. A mis-parsed sub does not announce itself; it enters the corpus as a truncated
  or over-long unit and changes a cluster. PPI does not make that class of error. If the
  owner judges that this task's evidence-only status justifies a local exception, D3
  becomes ~20 lines instead of ~150 and the reconciliation control below drops from a
  necessity to a sanity check. The decision recorded here is the conservative one; it is
  cheap to reverse and expensive to reverse late.
- **Matching discipline** (named here so the implementation phase does not re-derive it):
  `use re '/xms'` set once rather than per-pattern flags; `\G` with `/gc` for the
  tokenising scan; `/a` on the identifier patterns, because since 5.14 `\w` is Unicode by
  default and `sub\s+(\w+)` would otherwise accept identifier characters Perl's own
  grammar rejects; negated character classes (`[^"]*`) rather than greedy `.*` for the
  string-masking patterns, which is the named overshoot-and-backtrack case.
- **Reconciliation, and what it can and cannot tell you**: the extracted unit count is
  compared against `grep -c '^\s*sub '` over the same file set. **That baseline has its
  own blind spots in both directions** — it misses anonymous subs the scanner does emit,
  and counts `sub` occurrences inside POD, heredocs and `__END__` that the scanner
  correctly excludes. The report states the baseline's blind spots beside the number, so
  the residual is interpretable rather than a narrative.
- **Unit boundaries**:
  - **Leading comment block**: the contiguous run of `#` lines immediately above the
    `sub` line, with no blank line between.
  - **Body**: from the `sub` line to the line where brace depth returns to zero.
  - **Anonymous subs** (`sub {` as an expression) are recorded as `__ANON__` with their
    line number, not skipped.
  - **Nested subs** are emitted both as their own unit and as part of the enclosing one,
    and the containment relation is **recorded on the unit record** — not merely
    mentioned in the report. D7 uses it: a nested sub and its enclosing sub share text
    verbatim, so they are guaranteed near-duplicates, and a pipeline that reported them
    as a finding would be reporting duplication it manufactured.

### D4 — Markdown units are heading sections, sliced with the existing reader
- **Decision**: a markdown unit is one heading section — the heading line plus everything
  under it down to the next same-or-higher heading. Section boundaries come from
  `.cwf/scripts/command-helpers/cwf-markdown-reader sections <file>... --json`, which
  parses ATX headings fence-aware and frontmatter-aware.
- **Interface facts** (verified, and stated because the implementation phase will copy
  them): the subcommand is `sections … --json`, **not** `sections-json`. Its records are
  `{"line", "level", "title"}` — **start lines only**, so the extractor derives each
  section's end from the next same-or-higher-level heading, with the last section running
  to EOF. It accepts many files per invocation, so the whole corpus is one call. The
  invocation is list-form with no shell and a `--` separator before the path arguments,
  since a tracked path beginning with `-` would otherwise parse as an option.
- **Headingless files and pre-heading content**: five of the 100 corpus files carry no ATX
  heading at all, and the reader emits `[]` and **exits 1** for them — verified against
  `LICENSE.md`. Exit 1 here means "nothing matched", not failure, so the extractor treats
  it as such and emits the whole file as a single unit. Content *above* the first heading
  (frontmatter and preamble — every `SKILL.md` has 11–34 such lines) is emitted as a
  `preamble` unit rather than dropped.
- **Reconciliation**: per file, the sum of unit line-spans plus explicitly unassigned
  lines must equal the file's line count. This is the markdown half's equivalent of D3's
  count reconciliation — without it, the corpus that got no parser-level scrutiny also
  gets no instrument.
- **Rationale**: reusing the reader is genuine rather than nominal — it already solved the
  hard part, that a `#` inside a fenced block is not a heading, and getting that wrong
  silently deletes every heading after the first fence. Writing a second markdown parser
  beside it would be the parallel-implementation anti-pattern `.cwf/docs/dead-code-audit.md`
  names.
- **Trade-offs**: a section is coarser than a paragraph, so very local repetition inside
  one long section is invisible. Against that: a section is what a maintainer actually
  edits and moves, so a cluster of sections is directly actionable.
- **Corpus**: the 100 tracked markdown files outside `implementation-guide/` — 49 under
  `.cwf/`, 35 under `.claude/`, 6 under `docs/`, and the 10 repo-root documents.

### D5 — Over-length units: window, then length-weighted mean
- **Decision**: a unit whose token count exceeds the window is split into overlapping
  windows of 246 tokens with 48-token overlap (stride 150), each window embedded, and the
  unit's vector is the length-weighted mean of its window vectors, L2-normalised.
- **Rationale**: the window parameters are taken from the sibling project's chunking
  service, which sized them for this exact model and window (256 minus a safety margin for
  tokeniser variance, ~19.5% overlap so a term spanning a boundary appears whole in one
  window). This is the design being reused even though the code cannot be (D9). About 14%
  of named subs exceed the window, so the machinery earns itself.
- **Trade-offs**: mean-pooling dilutes a long unit — its distinctive part is averaged
  against its boilerplate. The alternative, letting one unit contribute several
  independent vectors, preserves that detail but breaks the one-unit-one-label mapping
  that makes the report readable. Mean-pooling is chosen for simplicity, and FR4 requires
  the over-length count to be reported so the bias is visible. This is the FR1/FR4 tension
  the requirements phase named: the *text* keeps every comment; the *vector* averages.
- **Token counts** come from the service's `/tokenize` endpoint, which returns exact
  model-side token ids — what makes FR4's "not truncated" an instrument rather than an
  assertion, and what removes any need for a local tokeniser asset.

### D6 — HDBSCAN, hand-rolled in numpy, dense
- **Decision**: cosine distance over L2-normalised vectors → core distance (distance to
  the `min_samples`-th neighbour) → mutual reachability distance → minimum spanning tree
  by Prim's algorithm over the dense matrix → single-linkage hierarchy → condensed tree at
  `min_cluster_size` → excess-of-mass stability selection. Points selected by no cluster
  are labelled `-1`.
- **Rationale**: neither `hdbscan` nor `scikit-learn` is installed (nor `scipy`), and
  nothing is being installed. At ~1000 units the dense matrix is about 8 MB, so the O(n²)
  formulation that is prohibitive at scale is not a constraint here. ~150 lines.
- **Exact duplicates are deduplicated before clustering.** Identical unit text gives
  identical vectors and zero pairwise distance, at which point core distance and mutual
  reachability are both zero and Prim's tie-breaking among a block of zero-weight edges is
  arbitrary — the hierarchy at those nodes is not well defined. Since copy-paste
  duplication is precisely what this study hunts, its target is also the algorithm's
  degenerate input. Identical texts collapse to one representative carrying its member
  list; the members are restored in the report. This also stops one copy-pasted block
  dominating a cluster's apparent size.
- **Correctness oracle** — three controls, because "a wrong clustering is not obviously
  wrong":
  1. **Planted blobs plus uniform noise** — the basic smoke test.
  2. **Pure uniform noise must return all `-1`** — catches over-eager cluster extraction,
     which is the failure mode that would make this whole study produce false findings.
     The blob test does not catch it.
  3. **Brute-force single-linkage at small n (~30), compared edge-for-edge against the
     Prim MST result** — catches condensed-tree and stability-selection errors, which
     surface as *which* clusters survive rather than as failing to find obvious blobs.
- **Parameters and the degeneracy rule**: `min_cluster_size = 3` (a pair is a coincidence,
  three is a pattern), `min_samples = 2`. A result is **degenerate** when the noise
  fraction exceeds 0.9 or a single cluster holds more than 0.5 of the non-noise units. On
  degeneracy the run sweeps `min_cluster_size ∈ {2,3,5,8}` × `min_samples ∈ {1,2,4}` and
  reports the whole grid. **A sweep that is degenerate throughout is itself the reported
  finding**, not a failure to report. Thresholds are fixed here rather than judged after
  seeing the result, which is the condition under which such a check does not fire.

### D7 — Ranking: stability × spread, with tightness reported
- **Decision**: clusters are ordered by `stability × log(1 + distinct_files)`; the report
  also states each cluster's size, mean pairwise cosine similarity, distinct-file count,
  and the fraction of its text that is comment. **Clusters whose members stand in a
  containment relation (D3's nested subs) are flagged and excluded from the score.**
- **Rationale**: stability is what HDBSCAN already computes and is the honest measure of
  "this is really a cluster". Cross-file spread is what makes a cluster *refactorable* —
  three near-identical subs in one file is a local tidy-up; the same three across three
  modules is a missing shared abstraction. The comment fraction is carried because the
  user's stated reason for keeping comments is that verbose comment blocks mark where an
  agent has been repeating itself, so a high-comment cluster is a distinct kind of finding.
- **Trade-offs**: any single score is arguable. The component figures are printed beside it
  precisely so a reader can re-rank by eye, which NFR2 requires.

### D8 — The independent signal (FR10): token-shingle Jaccard
- **Decision**: for each top-ranked cluster, compute pairwise Jaccard similarity over
  normalised token 5-grams of the member units' full text, and report whether it agrees.
- **Rationale**: shingling finds copy-paste directly and shares nothing with the embedding
  path — no model, no window, no vector — so agreement is real corroboration. A cluster
  the embeddings found and shingling did not is either paraphrase (a genuine find
  embeddings are better at) or a house-style artefact (the plan's stated top risk); the
  report says which by inspection.
- **Trade-offs**: ~30 lines of second mechanism. It is the cheapest available answer to
  "how do we know this is measuring duplication and not boilerplate".

### D9 — Reuse assessment (FR7)

The sibling project is Go (`go.mod`, `cmd/`, `internal/`, `pkg/` — paths inside
`~/repo/sibling-project-E`, not this repo). This pipeline is Perl plus Python. **That boundary settles
every code-reuse question at once**: no Go package here is importable, so the only reuse
available is invoking a built binary, adopting a design, or using a service the project
already runs. Stated once rather than repeated per component.

| Component | Verdict | Reason |
|---|---|---|
| Running MiniLM embedding services (six instances, `--ctx-size 256 --embedding --pooling mean`) | **Reused — referenced** | The deployed asset is exactly what is needed. Six endpoints also give a 6-way fan-out. Verified live: `/v1/embeddings` returns 384 dimensions. |
| `/tokenize` endpoint | **Reused — referenced** | Exact model-side token counts; removes the need for a local tokeniser asset, and makes FR4's truncation check an instrument. |
| Chunking service (`internal/service/chunking_service.go` in the sibling repo) | **Design reused, code rejected** | Go, not importable. Its window sizing (246/48, stride 150) is adopted in D5 — derived for this model and window, and re-deriving it would re-solve a solved problem. |
| Embedding client and endpoint fan-out | **Reimplemented** | Go. The reimplementation is ~20 lines of HTTP against an endpoint already proven from the shell. Vendoring a Go binary to make HTTP calls would be a heavier dependency than the thing it replaces. |
| pgvector store (`internal/repository/embedding_repository.go` in the sibling repo) | **Rejected — not needed** | Nothing requires vectors to outlive the run; FR9 reproduces by re-running. **This also moots NFR4's credential clause by elimination**: no datastore, therefore no `~/.pgpass`, no `PGPASSWORD`, and no credential anywhere in FR9's documented invocation. |
| Stored chat-memory vectors | **Assessed, not used** | Conversation text — a different corpus with different provenance and a different embedding history. They would neither validate the code clustering (different distribution) nor contribute units to it (not repo source). Reading is permitted and pointless; writing is prohibited. Recorded so the question is not re-opened. |
| Summariser (larger chat model on loopback) | **Rejected — contradicts FR1** | The study needs vectors, not summaries. A summarisation pass would paraphrase the comments, destroying the verbatim property FR1 exists to protect. |
| `FindTokenizerAssets()` / local tokeniser asset | **Rejected — obviated** | The `/tokenize` endpoint supersedes it. |

**In-repo prior art:**

| Component | Verdict | Reason |
|---|---|---|
| `cwf-markdown-reader sections … --json` | **Reused** | Fence- and frontmatter-aware heading extraction. D4 depends on it. |
| `CWF::Common::scratch_dir` / `scratch_parent` | **Reused** | Already implements the two-level `mkdir -m 0700` guard and parent-symlink reject that `tmp-paths.md` mandates. The extractors `use lib '.cwf/lib'` even though they live outside `.cwf/`. Hand-rolling the guard is where the symlink reject gets forgotten. |
| `backlog-manager add --body-file` / `list` | **Reused** | The only writer of `BACKLOG.md`. Its `find_all_entries_by_title` / `find_all_entries_by_slug` are the de-duplication primitive FR8 needs. |
| `git ls-files -z` | **Reused** | Corpus membership and path handling, per `docs/conventions/git-path-output.md`. |
| `.cwf/docs/dead-code-audit.md` verdict shape | **Consulted, deliberately departed from** | Its template is `Function / File:lines / per-category caller findings / DEAD-or-ALIVE / recommendation`. The subject here is duplication across a *cluster*, not deadness of a *function*, and there is no caller-category analysis to fill in — so the columns are genuinely disjoint. D7's cluster rows are the departure, and this row records it as a departure rather than claiming a reuse that is not performed. |

**If the sibling checkout is unreachable** at run time, the verdict recorded is
"unavailable" with the evidence of unavailability — the endpoints are what this design
depends on, and they are reachable independently of the source tree.

## System Design

### Component Overview
- **`extract-perl`**, **`extract-markdown`** (Perl): each emits one JSONL record per unit
  with comments intact, plus its reconciliation figures. Both `use` a small shared local
  module for the parts the requirements are strict about — `git ls-files -z` tracked-only
  membership, `:encoding(UTF-8)` handles, the JSONL writer, the `path:line:name` id, and
  temp-then-rename — so those rules are implemented once and reviewed once.
- **`embed`** (Python, **the only stage invoked unsandboxed**): validates endpoints, runs
  the endpoint-agreement probe, tokenises, windows over-length units, POSTs batches across
  the six endpoints, writes vectors, `ids.json` and per-unit token counts.
- **`cluster`** (Python): deduplicates identical texts, runs mutual-reachability HDBSCAN,
  writes labels, stabilities and per-cluster metrics.
- **`report`** (Python): ranks clusters, computes the shingle cross-check, queries
  `backlog-manager list` for existing entries covering each candidate, renders the report.
- **`run`** (shell, **sandboxed**): orchestrates `extract-*`, `cluster`, `report` in order,
  **stopping at the first non-zero stage**. It does *not* invoke `embed`.

**The sandbox boundary, stated rather than implied**: a sandboxed script cannot spawn an
unsandboxed child, so `run` cannot contain `embed` without dragging every other stage
outside the sandbox too. FR9's documented procedure is therefore two invocations —
`run --extract`, then the unsandboxed `embed`, then `run --cluster-and-report` — and that
is the price of keeping the widened-privilege surface to one stage. Per
`.cwf/docs/conventions/shell-hygiene.md`, both are written executable scripts, not
heredocs or inline `perl -e`/`python -c`.

### Data Flow
1. `git ls-files -z` → tracked file set (Perl by extension **and** shebang; markdown by
   extension minus `implementation-guide/`)
2. `extract-*` → `units.jsonl` (one record per unit, comments intact, containment marked)
3. `embed` → `vectors.npy` + `ids.json` + `tokens.jsonl`
4. `cluster` → `labels.json` (label, stability, per-cluster metrics; `-1` = noise)
5. `report` → `report.md` (ranked candidates, side by side per corpus)
6. Findings → `backlog-manager add --body-file`, after a `backlog-manager list` check for
   an entry already covering the candidate; a match is recorded as corroboration on the
   existing entry rather than as a new one.

Intermediate artefacts live in the scratch dir from `CWF::Common::scratch_dir`, never in
the committed `evidence/` directory. Each stage writes to a temporary path in that same
directory and renames on success.

**Rename-on-success has a failure mode the design must close**: a failed stage leaves the
*previous run's complete output* in place, which the next stage would consume as current.
Two guards — `run` stops at the first failing stage, and every stage output records the
identity (a hash) of the input it was derived from, so a complete-but-stale predecessor is
distinguishable from a current one. A length check alone would not catch it: a stale file
from a same-size corpus passes.

### Data Models
```
unit    { id, corpus, path, line, name, kind, contains[], text }
tokens  { id, n_tokens, n_windows }
ids     [ id, ... ]                    # row order of vectors.npy
vectors float32[n_units, 384]
labels  { id, label, stability }
cluster { label, size, n_files, mean_sim, comment_fraction, score, contained, members[] }
```
`id` is `path:line:name` and is the join key across every stage. **`cluster` joins on
`id` via `ids.json`, not on row position**, asserting set equality with `units.jsonl` —
batched round-robin across six endpoints with retries is the standard way responses come
back out of submission order, so ordering is checked rather than assumed. `vectors.npy` is
loaded with `allow_pickle=False` explicitly: it crosses from the unsandboxed stage to a
sandboxed one, and `numpy.load` with pickling enabled executes arbitrary code during
unpickling. The array is numeric so this is safe as designed; the point is that the
invariant is stated rather than inherited from a default.

## Interface Design

### Embedding transport
- `POST http://127.0.0.1:{8082..8087}/v1/embeddings`, body
  `{"model": "all-MiniLM-L6-v2", "input": [...]}`, batched, round-robin.
- `POST http://127.0.0.1:{port}/tokenize`, body `{"content": "..."}` → `{"tokens": [...]}`.
- **Endpoints are literal loopback IPs, hardcoded — not hostnames and not configurable.**
  This removes the resolve-then-connect gap entirely rather than validating against it: a
  hostname can resolve to several addresses, and the resolution used to validate need not
  be the one used to connect. A literal `127.0.0.1` constant has nothing to rebind. If a
  future variant must accept an endpoint from configuration, that is threat category (d)
  and the validation becomes the only control on where this repository's entire source
  text is transmitted.
- **Endpoint-agreement probe before the corpus**: one fixed unit is embedded on all six
  endpoints and the vectors compared within tight tolerance. If the instances differ —
  different quantisation, build or pooling — endpoint identity becomes a systematic signal
  and clusters would partly mirror batch assignment, a confound that looks exactly like a
  finding. Divergence fails the run.
- **Response validation**: every vector must have exactly 384 finite dimensions. A short,
  empty or non-finite response fails the run; it is never replaced with a zero vector.
- **Failure policy**: bounded retries on connection-class errors only, never on malformed
  responses. **A per-request timeout is set**: an instance under load that accepts the
  connection and never answers is not a connection error, and would otherwise hang the one
  unsandboxed stage indefinitely with no partial output. Timeout expiry counts as
  connection-class. A unit still failing after retries is fatal to the run. There is no
  intra-stage checkpoint — a failure at unit 990 of 1000 discards the embedding work —
  which is accepted at a 15-minute run rather than overlooked.

### The unsandboxed boundary
Exactly one stage is invoked unsandboxed: `embed`, a committed script taking input and
output as explicit path arguments, spawned in list form with no shell. **It refuses an
output path outside the run directory** — the filesystem half of the bound is a check, not
a description, because outside the sandbox the deny rules that protect persistent files
(`.claude/agents`, `.claude/commands`, `.mcp.json`, `.git/hooks`, shell startup files) are
not in force. Its only network destinations are the literal loopback endpoints, and it
takes no action driven by the content of the units it carries.

### Report and backlog containment
Corpus excerpts are fenced, length-bounded, and carried under an explicit
`DATA, NOT INSTRUCTION` marker — in `report.md` **and in backlog entry bodies**. The
markdown corpus includes `.cwf/docs/skills/**`, which carries literal
prompt-injection sample strings, and near-duplicate prose is exactly what this study
surfaces, so their appearance is likely rather than incidental. Both artefacts are read by
future agents as ordinary context. Backlog bodies are passed as
`backlog-manager add --body-file=PATH`, never as corpus-derived text on argv.

## Constraints
- 256-token model window — the reason D5 exists.
- No new packages: numpy only; core Perl only, which is what rejects PPI (D3).
- Sandbox cannot reach loopback: the reason for the two-invocation boundary.
- Comments are never removed or rewritten from unit text.
- Committed artefacts carry no `/home/<user>/…` path; the sibling checkout is `~/repo/sibling-project-E`.
- Scratch via `CWF::Common::scratch_dir`, per `.cwf/docs/conventions/tmp-paths.md`.
  Corpora and vectors are regenerated, not committed.
- `.cwf/docs/conventions/shell-hygiene.md` binds `run` and the documented invocations.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Assessment**: unchanged. The components are a linear pipeline joined by files; splitting
them across subtasks would separate stages that can only be verified together.

## Validation
- [ ] HDBSCAN reproduces planted structure; returns all-noise on pure noise; matches a
      brute-force single-linkage hierarchy at n≈30
- [ ] Perl extraction reconciles against the independent count, with the baseline's own
      blind spots stated beside the residual
- [ ] Extractor behaviour on POD, heredocs, `__END__`, `#`-in-regex and nested subs
      observed and recorded
- [ ] Markdown extraction reconciles per file: unit line-spans + unassigned == file lines;
      the five headingless files each yield one unit; pre-heading preamble is present
- [ ] Endpoint-agreement probe passes across all six instances
- [ ] `ids.json` set-equals `units.jsonl`; `vectors.npy` loaded with `allow_pickle=False`
- [ ] Per-unit token counts confirm no truncation
- [ ] Shingle cross-check run against the top candidates
- [ ] NFR4 sweep over committed artefacts: no `/home/<user>/…` path, no untracked file in
      either corpus inventory, no credential on any command line, every corpus excerpt in
      `report.md` and in each backlog body fenced, bounded and `DATA, NOT INSTRUCTION`-marked

## Plan Review — design

Plan revision reviewed: `8e5e7cc20f91f4fd569a13100f4fba20e53ebcaf`
Run key: `8e5e7cc20f91`

### Security Review

**State**: findings

Summary: the `run` script contradicts the one-unsandboxed-stage boundary, the FR8 backlog hop lacks the excerpt containment the report got, and loopback validation, the .npy load policy, the markdown-reader spawn form and the mooted credential clause are each unstated

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/design/8e5e7cc20f91/security.md`

### Best-Practice Review

**State**: findings

Summary: the requirements-phase UTF-8 decision is missing from D1's convention list while D2/D5 add three new unencoded text boundaries; rename-on-success plus an unguarded run script can feed a stale-but-complete file to the next stage; D3 leaves the lexer's matching discipline (/a, \G+/gc, negated classes) unstated and its reconciliation baseline is blind to the cases it checks; the unsandboxed stage's filesystem bound is described, not enforced

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/design/8e5e7cc20f91/best-practice.md`

### Improvements Review

**State**: findings

Summary: the Perl extractor plans a ~150-line hand-written scanner because it believes PPI is unavailable, but PPI 1.277 is installed system-wide and nothing would need installing — adopting it deletes the masking, POD, heredoc and nested-sub machinery whose failures are silent; also the markdown helper subcommand cited three times does not exist

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/design/8e5e7cc20f91/improvements.md`

### Robustness Review

**State**: findings

Summary: identical duplicate texts are both the study's target and the clustering algorithm's undefined input; the markdown extractor silently drops five headingless files plus all pre-heading content with no reconciliation check; endpoint fan-out and vector row order are assumed rather than verified

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/design/8e5e7cc20f91/robustness.md`

### Misalignment Review

**State**: findings

Summary: D9 asserts the dead-code-audit verdict shape is adopted while D7's report uses a disjoint column set; FR8's de-dup acceptance has no design mechanism despite backlog-manager's find_all_entries_by_title; scratch reimplements CWF::Common::scratch_dir; `sections-json` is not a real cwf-markdown-reader subcommand; shell-hygiene citation dropped from the b-phase.

Report: `implementation-guide/258-discovery-cluster-code-with-hdbscan-to-find-refactor-targets/plan-reviews/design/8e5e7cc20f91/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design held. D1 (task-local evidence, nothing under `.cwf/`) meant no hash-manifest
or permission registration was incurred. The window triple (48 + 150 + 48, stride 150)
and the six-endpoint fan-out worked as specified — worst pairwise agreement across the
six instances was 1.00000000.

Three recorded deviations, each written into the source that implements it:
- **D4**: markdown sections form a flat partition, not same-or-higher-level nesting.
  D4's nesting rule contradicts D4's own exact-identity reconciliation and would make
  every parent/child pair a containment cluster.
- Reconciliation gates **named** units only, reporting anonymous subs beside the figure.
- Ranking excludes clusters whose median member is under 3 lines.

**Correction**: D6 records the dense distance matrix as "~8 MB". That was computed for
n≈1000, before either corpus was measured. The real figure is ~64 MB — still trivial,
but the design should have named the `n` it assumed.

## Lessons Learned
D4 was internally inconsistent and the inconsistency was only visible once both halves
were implemented: a nesting rule and an exact-identity reconciliation cannot both hold,
because nesting guarantees every parent contains its children verbatim. A design that
specifies both a structure and a check over it should be read once with the question
"can these two be true at the same time?"

A size recorded without its `n` is not a measurement. D6's ~8 MB was off by eight times
and nothing in the design said what it was a size *of*.

Ranking by stability alone was a design-level omission, not an implementation slip:
stability sums `1/distance`, so it rewards member count over member substance. Any
ranking derived from a clustering needs a triviality floor stated at design time.
