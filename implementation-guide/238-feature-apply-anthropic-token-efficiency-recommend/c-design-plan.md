# Apply Anthropic token-efficiency recommendations - Design
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.2

## Goal
Fix the recommendation set, the audit method, and the shape of any intervention, so the
execution phase assigns verdicts against a frozen denominator rather than inventing one.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Build nothing new
One decision, three clauses, one rationale: at this scale every new artefact costs more than
it returns.

- **No script.** The audit is performed by reading artefacts and recorded as a table in
  `f-implementation-exec.md`. A tool would need the same judgement the reader supplies, plus
  its own tests, hash record, and maintenance — the Rule-of-Three failure in advance.
- **No new files.** No new convention document, skill, or helper unless the audit surfaces a
  concern with no existing home. Homes are named per AR below.
  - *If the escape hatch is ever used*: the new file carries an `## Index Entry` with a real
    `Applies-when` (never `always`) and is hash-recorded, or it is invisible to
    `alignment-resolve` and to every future reviewer.
- **No measurement harness.** 236 built one; its corpus is pruned and its apparatus is gone.
  Rebuilding it to price a ~8.8KB per-turn surface is disproportionate. FR6's Structural label
  carries the weight, and FR6's second clause is what stops that becoming a licence to guess.

*Corroboration, stated at its actual strength*: `CLAUDE.md` is 123 lines. The Claude Code
corpus places 100–200 lines at "consider splitting the largest section" and reserves "strongly
recommended" for >200 — so **the corpus does not mandate a split at this size**. That is all
the corroboration available, and an earlier draft over-claimed it as "consistent with external
guidance". The corpus's own preferred remedy for a long `CLAUDE.md` is explicitly *not*
deletion — "the solution is not to delete rules but to make them appear only when relevant",
via subdirectory `CLAUDE.md`, `.claude/rules/` path scoping, or conditional blocks. AR16 is
that remedy; D1 forbids only *new* files, not conditional loading of existing ones.

### D2 — Two kinds of AR, not five classes
- **Inspected ARs** are judged by reading one artefact class: **per-turn surface**, **helper
  output**, or **subagent configuration**. Each names its class, and the audit inspects only
  that class.
- **Operator-guidance ARs** are judged against `.cwf/docs/conventions/session-hygiene.md` —
  is the habit already recorded there, and correctly? No repo inspection is involved.
- **Rationale**: an earlier draft had five classes, nine of which resolved to "read one
  convention file". The taxonomy did no work in those nine cases. Two kinds, same testability.

### D3 — The per-turn set, split by stability
NFR1 requires a definitive set. Measured at design time on this branch:

**Fixed part — the AC7 subject.** These are repo content; a byte change here is a diff.

| artefact | bytes | mechanism | in `script-hashes.json`? |
|---|---|---|---|
| `CLAUDE.md` | 7,856 | project instructions, every turn | no |
| `.claude/rules/cwf-workflow-files.md` | 601 | rules file — **scoping appears not to bind; see AR16** | no |
| `.cwf/rules-inject.txt` | 331 | `cat`-ed by the UserPromptSubmit hook in `.claude/settings.json` | **no** — see D6 |
| **total** | **8,788** | | |

**A corpus claim exec must not act on.** `hooks-requirements.md` states that hooks "consume no
tokens". That is false for the two per-turn hooks above and is contradicted by the same corpus
elsewhere (its "Context Noise from Hooks" and "Ignoring hook output" sections). The measured
331 + 278 bytes stand. Recorded so that a reviewer or exec agent arriving with the corpus in
hand does not "correct" this table to zero.

**Path-dependent part — excluded from AC7 arithmetic.**
`.cwf/scripts/hooks/userpromptsubmit-context-inject` emits 278 bytes here, but its output is
`cwd` + `project_root` + `scratch` path literals: its length is a function of *where the repo
is checked out*, not of repo content. Run the same commit from a worktree and it diverges with
no diff involved. It is recorded, excluded from the before/after arithmetic, and no CwF edit
can shrink it meaningfully. (The hook script itself *is* hash-recorded.)

- The operator's `~/.claude/CLAUDE.md` and MEMORY.md are also per-turn but are **out of
  scope**: operator-owned, and FR7 would classify a change to them as neither installed nor
  repo-local.
- **Bytes are the declared proxy for tokens** — imperfect (~4 bytes/token for prose, worse for
  tables and paths), used only to compare the same text class before and after, never
  converted to a cost.
- **Excluded from measurement is not excluded from inspection.** The corpus's "ignoring hook
  output" anti-pattern applies squarely to that hook's 278 bytes of `cwd`/`project_root`/
  `scratch` literals on every turn, and no AR asks whether they need emitting every turn at
  all. Routed to **AR5b's noisy-output sweep** so the question is asked once rather than
  silently dropped along with the arithmetic.
- **Divergence rule (AC7 is [mech], so this must be decidable)**: a divergence from these
  figures **fails AC7 only when this changeset caused it**. Otherwise it is recorded with its
  cause and the baseline is restated, not silently re-based.

### D4 — Hash and integrity obligations apply by record, not by filename
Any edit to a path recorded in `.cwf/security/script-hashes.json` refreshes its entry **in the
same commit** (`.cwf/docs/conventions/hash-updates.md`). This is deliberately stated as a
property, not as a list: an earlier draft named only
`.cwf/docs/conventions/session-hygiene.md`, while D3's hook, all ten `.claude/agents/*.md`,
and `.cwf/docs/skills/cwf-agent-shared-rules.md` are equally recorded and equally in play.
Not recorded, and therefore *not* covered by that guard: `.cwf/rules-inject.txt`,
`.claude/rules/cwf-workflow-files.md`, `CLAUDE.md`, `.claude/skills/*`.

### D5 — The guard-rail floor: prohibitions do not move off the per-turn surface
NFR1 requires per-turn *additions* to be paid for. It says nothing about what a *removal*
costs, and that asymmetry is exploitable — AR9 ("move workflow-specific instructions into
skills") reads as licence to relocate exactly the text that must not be conditional.

- **Prohibitions and safety guard-rails stay on the per-turn surface regardless of byte cost.**
  In `CLAUDE.md` that is the "Never / Always" block, the `.cwf/task-stack` file-protection
  note, and the tagging/merge prohibitions. Only procedural how-to is eligible for relocation.
- **`.cwf/rules-inject.txt` is out of bounds for shrinking.** All four of its lines are
  prohibitions or gates.
- **AR10's compact-instructions section must name the guard-rail set as must-preserve.** A
  section that steers `/compact` toward "keep the task, drop the rest" can drop those
  prohibitions from post-compaction context — a session-scoped weakening with no diff to
  review. Whatever AR10 lands is verified once in a live compaction, not asserted.

### D6 — Per-turn injection artefacts are not a relocation destination
`.cwf/rules-inject.txt` is injected into every prompt and is **not** in `script-hashes.json`;
allowlist-based `validate` cannot see it. "Move it out of CLAUDE.md into rules-inject.txt" is
the cheap move an exec agent reaches for, and it would widen an unverified every-turn channel.
This task does not relocate instruction text into a per-turn injection artefact. If a future
task does, it states the integrity consequence and adds the hash record. No injected content
becomes dynamically derived from untracked input.

**This deliberately overrides guidance CwF is otherwise following.** The Claude Code corpus
lists "re-inject critical rules into context on every prompt" as a recommended hook category,
and CwF already implements it — `.cwf/rules-inject.txt` *is* that mitigation. The corpus
endorses the **mechanism**; CwF's stricter position is about this particular **channel** being
unverified (absent from `script-hashes.json`, invisible to allowlist-based `validate`). Stated
explicitly so D6 does not read as unaware of the guidance it overrides.

### D7 — AR5 remedy hierarchy: remove the cause before hiding the output
Ordered, most-preferred first. A lower remedy is used only when the ones above it do not apply,
and the reason is recorded.

1. **Remove the cause.** The noise is usually stale data, not chatty design.
2. **De-duplicate.** Emit once per distinct condition per invocation.
3. **Quiet flag.** Reserved for output that is legitimately voluminous and unavoidable.

Two hard constraints on all three:
- **Diagnostics are never suppressible.** Integrity, validation, hash, permission and
  version-mismatch warnings must remain reachable; a `--quiet` flag that can reach them is not
  acceptable. This is the "surface security issues, never smooth them" position applied to
  output volume.
- **If a flag is ever added**, the helper suite shares one spelling (GNU long option), and the
  option, its `--help` text, and the docs land in the same change. If the sweep implicates many
  helpers, AR5 splits into its own task rather than growing a shared CLI module prematurely.

*Corrected exemplar.* An earlier draft attributed the version-mismatch block to
`context-manager location`. **That was wrong** — `location` emits zero warnings. Verified at
design time:

| command | version-mismatch blocks | other |
|---|---|---|
| `context-manager location` | 0 | — |
| `context-manager hierarchy 238` | 3 | 1 × `Use of uninitialized value` (a real Perl defect) |
| `task-context-inference` | **6** — the same three, emitted twice per invocation | — |

The cause is three `v2.0` headers in dormant task dirs 27–29 (remedy 1); the doubling in
`task-context-inference` is remedy 2. Neither needs a flag. Whether the warnings reach STDOUT
(and so the transcript) or STDERR is part of AR5's evidence.

### D8 — AR9's cut criterion is a cited rule, not taste
AR9 needs a test or exec applies judgement and calls it a verdict. The criterion adopted:
**would removing this line cause mistakes? If not, cut it** — with long explanations,
self-evident practices, and frequently-changing information as the named exclude classes.

- *Provenance*: this is from the `claude-code-best-practice` corpus at
  `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/`,
  `claude-md-design.md` § "What Belongs in CLAUDE.md". At first draft that corpus was **not**
  registered in `~/.cwf/best-practices.json`, so `best-practice-resolve` could not surface it
  and a reviewer read it opportunistically. **The gap was surfaced to the owner and has been
  closed** — `claude-code` is now a registered and active tag, and the corpus resolves for this
  task. The criterion below is therefore cited evidence, not recollection.
- *Two further Exclude rows bear directly on this task*:
  - "Detailed API documentation (link to docs instead)" — `CLAUDE.md` lines 23–51 are precisely
    that row, which makes AR9's funding a cited rule rather than a house-consistency argument.
  - "File-by-file descriptions of the codebase" — brushes against `## Architecture Overview`
    and `## System Integration`. But the **Include** column carries "architectural decisions
    specific to your project", which protects them. **Examined and retained**; stated here so
    exec does not re-derive the tension and over-cut.
- *The `@import` trap*: `@path/to/import` is CLAUDE.md's import syntax and is described as
  keeping the root concise — but an import is **pulled into the every-turn load**. Relocating
  via `@import` scores **zero** under the bytes × (turns − reads) test while `CLAUDE.md`'s own
  byte count falls, so it would pass AC7 while making the surface bigger. It is the single
  cheapest way for exec to invert this task's goal and still show a green gate. Pointers are
  backtick path references, never `@` imports.
- *AR9's funding pairing*: `CLAUDE.md` lines 23–51 are a ~1.9KB enumeration of skills that
  duplicates each skill's own frontmatter description — and the file's own `## Conventions`
  section already argues against exactly this shape ("Read the directories, not a list here",
  written after such a list fell out of date). Cutting it funds AR10's addition and leaves the
  8,788-byte baseline net lower. Without this pairing AR10 arrives at exec unable to satisfy
  NFR1, and stalls.
- *Relocation is measured honestly*: moving text from `CLAUDE.md` into a skill reduces the
  per-turn count by construction, so AC7 would pass automatically. The Structural argument must
  therefore be expressed as **bytes × (turns − reads)**, not bytes removed. A destination read
  once per phase by every workflow run saves nearly nothing.

### D9 — Subagent `model:` pinning is designed, not decided
- **In scope**: recording that no agent definition pins a model, and what that costs.
- **Out of scope for implementation**: pinning any model on any reviewer. That moves a gate to
  a model that may not do the job — weakening-in-place, which FR8 reserves to the owner.
- **The escape hatch has an empty domain.** All ten definitions in `.claude/agents/` are
  reviewers, so AR12 collapses to **unconditionally backlogged**; exec need not sweep for
  exceptions. `cwf-plan-reviewer-security` and `cwf-security-reviewer-changeset` are out of
  scope for pinning under any reading.
- **The corpus supports this position and supplies the citation.**
  `workflow-patterns-design.md` § "Model Selection Strategy" states that an agent with no
  explicit model runs on the main session's model, and makes the pinning case for **noisy,
  mechanical, high-volume** work — log trawling, output filtering. CwF's ten definitions are
  judgement gates, not mechanical trawls, so the corpus's own rationale does not reach them.
  D9 therefore rests on a citation rather than on FR8 alone.
- That also settles D9's open question: AR12 becomes **backlogged with recorded guidance** for
  `.cwf/docs/conventions/subagent-tool-selection.md` — "reviewers deliberately do not pin a
  model, because …" — rather than backlogged with no doc change. Exec cites
  `workflow-patterns-design.md` in the `backlog-manager add` body.

### D10 — The source's own priority ranking, recovered from the infographics
The pasted text this task froze its AR set from is the article's **prose**. The article also
carried infographics whose content never made the text copy, and they contain a ranking the
prose does not state. Recovered via
`/home/matt/analysis/claude-code-best-practice/explainers/session-token-economics.md`.

**Anthropic rank four causes, in this order:**

| # | cause | fix they name | our ARs |
|---|---|---|---|
| 1 | **Long sessions** — every turn re-sends everything before it, so this is where most of a session's tokens go | `/clear` between tasks; `/compact` when the earlier part of a task is done | AR1, AR8 |
| 2 | **Too much in the context** — unneeded files, noisy output, previous-task leftovers, unused MCP servers | `@`-mention, quiet flags, `/context` audit, `/mcp` | AR3, AR4, AR5a, AR5b, AR7, AR9, AR10, AR16 |
| 3 | **A bigger model or higher effort than the task needs** — multiplies everything else, and both settings persist between sessions | `/model` and `/effort` deliberately at session start | AR2, AR12 |
| 4 | **Breaking the prompt cache** — mid-conversation switches, or returning after expiry, re-prefill at ×1 instead of ×0.1 | switch at a cheap moment; `/compact` *before* a break, not after | AR13, AR15 |

**What this changes.** The AR set is not reopened — a ranking is not a new recommendation, and
FR1's amendment rule is for missing items, not for ordering. But three consequences follow:

- **The ordering is now evidence, not taste.** Where exec must choose what to do first or what
  to cut, rank 1 and 2 come before 3 and 4. The apply-set is already concentrated in rank 2
  (eight of sixteen ARs), which is a reassuring alignment rather than a coincidence.
- **AR2 and AR12 sit in rank 3, and AR13/AR15 in rank 4** — the two lowest bands. This does not
  demote them, but it does mean neither is worth acquiring risk for. It independently supports
  D9's refusal to pin a model on a reviewer: rank 3's fix is "choose deliberately at session
  start", not "pin the fleet down-model".
- **CwF's own controllable surface is almost entirely rank 2**, which is the band Anthropic put
  second of four. The largest lever (rank 1, session length) is an operator habit CwF can
  document and cannot enforce — consistent with 236's finding that the biggest lever available
  was outside CwF entirely.

**A framing correction this task must absorb.** The same source states: *"Efficiency here does
not mean using fewer tokens overall. It means the tokens you spend go towards the thing you
asked for."* NFR1 is a byte-minimisation gate, and that is defensible **for the per-turn surface
specifically**, because bytes re-sent on every turn regardless of relevance are overhead by
construction. But the framing must not leak into the operator guidance FR3 delivers: guidance
that reads "minimise tokens" would misstate the source and would push an operator toward
under-reading files, which costs more. Guidance says *spend them on the thing you asked for*.

**A second registration gap, surfaced not fixed.** This explainer lives at
`/home/matt/analysis/claude-code-best-practice/explainers/`, a **sibling** of the registered
`best-practice-analysis/` path — so `best-practice-resolve` cannot reach it and no reviewer has
seen it. Same class as the gap closed earlier in this phase, and outside this repo. The owner's
call; recorded here so the next reader knows the corpus is larger than what resolves.

## System Design

### The recommendation set (AR1–AR16)

Frozen per FR1; AR16 was **appended** during design review under FR1's amendment rule (reason
recorded in its row). `src` is `tldr` (quoted verbatim in `b-`) or `body` (condensed copy).
Kind is **I**nspected (with its class) or **O**perator-guidance per D2. **No verdicts are
assigned in this phase** — `expected` is the design-time hypothesis, recorded so that a
divergence at exec is visible rather than absorbed.

| ID | recommendation | src | kind | expected | candidate home if actionable |
|---|---|---|---|---|---|
| AR1 | `/clear` between tasks | tldr | O | Partial | `.cwf/docs/conventions/session-hygiene.md` (has `## When to /clear`) |
| AR2 | Set model **and effort** before starting; avoid mid-session changes | tldr | O | Actionable | `.cwf/docs/conventions/session-hygiene.md` |
| AR3 | `@`-mention files rather than naming them | tldr | O | Operator-only | — (a user-message mechanism; no CwF file can perform it) |
| AR4 | Mention a file once — re-mentioning attaches a second copy | body | O | Operator-only | `.cwf/docs/conventions/session-hygiene.md` if AR3 lands |
| AR5a | Quiet flags on noisy commands — the **rule** | tldr | O | Actionable | `.cwf/docs/conventions/shell-hygiene.md`, which owns low-noise command idioms and delegates the catalogue to `.cwf/docs/skills/cwf-agent-shared-rules.md#blocking-bash-anti-patterns` |
| AR5b | Noisy helper output — the **defect** | tldr | I: helper output | Actionable | the helpers themselves, under D7's hierarchy |
| AR6 | Run noisy work in a subagent | tldr | I: subagent config | Honoured | `.cwf/docs/conventions/subagent-tool-selection.md` if guidance results |
| AR7 | `/context` once in a fresh session to see what is loaded | tldr | I: per-turn surface | Actionable | `.cwf/docs/conventions/session-hygiene.md` |
| AR8 | `/compact` **before** a break, not after — the cache expires (1h subscription, 5m API key) and **every turn resets the clock**, so summarising is far cheaper while the conversation is still cached | tldr | O | Partial | `.cwf/docs/conventions/session-hygiene.md` — **vendor-stated-and-unverified** |
| AR9 | Keep CLAUDE.md to specific instructions; move workflow-specific ones into skills | body | I: per-turn surface | Partial | `CLAUDE.md`, per D8's criterion and D5's floor |
| AR10 | A `## Compact instructions` section in CLAUDE.md — **exact heading**, harness-keyed; governs **auto**-compaction as well as manual `/compact` | body | I: per-turn surface | Actionable | `CLAUDE.md`, funded by AR9, constrained by D5 |
| AR11 | Turn off unneeded MCP servers (`/mcp`) | body | O | Operator-only | `.cwf/docs/conventions/session-hygiene.md` |
| AR12 | Pin `model:` on a repeatedly-used subagent definition | body | I: subagent config | Actionable → **backlogged** per D9 | `.cwf/docs/conventions/subagent-tool-selection.md` |
| AR13 | Cache-key hygiene: model/effort/fast-mode changes re-prefill. `opusplan` switches model on **every entry to and exit from** plan mode; turning fast mode *off* is free; the cheap moments are session start and just after `/clear` | body | O | Operator-only | `.cwf/docs/conventions/session-hygiene.md` — **vendor-stated-and-unverified** |
| AR14 | Run `/loop` from a separate fresh session | body | O | Operator-only | `.cwf/docs/conventions/session-hygiene.md` |
| AR15 | `BASH_MAX_OUTPUT_LENGTH`, `MAX_THINKING_TOKENS`, `ENABLE_PROMPT_CACHING_1H` | body | O | Operator-only | `.cwf/docs/conventions/session-hygiene.md`, **advisory only** — see below |
| AR16 | Path-scoped rules files should load conditionally, not every turn | body | I: per-turn surface | Unknown | `.claude/rules/cwf-workflow-files.md` — **appended during design review**; see below |

**AR11 is Operator-only, not Not applicable.** An earlier draft reasoned "CwF ships no MCP
server". That is true and beside the point: the recommendation is about MCP tool *definitions*
loaded into the operator's session consuming per-turn tokens — the same kind of habit as AR7.
Classing it Not applicable would have dropped it from the FR3 delivery set. (Exec note: the
`.mcp.json` at the repo root is a sandbox `/dev/null` bind mount, not a CwF artefact — do not
cite it either way.)

**AR15's consequence is gate-specific, per FR3 — with one mechanism corrected.**
`MAX_THINKING_TOKENS` lowers reviewer quality; that is well supported. **`BASH_MAX_OUTPUT_LENGTH`
does not truncate** — an earlier draft said it "can silently truncate the tail of a
`cwf-manage validate`". The corpus describes it as a character threshold (30,000 by default)
past which output is **written to a file, with a preview and the path entering the
conversation**. The risk is real but different: spill-and-not-followed, where an agent reads
the preview and never opens the path. Guidance must state that mechanism, not truncation, or a
false claim lands in an installed convention doc. Both are not to be tuned down on sessions
running implementation-exec or testing-exec.

**AR16, appended.** `.claude/rules/cwf-workflow-files.md` carries scoping frontmatter
`globs: ["implementation-guide/**/{a,b,c,d,e,f,g,h,i,j}-*.md"]`, yet its body is present in the
project-instruction block of sessions with no workflow file under edit — this session included.
The observable fact is that 601 bytes load unconditionally.

**The corpus supplies a named candidate: `paths:`.** `claude-md-design.md` § "Path Scoping"
and `GLOSSARY.md` both state that rules files scope via a `paths:` block and that *"files
without a `paths` block load every session"* — which is exactly the observed symptom. AR16's
hypothesis is corroborated rather than merely suspected.

**It remains a candidate, not the answer.** That corpus section is attributed to a community
source, not to Anthropic's documentation, so the verification bar is unchanged: exec confirms
against Claude Code's own documentation (the corpus itself cites the memory docs) before
changing anything, and records **Unknown** if it cannot. Two further points for exec:
- The corpus's glob examples are ordinary file patterns, so the concern is the **key**, not
  glob syntax generally — **except** the brace-alternation form `{a,b,…,j}-*.md`, which no
  corpus example exercises. A supported key with an unsupported glob is precisely the
  fail-open, no-diff failure D-space's activation check exists to catch, so brace support is
  verified explicitly, not assumed.
- If the scoping binds, the fix removes 601 bytes from the unconditional surface at near-zero
  cost — the cheapest item in the set, and the corpus's own preferred remedy shape (make rules
  appear only when relevant, rather than delete them).

### Component overview
Three inspection targets and one output. There is no runtime system.

- **Per-turn surface** (D3's fixed part) — AR7, AR9, AR10, AR16.
- **Helper output** (`.cwf/scripts/command-helpers/`) — AR5b, under D7.
- **Subagent configuration** (`.claude/agents/`) — AR6, AR12.
- **Output**: the verdict table (FR2) and the twelve-row reconciliation table (FR4), both in
  `f-implementation-exec.md`.

The skill instruction surface (81KB, of which `.cwf/docs/skills/security-review.md` is 22KB)
is **not** an inspection target. An earlier draft listed it as a fifth component judged for
"AR9's spirit" with no AR, no measurement and no output — an unbounded scope generator. 236's
F14 already measured its read frequency; nothing here re-measures it, and any consolidation
remains 236's candidate 3, reconciled under FR4 rather than acted on.

**Corpus-sourced levers deliberately outside the AR set.** The AR set derives from one post, and
the frozen denominator is not reopened for material the post does not contain. But the corpus
surfaces three levers that would otherwise read as oversights to the next reviewer holding it,
so they are **routed to the backlog**, not silently absent:
- **`context: fork`** — per-skill frontmatter that runs a skill in an isolated subagent and
  discards its intermediate reads. CwF controls that frontmatter and ships an 81KB skill
  surface, so this is the corpus's principal context lever for skills and the most substantial
  of the three.
- **`/rewind`** — free, against `/compact` which always costs; a cheaper habit than AR8's.
- **`/btw`** — absent from the AR1/AR8 session-hygiene rows.

### Data flow
1. `b-`'s quoted TL;DR and the condensed copy → the frozen AR1–AR16 table (this file).
2. Each AR → inspected class or `session-hygiene.md` (D2) → verdict + citation.
3. Verdicts → partition into applied / backlogged (FR5).
4. Applied set → edits to existing files → byte re-measurement against D3's fixed part → AC7.
5. Backlogged set → `backlog-manager add`.
6. Verdicts ∪ 236's candidates ∪ R11/R12/R13 → twelve-row reconciliation table (FR4).

## Interface Design

No API. Two table shapes.

**Verdict row** — one per AR, in `f-implementation-exec.md`:
```
| AR<n> | <recommendation> | <src: tldr|body> | <verdict: Honoured|Partial|Actionable|
  Operator-only|Not applicable|Unknown> | <citation path, or reason if Unknown> |
  <disposition: applied <ref> | backlogged <ref> | n/a> |
```
The disposition column makes FR5's partition mechanically checkable, and is where a **Partial**
verdict records its remainder.

**Reconciliation row** — twelve, per FR4:
```
| <236 candidate 1-5 | BACKLOG item> | <what this audit adds> | <action: adopted here |
  left with owner | not bearing> |
```

## Constraints
- The five-reviewer changeset MAP judges this task's own changeset; changes must be legible to
  reviewers reading the alignment set, not just to this session.
- Any edit to a hash-recorded path refreshes its entry in the same commit (D4); if an edit
  widens a target's stated scope, its `## Index Entry` is updated to match (FR3).
- `CLAUDE.md` is repo-local and is **not** seeded downstream — checked against FR7's mechanism
  test; the settings seed carries `settings.json` content, not `CLAUDE.md`.
- Text landing in `session-hygiene.md` from AR8, AR13 or AR15 carries the
  **vendor-stated-and-unverified** label required by NFR5. Cache TTLs and cache-key composition
  are harness internals asserted by the post alone, and the corpus is **not** independent
  confirmation — it traces the same TTL claim to the same post, so the label stands.
  - *Withdrawn*: an earlier draft argued that "`ENABLE_PROMPT_CACHING_1H` existing at all is
    evidence the default is not simply an hour". The corpus contradicts this — the variable
    brings **API keys** up to an hour, which subscriptions already have. The inference was
    wrong and does not carry into any guidance text.
- Intra-repo references use full repo-relative paths in backticks
  (`docs/conventions/cross-doc-references.md`), including in the candidate-home column above,
  which exec copies verbatim into `f-`.

## Decomposition Check
- [ ] **Time**: >1 week?
- [ ] **People**: >2 people on different parts?
- [x] **Complexity**: 3+ distinct concerns?
- [ ] **Risk**: high-risk components needing isolation?
- [ ] **Independence**: parts workable separately?

**One signal, down from two.** The design collapses the apply-set: AR3, AR4, AR11, AR13, AR14,
AR15 produce no CwF change; AR12 is reserved to the owner (D9); the remainder lands in
`.cwf/docs/conventions/session-hygiene.md`, `CLAUDE.md`, `.claude/rules/cwf-workflow-files.md`,
and whichever helpers AR5b implicates. **Recommendation: do not decompose.** Revisit only if
AR5b's sweep turns out to touch many helpers, which splits off cleanly (D7).

## Validation
- [ ] AR1–AR16 covers all six TL;DR bullets (AC1) — AR1, AR2, AR3, AR5a+AR5b+AR6, AR7, AR8
- [ ] Every AR names a kind and a candidate home or an explicit "—"
- [ ] The per-turn set is enumerated and split fixed/path-dependent, with AC7 scoped to the
      fixed part (NFR1)
- [ ] No design decision requires a new file (D1)
- [ ] No design decision reduces a gate's coverage or evidence, in place or otherwise (FR8, D9)
- [ ] No prohibition or guard-rail is relocated off the per-turn surface (D5)
- [ ] No instruction text is relocated into a per-turn injection artefact (D6, NFR4)
- [ ] AR8/AR13/AR15 text carries the vendor-stated-and-unverified label (NFR5)
- [ ] Every hash-recorded path edited has its entry refreshed in the same commit (D4)

## Plan-review adjudications
- `plan-mechanical-check` reported one `path-high` finding: `~/.claude/CLAUDE.md` "does not
  exist". **False positive** — the checker does not expand `~`; the file exists and is the
  operator's global instruction file. No change.
- **Best-practice corpus resolution — raised and closed mid-phase.** The first design review
  resolved only `golang`, `postgres` and `perl`, two of which have no bearing on a
  markdown-and-config task, while the on-topic `claude-code` corpus was unregistered in
  `~/.cwf/best-practices.json` and therefore unreachable by any CwF task. Surfaced to the owner,
  who registered it as an active tag. The design and implementation plans were then **re-reviewed
  against the now-resolvable corpus**, which corrected two factual claims in this file
  (`BASH_MAX_OUTPUT_LENGTH` spills rather than truncates; the `ENABLE_PROMPT_CACHING_1H`
  inference was wrong), supplied AR16's `paths:` candidate, and added the `@import` trap, the
  D6 override note, and the D9 citation. Recorded here because the earlier state of this file
  asserted a config defect that no longer exists.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 238
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Eight of the ten decisions survived implementation unchanged. Three were found wrong by
executing them, all in the same area — D3 and D4 both assumed the per-turn artefacts were
this repo's alone, when `.claude/rules/cwf-workflow-files.md` is integrity-tracked, ships
downstream via `install-manifest.json`, and the manifest is itself hash-recorded. The
corrections were made in-phase rather than deferred.

D5 (the guard-rail floor) and D7 (remove the cause before hiding the output) both held
under pressure and each blocked a change that would otherwise have looked like a saving.
D8's cited cut criterion is what made the CLAUDE.md trim defensible when the first pass
failed its byte gate: the content cut was content D8 had already condemned.

## Lessons Learned
D10 — recovering the source's own priority ranking from its infographics — changed the
shape of the work. Without it the recommendations were a flat list and the apply-set would
have been chosen by whatever was easiest. With it there was an ordering to defend.

The design errors clustered in exactly one place: assumptions about *reach* — who sees a
file and when. Nothing else in the design was wrong. That is worth generalising: for a
system that ships itself, "which audience does this bind?" deserves explicit verification
per file rather than inference from its directory.
