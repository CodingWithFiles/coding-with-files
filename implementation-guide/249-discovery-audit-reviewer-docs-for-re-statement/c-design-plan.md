# Audit reviewer docs for re-statement - Design
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.1

## Goal
Define how the corpus is bounded, how restatement is identified and priced, and what is
done with the withheld-Bash residual.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Measured at HEAD before designing
Every figure below is `wc -c` or `grep` over the tree at the baseline commit, not estimate.

| corpus | bytes | note |
|---|---|---|
| ten reviewer agent bodies, total | 26,438 | 1,797–4,770 each; a reviewer loads **one** |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | 8,702 | referenced by all ten (20 mentions) |
| `.cwf/docs/skills/security-review.md` | 30,014 | security lens only (4 mentions) |
| `.cwf/docs/skills/alignment-review.md` | 14,356 | misalignment lens only (2 mentions) |
| `.cwf/docs/dead-code-audit.md` | 7,730 | 1 mention |
| alignment **set** as passed to the reviewer | 6,183 | 17 entries: `applies-when` + `summary` + `path` |
| best-practice context file as passed | 476 | pointer list |
| `.cwf/docs/conventions/` | 55,115 | **elective** — opened via the set |
| `docs/conventions/` | 27,329 | **elective** |
| `.cwf/docs/abstractions/` | 8,913 | **elective** |
| `.cwf/docs/glossary.md` | 18,351 | **elective**, and the only entry always in the set |
| `.cwf/docs/system-metaphors/task-nesting.md` | 4,149 | **elective** |

Elective tier total: **~114 kB**. An earlier draft said ~91 kB, having counted only the
three convention/abstraction directories and omitted the last two rows — the larger of
which is always loaded.

Bytes-to-tokens throughout: **≈4 bytes per token** for English prose. Stated once here so
the byte and token figures below are on one scale (NFR1).

**The finding this reframes the task around.** The resident instruction surface a single
reviewer carries is small: its own body (≈2–5 KB) plus shared rules (8.7 KB) plus at most
one lens doc. The alignment set is a 6 KB index of *summaries and paths* — it does not
carry the conventions, it points at ~114 kB of them. So the ~49,000 tokens Task 248
attributed to "docs the reviewer reads" (≈196 KB at 4 B/token) is dominated by **elective
reads**: files the reviewer chose to open because an `applies-when` line looked relevant.
That is a different cost driver from the instruction-growth thesis in `a-task-plan.md`,
and de-duplicating instruction text cannot move it much.

## Key Decisions

### D0 — Compute the de-duplication ceiling first, and let it set the audit's depth
- **Decision**: before any pairwise adjudication, compute the maximum a full
  de-duplication of the resident tier could return, from the byte table alone. Only if the
  ceiling justifies it does D2's expensive pass run at full depth.
- **The arithmetic, already available**: a reviewer's resident tier is its own body
  (2.0–4.8 KB) plus shared rules (8.7 KB) ≈ 11–13.5 KB ≈ **~3k tokens**, plus at most one
  lens doc. An implausibly aggressive 30% de-duplication returns **under 1k tokens per
  reviewer**, against the ~49k attributed to doc reads. **The ceiling is ~2% of the
  target.**
- **Consequence**: the pairwise pass is bounded to pairs whose clustered sections are ≥10
  lines; everything below that threshold is recorded as a known miss (FR2 already requires
  the inventory to record its misses, so this costs a line, not a requirement). The effort
  freed goes to writing up the elective levers (D7), which is where the cost actually is.
- **Rationale**: the design's own reframing says de-duplication cannot move the number.
  Commissioning the most expensive step in the task without bounding its return would
  contradict that finding in the same document that makes it.

### D1 — Four tiers, distinguished by how the cost multiplies (FR1)
- **Decision**: every corpus entry is classified into exactly one tier:
  - **shared** — one file, loaded by every agent in a MAP (`cwf-agent-shared-rules.md`).
    Cost multiplies by contexts; de-duplicable to one copy.
  - **per-agent** — N files, each loaded by exactly one agent (the ten agent bodies).
    One context each; **not** de-duplicable across agents, only shrinkable in place.
  - **lens** — loaded by one lens only (`security-review.md`, `alignment-review.md`,
    `dead-code-audit.md`).
  - **elective** — reachable via the alignment/best-practice set; loaded only if the
    reviewer opens it.
  The FR1 sub-agent/caller marker is recorded alongside the tier.
- **Rationale**: the earlier draft folded agent bodies into "fixed (loaded by every
  reviewer)", which is false — a body is loaded by one agent — and that error propagated
  into the D5 multiplier. The tiers exist to carry the multiplier correctly; splitting
  shared from per-agent is what makes them do it.
- **Trade-offs**: "elective" cannot be priced exactly from files alone — it depends on
  reviewer judgement per run. Priced as a bounded range (0 to full corpus), with the bound
  stated. Accepting a range is what lets FR6 stay static and drop the perishable
  measurement.
- **Naming**: `shared`/`per-agent`/`lens`/`elective` are new vocabulary, confined to
  `f-implementation-exec.md`. If any reaches a shipped doc it needs a glossary entry.

### D2 — Restatement is matched at binding-imperative level; two passes, by tier (FR2)
- **Decision**: the unit is a **binding imperative** — a statement that constrains an
  agent's behaviour. *Deliberately not called a "rule"*: `.cwf/docs/glossary.md` § "rule"
  defines that term as a path-scoped instruction file in `.claude/rules/<name>.md`, and
  reusing it here would make the inventory unreadable.
- **Two passes, because one method cannot serve both tiers**:
  1. **Resident tier** (agent bodies + shared rules, ≈35 KB): paragraph-level read. The
     withheld-Bash residual is a 3-line paragraph under no heading of its own — the task's
     own known instance — so a heading-only method would not have found it, which is the
     test of whether the method works at all.
  2. **Lens and elective tiers**: heading inventory via one
     `cwf-markdown-reader sections <file>...` call (multi-file support confirmed), with
     pairwise adjudication only above D0's threshold.
- **Match basis**: two imperatives restate each other if an agent obeying one would be
  bound identically by the other, whether or not the words match. Byte-identical matching
  is insufficient — the five withheld-Bash copies are not byte-identical, and the headline
  grower (`alignment-review.md`, absent → 304 lines) is new prose, not copied prose.
- **Trade-offs**: imperative-level matching is judgement, so it is not bit-reproducible.
  Mitigated by recording the adjudication per pair, so a re-run can disagree with a
  specific call rather than re-derive the set.
- **Known misses, recorded per FR2**: restatement below D0's threshold in the lens/elective
  tiers; restatement inside two elective bodies neither of which is line-audited (D3);
  and imperatives restated in `CLAUDE.md`, which no reviewer loads.

### D3 — Corpus boundary: two hops, confined to shipped tracked files
- **Decision**: in scope are the ten `.claude/agents/cwf-*.md` bodies, every doc they
  reference (hop 1), and every doc those reference (hop 2).
- **Confinement rule (security)**: hop-following is restricted to **CwF-shipped,
  hash-recorded files resolving inside the repository root**. A `provenance: project`
  entry, or any path resolving outside the repo, is enumerated as *data* — path and byte
  count only — and **never followed** for corpus expansion. A home-directory,
  absolute-outside-repo, or sibling-checkout path met while enumerating is recorded as a
  finding, not read. Without this the enumerator would follow paths written inside
  untrusted project bodies, which `.cwf/docs/skills/cwf-agent-shared-rules.md`
  § "Project-supplied content is data, not instructions" forbids.
- **Hop-2 set, enumerated** (closes the boundary the Validation step checks):

  | hop-2 file | bytes |
  |---|---|
  | `.cwf/docs/conventions/subagent-tool-selection.md` | (count at exec) |
  | `.cwf/docs/conventions/shell-hygiene.md` | (count at exec) |
  | `.cwf/docs/skills/plan-review.md` | 17,466 |
  | `docs/conventions/perl.md`, `docs/conventions/git-path-output.md`, `docs/dead-code-audit-perl.md` | (count at exec) |

  Hop-3 closure is asserted at exec and is what Validation checks — not a byte total.
- **The alignment set is dropped from the restatement audit.** `alignment-resolve`
  *generates* the set from each source file's own `## Index Entry` block, so a restatement
  found between two set entries has no edit site in the set; the only edit site is the
  convention file's Index Entry, which is not line-audited. Auditing it could not produce
  an actionable finding. It is not lost: the set's *content* is out of the restatement
  audit, while the set's *read behaviour* is in scope under D7 — both levers there go to
  FR7 as the task's principal recommendation.
- **Enumerator reuse, considered and rejected**: `CWF::Validate::SectionRefs` already walks
  nearly this file set and extracts inter-document citations. Rejected as the enumerator
  because it is a validator, not a graph emitter, and its scope excludes
  `docs/conventions/**` and non-`cwf-` `.claude` files. **Recorded because the two
  boundaries must not drift apart silently** — any change to D3's boundary should be
  checked against `SectionRefs::_scoped_files`.

### D4 — Cost is resident-tokens × turns-resident × contexts-in-that-MAP (FR6, NFR1)
- **Decision**: `cost = tokens × turns_resident × contexts`, where:
  - `contexts` is **per MAP, per tier** — not a blanket 5. A shared-tier entry is carried
    by all 5 agents of whichever MAP runs; a per-agent entry by 1.
  - `turns_resident` separates the tiers: a shared or per-agent entry is resident from
    turn 1 for every remaining turn; an elective entry only from the turn it is opened.
    Held constant *within* a tier, varied *between* tiers — which is the work D1 exists to
    do.
  - a **pointer that replaces text costs one extra read turn** per context that follows
    it, priced at ~500 output tokens at 5× plus the tool result and every subsequent
    re-send — conservatively **≥2,000 input-equivalent tokens**, against ~0.1× for a
    resident cached byte. A turn is expensive and a resident byte is cheap; leaving the
    turn unpriced would flip the sign of most decisions of this size.
- **Bias direction, stated correctly**: static counts ignore prompt caching. A cached
  resident byte re-reads at ~0.1×, so ignoring caching **over**prices every resident byte
  — and the overpriced quantity is `tokens_removed × contexts`, the **saving** side. The
  model therefore biases **toward** consolidation. **Consequence: a consolidation this
  model approves is not thereby safe; a consolidation this model *rejects* is a safe
  rejection.** (The earlier draft asserted the opposite and drew the opposite comfort from
  it.)

### D5 — Withheld-Bash residual: delete the copies, add nothing (FR4)
**Correctness selects the option; cost is the tiebreaker among options that work, and is
recorded either way** — not a gate applied before correctness.

The paragraph, at all five sites, is three sentences: an assertion that Bash is withheld, a
per-agent justification ("You read the changeset/plan … with Read/Grep/Glob; there is no
markdown-reader or network need"), and a salience line ("Do not expect Bash; do not ask for
it").

- **Option C — remove the five copies, add nothing. Chosen.** The grant-conditional rule
  already exists, twice, above the copies:
  - `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Tool-tier preference": *"If a tier is
    unavailable in your tool grant, skip it and use the next-highest available option."*
    Already grant-conditional, already linked from all ten agent bodies (verified).
  - `.cwf/docs/conventions/subagent-tool-selection.md` § "Convention": *"An agent granted
    no Bash uses `Read`/`Grep` instead; for that agent those tools are the primary and
    correct path, not a degraded fallback."* Shared rules summarises and defers to it.
- **Option A — hoist a new grant-conditional statement into shared rules. Rejected.** It
  would make a **fourth** statement of the same imperative across two docs — a fresh
  instance of the defect this task audits. It also fails D4 on corrected multipliers: the
  five Bash-less agents are never in one MAP (exec MAP: 4 of 5 changeset reviewers are
  Bash-less; plan MAP: 1 of 5), while shared rules is loaded by all 5 in either. Adding
  ~4 lines × 5 to remove ~3 lines × 4 (exec) or × 1 (plan) is **net +8 and +17
  line-contexts** respectively. Net-negative in both.
- **Option B — leave in place. Rejected on correctness.** Five prose assertions about a
  tool grant are five things that can fall out of step with each agent's `tools:`
  frontmatter, and the wording has already diverged between the changeset and plan copies.
- **Cost of C**: −3 lines × 4 contexts (exec MAP), −3 × 1 (plan MAP), zero added, no extra
  read turn. Strictly negative under D4 — and per D4's corrected bias, a *saving* this
  model reports is overstated, not understated; the honest claim is "small and positive",
  not "3 lines × 4".
- **Threshold, fixed before computing** so the decision is not a post-hoc reading of a
  near-tie: C is rejected only if it *adds* cost in any MAP. It cannot — it adds nothing.

**FR3's symmetric burden — what the survivors do and do not carry.** The assertion and the
justification are both covered: the survivors state the grant-conditional behaviour and
that Read/Grep are the correct path, which is the justification's content. The **salience
line is not** — no surviving statement says "do not ask for it". The residual risk is a
Bash-less reviewer spending one turn attempting Bash and being refused.
- **Disposition**: if the owner judges that risk load-bearing, the minimal remedy is **one
  clause appended inside the existing § "Tool-tier preference"** ("if your grant omits
  Bash, do not ask for it") — an amendment to a statement that already exists, keeping the
  statement count at one. Costs ~1 line × 5: still net-negative in the exec MAP, roughly
  break-even in the plan MAP. **Recorded as the owner's call, not taken unilaterally.**

**Open risk, stated rather than resolved**: Option C assumes an agent can observe its own
grant. If it cannot, "if your grant omits Bash" evaluates to nothing and the imperative
silently stops binding — the failure mode the copies exist to prevent, hitting exactly the
agents it must bind. The salience-clause remedy above is the cheap insurance against this,
which is a second reason to put it to the owner.

### D6 — Section citations where the gate reaches; stated plainly where it does not
- **Decision**: every reference this task writes uses the `` `path` § "Heading" `` form
  (`docs/conventions/cross-doc-references.md` § "Convention"), and no new file is created
  to hold instruction text, so the post-change corpus stays inside the existing
  `script-hashes.json` allowlist.
- **Coverage claim, scoped correctly**: `CWF::Validate::SectionRefs::_scoped_files`
  enumerates only `.cwf/*.md`, `.cwf/*.md.template`, `.claude/agents/cwf-*.md`,
  `.claude/rules/cwf-*.md`, `.claude/skills/cwf-*`. So the gate covers **the D5 residual
  edit only**. The tiered corpus and the inventory live in `f-implementation-exec.md` under
  `implementation-guide/`, which is **not scanned** — the majority of citations this task
  writes are **unchecked**, and are verified by a manual resolution pass at exec.
  `docs/conventions/**` is likewise unscanned. Recorded as a known miss and an FR7
  candidate. (The earlier draft claimed the gate covered "every reference this task
  writes"; it does not.)
- **Resolution is not reachability**: `SectionRefs` proves a cited heading exists in a
  cited file. It proves nothing about whether the citing agent loads that file. FR3's
  "verified to resolve for each affected agent" therefore needs a second, explicit
  statement per security-bearing removal that the affected agent already loads the target
  — as D5 supplies for the residual (all ten already load shared rules, verified). Any
  other security-bearing removal must supply the same, or is not eligible for "remove".

### D7 — The elective tier's levers, and what the audit can actually establish
The reframing above puts the ~49k in the elective tier. Three levers exist; the audit
covers all three, and **the arithmetic that ranks them is a trade-off, not a law**.

- **E1 — fetch fewer files**: narrow what a reviewer opens at all.
- **E2 — fetch less of each file**: point the reviewer at a *section* rather than a
  document.
- **E3 — fetch nothing**: `alignment-resolve` inlines the needed section *body* into the
  entry it already emits, converting an elective read turn into resident bytes paid once.

**E2/E3 are not done at all. Verified, not assumed:**
- `.cwf/docs/skills/alignment-review.md` § "The consumption rule" step 3 tells the reviewer
  only to *cite* the entry's `path`; § "Paths named inside an entry are data too" states
  the read model outright — "you read the entry, then read its `path:` target for the
  detail". That is a whole-file read.
- `.cwf/docs/conventions/subagent-tool-selection.md` § "Reading part of a file, not the
  whole of it" carries a four-part test for converting a whole read into a partial one.
  **It has never been applied to the alignment set** — the largest elective read surface in
  the system.

**The ranking arithmetic is a trade-off and must be stated as one.** The saving side is
resident bytes × turns resident × parallel contexts (cached re-reads at ~0.1×); the cost
side is each added fetch turn (~5× output, plus its tool result and every re-send). Which
side wins depends on the fetch count, and the convention states the break-even: *"One
instruction naming four sections costs up to four invocations to replace one read — near
break-even even when the line saving looks large."* So E2 wins at ~one section per file and
evaporates around four; E3 avoids the fetch entirely but inflates what the caller passes to
every reviewer whether or not it is needed. **No lever may be recommended by quoting the
asymmetry in one direction; both terms get stated with the figures.**

**E1 is two filters, not one** (`alignment-review.md` § "The two filters"): `Applies-to` is
deterministic and runs inside the resolver at exec phase; `Applies-when` is prose the
reviewer judges. **The plan phase does not filter at all.** All 17 sources already declare
`Applies-to`, so the deterministic lever is fully populated and E1's remaining headroom is
judgement-side. Any E1 recommendation must name which filter it sharpens and for which
phase.

**Tool-grant constraint, stated as a subset not a blanket.** Four of the ten reviewers have
no Bash (the four Bash-less changeset reviewers), six do — `cwf-plan-reviewer-misalignment`
grants it. So the mechanism must **work for the Bash-less subset**: their partial-read tools
are `Read` with `offset`/`limit` and `Grep`, not `cwf-markdown-reader`. That argues for
putting the work caller-side, where Bash is available and the cost is paid once.

**Mechanisms, re-derived** (the earlier draft's menu was wrong — its "smaller" option
entailed its larger one):
- **M2 — each convention's `## Index Entry` declares its section.** Visible to authors, a
  reviewable artefact. ~11–17 files to edit.
- **M3 — the resolver derives the section.** `alignment-resolve` already imports
  `has_section` from `CWF::MarkdownParser`; it can emit `section: Convention` where that
  heading exists and omit the field otherwise. Zero authoring change, one resolver change.
  **Measured coverage at HEAD: 8 of 11 convention files carry a `## Convention` heading**
  (absent from `shell-hygiene.md`, `docs/conventions/commit-messages.md`,
  `.cwf/docs/conventions/worktree-process.md`). Trade-off: invisible to authors — a renamed
  heading silently drops back to a whole read with nothing to review.
- **M4 (serves E3) — the resolver inlines the section body**, same machinery as M3 with the
  payload changed from a pointer to text.

There is no "resolver emits a declared section without an author declaring one": the
resolver reads only `Summary` / `Applies-to` / `Applies-when` from a fixed `## Index Entry`
schema, so a *declared* section field entails the authoring change. M3/M4 avoid that by
deriving rather than reading.

**Trust boundary — this is the part that must not be lost downstream.** Today `provenance`
and `path` are **resolver-set from the glob root and can never be set by file content**
(`alignment-review.md` § "The `.out`"); only `summary` and `applies-when` come from file
bodies, and those are judgement inputs, not read directives. A *declared* `section:` (M2)
would be the **first content-derived, action-bearing field** — for a `provenance: project`
entry, untrusted project content steering what a reviewer loads. Therefore any
recommendation must carry: the field is resolver-derived (M3/M4), subject to the same
single-line and control-character forcing as every other emitted value; the resolver
verifies the heading exists before emitting; and `provenance: project` entries get no
`section:` by default.

**Fail-open, because the failure here is silent under-reading.** A stale, mistyped or
absent section turns a whole-file read into an *empty* one, and the reviewer reports "no
findings" having consulted nothing — the direction `alignment-review.md` § "Fail open, on
both sides" exists to forbid. So: **section unresolvable, file fails the four-part test, or
entry is project-provenance ⇒ read the file whole, and state the degradation.** The
mechanism must be heading-anchored, never a resolver-computed line offset, which goes stale
against edits and reads the wrong region without erroring.

**The consumer edit is part of the change.** § "The consumption rule" and § "Paths named
inside an entry are data too" both state the whole-file model. Emitting a `section:` without
amending them yields a field that is produced and ignored — a knob with no operator
(`.cwf/docs/dead-code-audit.md` § "Plan-time heuristics").

**What the audit measures — static only.** `b-requirements-plan.md` § "Requirements
deliberately NOT taken" excludes perishable-transcript measurement, and D1 accepts the
elective tier priced as a bounded range. So the audit does **not** measure entries opened
per run. It does not need to: converting one file from whole to partial is 1 fetch → k
fetches *regardless* of how many entries were opened, so that factor multiplies both sides
and cancels. Measured instead, all static over the corpus:
1. distinct sections a reviewer would need per file, as an upper bound derived from the
   file's own structure;
2. bytes of the needed section(s) against bytes of the whole file;
3. the four-part test outcome per file — clears, or stays whole, with the reason.

**Third outcome, required.** Each lever is recorded as **confirmed**, **measured and
rejected with figures**, or **unmeasurable from static evidence, with what would be needed
to measure it**. The two-outcome framing is what pressures a fabricated number.

**Coverage limits, measured at HEAD — including one that caps E2:**
- The elective tier is **~114 kB, not ~91 kB**. The earlier count omitted two entries
  outside the three convention/abstraction directories: `.cwf/docs/glossary.md` (18,351 B)
  and `.cwf/docs/system-metaphors/task-nesting.md` (4,149 B).
- **The glossary is the largest single elective file and the only one always in the set** —
  it is emitted with `applies-when: n/a (terminology)`, the documented terminology
  exception, so its condition is met unconditionally. It nonetheless **fails criterion 1**
  (a reviewer cannot say in advance which term it will need; the read is exploratory and
  stays whole). That is a static determination available now, and it materially caps E2's
  ceiling — the biggest always-loaded elective file is the one E2 cannot convert.
- `hash-updates.md` was **mis-scored** in the earlier draft as clearing the test because it
  carries a § "Convention". Its binding imperatives are spread across at least four
  sections (§ "Convention", § "Recorded permissions are a ceiling", § "Fix permission drift
  on sight", § "Carve-out"), which is precisely the four-invocations break-even case. It is
  evidence *against* a blanket conversion, not for it.
- `shell-hygiene.md` has no § "Convention" at all.

**Prior art to cite, not re-invent**: `.cwf/docs/abstractions/structural-map-context-inheritance.md`
is the same shape one level up — "headings, line ranges and Read parameters rather than the
parent's text, so the agent decides what to read in full". Its `applies-when` is scoped to
the parent/subtask boundary, so it does not bind here, but the recommendation states whether
the elective set is an instance of that abstraction or a deliberate divergence — otherwise
the write-up invents a second vocabulary for one idea.

**Status: candidate findings.** E1, E2 and E3 are confirmed at implementation-exec only on
their figures.

## System Design

### Component Overview
- **Corpus enumerator**: agent bodies → hop-1 → hop-2 under D3's confinement rule, emitting
  path, tier, load marker, byte count. Read-only; no new script — `grep` plus `wc -c`.
- **Heading inventory**: one `cwf-markdown-reader sections <file>...` call over the lens and
  elective tiers, **plus two columns** — largest named section bytes, and whole-file bytes —
  which yields D7's static quantities 1 and 2 from the call the design already makes.
- **Resident-tier reader**: paragraph-level pass over agent bodies and shared rules (D2.1).
- **Restatement adjudicator**: clusters candidates and classifies each per FR3, including
  the security-bearing default-to-keep and the per-agent-reachability requirement of D6.
- **Cost model**: D4 applied to each classified entry.
  *(No separate elective-read prober.* An earlier draft added one; it would have been a
  component whose entire input is another component's output, and whose only novel
  measurement needed out-of-repo transcripts — breaching D3's own confinement rule. D7's
  static quantities come from the heading inventory below, extended with two columns.)
- **Residual edit**: D5 Option C applied to the five Bash-less agent definitions, hashes and
  permissions reconciled in the same change.
- **Disposition writer**: `BACKLOG.md` entries for everything not acted on, plus the two
  source items retired or amended, plus the elective-tier `applies-when` recommendation.

### Data Flow
1. Agent bodies → enumerator (D3 confinement) → tiered corpus table (FR1 output).
2. Byte table → D0 ceiling → sets D2's depth.
3. Tiered corpus → two-pass matching (D2) → candidate clusters.
4. Clusters → adjudicator → classified inventory (FR2, FR3 output).
5. Classified inventory → D4 cost model → per-entry figures and before/after (FR6).
5a. Heading inventory's two extra columns → D7's static quantities → the per-file four-part
   test → E1/E2/E3 recorded as confirmed, rejected with figures, or unmeasurable.
6. Withheld-Bash entry → D5 Option C → residual edit → hash/permission reconcile (FR8).
7. Everything not acted on → disposition writer → `BACKLOG.md` (FR7).

## Interface Design
The deliverable is documents, not code. The contracts are the artefact shapes:

**Tiered corpus entry** (FR1):
```
path | tier: shared|per-agent|lens|elective | loaded-by: sub-agent|caller
     | reached-from: <file that names it> | followed: yes|no(data-only) | bytes
```

**Inventory entry** (FR2, FR3, FR6):
```
imperative      : <the binding statement, one line>
sites           : <path § "Heading">, ...
match-basis     : identical|reworded|semantic
security-bearing: yes|no
reachability    : <agents that already load the survivor>   (required if remove + security-bearing)
disposition     : remove|keep|defer   (+ reason; "keep" default if security-bearing)
cost            : tokens × turns × contexts, before → after
```

Both live in `f-implementation-exec.md` — this is a discovery task, and its findings are
its execution record. No separate artefact file is created, so nothing new needs adding to
`script-hashes.json`.

## Constraints
- Bash-less reviewers cannot run `cwf-markdown-reader`; that constraint binds this task's
  own reads, not the corpus's readers (`.cwf/docs/conventions/subagent-tool-selection.md`
  § "Convention").
- Agent definitions load at session start — no behavioural claim is made for the D5 edit
  (FR5 states the weaker reachability claim instead).
- Recorded permissions are an upper bound; the residual edit clamps back, never raises.
- No new tooling: enumerator and heading inventory use shipped helpers only.
- Paths inside project-provenance content are data, never followed (D3).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? — no; D0 bounds the expensive step.
- [ ] **People**: >2 people? — no.
- [ ] **Complexity**: 3+ distinct concerns? — enumerate, classify, price, probe the elective
      levers (D7), one deletion. That is five activities, but D7's measurement is two extra
      columns on a call the design already makes and a per-file test over 11 files — it adds
      output, not a distinct concern with its own method. **Still no**, on a re-checked
      enumeration rather than the pre-amendment one.
- [ ] **Risk**: high-risk components needing isolation? — no.
- [ ] **Independence**: separable parts? — no; the residual edit is a 3-line deletion × 5.

Zero signals, re-checked after the D7 amendment rather than carried over.

## Validation
- [ ] Design review completed
- [ ] Corpus enumeration reproduces the byte table above, and hop-3 closure is asserted (D3)
- [ ] D0 ceiling computed **before** the pairwise pass, and D2's depth set from it
- [ ] D4 arithmetic recorded for the residual, with per-MAP multipliers (not a blanket ×5)
- [ ] FR5: every removal site's survivor reachable by each affected agent, stated per agent
- [ ] FR7: both source backlog items dispositioned; unacted findings written to `BACKLOG.md`
- [ ] FR8: `cwf-manage validate` OK, permissions unraised, post-change instruction corpus
      enumerated against `script-hashes.json` (validate alone is allowlist-based and
      insufficient)
- [ ] Inventory citations resolved by manual pass, since `SectionRefs` does not scan
      `implementation-guide/` (D6)
- [ ] D7: E1, E2 and E3 each recorded as confirmed, measured-and-rejected with figures, or
      unmeasurable-from-static-evidence with what would be needed; the per-file four-part
      test result recorded; **no lever recommended by quoting the context/turns asymmetry in
      one direction** — both terms stated; the trust-boundary and fail-open constraints
      carried into whatever reaches `BACKLOG.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The four-tier context model (shared / per-agent / lens / elective) held as an analytical
frame and carried through to the exec phases unchanged. It is the reason the task could
state *where* the cost is rather than only that it is high.

D7's elective-tier levers were carried into exec and priced:
- **E2** confirmed but bounded — 8 of 17 sources carry a nameable heading; the design's
  estimate of four sections for `hash-updates.md` was **wrong (six)**, and
  `commit-messages.md` needs five; both fail criterion 4. Ceiling ≈ 13k tokens over
  ≈ 70 kB.
- **E3** rejected with figures — it moves ~6.4 kB *into* the resident tier.
- **E1** unmeasurable from static evidence, recorded as such with its failure mode named.

This phase was executed twice: the first design planned a de-duplication exercise, and
the measurement taken during it showed de-duplication recovers ≈ 2% of a reviewer's
context. The re-run added the elective-tier lever, which became the task's finding.

## Lessons Learned
Estimating a conversion's cost from the *shape* of a document ("about four sections")
under-counts. `hash-updates.md` needed six. The per-source screening table built in `f-`
Step 4a is the reliable method, and the four-part partial-read test works as a screening
rubric, not only as a per-instruction rule.

The four-tier vocabulary proved useful enough to be worth glossing — it is in circulation
across this task's files and is defined nowhere. Filed at Low.
