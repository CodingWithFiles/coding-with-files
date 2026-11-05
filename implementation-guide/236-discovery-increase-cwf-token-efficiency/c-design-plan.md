# Increase CwF token efficiency - Design
**Task**: 236 (discovery)

## Task Reference
- **Task ID**: internal-236
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/236-increase-cwf-token-efficiency
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Increase CwF token efficiency.

This is a discovery, so the artefact being designed is an **analysis pipeline** and the
evidence discipline around it. It produces findings, not a shipped feature.

## Revision note

This design has been revised once. The first revision built a **capture** stage: copy
~1.2G of session trees to a durable location, hash source against copy, detect torn
files, enforce read-only, and manage a disposal date. That apparatus existed to defend
against a perishability premise — that the transcripts would be retention-swept before
analysis could be repeated.

The premise was never verified, and V7 below falsifies it. The analysis store already
exists, already holds more history than the live tree, and is queryable. The capture, and
every control invented to manage the risk it created, is deleted rather than reduced.

**This retires requirements that `b-requirements-plan.md` still asserts** — see
"Requirement amendments" below. A design cannot retire a requirement by prose, so that
file must be revised through `/cwf-requirements-plan` before `d` is written.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Verified findings that shape this design

Established first-hand by measurement, not assumption. V1–V6 come from parsing the live
transcript tree; V7–V13 from querying sibling project E directly during this revision.

**V1 — Subagent traffic is separable in the transcripts, and the recorded method missed
it.** Subagents log to `<project>/<session-uuid>/subagents/agent-<id>.jsonl`, with
`agent-<id>.meta.json` carrying `agentType`, `description`, `spawnDepth`, and the parent
`toolUseId`. Session directories also hold `tool-results/toolu_*.txt`. This resolves the
FR6 reconciliation: `isSidechain` is indeed never true, but the inference drawn from that
— "subagents log as separate top-level sessions" — was wrong. Account-wide file counts:
**155** top-level transcripts against **3352** subagent transcripts. The stored memory has
been corrected.

**V2 — Consequence for the prior diagnosis.** The Jun–Jul 2026 run globbed `*/*.jsonl`
only, so its "per-request metrics stayed flat" conclusion covers main-loop requests alone.
It must be re-derived, not cited.

**V3 — One JSONL line per content block, not per request.** Each line repeats the message
`usage`. A per-line sum overstates figures by roughly 2.1–2.6×, and non-uniformly —
tool-heavy turns inflate most, which are exactly the turns FR2 is hunting. *Binding only
on the C1a cross-check path; V8 shows sibling project E has already solved this.*

**V4 — The correct collapse is LAST-wins, and main and subagent transcripts differ.**
Within a request group:

| corpus | request groups | groups whose usage varies | first-wins output | last-wins output |
|---|---|---|---|---|
| main (this project) | 5002 | 9 (0.2%) | 4,624,392 | 4,634,561 |
| subagents (this project) | 3537 | 2535 (72%) | 131,948 | 2,290,701 |

Main-loop lines repeat an effectively final usage block, so any collapse rule works there.
**Subagent lines record cumulative usage as the response builds**, so first-wins discards
94% of subagent output tokens — a 17× error concentrated precisely in the traffic V1
showed was already being missed entirely. **Adopt last-wins; never first-wins.**

Account-wide: main-loop 39,850 groups, 46 varying, first-wins 37,423,956 against last-wins
37,471,558; subagents 22,914 groups, 16,702 varying, first-wins 1,894,871 against last-wins
**15,402,795**. Note **max-wins gives 37,471,561 on main — three tokens more than
last-wins**, so in a small number of groups reported usage *regresses* on the final line.
Immaterial to any conclusion, but it falsifies the assumption that the progression is
monotonic, and is why C1a counts regressions rather than silently taking a value.

**V5 — The prior analysis scripts are gone.** They lived in session scratch, which did not
survive. This settles the task plan's "reusable helper vs one-off" open decision: there is
nothing to reuse. It also voids FR6's instruction to start from those scripts by name.

**V6 — Live transcript corpus scale**: ~1.2G across ~30 project directories, retaining
roughly 29 days. A full parse exceeds 120s and must run in background.

**V7 — sibling project E already stores per-request usage, over a far longer window than the live
tree.** This is the finding that restructured the design. `memories` carries
`input_tokens`, `output_tokens`, `cache_read_input_tokens`,
`cache_creation_input_tokens`, `cache_creation_ephemeral_5m_input_tokens`,
`cache_creation_ephemeral_1h_input_tokens`, `llm_model`, `llm_effort`, `session_id`,
`agent_id`, `project_id`, and both prompt and response timestamps. A single
`memory_cost_estimate` view exists.

Coverage for this user: **628,396 rows spanning 2025-07-23 → 2026-07-29**, of which
**98,142 carry usage**. Against the live tree's ~29 days, sibling project E holds **over twelve months**
— not a substitute for the capture, a superset of what the capture could ever have
preserved. FR1's durability requirement is already satisfied by an existing system.

**V8 — sibling project E's ingest already collapses per message.** 92,762 usage groups keyed on
(session, response timestamp, output tokens), with only **4,663** showing repeats across
10,043 rows — roughly 5%, and the grouping key is coarse enough that some of those are
genuinely distinct requests with coincidentally equal output. Nothing resembling the
2.1–2.6× per-block inflation of V3. One row per message, not per content block. The
98,142-versus-62,764 gap against the transcript request-group count is explained by
coverage — a year against a month — not double-counting.

**V9 — The main/subagent split is recoverable from sibling project E today, but only implicitly.**
`agent_id` discriminates:

| population | usage rows | output tokens |
|---|---|---|
| `agent_id IS NULL` — main loop | 53,825 | 81,101,436 |
| `agent_id IS NOT NULL` — subagent | 44,317 | 14,367,461 |

The subagent figure cross-checks against V4's independently derived transcript last-wins
total of 15,402,795 over a shorter window — different corpora, same order, consistent
direction. **Subagents are 45% of requests but 15% of output**: numerous and short.

No schema change is needed to obtain this split, which is why none is proposed. But the
discriminator is a NULL test plus two prefix exclusions (V10), not a column — implicit,
undocumented, and easy to get wrong. Making it explicit is a C6 candidate, not work here.

**V10 — sibling project E does *not* close the compaction blind spot; the stored memory was right.**
`agent_id` has three families: `acompact-*` (53,996 rows, 230 distinct),
`aprompt_suggestion-*` (634 rows), and hex subagent ids. **Both named families carry zero
usage rows.** Compaction is captured as text with no billing metadata, exactly as the
prior finding recorded — so "transcript analysis structurally cannot see compaction cost"
survives into the sibling project E path unchanged, and NFR5's floor treatment still applies.

Separately, **3,846 Haiku requests do carry usage**, at 137,968,780 in against 434,814 out
— a 317:1 read-to-write ratio matching the summarisation fingerprint — yet **none is an
`acompact` row**. What that traffic is remains unidentified. Recorded as an open question
for C2 rather than guessed at.

**V11 — CwF is not the burn.** Ranked by cache read across the six projects with
material usage, CwF places **fifth of six at roughly 12%**; the leader carries about 1.9×
CwF's volume. Project identities are held in the C1 allowlist (D3) rather than named here
— per the clearing criterion in D8, which binds this file too. Consistent with the prior
"10–22%, falling" finding, now resting on a year rather than a month. **FR2's framing must
survive this**: the largest available lever is cross-project concurrency, outside CwF.

**V12 — The corpus is overwhelmingly Opus 4.8.** 87,285 usage-bearing requests against
6,921 for Opus 5, 81 for Sonnet 5, 3,846 for Haiku 4.5. `llm_effort` is populated on only
13,801 rows. This bounds the FR4 scope addition: there is not yet enough Opus 5 history
for a well-powered "newer models are chattier" comparison, and effort cannot be controlled
for across most of the window.

**V13 — Cost figures describe a capped subscription, so efficiency buys headroom, not
money.** CwF runs on a **Claude Max 20× plan** — a flat monthly subscription with a weekly
cap and separately-purchased overage credits beyond it. Marginal token cost is therefore
**zero in money up to the cap**, and only above it does spend become monetary.
`memory_cost_estimate` values 2026-06-13 → 2026-07-29 at roughly **60× the plan's monthly
price**, because it applies list per-token rates to a plan that does not bill that way.
*(Absolute subscription and credit amounts are deliberately not recorded — they are
private financial data, nothing here depends on them, and D8's clearing criterion binds
this file. The plan tier is recorded because it is a public product tier and it is what
makes the reasoning reproducible for any reader on the same plan.)* **No currency figure
derived from that view describes this account's economics, at any scale.**

The consequences are structural, not cosmetic:
- The unit of "saving" is **cap headroom reclaimed**, not currency. Monetary value is
  *conditional* — realised only in periods that would otherwise have gone into overage. A
  20% saving in a week finishing at 60% of cap is worth nothing; the same saving in a week
  that would have overrun is worth the credits avoided. C5's candidate list must carry the
  saving in headroom and the monetary value as conditional on overage.
- The view reports cache operations at 82% of valued spend, which is what points this task
  at caching. That proportion is only sound if the pricing error is **uniform across token
  classes** — if the view misprices cache reads specifically, the 82% is distorted by the
  same defect. It is therefore recorded as **inferred, not measured** (NFR2), and C1 must
  either verify the view's per-class unit prices against a source retrieved in C4, or
  recompute proportions from raw token counts with independently sourced prices, before
  any decision leans on it.

**RESOLVED 2026-07-29** (was: is the constraint the weekly cap, the 5-hour window, or
neither?). The **weekly cap** binds, and headroom is scarce — two recent weeks, one
spending overage credits, one curtailing development for want of overhead.

Three consequences for this design:
- **The analysis unit is the ISO week (Mon-anchored).** The 5-hour window is not modelled;
  a candidate that smooths intra-day bursts is worthless unless it moves a weekly total.
- **C2 must surface the binding weeks specifically and characterise them**; C5 reports
  **both** binding-week and all-weeks figures per candidate (FR10).
- **Headroom pays on two margins, and the design must not collapse them.** *Defensive*, in
  binding weeks: averts overage and curtailed development. *Offensive*, in every week:
  freed capacity converts into work the owner would otherwise not take on — **conditional
  on same-week uptake, because weekly headroom does not roll over**. An earlier revision
  of this section ranked by binding weeks alone; that was wrong and would have discarded
  the larger share of the value.
- **The largest harm is unmeasurable here.** Curtailed development, and work never
  started, are both lost work; this pipeline counts tokens. Named as unmeasured, never
  omitted — and it is why "change nothing" is now an unlikely C5 outcome.

This also raises the prior expectation that the answer lies in **cross-project
concurrency** rather than in CwF behaviour: V11 puts CwF at ~12%, and the previous
diagnosis attributed a doubling to request volume across parallel projects while every
per-request metric stayed flat. If the binding weeks are the parallel ones, the lever is
scheduling, and C5 says so plainly.

## Requirement amendments

`b-requirements-plan.md` is marked Finished and still asserts requirements this design
cannot satisfy. Listed here so the divergence is explicit; the b- file is the authority
and must be revised before `d`.

| requirement | status under this design | reason |
|---|---|---|
| FR1 — preserve perishable evidence via durable 0700 capture, checksum manifest, disposal point | **Retired** | V7: sibling project E holds 12+ months against the tree's 29 days. The capture would have preserved strictly less. |
| FR1 — record the retention truncation boundary as censoring | **Retained, re-homed** | Still required, now against sibling project E's own boundaries: the 2025-07-23 start and any ingest gaps. |
| FR1 — characterise the window or declare it unrepresentative | **Retained, re-homed** | Still required. Without it every FR2 denominator generalises from an uncharacterised window. |
| FR1 — in-flight / torn-file handling | **Retained, re-homed** | Moves to C1a, which reads the *growing* live tree (D2a). |
| AC1, AC10 — "analysis ran against the captured copy" | **Reword** | Substitute the sibling project E instrument plus the C1a cross-check. |
| NFR4 — read-only "enforced by mechanism": the immutable copy | **Reword** | Mechanism becomes the database grant set plus `BEGIN READ ONLY` (Constraints), and read-only file access in C1a. |
| FR6 — start from the recorded method's scratch scripts, named | **Amend** | V5: those scripts do not exist. V2: the method itself globbed `*/*.jsonl` and predates last-wins, so its shape is reused and its results re-derived, never cited. |
| FR4 — test the "chattier models" premise and report either way | **Amend** | V12: 6,921 Opus 5 rows against 87,285 Opus 4.8 cannot support the comparison; "unmakeable with power stated" becomes a passing outcome. V13 adds per-class unit-price retrieval. |
| FR2 — session-inclusion rule | **Amend** | V11 + D3: the axis is projects, by literal allowlist; and reporting CwF as a minority contributor is a passing outcome. |
| NFR1 — compare this task's spend against projected saving | **Amend** | V13: both sides in cap headroom, conditional on FR9's open question. |
| Compaction backlog item "subsumed by FR3/FR6" | **Qualify** | V10: frequency is measurable, cost is not — in either instrument. |
| *(no requirement)* — the no-change prohibition the design cites 3× | **Promote to FR8** | It existed only as prose and carried no acceptance criterion. |
| *(no requirement)* — stop early if headroom is not scarce | **Add as FR9** | V11 + V13: the constraint may not bind at all. |

## Key Decisions

### D1 — Architecture: a deterministic pipeline with a narrow stochastic tail
- **Decision**: Deterministic stages (query/normalise → attribute → detect) feed two
  model-driven stages (research → synthesis). Every quantitative claim originates in the
  deterministic half; the model interprets and prioritises but never produces a number.
- **Rationale**: NFR3 requires re-runnable baselines, which a model reading transcripts
  cannot deliver. V3/V4/V8 demonstrate the point empirically — each was an arithmetic
  property invisible to reading and obvious to measurement.
- **Trade-offs**: detectors only find rule-expressible patterns. Blind spots are reported
  (D5, V10).

### D2 — Instrument: query sibling project E read-only; capture nothing
- **Decision**: The corpus is **sibling project E's `memories` table, queried in place**. No copy is
  made, no capture directory is created, no disposal date exists for a corpus.
- **Rationale**: V7. The requirement was that the *analysis* survive retention, not that
  the bytes be duplicated. Every control in the previous D2 — source-versus-copy hashing,
  torn-file detection, free-space pre-flight, completion sentinel, `chmod -R a-w`,
  disposal owner, and a sandbox-disabled write — existed only to manage a risk introduced
  by the copy itself.

- **Snapshot boundary**: C1 fixes and records a single upper-bound `response_timestamp`
  cutoff, and **every downstream stage filters on that same literal predicate**. The
  corpus grows throughout the run — this session writes to it — so without a pinned
  population, C1's counts and C2's roll-ups are taken against different data, and the
  "axis totals reconcile with remainder stated" check reports a remainder caused by
  arrivals rather than by attribution failure, which is precisely what it exists to
  detect. A long-lived `REPEATABLE READ` transaction would also pin the population but is
  **rejected**: holding a snapshot open across a multi-hour analysis blocks autovacuum
  from reclaiming dead tuples and impedes XID advancement on a store being actively
  written. A shared timestamp predicate achieves the same consistency with no open
  transaction.

- **Transaction discipline**: every query runs in its own short transaction with an
  explicit `statement_timeout`; no stage holds a session or transaction open across
  model-driven work (C4/C5).

- **Derived-output store**: derived records and aggregates only — a few MB, not the
  corpus. Written to `~/.cwf-analysis/236/`, created `mkdir -m 0700`, outside any git
  working tree so `git add -A` cannot reach it, with disposal assigned to the owner at
  handoff. These aggregates contain project identifiers, which D8 classes as private, so
  the mode and disposal point are required even at this size — the previous design's
  mistake was the 1.2G corpus copy, not the protections around it. Writing outside the
  sandbox allowlist requires a sandbox-disabled call, surfaced per-run.

- **Access**: peer-authenticated unix socket; no credential on any command line, no
  `PGPASSWORD`. Requires a sandbox-disabled call, surfaced per-run, not standing.

- **Degradation**: if sibling project E is unreachable or the sandbox-disabled call is declined, C1a's
  transcript path becomes primary over the ~29-day window, and **every downstream figure
  is re-labelled as covering a month rather than a year**. The run is narrowed explicitly,
  never silently.

- **Trade-offs**: the analysis depends on sibling project E's ingest being correct and complete. That
  dependency is checked rather than assumed — see D2a.
- **Rejected**: copying the live tree (V7 — smaller corpus, invented risk); in-repo
  storage (`git add -A` would commit conversation content); `/tmp`-class scratch per
  `tmp-paths.md` for the *durable* output (does not survive reboot, and NFR3 needs the
  baseline to outlive the session — task scratch still holds intermediates).

### D2a — The transcript parser survives, tightly scoped, as a cross-check
- **Decision**: The V4 last-wins transcript parser is retained as **independent
  verification of sibling project E's ingest** over the ~29-day overlap window.
- **Scope bound**: C1a produces **two scalar totals over the overlap window — main-loop
  and subagent output tokens — plus the residual against C1**. It is not a general parser:
  no per-session, per-project or per-model breakdowns, no reusable tooling. Without this
  bound stated, "independently implemented" reads as "build a second instrument", and C1a
  becomes the largest build item in a task whose thesis is that deterministic work should
  be small.
- **Rationale**: D2 makes sibling project E a single point of failure for every number. An independently
  implemented counter over a different source is the only thing that would catch a
  systematic ingest error — and V8's collapse property is exactly the class of error a
  self-consistent store reports cleanly while being wrong.
- **Independence**: C1a must not reuse C1's query or its collapse logic. A shared helper
  would reconcile with a shared error and pass.
- **Fixture, not a full suite**: C1a carries a hand-counted fixture of a few JSONL records
  with known last-wins totals, asserted before the full run — plus one record whose usage
  regresses, asserting the regression is counted rather than swallowed. This is the one
  place D6's no-tests trade actually bites: an unverified verifier reconciling against an
  unverified primary establishes nothing, and V4 records that first-wins produces a 17×
  error while still looking plausible.
- **Torn input**: C1a reads the *live, growing* tree, so truncated trailing records are
  certain, not hypothetical. It counts and skips unparseable **trailing** records per
  file, treats a **mid-file** parse failure as fatal, and reports files parsed, files
  skipped, and records dropped. An unreported partial parse biases the residual toward
  agreement.
- **Residual threshold**: agreement is expected within **one order of magnitude with
  consistent direction**, per-population. Breach **halts and is diagnosed** — it is not
  reported and passed over. Without a stated bound the cross-check can be satisfied by
  narrating any number.

### D3 — Attribution unit: the sibling project E row, rolled up along several axes
- **Decision**: The atomic record is one **usage-bearing `memories` row** (V8: one per
  message). Roll-ups run along independent axes — project, model, effort,
  main-versus-subagent, session, and workflow phase where joinable — reported
  **separately, never summed across axes**. An explicit `unattributed` bucket carries every
  row no axis claims.
- **Main-versus-subagent**, per V9: `agent_id IS NULL` ⇒ main loop; `agent_id` matching
  `acompact%` or `aprompt_suggestion%` ⇒ auxiliary traffic, which carries no usage
  regardless; anything else ⇒ subagent. Written down here because it is implicit in the
  schema and would otherwise be re-derived, wrongly, by anyone repeating the analysis.
- **CwF-versus-other — by literal allowlist, never by dereference.** Classification uses a
  **hand-written allowlist of the project ids V11 enumerates, compared as strings**. The
  earlier formulation (`project_id` → repo path → repo contains `.cwf/`) is **rejected on
  two independent grounds**: it dereferences an untrusted corpus value into a filesystem
  probe, contradicting D8; and dashification is **not invertible** — `-home-x-repo-a-b`
  may be `/home/x/repo/a-b` or `/home/x/repo/a/b`, so inversion requires guessing. Where
  the corpus must be matched against repositories not in the allowlist, run the transform
  **forward**: enumerate candidate repo roots, dashify each, and prefix-match against
  `project_id`. Prefix rather than equality is required regardless, because per-task
  sub-project ids appear in the data (an `implementation-guide-<num>-...` suffix).
  - The `tmp-paths.md` citation is **withdrawn as a misattribution**: that convention
    documents CwF's *scratch* naming (a `cwf` prefix abutting the leading dash, via
    `CWF::Common::scratch_parent`), a different producer from the harness's
    `~/.claude/projects/` form. `tmp-paths.md` itself records that a third CwF surface uses
    a different dashify rule again.
- **Quarantine**: this session's own id is excluded from the attribution population and
  reported separately (NFR1/AC8). The session id is obtained from the harness-provided
  session path, not inferred from the corpus.
- **Trade-offs**: several tables rather than one headline number. Correct and less
  quotable.

### D4 — Workflow-phase attribution: cheapest join first, measured before adding more
- **Decision**: Derive phase from the **`project_id` sub-project suffix first** — D3
  establishes that per-task ids appear directly in the data, so this is a single-column
  string operation needing no git traversal. **Measure its coverage.** Add a second join
  surface only if coverage is inadequate, and record the coverage figure that triggered
  the addition.
- **Second surface, if needed**: the `-checkpoints` branch suffix plus the fixed
  commit-subject grammar written by `.cwf/scripts/command-helpers/cwf-checkpoint-commit`
  (`Task <num>: Complete <phase> phase`). **Not** `checkpoints-branch-manager`, which
  wraps `git branch`/`git log`, has no phase awareness, and emits nothing joinable.
- **Third surface, if needed**: `CWF::TaskPath::resolve_branch` and `parse_dirname` (both
  in `@EXPORT_OK`) for the branch and `implementation-guide/` directory conventions.
  **Not** `task-context-inference`, which resolves the *current* task from cwd, HEAD and
  mtime recency — a live-context resolver whose recency signals are meaningless applied
  retrospectively.
- **Known bound**: per-phase checkpoint commits exist only in this repository, a
  consequence of the archaeological-main methodology. With V11 putting CwF at ~12% of
  spend, phase attribution covers a minority of a minority by construction. That asymmetry
  is a reportable finding, not a defect — and it is the reason coverage is measured before
  more join surfaces are built.
- **Constraint**: `project_id` is used only in string comparison against literals, never
  to construct a path. Any git join is restricted to **this repository's own** task record.

### D5 — Rediscovery: deterministic detector, with an optional precision estimate
- **Decision**: Primary signal is mechanical — the same path read by `Read`/`Grep`/`Glob`
  in more than one session, and repeated derivation of facts already recorded in a
  persisted surface. Framed against `.cwf/docs/conventions/session-hygiene.md`.
- **Source and its cost**: tool calls live in `content_blocks` (jsonb). `->`/`->>`
  extraction **cannot use a GIN index** (only `@>`, `?`, `@?`/`@@` can) and FR8 forbids
  creating one, so over ~628k rows this is a sequential scan plus per-row jsonb
  decomposition on a live server. Therefore: run `EXPLAIN (ANALYZE, BUFFERS)` before
  committing to the SQL path and fold the plan into the D6 decision, and **project the
  tool-call fields only** — never pull whole `content_blocks` values to the client.
- **Fidelity is verified, not assumed**: whether `content_blocks` preserves tool inputs
  faithfully for every tool is checked in C1 as a precondition of C3. If it fails, the
  detector falls back to the transcript path over the shorter window, and says so.
- **Path canonicalisation**: canonicalise to repo-relative before comparison, using
  `File::Spec->abs2rel($path, $git_root)` as `CWF::Validate::PerlConventions` already
  does. Tool arguments are not uniform — `Read`/`Edit`/`Write` carry `file_path`,
  `Grep`/`Glob` carry `pattern` plus `path`, and worktree runs give a different absolute
  prefix for the same file. Without this the detector silently under-counts.
  Un-canonicalisable paths are a counted class.
- **Censoring**: session-pair measures state their censoring and the affected fraction.
  sibling project E's twelve months reduces the problem against the 29-day tree but does not remove it —
  pairs straddling the 2025-07-23 start boundary are invisible, and the bias is worst for
  the longest-lived knowledge, which is exactly the knowledge whose rediscovery matters
  most (FR3).
- **Validation**: FR3 is satisfied by determinism alone. A hand-labelled sample is an
  **optional precision estimate**, first to cut if the task runs long. If run, it fixes *n*
  in advance and samples across both hits and non-hits — sampling only hits measures
  precision and leaves recall unmeasured, the direction the detector is already weak in.
- **Trade-offs**: under-counts conceptual rediscovery touching no file. A floor, not a
  total, consistent with NFR5.

### D6 — Tooling: SQL first, `psql` named, Perl only at the edges
- **Decision**: Roll-ups are expressed as **SQL against sibling project E** wherever SQL can express
  them *and the plan is acceptable* (D5). Perl appears only where SQL cannot reach — C1a's
  transcript cross-check, and `content_blocks` traversal if D5's fidelity check fails.
- **Rationale**: the task's own thesis applied to itself. Deterministic work belongs in
  software, and a database is software that already exists. Re-implementing aggregation in
  Perl over a database would be the duplication this discovery is chartered to find.
- **Client**: **`psql`**, invoked `-X` (ignore `~/.psqlrc`) and `-v ON_ERROR_STOP=1`, with
  query files under task scratch and results captured by **shell redirection, never `\o`**.
  Core-modules-only excludes `DBD::Pg`, so `psql` is the only option — which is why D8's
  invariant is stated in terms `psql` can actually uphold.
- **Location**: query files and Perl tooling in task scratch; *derived outputs* persist per
  D2. NFR3/AC9 need the queries and the aggregates, not a corpus copy.
- **Form** (Perl components): extensionless executables with a shebang, matching CwF's
  helpers. Full house preamble `use strict; use warnings; use utf8;` as all 36 existing
  helpers use. Core modules only. `PERL5OPT=-CDSLA` from the environment. `git ... -z` for
  paths.
- **Library reuse and its cost**: reusing `.cwf/lib/CWF/Common.pm` requires an **absolute**
  `use lib`, because every existing helper uses `$FindBin::Bin/../../lib` relative form
  which resolves to nothing from task scratch. That embeds an absolute home path in the
  tooling — the string class D8 bans from *artefacts*; tooling in 0700 scratch is not a
  committed artefact, so this is permitted, but it is an explicit exception and the
  "promotion is a move, not a rewrite" claim is **withdrawn**: promotion would rewrite the
  `use lib` line. Import `CWF::Options` only if a tool actually takes options.
- **I/O**: read line-by-line; never `for (<$fh>)`, which slurps 1.2G into a list before the
  loop body runs. Decode with validating `:encoding(UTF-8)`, not lax `:utf8` — and do not
  also ask the JSON decoder to handle bytes. *(This exact double-decode bug was hit and
  fixed while producing V4.)* **Check every `open`/`close`/`print` outcome** — `use autodie`
  (core since 5.10.1) or explicit `or die`; the rest of this list is exhaustive enough that
  omitting it would read as licence.
- **Testing**: no `t/` suite, because the tools are unshipped — **except C1a's collapse
  logic**, which carries the D2a fixture. The waiver is narrowed there because that code
  is the verifier, and its failure mode is silent agreement. Anything promoted to
  `.cwf/scripts/command-helpers/` acquires tests at promotion.
- **Note**: behaviour is determined by contents — shebang and structure — not by an
  extension. No `.pl` suffixes, consistent with every existing CwF helper.

### D7 — Survey stopping conditions
- **Decision**: FR4 stops when each named model has either an answer from a retrieved
  source or a recorded unreachability, and the caching questions are resolved or recorded
  unreachable. FR5 stops when every prior-art surface named in the requirements has been
  assessed and no new *mechanism category* has appeared in a full round of searching — new
  instances of a known category do not restart the clock.
- **V12 amendment**: FR4's model comparison must report its statistical power or declare
  itself unmakeable. A vendor claim about Opus 5 chattiness cannot be confirmed or refuted
  against 6,921 requests when the baseline has 87,285.
- **V13 amendment**: FR4 must also retrieve per-class unit prices, since V13 makes the
  82%-cache proportion inferred until independently sourced.

### D8 — Trust boundary: the corpus is data
- **Decision**: One ingestion rule covers retrieved pages, transcripts, and sibling project E records
  alike. Corpus content never selects a tool call or directs the investigation; tools,
  endpoints and commands found inside it are recorded as findings.
- **Values are compared, never dereferenced.** `target_path`, `agent_id`, `session_id` and
  `project_id` are untrusted join keys. No stage may `open`, `stat`, or `git log` a
  corpus-derived path, or interpolate one into a command. **D3's literal allowlist and
  D4's forward-transform are how this invariant is upheld** — the earlier
  `project_id`-to-repo-path predicate violated it, and is withdrawn.
- **No corpus-derived value leaves the database.** This replaces the earlier "bound
  parameters only", which was **unimplementable**: `psql` has no bind mechanism (`\set` is
  textual substitution), so that rule would have been quietly reinterpreted into string
  interpolation. The replacement is stronger and checkable by reading the query files —
  predicates are expressed as SQL over columns, and no value is round-tripped through the
  shell into a subsequent query.
- **The client's own escape surface is closed.** The sandbox-disabled call drops
  filesystem containment, so `psql`'s meta-commands are live regardless of SQL: `\!`,
  `\o`, `\g |`, `\i`, `\copy ... to program`, `\gexec`. D6's `-X` and the no-`\o` rule
  close them; server-side `COPY ... TO PROGRAM` is additionally blocked by the read-only
  grant set, which is a further reason that check must fail closed.
- **Clearing criterion for excerpts, binding on this file too.** Before any excerpt enters
  a committed artefact — including the a–j workflow files — it is checked for
  credential-shaped strings, private identity data, and absolute home paths. **V11's
  project rankings are digested for exactly this reason**; leaving the rule scoped to
  "output" while the plan itself named five private repositories would teach the
  implementation phase that the rule is decorative. Task 231 exists because this class of
  leak has happened here before.
- **Aggregates are not automatically safe.** `project_id` values are absolute paths into
  unrelated private repositories. A rediscovery table is a natural leak channel. Committed
  output carries allowlist-mapped labels or digests only.
- **C3 emits structure, not prose.** Candidate instances are `ToolCallRecord` values only
  — tool name from a fixed set, canonicalised repo-relative path, counts, timestamps — and
  never a free-text excerpt, so "the model reads aggregates, not raw conversation" is true
  as stated where C5 consumes them.

## System Design

### Component Overview
- **C1 Query and normalise** — read-only SQL against sibling project E: fixes the snapshot cutoff,
  establishes coverage and the usage-bearing population, resolves the D3 predicates,
  verifies `content_blocks` fidelity, records sibling project E's censoring boundaries, and counts every
  unresolvable row by reason. Deterministic. Runs first. *(The previous C1/C2 split was
  two contracts over the same table with no intervening input — the D3 predicates are the
  population definition.)*
- **C1a Cross-check** — the D2a transcript parser: two scalar totals over the overlap
  window plus the residual, fixture-asserted, torn-input aware. Independent of C2–C4.
- **C2 Attribute** — rolls records up along the D3 axes, emitting `unattributed`. Carries
  V10's unexplained Haiku population as a named open question. Deterministic.
- **C3 Detect** — computes the rediscovery signal per D5 and emits `ToolCallRecord`
  candidates. Deterministic.
- **C4 Research** — FR4/FR5 retrieval bounded by D7 and D8, sources recorded per claim.
- **C5 Synthesise and hand off** — reads C2/C3 aggregates plus C4 findings; reconciles
  against the manually-read `/usage` figure and states the gap; produces the prioritised
  candidate list **in cap headroom, with monetary value conditional on overage** (V13);
  reconciles with backlog items R11/R12/R13; records elected recommendations as backlog
  entries or follow-on tasks; assigns derived-store disposal to the owner.

`/usage` reconciliation sits in C5, not C2: it is a human-transcribed machine-local number
no script can ingest, and putting it inside the deterministic half would blur D1's split.
Handoff is likewise an owner action through `/cwf-backlog-manager`, not a pipeline stage.

**Named C5 handoff candidates already identified** (recorded so they are not rediscovered,
and explicitly *not* actioned under FR8):
- Make sibling project E's main-versus-subagent distinction **explicit** rather than the implicit
  predicate of V9/D3. Small change, removes a standing correctness trap.
- Investigate the V10 Haiku population — 3,846 usage-bearing requests at 317:1, not
  compaction, currently unattributed to any known caller.
- Record usage for `acompact` traffic if the harness exposes it, closing the V10 blind
  spot both instruments share.

### Data Flow
1. sibling project E → **C1** → snapshot cutoff, coverage, censoring, resolved predicates, unresolvable
   counts
2. Live transcripts → **C1a** → two overlap-window totals + residual against C1
3. C1 → **C2** → attribution tables + unattributed
4. C1 → **C3** → rediscovery baseline + `ToolCallRecord` candidates
5. Web and prior-art surfaces → **C4** → sourced findings, incl. per-class unit prices
6. C2 + C3 + C4 → **C5** → `/usage` reconciliation, prioritised candidates, handoff

C2 and C3 both consume C1 and are independent of each other; C1a and C4 are independent of
everything and may proceed in parallel.

### Interface Design

No component materialises a struct mirroring the `memories` schema — D6 commits to SQL
first, so a restated column list would only drift. What matters, and what is not in the
schema, are the two derivations:

- **`agent_class`** ∈ {main, subagent, auxiliary} — derived by the D3 predicate over
  `agent_id`. Not a column; the single most error-prone value in the analysis.
- **`cwf_project`** boolean — derived by the D3 literal allowlist over `project_id`, prefix
  match. Not a column.

Columns consumed: `uuid`, `session_id`, `project_id`, `agent_id`, `llm_model`,
`llm_effort`, `prompt_timestamp`, `response_timestamp`, `input_tokens`, `output_tokens`,
`cache_read_input_tokens`, `cache_creation_input_tokens`,
`cache_creation_ephemeral_1h_input_tokens`, `cache_creation_ephemeral_5m_input_tokens`.
Both cache TTLs can be non-zero; `output_tokens` includes thinking tokens; `llm_effort` is
populated on only 13,801 rows (V12).

`ToolCallRecord` is a genuine derived shape, emitted by C3 and consumed by C5:

```
ToolCallRecord {
  uuid          string
  session_id    string
  agent_class   enum      # main | subagent | auxiliary
  tool_name     string    # from a fixed set
  target_path   string?   # canonicalised repo-relative per D5
  canonicalised bool      # false ⇒ counted as un-canonicalisable
  timestamp     timestamptz
}
```

sibling project E carries **no `request_id`**, so V4's collapse identity has no analogue in the sibling project E
path. Acceptable because V8 shows the ingest has already collapsed — and it is the precise
reason C1a exists, since the sibling project E path cannot verify its own collapse from within.

## Constraints
- **Database access is read-only by two independent mechanisms.** (a) A role that is
  `NOSUPERUSER`, holds **no role memberships**, and holds only `CONNECT`, `USAGE ON SCHEMA`
  and `SELECT` — stated as a positive grant set because the negative form ("no write
  privilege") misses write access arriving via role membership or default privileges.
  (b) Every session opens `BEGIN READ ONLY`, which the server enforces regardless of
  grants. C1 pre-flight **aborts** — not warns — unless
  `has_table_privilege` reports INSERT/UPDATE/DELETE/TRUNCATE all false.
- **Role provisioning may itself be work.** If no such role exists, creating one is DDL
  against sibling project E and contradicts "no change to sibling project E". Resolve at C1 pre-flight: name the role
  and cite the evidence, or scope provisioning as deliberate work. The `BEGIN READ ONLY`
  mechanism holds in the interim and must be labelled as the weaker single control while
  it is the only one. A `CONNECTION LIMIT` of 2–5 is a cheap additional guard given C1a
  runs in background.
- **Temp tables are a decision, not an assumption.** C1's resolved set feeds both C2 and
  C3; the conventional structure is a temp table, which needs CREATE on the temp schema
  that the read-only grant set excludes. Default: **persist C1's resolved set client-side**
  into the derived store per D2, and have C2/C3 read from there. If temp tables are
  preferred instead, the grant-set invariant above must say so explicitly.
- No changes under `.cwf/`; no configuration or allowlist changes (FR8). Reading
  `.cwf/lib` modules is not a change under `.cwf/`. **No change to sibling project E** — V9 shows none is
  needed for the analysis; improvements are C5 handoff candidates.
- Full transcript parse exceeds 120s — C1a runs in background, streaming, bounded memory.
  It opens the tree with three-arg `open my $fh, '<', $path` only; the finished tooling
  contains **no write-mode open, `unlink`, `rename`, `chmod`, or `>`/`>>` redirection
  targeting a `~/.claude/projects` path**. This is the read-only mechanism NFR4 requires
  now that the immutable copy is gone — locality alone is not read-onlyness.
- Network fetching is allowlist-bound; unreachable sources are recorded, not routed around.
- `/usage` is machine-local and excludes unlogged auxiliary calls; reconciliation states a
  gap rather than balancing to zero. V10 confirms both instruments share this blind spot.
- No currency figure derived from `memory_cost_estimate` may be presented as money (V13).

## Decomposition Check
- [x] **Time**: >1 week? — *Borderline. Reduced by this revision — the capture stage and
      its integrity apparatus are gone, C1/C2 merged, C1a bounded to two scalars.*
- [ ] **People**: >2 people? — *No.*
- [x] **Complexity**: 3+ distinct concerns? — *Yes; C2, C3, C4.*
- [ ] **Risk**: isolation needed? — *No; findings only, owner-reviewed before action.*
- [x] **Independence**: separable? — *Yes; C2, C3 and C4 are mutually independent once C1
      has run.*

**Three signals; recommendation unchanged** — one discovery whose output is decomposition.
C1 remains shared infrastructure every strand depends on, so splitting would either
duplicate it or create a blocking dependency between subtasks. Remains an owner decision.

## Validation
- [ ] C1 pre-flight: grant set verified and `BEGIN READ ONLY` in force; run aborts if
      write privilege is present
- [ ] Snapshot cutoff fixed by C1 and applied verbatim by every downstream stage
- [ ] sibling project E coverage gaps and the 2025-07-23 start boundary recorded as censoring; the
      window characterised against known usage variation or declared unrepresentative
- [ ] D3 predicates (`agent_class`, `cwf_project`, quarantine) stated explicitly with
      their derivation recorded per NFR3
- [ ] `content_blocks` fidelity verified, and `EXPLAIN (ANALYZE, BUFFERS)` run, before C3
      relies on the SQL path; fallback recorded if either fails
- [ ] C1a fixture asserts last-wins and regression-counting before the full run
- [ ] C1a reports files parsed / skipped / records dropped; mid-file parse failure is fatal
- [ ] C1a residual stated with direction and magnitude, **halting on breach** of the
      one-order-of-magnitude bound — not reported and passed over
- [ ] C1a independently implemented; shares no query or collapse logic with C1
- [ ] Unresolvable rows counted by reason, with a stated threshold above which the run is
      failed rather than reported
- [ ] C2 axis totals reconcile to the pinned population with the remainder stated
- [ ] The V10 Haiku population identified or carried forward as a named open question
- [ ] D5 censoring stated with the affected fraction
- [ ] No component other than C1a references a `~/.claude/projects` path, and C1a's
      tooling contains no write-mode file operation against one
- [ ] No corpus-derived value appears in query text or is round-tripped through the shell;
      `psql` invoked `-X -v ON_ERROR_STOP=1` with no `\o`
- [ ] Every C4 claim carries a source retrieved this task; FR4 reports statistical power
      or declares the comparison unmakeable (V12), and sources per-class unit prices (V13)
- [ ] Every C5 candidate carries headroom saved, conditional monetary value, recurring
      cost, risk, confidence, evidence, and its confirming measurement
- [ ] Committed artefacts — including these workflow files — contain no raw absolute
      paths, private project names, credentials, private identity data, or absolute cost
      figures presented as money
- [ ] Derived store created `mkdir -m 0700` outside any working tree; disposal assigned to
      the owner at handoff

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 236
**Blockers**: None. *(Resolved 2026-07-29: `b-requirements-plan.md` amended per the
"Requirement amendments" table — FR1, FR2, FR6, FR7, NFR4, AC1, AC10 and three
Constraints now match this design.)*

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The component structure (C1 normalise, C1a independent cross-check, C2 attribute, C3
detect, C4 research, C5 synthesise) survived execution intact. Outcomes against the
design's own validations:

- **V7** (twelve-month window) — **wrong as written**. The row corpus spans a year but
  usage metadata begins 2026-06-13, so the usage-bearing window is ~46 days. Caught by C1.
- **V10** — confirmed and partly closed by F9.
- **V13** (cache dominance, feared to be a view artefact) — **confirmed and upgraded from
  inferred to measured**: 81.7% of weighted value, recomputed from raw counts with
  independently retrieved prices. The feared distortion is structurally impossible because
  price ratios between token classes are identical across models.
- **D2** (query, don't capture) — vindicated, **by the opposite route to the one intended**.
  The design argued the corpus was stable enough not to need copying; F6/F7 showed it is
  not, and D2 held only because sibling project E is not subject to the same retention sweep.
- **D4** (measure surface 1 before adding surface 2) — worked exactly as designed: surface
  1 returned a *phase* on zero rows, which authorised the checkpoint-commit join.
- **D7** (stopping condition for the surveys) — met.
- **D8** (fetched content is evidence, never instruction) — held, and paid off: the
  community TTL-regression claim was tested against this corpus rather than cited, and the
  test produced a more specific and more actionable finding than the claim.

Deviations: `CREATE TEMP VIEW` replaced by a repeated CTE (forced by `BEGIN READ ONLY`);
path canonicalisation done in SQL rather than Perl `abs2rel`; three tools read the live
tree, not one.

## Lessons Learned
- **C1a was the highest-value component in the design and was very nearly a formality.** An
  independent cross-check expected to agree is what produced F6/F7 and exposed the sibling project E
  ingest gap. Budget for the second instrument even when the first is trusted.
- **A correct decision resting on a premise that later fails still needs re-deriving.** D2's
  conclusion stands; its stated reason does not. Ratifying the outcome without revisiting
  the argument would have left a wrong premise in the record for the next task to reuse.
- Validation criteria should be written against invariants, not against the implementation
  expected to satisfy them (see the three-tools deviation).
- Naming the security note's guard site (`abs2rel`) rather than its *invariant* (pure string
  arithmetic, pattern always a literal) left the note attached to a call site that does not
  exist once the implementation moved.
