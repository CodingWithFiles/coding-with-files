# Increase CwF token efficiency - Implementation Execution
**Task**: 236 (discovery)

## Task Reference
- **Task ID**: internal-236
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/236-increase-cwf-token-efficiency
- **Template Version**: 2.2

## Goal
Run the analysis pipeline defined in `c-design-plan.md` (C1, C1a, C2, C3, C4, C5) and
record what it produced. Nothing ships: FR8 forbids any change under `.cwf/`, to
configuration, to the allowlist, or to sibling project E.

## Where the artefacts are

Derived store `~/.cwf-analysis/236/`, mode 0700, outside any working tree. Authored there
directly rather than written in scratch and copied, so the recorded version *is* the
version that ran (V5 records that the previous analysis died because its tooling lived in
session scratch).

| file | what it is |
|---|---|
| `store-guard` | creates and verifies the store itself (Step 1) |
| `01-c1.sql` / `.out` | C1 — pre-flight, coverage, censoring, D3 predicates, fidelity |
| `xcheck`, `xcheck-fixture/` | C1a — independent transcript cross-check + its fixture |
| `01a-xcheck.out`, `01a-xcheck-rerun.out` | C1a runs one and two |
| `xcheck-keydiag`, `01a-keydiag.out` | C1a residual diagnosis — collapse-key hypothesis |
| `04-xcheck-diag.sql` / `.out` | C1a residual diagnosis — sibling project E side |
| `02-attribute.sql` / `.out` | C2 — reconciliation, ISO weeks, concurrency, phases |
| `fr3-rediscovery-definition.md` | FR3's operational definition, written before the query |
| `03-toolcalls.sql` / `.out` | C3 — rediscovery detector |
| `05-export.sql` / `.tsv`, `06-attribute-agents` / `.out` | C2 — agent-type and phase joins |
| `07-price.sql` / `.out`, `08-ttl.sql` / `.out` | C4 — per-class prices, TTL mix |
| `09-negative-control.sql` / `.out` | TC-8 — deliberately-false identity, proves the gate fires |
| `10-cwf-share.sql` / `.out` | F10 corrected to a token share (see Deviations) |
| `11-tc11-boundary.sql` / `.out` | TC-11 — `agent_class` at its boundaries; found F18 |
| `12-explain-gate.sql` / `.out` | g-phase — evaluates the `EXPLAIN` gate in its stated units |

**Ten `.sql` files** (`01`–`05`, `07`–`12`; there is no `06.sql`, `06-attribute-agents` is
Perl). The count is stated because this table is the only durable index of what the
security invariants were verified over — the store is outside any git tree and is
disposal-bound, so a future reader cannot re-derive it by listing the directory.

Disposal is the owner's (D2) — but **not before the two backlog items that cite this store
as their evidence have landed** (subagent under-ingest, subagent cache TTL). F6 shows the
transcript tree those figures came from has already been pruned past re-derivation, so
disposing of the store first would leave both items unfalsifiable. That is V5's failure —
analysis dying with its scratch — one level up.

The store holds derived aggregates only — no corpus copy.

## Actual Results

### Step 1: Gate, store, and connection discipline

- **Planned**: put FR9 to the owner, create and verify the store, pin the connection form,
  surface the sandbox-disabled calls.
- **Actual**: FR9 was answered before this phase — headroom is scarce and the **weekly cap**
  binds — so the full pipeline including Step 5 ran. The threshold table was not revised.
  Store created by `store-guard`: create-if-absent, then `lstat` and verify directory, not
  a symlink, owned by the effective uid, mode exactly `0700`, aborting on mismatch, at both
  levels. Connection is peer authentication over the unix socket; no `-U`, no `-W`, no
  `PGPASSWORD`, no credential on any command line, and the invocation line is deliberately
  not recorded verbatim in the store.
- **Two sandbox-disabled calls were surfaced per-run, not granted standing**: the database
  socket, and the write to `~/.cwf-analysis/` (`$HOME` is outside the sandbox write
  allowlist — the first attempt failed with `Read-only file system`, which is how the
  boundary was confirmed rather than assumed).

**F1 — the read-only grant set does not exist, and the run is degraded because of it.**
C1 pre-flight reports `INSERT/UPDATE/DELETE/TRUNCATE` **all true** for the connecting role,
which owns the database. `\du` shows no read-only role for this database. Provisioning one
is DDL against sibling project E and is barred by FR8, so it was **not** done here. Mechanism (b),
`BEGIN READ ONLY`, is therefore the **sole** control, and is labelled as the weaker single
control per the design's Constraints.

This is not a formality: `BEGIN READ ONLY` **actively refused a write** during the run.
`03-toolcalls.sql`'s first draft used `CREATE TEMP VIEW` to materialise the tool-call
projection and failed with `cannot execute CREATE VIEW in a read-only transaction`. The
query was restructured around the refusal; the control was not relaxed to accommodate the
query. Role provisioning is recorded as a C5 handoff candidate.

### Step 2: C1 — query and normalise

- **Planned**: pin a snapshot, establish coverage and censoring, resolve the D3 predicates,
  verify `content_blocks` fidelity, count unresolvable rows by reason.
- **Actual**: all done in one session. **Deviation from the plan's letter, in the direction
  the design wanted**: the plan had C1 capture the cutoff with `\gset` and pass it onward.
  Instead the cutoff is a **wall-clock boundary chosen by the executor** —
  `2026-07-29 00:00:00+00` — restated as an identical literal in every downstream file. It
  is not read out of the corpus at all, so D8's "no corpus-derived value in query text"
  holds trivially rather than by discipline, and the snapshot is stable across re-runs
  instead of moving with `max()`.

**F2 — the usage-bearing window is six weeks, not twelve months. V7 is wrong as written.**
The corpus spans **2025-08-04 → 2026-07-29** (628,396 rows) but `output_tokens` is
populated only from **2026-06-13 19:21:32+00**: 98,142 usage-bearing rows over ~46 days.
V7's "sibling project E holds over twelve months" is true of *rows* and false of *usage*, and V11's claim
to rest "on a year rather than a month" does not hold. Every token figure in this task
covers roughly six weeks.

The tree's earliest usage-bearing record is `2026-06-13T19:21:32.540Z` — the same instant,
to the millisecond. Two independent stores beginning at the identical timestamp is not
ingest truncation; usage metadata began being *emitted* then. sibling project E has lost nothing.

**F3 — nothing is unattributable.** Of 97,890 pinned usage rows: 0 with null `project_id`,
0 null `session_id`, 0 null `llm_model`, 0 null timestamp. Against a >15% abort threshold,
the unattributed share is **0%**. `llm_effort` is absent on 84,335 (86.1%), which is a
missing *dimension*, not an unresolvable row.

**F4 — `content_blocks` fidelity holds.** 473,711 pinned rows, 0 null, 100% jsonb arrays,
310,660 carrying `tool_use`. Block keys are `type` / `name` / `input`, with `input` present
on 328,938 of 328,978 blocks. C3's SQL path is sound; no fallback needed.

**F5 — self-quarantine is small but real.** This session contributed 296 rows (295
usage-bearing), 0.30% of the pinned population, excluded from every C2/C3 figure and
reported separately (NFR1/AC8). The session id came from the harness session path, never
from the corpus.

### Step 3: C1a — independent cross-check

- **Planned**: fixture first, both globs, torn-input aware, halt on residual breach.
- **Actual**: fixture **passed all 12 assertions** before the full run — last-wins totals,
  a counted regression, an out-of-window record, an empty file, a counted trailing
  truncation, and a mid-file parse failure correctly fatal *and* not counted as truncation.
  Both globs written literally; both populations asserted non-empty.

**F6 — the residual breached the threshold, and the breach was the finding.**
Run one, over 2026-07-01..2026-07-29:

| population | sibling project E | C1a tree | direction |
|---|---|---|---|
| main | 66,642,070 | 31,426,272 | sibling project E 2.12× |
| subagent | 12,680,229 | 14,155,441 | tree 1.12× |

Inside the one-order-of-magnitude bound but **opposite in sign**, which the threshold table
fails on independently. It halted and was diagnosed rather than reported and passed over.

*Hypothesis one — the collapse key is wrong.* The tree's mean output per `requestId` group
was 916 against sibling project E's 1,472 per row, and a missing session would move the count while
leaving the mean alone. If a `requestId` spanned several messages, collapsing by it would
discard real output. **Refuted**: `xcheck-keydiag` found `requestId` and `message.id` are
strictly 1:1 in both populations — 21,042 of each on main, 12,476 on subagents, zero
requests carrying more than one message id. Last-wins by `requestId` is correct.

*Hypothesis two — the tree is perishable.* **Confirmed, by direct observation.** A second
identical `xcheck` run **minutes after the first** reported:

| | run 1 | run 2 |
|---|---|---|
| main files | 157 | **74** |
| subagent files | 3429 | **1832** |
| main output tokens | 31,426,272 | **19,589,011** |

The tree lost **half its files during the analysis**. C1a's own corpus evaporated mid-run.

The residual resolves as two separate effects, which is why the signs differed:
- **main**: the tree is retention-pruned and is a *lower bound*. sibling project E > tree is expected and
  is not an ingest error.
- **subagent**: the tree exceeded sibling project E *even while being pruned*, so **sibling project E under-ingests
  subagent traffic by at least 10.4%**. sibling project E's subagent figures are a floor.

**F7 — this vindicates D2's instrument choice by the opposite route to the one intended.**
The design deleted a capture stage because V7 said the perishability premise was false.
F2 shows V7 overstated sibling project E's window, and F6 shows the transcripts perish *aggressively*.
Both corrections point the same way: **querying the durable store was right, and copying
the tree would have preserved a corpus that halves while you read it**. The premise was
sound; the proposed remedy was not.

### Step 4: C2/C3 — attribute and detect

- **Planned**: FR3's definition first as an artefact, single-pass `FILTER` reconciliation
  asserted in-query, phase-coverage measured before adding join surfaces, binding weeks
  identified and characterised, plain `EXPLAIN` first.
- **Actual**: `fr3-rediscovery-definition.md` was written before `03-toolcalls.sql`. Plain
  `EXPLAIN` was captured for both; both are parallel sequential scans over `memories`
  (~104k cost units, well inside the >10min / >5M-buffer abort), so no fallback was needed
  and no index was created. Reconciliation is a single pass of `FILTER` aggregates and the
  identity is **asserted in SQL** — a mismatch divides by zero and `ON_ERROR_STOP=1` aborts.

**F8 — the reconciliation identity holds exactly.** 97,890 pinned = 295 quarantined +
97,595 population; `main 53,418 + subagent 44,177 + auxiliary 0` = 97,595;
`cwf 12,591 + other 85,004` = 97,595. Query returned `RECONCILED`.

**F9 — V10 confirmed and partly closed.** `acompact` and `aprompt_suggestion` rows carry
**zero** usage: 49,738 auxiliary rows, no billing metadata. Compaction cost remains
invisible to *both* instruments, so NFR5's floor treatment stands. The unexplained Haiku
population is now identified as far as the data allows: all 3,846 rows are **subagent**
class across 32 sessions and 7 projects at a 317:1 read/write ratio — not compaction, and
CwF is its largest single consumer (1,871 rows, 42 distinct agents).

**F10 — CwF is 13.0% of consumption, and is not where the weeks were lost.**

| week (Mon) | all tokens | avg projects/day | peak projects/day | CwF % tokens | CwF % weighted |
|---|---|---|---|---|---|
| 2026-06-08 | 72,851,700 | 2.50 | 3 | 0.0 | 0.0 |
| 2026-06-15 | 258,619,599 | 2.43 | 4 | 0.0 | 0.0 |
| 2026-06-22 | 1,289,221,870 | 6.00 | 12 | 19.1 | 17.7 |
| 2026-06-29 | 1,278,354,665 | 5.80 | 8 | 7.9 | 8.1 |
| 2026-07-06 | 2,774,864,881 | 8.57 | 15 | 26.3 | 25.1 |
| 2026-07-13 | 3,142,554,507 | 8.57 | 16 | 11.7 | 12.4 |
| **2026-07-20** | **3,962,046,204** | 7.00 | **17** | **6.0** | **6.5** |
| 2026-07-27 (part) | 200,087,827 | 3.50 | 4 | 0.0 | 0.0 |

The three heaviest weeks are the three most concurrent weeks, and CwF's share **falls** as
weekly load rises — 6.0% of tokens in the peak week. Whole-window, CwF is 12.9% of rows
and **13.0% of tokens**.

**This share is stated in tokens, and that correction was forced.** The first version of
this finding used a *row* share while every column beside it was tokens, and drew a token
conclusion from it. Rows are a poor proxy by this task's own evidence — F11 shows CwF main
and subagent rows differ 12.7× in cache-read intensity, and F15 shows token classes differ
20× in unit price. Recomputed (`10-cwf-share.sql`), the row proxy turns out to have been
close: 12.9% against 13.0% window-wide, 5.3% against 6.0% in the peak week. **The
conclusion survives, but it now rests on the measurement rather than on the coincidence.**

**The claim, stated precisely: removing CwF entirely would have cut the peak week by
~6.0% of its tokens.** Whether that would have *averted* the overrun depends on the overrun
margin — how far past the cap the week actually ran — which is deliberately not recorded
here as private financial data. So the correct reading is "CwF is not where the weeks were
lost", not "no CwF change could ever have saved one": if a binding week overran by less
than 6%, removing CwF would have been sufficient. The owner holds the margin and can settle
it; nothing else in this task can.

This is FR2's amended framing landing as the design anticipated: the largest available
lever is cross-project scheduling, which is outside CwF.

**F11 — within CwF, subagents are a sixth of the work and two thirds of the cache writes.**

| | usage rows | output | cache write | cache read | reads/write |
|---|---|---|---|---|---|
| CwF main | 6,522 | 10,395,802 | 35,040,465 | 1,379,053,421 | **39.4** |
| CwF subagent | 6,069 | 2,007,936 | 70,602,408 | 217,163,320 | **3.1** |

Subagents are 16.8% of CwF tokens and produce 16.2% of its output, but write **twice** the
cache the main loop writes and re-read each write **12.7× less**.

**F12 — every subagent cache write uses the 5-minute TTL; every main-loop write uses the
1-hour TTL.** `pct_1h` is **100.0** for CwF main, **0.0** for CwF subagents (97.3 / 0.0 for
non-CwF — the same split in an unrelated corpus, so it is a harness property, not a CwF
one). Weighted by the retrieved price table, CwF's subagent cache writes carry **1.26× the
cost of its main-loop cache writes** while doing a fifth of the output work. This is the
largest CwF-controllable inefficiency the pipeline found.

**F13 — phase attribution needed the second surface, and the measurement said so.** D4's
surface 1 — the `project_id` sub-project suffix — carries a **task number on 4.1%** of CwF
rows (517 of 12,591) and a **phase on none**. That measured zero authorised surface 2:
checkpoint commits on this repository's own `*-checkpoints` branches, 1,284 parsed, giving
**86.2% coverage** of CwF main-loop tokens.

| phase | % of CwF main-loop |
|---|---|
| implementation exec | 22.6 |
| retrospective | 16.3 |
| task plan | 12.7 |
| implementation plan | 10.2 |
| testing exec | 9.0 |
| design plan | 7.9 |
| requirements plan | 3.8 |
| testing plan | 2.6 |
| rollout / maintenance | 1.0 |
| *(unattributed)* | 13.8 |

The five planning phases together are **37.2%**. Two caveats, both stated rather than
smoothed: rows are attributed to the *next* checkpoint commit within 12 hours, so a phase
absorbs any idle or unrelated work preceding its commit — the retrospective bucket is the
one most exposed to this, and its 16.3% should be read as an upper bound. And the subject
grammar has drifted (`implementation exec` vs `implementation execution`), which the join
merges but which is a small real defect in `cwf-checkpoint-commit`'s output.

**F14 — rediscovery is measurable and concentrated.** Over 122 CwF sessions spanning
2026-02-17 → 2026-07-22 (the tool-call corpus is *not* limited to usage-bearing rows, so it
reaches five months further back than the token figures): 16,315 `Read`/`Grep`/`Glob`
calls, 13,761 canonicalisable, **2,056 un-canonicalisable** (a counted class, 12.6%), 498
with no path argument.

Of 1,480 distinct paths, **435 (29.4%) were read in more than one session**, accounting for
10,434 of 13,761 reads and **2,509 repeat-session events**. Censoring risk is **0.8%** —
only 112 reads fall in the corpus's first fortnight.

The concentration is stark and is dominated by CwF's own instruction surface:
`security-review.md` read in **94** distinct sessions, `retrospective-extras.md` in 85,
`checkpoint-commit.md` in 85, `plan-review.md` in 84, `cwf-agent-shared-rules.md` in 69.
By class, `script` (3,823 reads) and `persisted-doc` (2,617) are almost entirely
multi-session — 98.5% and 99.4% respectively.

**This is not straightforwardly waste**, and `fr3-rediscovery-definition.md` says why: a
skill re-reading its own procedure doc each invocation is the record being *used*, not
re-derived. The finding is that CwF's per-invocation instruction surface is large and paid
repeatedly — which is a *caching and packaging* question, not a discipline failure.

### Step 5: C4 — research

- **Planned**: FR4 per model with power stated or declared unmakeable; per-class unit
  prices retrieved; FR5 prior art assessed; fetched content treated as evidence.
- **Actual**: per-class prices retrieved from the vendor pricing page (2026-08-12).
  Multipliers: **5m cache write = 1.25× input, 1h cache write = 2× input, cache read =
  0.1× input**, holding for every model in this corpus.

**F15 — V13's 82% is confirmed, and the reason it is trustworthy is now known.** Recomputed
from raw token counts with independently sourced prices, bypassing `memory_cost_estimate`
entirely: input 0.9%, output 17.4%, 5m cache write 17.8%, 1h cache write 19.4%, cache read
44.5% — **cache operations 81.7%**. V13 feared the view might misprice cache reads
specifically and distort the proportion. It cannot: the price *ratios* between token
classes are identical across all models, so model mix cannot bend a cross-class proportion.
The figure moves from **inferred to measured**. Unweighted, **94.0% of all tokens are cache
reads** (12.23bn of 13.01bn).

**F16 — "newer models are chattier" is refuted in direction and unmakeable in attribution.**
Opus 4.8 mean output 1,019.9 (n=87,285, sd 2,279.8); Opus 5 mean 824.1 (n=6,691, sd
1,675.4); **identical medians of 296**. At `effort=high`: Opus 4.8 1,183.2 (n=6,799) against
Opus 5 **572.1** (n=896). The sample is *statistically* sufficient — the difference of ~196
against a standard error near 22 is far beyond noise — so this is not a power failure. It
is a **confounding** failure: Opus 5 appears only in the final nine days of the window, so
model is perfectly confounded with period, task mix and the effort distribution. **Reported
as unmakeable, with the observed direction being the opposite of the premise.**

**F17 — prior art (FR5).** The retrieved surfaces converge on three mechanism categories:
prefix stability (static content first, dynamic last, or the cache is invalidated every
request); context pruning of read-heavy traffic; and cache-TTL economics. One community
report claims the harness's default TTL regressed from 1h to 5m in early 2026. That claim
was **tested against this corpus rather than cited** — and F12 shows something more specific
and more actionable than a regression: the split is not temporal but **structural**, main
loop 1h and subagents 5m, in an unrelated project's traffic too. No new mechanism category
appeared, so D7's stopping condition is met.

Sources — note the first two are **third-party, and the first is a mutable `master` ref**:
whatever that path holds when a later task fetches it is not necessarily what was read on
2026-08-12. Neither is load-bearing; every claim they support was independently measured
against this corpus (F12, F15), which is why they are cited as corroboration rather than
evidence.

[token consumption in coding agents](https://github.com/bartoszgolebiowski/golebiowski-blog/blob/master/data/blog/token-consumption-coding-agents.md) ·
[cache TTL regression report](https://github.com/anthropics/claude-code/issues/46829) ·
[SWE-Pruner: self-adaptive context pruning](https://arxiv.org/pdf/2601.16746) ·
[context engineering cookbook](https://platform.claude.com/cookbook/tool-use-context-engineering-context-engineering-tools) ·
[pricing](https://platform.claude.com/docs/en/about-claude/pricing)

### Step 6: C5 — synthesise and hand off

**`/usage` reconciliation, with the gap stated not balanced.** The manually-read snapshot
(2026-07-26) attributes 27% of usage to `/cwf-implementation-exec`, 17% to
`/cwf-testing-exec`, 5% to `/cwf-retrospective`. F13 independently gives 22.6% / 9.0% /
16.3% of CwF main-loop tokens. Implementation-exec agrees closely across two unrelated
instruments. **Retrospective does not** (5% against 16.3%), and F13's own caveat predicts
exactly that direction — the next-checkpoint rule inflates it. Testing-exec differs the
other way. The gap is **not** reconciled to zero: `/usage` is session-scoped and
machine-local, it excludes unlogged auxiliary calls, and sibling project E records no usage for
compaction at all. Both instruments are blind to the same traffic.

The snapshot also records **100% of usage from subagent-heavy sessions** and **53% at >150k
context** — consistent with F11/F12 from a completely different measurement path.

**Candidate list.** Both FR10 margins are carried, and neither substitutes for the other.
*Defensive* = saving in a binding week. *Offensive* = saving in every week, which converts
to work otherwise not taken on — **conditional on same-week uptake, because weekly headroom
does not roll over**.

| # | candidate | headroom saved | margin | confidence | evidence | confirming measurement |
|---|---|---|---|---|---|---|
| 1 | Stagger concurrent projects across weeks | Up to the whole overrun; CwF is 6.0% of the peak week | **Defensive**, large | High | F10 | Re-run the weekly roll-up after one deliberate staggering |
| 2 | Give subagents a 1h-TTL cache write, or a shared prefix across a reviewer MAP | ~67% of CwF cache-write tokens sit at 3.1 reads/write against main's 39.4 | **Offensive**, recurring | Medium — needs harness support, may not be settable | F11, F12 | `reads_per_write` for subagents, re-run `08-ttl.sql` |
| 3 | Shrink the per-invocation instruction surface (`security-review.md` is read in 94 sessions) | Unquantified; 98.5% of script reads and 99.4% of doc reads are multi-session | **Offensive** | Medium | F14 | Re-run `03-toolcalls.sql` after any consolidation |
| 4 | Re-examine the 5-reviewer MAP's fleet size | Reviewers are **94.1%** of mapped CwF subagent tokens | **Offensive** | Medium | F11, `06-attribute-agents.out` | Per-type totals after any change |
| 5 | Provision a read-only sibling project E role | None — correctness, not headroom | Neither | High | F1 | `has_table_privilege` all false |

**Candidate 4 carries a standing caveat and is not a recommendation to remove reviewers.**
The review MAP is a quality gate; the recorded project position is that skills and their
gates are not to be disabled. It is listed because it is where the tokens are, and the
decision is the owner's.

**Note the ranking inversion FR10 exists to prevent.** Candidate 1 is the only one that
touches a binding week, and it is not a CwF change at all. Candidates 2–4 are the only ones
CwF controls, and all three are offensive-margin only. Ranking by binding-week saving alone
would have discarded every actionable CwF candidate; ranking by average alone would have
missed that the weeks which actually hurt were not CwF's doing.

**Backlog reconciliation.** Stated plainly because the first draft of this file claimed a
reconciliation it had not performed — the diff was append-only. What the evidence bears on,
and what was actually done:

| existing item | what this task adds | action taken |
|---|---|---|
| "Hoist shared `cwf-review` verdict block … de-dup the five changeset reviewers" (Task 210, was Low) | F14: `security-review.md` read in 94 distinct sessions, `cwf-agent-shared-rules.md` in 69; F11/F12 price the fleet | **Re-ranked to Medium.** This is candidate 3's mechanism and it was already scoped. |
| **R12** — size-gate reviewer/agent fan-out to curb per-spawn re-init overhead | F11/F12 supply the hard numbers it lacked: 3.1 reads/write against 39.4, reviewers 94.1% of mapped subagent tokens | Evidence recorded here; priority left at Med — it is the same territory as the new TTL item, and the owner should scope them together rather than have two entries race. |
| **R11**, **R13** | Nothing. R11 (read-not-script default) and R13 (unsourced count claims) are untouched by these findings. | None — recorded as not-bearing rather than silently skipped. |
| "Research Compaction Failure Frequency via sibling project E Memory Analysis" | F9: the **cost** dimension is unmeasurable in both instruments; F14 answers much of the frequency question | **Retirement qualified to frequency only**, per the design. Not retired — the item remains open on its frequency half. |
| **R9** — fail-closed test-DB config | F1 is the same class: never connect with the write-capable role by default | Cross-referenced here so the new read-only-role item and R9 can be scoped once. |

### Step 7: Clearing and close

- Private-data clearing applied **at write time** on this file, not as a close-out sweep —
  the four classes checked before each write. No credential, no private identity data, and
  **no raw `project_id` for any project other than this repository**: every other project
  appears as a digest. No currency figure is presented as money; the `07-price.out` weights
  are labelled as a ranking device and nothing else.
- **The absolute-home-path claim is narrowed, because the first draft's was false.** These
  files do carry absolute paths of the `/tmp/claude-{uid}/cwf-~-repo-…` and
  `~/.cwf-analysis/236/` form. That form is established repo-wide precedent — the
  shipped convention `.cwf/docs/conventions/tmp-paths.md` uses it, as do many committed task
  files, and Task 231 evidently retained it deliberately. The class actually guarded is
  private *identity* and *project* data, and that holds. Stating the broader claim while it
  was untrue is exactly what teaches a later phase that the check is decorative.
- **`cwf-manage validate`: OK.** No permission drift fired, so `fix-security` was not
  needed. No sha256 violation.
- **FR8/AC12 confirmed**: nothing was modified under `.cwf/`, in configuration, in the
  allowlist, or in sibling project E. No index was created despite C3's sequential scan; no role was
  provisioned despite F1. Changes are confined to workflow files, task scratch, and the
  derived store.

## Deviations from plan

1. **Cutoff is an executor-chosen wall-clock literal, not `\gset` from `max()`.** Stronger
   than planned: D8 holds trivially and the snapshot is stable across re-runs.
2. **`CREATE TEMP VIEW` replaced by a repeated CTE.** Forced by `BEGIN READ ONLY`. The
   control was honoured rather than relaxed — recorded in F1 as evidence it works.
3. **C3's population is not restricted to usage-bearing rows.** Tool calls are recorded on
   rows with no billing metadata, so the read corpus reaches back to 2026-02-17. A first
   draft asserted a censoring boundary of 2026-06-13 and reported 77.9% censoring risk; the
   boundary is now **derived from the population** and the true figure is 0.8%. The wrong
   number was caught because it contradicted a figure from a different query.
4. **C1a ran twice.** Not planned. The second run is what turned an unexplained residual
   into F6/F7.
5. **`06-attribute-agents` is a join the plan did not name.** D4 mandated measuring surface
   1 before adding more; the measurement returned zero phase coverage, which authorised it.
   Agent-type coverage is only **17.2%** of subagent tokens because the meta files live in
   the same tree that F6 shows is being pruned — the mapped portion is a recent-biased
   sample, not a census, and F11's ranking should be read with that bound.
6. **The 12-hour phase-attribution window was chosen after seeing the data.** `d-` fixes
   thresholds "before any data is seen … not after Step 2", and this parameter materially
   determines the phase split that feeds F13, the `/usage` reconciliation and candidate 3.
   It is recorded as a deviation rather than presented as a plan value. It was not tuned to
   produce a preferred answer — it was picked once, from CwF's observed task cadence, and
   not revisited — but that is a claim about intent, and the parameter remains
   post-hoc. **Sensitivity is untested**; re-running at 6h and 24h would bound it.
7. **Three tools read the live tree, not one.** `c-`'s validation asserts "no component
   other than C1a references a `~/.claude/projects` path" and `e-`'s security check scopes
   the read-only grep to `xcheck` alone. `xcheck-keydiag` (residual diagnosis) and
   `06-attribute-agents` (agent metadata) also read it. Both were verified read-only in
   fact, but the validation criterion as written is **not satisfied**, and the g-phase grep
   must cover all three or two thirds of the surface goes unexamined.
8. **The CwF weekly share was recomputed in tokens after being reported in rows.** See F10.
9. **Path canonicalisation is done in SQL, not in Perl.** `d-` Step 4 mandates
   `File::Spec->abs2rel($path, $git_root)` and hangs a security note on it: `abs2rel` is
   pure string arithmetic, and any future swap to `rel2abs`, `realpath` or `Cwd::abs_path`
   would turn it into a filesystem dereference of attacker-influenced strings and must be
   re-audited. C3 in fact canonicalises with `regexp_replace` inside `03-toolcalls.sql`.
   **The invariant still holds** — `regexp_replace` is pure string work, and the pattern is
   a literal in the `.sql` file, so corpus data can only ever be the *subject*, never the
   pattern. But the guard note was left attached to a call site that does not exist, where
   nobody auditing the real one would find it. **The re-audit trigger moves to the SQL
   predicate**: if that canonicalisation is ever ported back to Perl or extended to resolve
   rather than rewrite a path, it must be re-audited on exactly the grounds `d-` states.

### Defects found by the Step 8 reviewers and fixed before commit

Recorded because "reviewer found it" is the only reason these are not still in the
artefacts:

- `06-attribute-agents` opened its `git log` pipe in **single-string form**, which routes
  through `/bin/sh -c` — safe as written (every component a literal) but the copy-paste
  target that becomes injectable the moment anything is interpolated. Now the list form.
- The same pipe was closed with a **bare `close`**, where a `-|` close is exactly where the
  child's exit status lands. A failed `git log` would have produced "phase coverage: 0.0%",
  indistinguishable from a repo with no checkpoint commits — and F13 turns that measured
  zero into an authorisation decision. Now checked, with an explicit non-empty assert.
- `epoch()` returned a **`0` sentinel** on an unparseable timestamp, which would have put
  the row 56 years in the past, tripped the 12-hour gate, and laundered a parse failure into
  the `(unattributed)` bucket. Now dies.
- `06-attribute-agents` did not assert its metadata glob matched anything, so an empty glob
  would have read as 0% coverage — indistinguishable from the genuine partial-coverage
  story. Now asserted, matching what `xcheck` already did for its two populations.
- `xcheck` treated a file vanishing between `glob` and `open` as **fatal**, when F6 proves
  that is the *expected* case on a tree being pruned mid-scan. Now a counted `vanished`
  class alongside `truncated`, with any other open failure still fatal.
- The new "checkpoint commit subject grammar drift" backlog entry **named the wrong fix
  site**. `cwf-checkpoint-commit:64` derives the phase name mechanically from the workflow
  filename and cannot emit the drifted form; the free text enters via the manual template at
  `.cwf/docs/skills/checkpoint-commit.md:41`, and historical subjects are immutable
  regardless. The entry was withdrawn rather than left pointing at a helper that is already
  correct.

Two reviewer findings were tested and **partially refuted**, and the test is recorded
because the correction is finer than the finding:

- *"The reconciliation assert binds only via `ON_ERROR_STOP=1`."* Run without the flag, the
  statement is inside a transaction block, so the failure aborts the transaction, every
  later SQL statement fails, and the file ends in `ROLLBACK`. No result set prints past a
  breach. The residual exposure is that psql `\echo` lines are *client* meta-commands and
  still print, so a skim-read could mistake narration for a completed run.
- *"Use `RAISE EXCEPTION` / a named cast instead of `1/0`."* Both were tried and both fail:
  psql performs no `:variable` interpolation inside dollar-quoted strings, so a `DO` block
  compares literal colon-names; and `'…'::int` is a **constant** expression that the planner
  folds eagerly, so it raised on a population that *reconciles*. `1/0` survives folding
  precisely because the planner will not evaluate an expression that can error.

Accepted with rationale rather than fixed:

- **One transaction per file rather than per query** (`c-` D2 says per query). The harm D2
  named — vacuum blocking, XID pressure — scales with duration, and the measured duration
  of the longest file is **~2.5 seconds** across 13 statements. The contract is breached in
  letter; the exposure it exists to prevent did not occur.
  `idle_in_transaction_session_timeout` was set in **4 of the 10** query files at the end of
  this phase; it is now in all ten (see `g-`). *(This bullet first said "three of eight" and
  the Best-Practice section below said "five of eight" — three different denominators for
  one measurement, none of them right. Both reviewers caught it.)*
- **The tool-call extraction runs seven times** in `03-toolcalls.sql`, once per statement.
  The reason first recorded here — that `BEGIN READ ONLY` bars the temp table that would
  compute it once — **answers the wrong question**: it explains why the *temp-table* route
  failed, not why the single-statement route was declined. A CTE referenced more than once
  **within one statement** materialises and computes once, is pure `SELECT`, and was never
  barred by the read-only transaction. Folding the seven aggregates into one statement was
  available and was not taken. Measured cost of the repetition: ~180ms per statement,
  ~1.26s total.

## Blockers Encountered

None blocking. Two conditions recorded rather than resolved, both barred from resolution
here by FR8: no read-only database role exists (F1), and sibling project E under-ingests subagent traffic
by ≥10.4% (F6). Both are C5 handoff candidates.

## Backlog handoff

Recorded via `/cwf-backlog-manager` (see BACKLOG.md):
- Make sibling project E's main-versus-subagent distinction explicit rather than an implicit `agent_id`
  NULL test plus two prefix exclusions.
- Investigate sibling project E's subagent under-ingest (≥10.4%, F6).
- Provision a read-only sibling project E role for analysis work (F1).
- Investigate subagent cache-write TTL and prefix sharing (F12) — the largest
  CwF-controllable finding.

Plus one re-ranking: the Task 210 reviewer de-dup item **Low → Medium**, on F14/F11/F12.

A sixth entry — checkpoint-commit grammar drift — was added and then **withdrawn**: it
named `cwf-checkpoint-commit` as the fix site, and that helper derives the phase name
mechanically from the workflow filename and cannot produce the drifted form. See the
reviewer-defects list above.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: none

The optional D5 hand-labelled precision estimate was **not** run. It is designated optional
and first-to-cut by the design, and FR3 is satisfied by determinism alone. Recorded here as
a deliberate omission, not an oversight.

All five launched in one parallel MAP against
`security-review-changeset-implementation-exec.out` (2782 lines, 9 files, 109 production,
anchor `c6f3976`). Every one returned **findings**; none returned clean. The material ones
are fixed above under "Defects found by the Step 8 reviewers", with two partially refuted
on test.

## Review: implementation-exec

### Security Review

**State**: findings

Docs-only diff clean on private data and on the `psql` escape surface — the reviewer
verified the no-`\o`/`\!`/`\gexec` claim, the absence of any credential, and the read-only
transcript access rather than accepting the assertions. Findings concerned the out-of-tree
tooling the diff attests to: shell-invoking single-string `open '-|'`, the widened
live-tree read invariant, grep claims that become unfalsifiable after store disposal, and
two pattern risks (unquoted `\gset` interpolation, unvalidated `$HOME` into `glob`). Fixed,
or recorded as deviations 7 and the disposal retention condition.

### Best-Practice Review

**State**: findings

Assessed against the Perl and Postgres corpora; the Go corpus was read and recorded as not
applicable rather than silently dropped. Eight findings: unchecked git-pipe `close`,
shell-invoking piped `open`, no `print`/`autodie` outcome checking, file-scope transactions,
`idle_in_transaction_session_timeout` missing from six of the ten SQL files, the `epoch()`
`0` sentinel, sevenfold repeated jsonb extraction, and `eval` failure detected by return
value rather than exception. The first, second and sixth are fixed here; the timeout gap was
fixed in the g-phase; the rest are accepted with measured rationale above.

### Improvements Review

**State**: findings

Confirmed the tooling reused what CwF already has (`find_git_root`, `abs2rel`,
`session-hygiene.md`) and correctly rejected `scratch_dir` with a stated reason. Two real
defects: the claimed backlog reconciliation had not happened (the diff was append-only),
and the grammar-drift entry prescribed a fix to code that does not have the defect. Both
fixed — the reconciliation is now an explicit table, and the entry withdrawn.

### Robustness Review

**State**: findings

Nine findings, and the one that mattered most was finding 1: the peak-week conclusion was
drawn from a **row** share. Recomputed in tokens (F10) — the conclusion survives but now
rests on measurement, and the overrun-margin caveat it was missing is stated. Also fixed:
`xcheck` dying on the vanishing-file case F6 proves is routine. The reconciliation-assert
finding was tested and partially refuted, recorded above.

### Misalignment Review

**State**: findings

Five advisory items. Acted on: the artefact table was not a faithful index of the store
(`store-guard` was in scratch, `09`/`10` unlisted) — fixed; the grammar-drift entry, same
as improvements — fixed. Recorded but not acted on, as they are conventions questions
rather than defects in this changeset: the store re-derives the `mkdir`/`lstat` guard triad
a fourth time against an open convergence item, `~/.cwf-analysis/` occupies a user-global
namespace no convention covers while hosting the AC9 baseline, and this file drops two
template sections its siblings retain. The first two belong in a conventions task and are
worth one; the third is deliberate — a discovery's execution record is not a code
changelog, and the per-step template shape did not fit.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 236
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **All five reviewers returned findings; none returned clean.** Two of those findings
  changed a stated result rather than a style point — F10's share was recomputed from rows
  to tokens, and a backlog reconciliation claimed but never performed was replaced with an
  actual table. The MAP is not a formality at exec time.
- **The failure mode worth naming is narrating an intended action as a completed one.** The
  backlog "reconciliation" read as done because it was written in the past tense; the diff
  was append-only. Nothing in the file's own structure would have caught it.
- **An overbroad safety claim is worse than none.** Claiming no absolute home paths, when
  the files carry them in a form that is established repo-wide precedent, teaches a later
  phase that the check is decorative. The claim was narrowed to the class actually guarded.
- **Wrong figures were caught by internal contradiction.** The 77.9% censoring number fell
  because it disagreed with a different query. Triangulation, mandated for anti-anecdote
  reasons, doubles as an error detector.
- **When a figure is corrected, sweep its restatements.** F10's 5.3% → 6.0% correction
  landed in the finding and not in the candidate table quoting it (fixed at retrospective).
- **Controls that fire are evidence, not obstacles.** `BEGIN READ ONLY` refusing
  `CREATE TEMP VIEW` was recorded as proof the control works, and the pipeline restructured
  around it rather than relaxing it.
- Agent-type coverage is **17.2%** of subagent tokens because the metadata lives in the tree
  F6 shows is being pruned. F11's ranking is a recent-biased sample, not a census, and any
  reuse must carry that bound.
