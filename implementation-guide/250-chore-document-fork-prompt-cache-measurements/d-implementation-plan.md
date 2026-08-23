# Document fork prompt-cache measurements - Implementation Plan
**Task**: 250 (chore)

## Task Reference
- **Task ID**: internal-250
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/250-document-fork-prompt-cache-measurements
- **Template Version**: 2.1

## Goal
Write the measured fork prompt-cache finding into CwF's shipped documentation as a
dated, build-stamped record that cites Task 240 for what 240 already settled, and
point the reviewer fan-out rule at it — without changing any reviewer's behaviour.

**Scope widened by owner decision (D6)**: the task also corrects the stale cache-TTL
claim at all four sites the open backlog item names, and retires that item. Still
documentation-only — no code, no reviewer behaviour change — but it is now two
deliverables, and `e-testing-plan.md` gates them separately.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

---

## Step 0 — Capture the source data into this file, first

**This step runs before anything else and its output is this section.** The nine-fork
table exists only in the measuring session's context and in
`~/.claude/projects/` JSONL that rotates. The exec phase runs in a fresh session with
neither. Recorded here, in a committed file, the data survives independently of both.

### 0a. Raw per-fork observations

Shared parent context ≈68k tokens, built by reading two large Task 249 files
(`c-design-plan.md`, 33,278 bytes; `f-implementation-exec.md`, 36,699 bytes). All
values are `message.usage` fields from the forks' own subagent transcripts. Every
`cache_creation` value below is `ephemeral_5m_input_tokens`; `ephemeral_1h_input_tokens`
was zero on every fork request.

| Run | Launch pattern | Fork | `cache_creation` (5m) | `cache_read` | first-request total |
|---|---|---|---|---|---|
| A | same turn, ≈2s apart | 1 | 67,802 | 0 | 67,802 |
| A | | 2 | 48,232 | 19,529 | 67,761 |
| B | staggered 27s | ALPHA | 67,878 | 0 | 67,878 |
| B | | BETA | 50,490 | 19,529 | 70,019 |
| C | same turn, 5 forks | 1 | 67,867 | 0 | 67,867 |
| C | | 2 | 48,342 | 19,529 | 67,871 |
| C | | 3 | 48,342 | 19,529 | 67,871 |
| C | | 4 | 48,339 | 19,529 | 67,868 |
| C | | 5 | 48,339 | 19,529 | 67,868 |

### 0b. Supporting corpus observations

- **TTL split (this session's own check)**: across the session corpus, main-conversation
  requests recorded `ephemeral_1h_input_tokens` on 10,837 requests and subagent requests
  recorded `ephemeral_5m_input_tokens` on 10,221, with zero crossover in either
  direction. **This reproduces Task 240 V1 and does not supersede it** — see D6.
- **The shared head is not a constant**: the value 19,529 appears in 6 of 400 subagent
  transcripts in the corpus, all of them today's forks. Neighbouring sessions cluster at
  other values (19,358; 19,446; 19,462), so the figure is session- and
  config-scoped.

### 0c. Derived arithmetic, shown

Multipliers: cache write `1.25×` base input, cache read `0.1×` (the same page and the
same multipliers Task 240 V4 uses, so the two records are comparable).

Run C, forked, in base-input-token equivalents:

```
writes  261,229 × 1.25 = 326,536
reads    78,116 × 0.10 =   7,812
                  total ≈ 334,348
```

Run C, naive unforked baseline — five agents each writing the full 67,867 prefix with
no sharing at all:

```
writes  339,335 × 1.25 = 424,169
```

**Saving against the MAP's first-request write: ≈21.2%.** Forks share 19,529 of a
≈67,870-token prefix, i.e. **28.8% of the prefix**.

**A ≈1.5% figure was stated earlier in the originating session and is NOT reproducible
from this table.** It was almost certainly computed against a whole-session denominator
rather than a first-request one. Task 240 V4 hit exactly this class of error, corrected
itself in place, and responded by stating its saving against **both** denominators —
≈5.5% of first-request write and ≈0.5% of whole-run write for the same change.

**Acceptance rule for this task**: the record states the first-request figure above,
whose derivation is shown. It states a whole-run figure **only if** exec re-derives it
from the transcripts (still on disk at time of writing) with the arithmetic shown the
same way. If exec cannot re-derive it, the record says so and carries the first-request
figure alone. **No unsourced percentage ships.**

### 0d. What this means for the conclusion

≈21% of first-request write is **larger** than the ≈5.5% Task 240 V4 sized for aligning
reviewer tool grants — so "keep typed reviewers, do not fork" **cannot** rest mainly on
the cache arithmetic, as the previous draft of this plan had it. The conclusion now
rests on the three structural reasons (see Step 1), with the cache arithmetic recorded
as what it is: a real but modest saving that the structural costs outweigh.

---

## Resolved Open Decisions

The plan phase left five decisions open. Plan review reopened two of them and added a
sixth. Resolutions below supersede the previous draft.

### D1 — Placement: `.cwf/docs/fork-prompt-cache.md` (**revised**)

**Previous draft said** `.cwf/docs/reference/`. That was wrong. `.cwf/docs/reference/`
is not a general reference tree — it is the registered slot for **helper** reference
docs keyed by helper name:

- `docs/conventions/design-alignment.md` §1 table: `.cwf/docs/reference/<name>.md` for
  "Helper reference doc".
- `.cwf/docs/skills/skill-reference-convention.md` states the distinction explicitly, so
  it is not inferred: a helper reference doc "answers 'where did these bytes come from
  and what was changed in them?'".
- `.cwf/docs/glossary.md` spells it `<helper-name>.md`.

`fork-prompt-cache` names no helper and answers neither question. The previous draft
reasoned from the *shape* of `cwf-markdown-reader.md` and never reached the registry
entry that owns the directory.

**Resolved**: `.cwf/docs/fork-prompt-cache.md`, alongside `.cwf/docs/sandboxing.md` —
already the "platform CwF runs on, not CwF's own source" class, already unregistered,
already `0600`/`100644`. Its `## Limitations (read before relying on this)` heading is
also the right precedent for this record's caveat section.

`.cwf/docs/` rather than `docs/` because the finding is about the platform, not CwF's
source: any CwF-using project fanning out subagents faces the same question.
`scripts/install.bash` lays `.cwf/` down wholesale with `cp -r`, so no manifest entry
is needed.

### D2 — Hash registration: no, on this file's own reasoning (**restated**)

The previous draft inherited the policy stated *about helper reference docs* in
`cwf-markdown-reader.md`. With D1 revised, that class no longer applies, so the
conclusion is restated on its own terms — it must not stand or fall with D1.

**Resolved: not registered.** Verified mechanically: neither `.cwf/docs/sandboxing.md`
nor `.cwf/docs/skills/plan-review.md` is in `.cwf/security/script-hashes.json`, so
Step 2's edit triggers no hash cycle. The record states no rule any agent must obey and
bounds no accepted risk; it is a dated measurement designed to be superseded by a later
measurement, and registration would put a hash-update cycle in front of exactly the
update the file exists to receive.

**Scope note after D6**: this decision governs **the new record only**. The folded-in
D6 work edits `session-hygiene.md`, which **is** registered, so that half of the task
does run a hash cycle — see Files to Modify and Step 3. The two halves of this
changeset sit on opposite sides of the allowlist, which is why `e-testing-plan.md`
gates them separately.

**Consequence, stated so the choice is legible**: `cwf-manage validate` is
allowlist-based and will not see this file at all — it cannot report the record as
correct, wrong, or missing. Step 4 therefore supplies its own gates rather than
treating a green `validate` as coverage.

**On the security column's objection**: it correctly noted that a file carrying the
`useExactTools` / Bash-carve-out rationale *would* carry a security disposition, which
would cut against "purely descriptive". D4 resolves that by not putting the rationale in
this file at all — it is cited, not restated (see Step 1). The objection is answered by
removing the content, not by overruling it.

### D3 — Probe script: prose method, not committed (**kept, narrowed**)

**Resolved**: no script committed. The record's `## Method` section does **not** restate
the field-by-field recipe — that already exists at
`implementation-guide/240-.../f-implementation-exec.md` V4 and at `BACKLOG.md:3948`, and
a third copy is the duplication this task's own criterion 6 forbids. The record names
the transcript layout and the four `usage` fields, then cites 240 V4's fuller recipe
(which additionally covers `attributionAgent`, `sessionId`, and the `agentType` join
from `agent-<id>.meta.json`).

**Not doing**: rewriting `BACKLOG.md:3948` to point here. That paragraph belongs to a
different open backlog item — 240 V4's unresolved half, about extending the shared
segment between *typed* reviewers — whose recipe serves that item's own next step.
Editing another open item's body to serve this one couples two items for no gain.

**Fenced as human-only** (security column, FR4(e)): the method reads
`~/.claude/projects/**/*.jsonl` — repo-external transcripts containing arbitrary text
from every project in that tree. Safe as specified, because the reader is a human
summing integers. The record must say so in the required form: *safe here because the
reader is a human summing numeric counters; audit any future use where an agent
performs the read.* It must add that any automation emits only the numeric `usage`
counters and never echoes transcript text, headings, or paths into agent context, and
that transcripts outside the project under measurement are out of scope. This matters
because `cwf-agent-shared-rules.md` already tells reviewers to decline repo-external
paths met in their inputs, and a shipped CwF doc naming one unqualified would cut
against a rule CwF states elsewhere.

### D4 — Index Entry block: **dissolved** by D1

`.cwf/docs/sandboxing.md` carries no `Index Entry` block, and `alignment-resolve` does
not scan the `.cwf/docs/` top level. No block is added. This also removes the defect two
columns independently flagged: `cwf-markdown-reader.md`'s parenthetical opens "This is a
**helper** reference doc", which would have asserted a false category if copied
"exactly" as the previous draft instructed.

### D5 — Re-measurement trigger: an in-file build check, not a backlog item (**revised**)

The previous draft declined a tracked item because "the record's own caveat carries the
instruction". The robustness column correctly observed that nothing observes the build
changing, so the risk `a-task-plan.md` names was mitigated by the one option with no
trigger.

**Resolved**: put the actuator where the reader already is. The record opens with a line
the reader acts on by reading it — in substance: *these numbers were taken on Claude
Code 2.1.240; if your `claude --version` differs, treat them as unverified and
re-measure by the method below.* That converts a passive date stamp into a check
performed at the moment of reading, with no tracked item to go stale.

### D6 — The contradicting shipped sentence: **fold in, all four sites** (owner-decided)

> **Owner decision, 2026-08-22**: "fold it." The recommendation below to cite rather
> than fold is **superseded**. It is kept in place because its reasoning still binds the
> *shape* of the fix: the backlog item says "Fix all four together", so folding in means
> all four sites, not the one in this repo. Doing one would repeat the error the item
> itself criticises.

**Resolved**: this task corrects the claim at every site the backlog item names, and
retires `BACKLOG.md:3960`.

The four sites, verified present on 2026-08-22 (two line numbers have drifted from the
values the backlog item records — cited below as found, not as filed):

| # | Site | In repo? | Current text |
|---|---|---|---|
| 1 | `.cwf/docs/conventions/session-hygiene.md:62` | **yes** | "Stated lifetimes are an hour on subscription plans and five minutes on API-key auth", under a `Vendor-stated and unverified` banner |
| 2 | `~/analysis/claude-code-best-practice/best-practice-analysis/GLOSSARY.md:49` | no | "…letting the cache expire (1 hour on a subscription, 5 minutes on an API key)…" inside the **definition** of prompt caching |
| 3 | `~/analysis/claude-code-best-practice/explainers/session-token-economics.md:83` | no | "Cache expires after 1 hour on a subscription, 5 minutes on an API key (`ENABLE_PROMPT_CACHING_1H=1` makes it an hour)" (backlog records this as `:89`) |
| 4 | `~/analysis/claude-code-best-practice/best-practice-analysis/context-management-implementation.md:46` | no | "Extends the prompt cache TTL to an hour on an API key (subscriptions already get an hour)" (backlog records this as `:51`) |

**Sites 2–4 are outside this repository.** They live in the owner's best-practice
corpus, which CwF reads at review time (via `best-practice-resolve`) but does not
version. They are corrected as part of this task's work, but they **cannot appear in
this task's changeset or commits**, and no CwF gate covers them. `g-testing-exec.md`
records their state explicitly so that "fixed" is not inferred from a clean CwF diff.
Site 3 is the highest-leverage of the three per the backlog item's own reasoning — a
definition entry is re-read and quoted forward more than prose — and site 2 is the
`GLOSSARY.md` definition it names for exactly that reason.

**The correction to make**, at all four: the sentence currently reads as though billing
mode alone determines the TTL. Task 240 V1 measured, in the same sessions and on the
same subscription, main-loop writes at 100.0% 1h and **subagent** writes at 0.0% 1h
across 4,737 records and 232 runs. So there are **two** axes — main-loop versus
subagent, as well as subscription versus API key — and a reader who knows only the
current sentence will infer from "subagent writes are 5m" that an API key was in use,
which is the one thing the run context rules out.

At site 1 the `Vendor-stated and unverified` label also goes: per
`implementation-guide/238-.../i-maintenance.md:45`, "the label is a debt marker, not a
permanent disclaimer", and Task 240 discharged the debt. The replacement cites Task 240
V1 and carries forward 240's one clause left unverified (`ENABLE_PROMPT_CACHING_1H`,
which was unset throughout and is the single lever that would reverse the conclusion).

**This does not make the new record redundant.** Sites 1–4 state the *TTL* rule; the
record states fork *prefix sharing*, which Task 240 never measured. The record still
attributes fact 1 to Task 240 rather than claiming it, and now cites the corrected
`session-hygiene.md` line rather than warning that it disagrees.

### D6 (superseded recommendation, retained for its reasoning)

`.cwf/docs/conventions/session-hygiene.md:62` ships "Stated lifetimes are an hour on
subscription plans and five minutes on API-key auth" under a
`Vendor-stated and unverified` banner. Task 240 V1 both verified and refined that:
main-loop writes 100.0% 1h and subagent writes 0.0% 1h in the **same** sessions on the
**same** subscription, across 4,737 records and 232 runs. The split is
main-loop-versus-subagent as well as subscription-versus-API-key. There is an open
backlog item for the correction at `BACKLOG.md:3960`, filed rather than applied because
Task 240's AC7 barred it from touching `.cwf/`.

The improvements column proposed folding that one-sentence fix into this task, since
this task edits `.cwf/` already and shipping two docs that disagree is the a-plan's own
Medium risk realised.

**Recommended: do not fold it in.** The backlog item names **four** sites and says
explicitly "Fix all four together", noting that Task 240's reconciliation "was again
discharged one site too narrowly". Two of the four are outside this repo
(`~/analysis/claude-code-best-practice/...`). Fixing one of four here would repeat the
precise error that item criticises, in a chore whose scope is one record.

**Instead**, and sufficient to avoid shipping a contradiction: the record attributes
fact 1 to Task 240 V1 rather than claiming it as a nine-fork finding, carries forward
240's named unverified clause on `ENABLE_PROMPT_CACHING_1H`, and names
`session-hygiene.md:62` as carrying older phrasing with a filed correction at
`BACKLOG.md:3960`. That is a pointer, not a duplicate, and it leaves no reader able to
believe the two agree.

**Outcome**: the owner chose to fold it in, and the "all four sites" condition above is
what the resolved D6 now implements.

---

## Files to Modify
### Primary Changes
- `.cwf/docs/fork-prompt-cache.md` — **new file**. The authoritative record.

### Supporting Changes
- `.cwf/docs/skills/plan-review.md` — one cross-reference sentence, inserted **after**
  the `| Column | subagent_type |` table (which ends at line 106) and before the
  "**Core prompt template**" paragraph, so the fan-out instruction at line 98 stays
  joined to its own table. The sentence carries **no percentage** — see Step 2.
- `.cwf/docs/conventions/session-hygiene.md` — line 62 rewritten to name both axes and
  cite Task 240 V1; the `Vendor-stated and unverified` banner at lines 52–54 amended so
  it no longer covers a claim that has been measured (D6, site 1).
- `.cwf/security/script-hashes.json` — **required**, because `session-hygiene.md` is a
  hashed path. `hash-updates.md` § "Plan-time disclosure" makes this a plan-time
  obligation: "Any implementation plan whose Files-to-Modify list includes a hashed
  path MUST list `.cwf/security/script-hashes.json` as a Supporting Change. The check is
  one grep … perform it during d-plan, not at f-exec when validate fires." Verified:
  the entry records `sha256 d29da13e…` and `permissions 0444`; the file is `0400` on
  disk. This supersedes the previous draft's claim that no hash cycle was engaged —
  that was true only while D6 was "cite, do not fold in".
- `BACKLOG.md` — the item at `:3960` retired via
  `.cwf/scripts/command-helpers/backlog-manager retire` (transactional; the same
  mechanism Task 240 used at its own Step 9). **Not** hand-edited.

### Outside the changeset (D6, sites 2–4)
Corrected as task work but not committed here, because they are not in this repo:
- `~/analysis/claude-code-best-practice/best-practice-analysis/GLOSSARY.md:49`
- `~/analysis/claude-code-best-practice/explainers/session-token-economics.md:83`
- `~/analysis/claude-code-best-practice/best-practice-analysis/context-management-implementation.md:46`

**Deliberately not modified** (named so the boundary is visible):
- Any `.claude/agents/cwf-*-reviewer-*.md` — no reviewer changes behaviour, tool set,
  effort, or model.
- `BACKLOG.md:3948` and `implementation-guide/240-.../f-implementation-exec.md` — see
  D3. The 240 exec file is an archaeological record and is not edited; `:3948` belongs
  to a **different** open item (240 V4's unresolved half) which this task does not
  touch. Retiring `:3960` must not disturb it — verified in Step 5.
- `.cwf/security/script-hashes.json` — see D2.

<!-- Deletes: none -->

## Implementation Steps

### Step 1: Write the record at `.cwf/docs/fork-prompt-cache.md`
- [ ] **Opening build check** (D5): the `claude --version` line, before any heading
      content, so it is read first.
- [ ] `## What this file is` — one paragraph. State the Forked Prefix Pattern's claimed
      saving **inline as a number**, not behind a citation: the record's primary reader
      is a CwF reviewer agent with `Read, Grep, Glob` and no network, for which a link
      is a dead end that fails silently. Keep any URL as attribution only.
- [ ] `## Observation window` — a table carrying date **2026-08-22**, Claude Code build
      **2.1.240**, model, effort level, tool set, interactive subscription session,
      **fast-mode state**, and the value or absence of **`ENABLE_PROMPT_CACHING_1H`**.
      The last two are part of the cache key; without them a future re-measurer cannot
      distinguish a platform change from a config difference, which defeats the
      record's own instruction to treat divergence as new data.
- [ ] `## Method` — transcript layout and the four `usage` fields, the human-only fence
      and no-echo constraint (D3), and a citation to 240 V4's fuller recipe. No command
      line. If any command line is added, `shell-hygiene.md` and `tmp-paths.md` bind:
      no heredoc, no `perl -e '<inline>'`, chmod-and-execute from the scratch parent.
- [ ] `## What was measured` — the Step 0a table with its columns **named explicitly**
      (run, launch pattern, fork, `ephemeral_5m`, `cache_read`, first-request total),
      plus the Step 0b corpus observations. A merged `cache_creation` column could not
      support the TTL fact, and no launch-offset column could support the staggering
      fact; both are now columns.
- [ ] `## What it means` — the six facts, each tied to rows that support it. Fact 1 is
      **attributed to Task 240 V1** with 240's unverified `ENABLE_PROMPT_CACHING_1H`
      clause carried forward, and the Step 0b figures given as this session's
      reproduction of it, not as its basis (D6).
- [ ] `## How this compares to Task 240` — 240 V4 measured tool-identical typed
      reviewers already sharing **4,074** tokens (Bash-granted) or **2,407** (not) on
      their first request, with the tool-divergent sibling reading **0**. Forks share
      **19,529**. State the comparison plainly: forking raises sibling sharing by
      roughly 4.8× over today's typed agents.
- [ ] `## Why CwF's reviewers are not forks` — lead with the **structural** reasons,
      per Step 0d: five distinct reviewer bodies collapse into one parent system prompt;
      `useExactTools` propagates the security reviewer's `Bash` grant to all five; forks
      are unavailable in non-interactive (`--print`/SDK) sessions, so a forked MAP would
      break in CI while working locally. **Cite** `.cwf/docs/skills/alignment-review.md`
      § "Why these agents have no Bash" and `.cwf/docs/conventions/subagent-tool-selection.md`
      for the tool-grant reasoning rather than re-arguing it — those two files own it.
      Then give the cache arithmetic as the *new* contribution, stated against both
      denominators per Step 0c, and say plainly that it is a real saving the structural
      costs outweigh — not a negligible one.
- [ ] `## Limitations (read before relying on this)` — the caveat, in its own words:
      Claude Code's behaviour has changed before; these are nine forks in one session on
      one build with one configuration; the 19,529 head is session/config-scoped, not a
      constant (6 of 400 transcripts, neighbours at other values); re-measure by the
      method above when the build changes, and treat divergence as new data rather than
      as an error in this file.

### Step 2: Cross-reference the fan-out rule
- [ ] Insert one sentence into `.cwf/docs/skills/plan-review.md` after the column table,
      pointing at `.cwf/docs/fork-prompt-cache.md` for why the MAP is distinct typed
      agents rather than forks of a context-loaded parent.
- [ ] **No percentage in that sentence.** The record is designed to be re-measured; a
      number copied into an instructive file goes stale with nothing pointing at it.
      Wording of the shape: "the columns are distinct typed agents rather than forks of
      one context-loaded parent; the token trade-off was measured — see
      `.cwf/docs/fork-prompt-cache.md`."

### Step 3: Correct the TTL claim at all four sites (D6)

Runs **after** Steps 1–2, so the record exists for the corrected sentences to cite.

- [ ] **Site 1 — `.cwf/docs/conventions/session-hygiene.md`.** Rewrite line 62 to name
      both axes: main-loop versus subagent, as well as subscription versus API key.
      Cite Task 240 V1 at
      `implementation-guide/240-discovery-subagent-cache-write-ttl-and-prefix-sharing/f-implementation-exec.md`
      and carry forward its unverified `ENABLE_PROMPT_CACHING_1H` clause.
- [ ] **Site 1, the banner.** The `Vendor-stated and unverified` block at lines 52–54
      covers the whole `## Timing a /compact` section, but only line 62 has been
      measured — lines 56–61 (cache-clock behaviour, `/compact` timing) have **not**.
      Do not delete the banner wholesale: narrow it so it no longer claims line 62 is
      unverified while still covering the bullets that remain vendor-stated. Deleting it
      outright would silently promote two unmeasured claims to measured.
- [ ] **Sites 2–4** — apply the same two-axis correction in the owner's best-practice
      corpus. These are outside the repo: no commit, no CwF gate. Record each one's
      before/after state in `g-testing-exec.md` so completion is evidenced rather than
      inferred from a clean CwF diff.
- [ ] **Hash cycle for site 1**, per `hash-updates.md` § "How (mechanical, in order)"
      and § "Pre-refresh verification":
      1. `git log --oneline <last-hash-set-commit>..HEAD -- .cwf/docs/conventions/session-hygiene.md`
         first — confirm the intervening commits are the known, intended modifications
         for **this file**, not an assumed-shared baseline.
      2. `chmod u+w` the file (recorded `0444`, on disk `0400`), make the edit, then
         restore a mode no more permissive than the recorded ceiling.
      3. `sha256sum .cwf/docs/conventions/session-hygiene.md`.
      4. Update the matching `sha256` entry in `.cwf/security/script-hashes.json`
         **in the same commit**.
      5. `cwf-manage validate` — clean.
      This is a legitimate refresh of a file this task deliberately edits, **not**
      smoothing a violation. The distinction matters and is the one
      `hash-updates.md` § "What NOT to build" draws: never recompute a hash to clear a
      warning about bytes you did not intend to change.
- [ ] **Retire the backlog item**: `backlog-manager retire` for the item at
      `BACKLOG.md:3960`. Use the helper, not a hand edit — it is transactional, and the
      file is large enough that a manual splice risks the neighbouring item.
- [ ] **Confirm the neighbour survived**: `BACKLOG.md:3948` (Task 240 V4's open half,
      with its own reconstruction recipe) must still be present and intact afterwards.

### Step 4: Fit and hygiene
- [ ] British spelling; "CwF" in prose. (The existing line-98 sentence spells it "CWF";
      this task does not touch it.)
- [ ] **No verbatim corpus material**: token counts and build/model identifiers only —
      no transcript excerpts, no session IDs, no project names or paths from the corpus,
      no agent prompt text. The file ships to every CwF user.
- [ ] Every number traceable to a Step 0 row, and no percentage without its arithmetic
      shown.
- [ ] Confirm mode with `stat -c '%a' .cwf/docs/fork-prompt-cache.md` — expect `600`,
      matching `.cwf/docs/sandboxing.md`. No chmod step: `0600` is what the default
      umask already produces.

### Step 5: Validation
- [ ] `git status --untracked-files=all` — new file present, nothing stray.
- [ ] `grep -rn "API-key auth\|on an API key" .cwf/` returns nothing stating the TTL is
      determined by billing mode alone — the mechanical check that site 1 was corrected
      and that no other in-repo copy was missed.
- [ ] `BACKLOG.md:3948`'s item still present and intact after the retire (Step 3).
- [ ] `test -f .cwf/docs/fork-prompt-cache.md` — the path `plan-review.md` now cites
      resolves. (`cwf-manage validate` cannot check this; see D2.)
- [ ] `grep -rn "19,529" --include=*.md .cwf/` returns the record and nothing else —
      the only mechanical test of criterion 6.
- [ ] `git diff --word-diff .cwf/docs/skills/plan-review.md` shows exactly one added
      sentence: the rule's wording, table, and templates unchanged.
- [ ] `.cwf/scripts/cwf-manage validate` — OK. This is a **drift check on other files
      only**; it is not coverage for this change.
- [ ] Testing per `e-testing-plan.md`.

## Mechanical-check findings (adjudicated)

`plan-mechanical-check` returned 5 `path-advisory` findings against the previous draft:

- `.cwf/docs/reference/fork-prompt-cache.md` — moot: D1 revised the path. The new path
  `.cwf/docs/fork-prompt-cache.md` is likewise a file this task creates.
- `reference/`, `conventions/`, `abstractions/`, `system-metaphors/` — bare directory
  names quoted from `cwf-markdown-reader.md`'s parenthetical, which the checker resolved
  against the repo root rather than `.cwf/docs/`. D4 removes the quotation entirely, so
  these do not recur.

No `path-high` and no `symbol` findings. Nothing blocking.

## Code Changes

No code changes. The only edit to an existing file is one additive prose sentence in
`.cwf/docs/skills/plan-review.md`, inserted after the column table that ends at line
106. The table and the instruction at line 98 are unchanged.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every step executed. Three plan decisions were superseded during exec or testing, each by
evidence the plan did not have:

- **D2 (no hash registration) — superseded by owner ruling.** The record *is* registered.
  The criterion is not "is it a doc" but "does it carry authority over behaviour"; the
  record's human-only fence is an instruction, so it is tracked.
- **D3's citation targets — corrected.** The plan had the record defer its
  `useExactTools` reasoning to `alignment-review.md` and `subagent-tool-selection.md`.
  Neither carries it: the former covers only the changeset misalignment reviewer, the
  latter contains no occurrence of `useExactTools` or `fork`. The record now points at the
  agent definitions' `tools:` lines, which is where the fact actually lives.
- **Step 0c's acceptance rule — operated, then superseded in the good direction.** Exec
  could not re-derive a whole-run figure and said so, as instructed. Testing then found
  the denominator in Task 240's backlog entry, so the record ships ≈6.8% with arithmetic
  rather than an admission of absence.

Step 0's central bet — capture the source data into this committed file because the exec
session will not have it — paid off, though not as expected: the transcripts turned out to
still be on disk, so exec *verified* the table rather than depending on it. All nine values
matched.

## Lessons Learned

- **Plan-time disclosure caught the hash cycle, exactly as designed.** Adding
  `script-hashes.json` as a Supporting Change at d-plan meant the cycle was budgeted before
  exec, not discovered when `validate` fired. It then ran three times (two edits to
  `session-hygiene.md`, one registration) without incident.
- **Writing the acceptance rule for a number I could not yet derive was the highest-value
  paragraph in this plan.** It converted a judgement call under pressure into a decision
  already made.
- **The plan reasoned from document *shape* twice and was wrong both times** — D1's
  placement (corrected by review) and D3's citation targets (corrected by review). Both
  times the fix was to read the file that owns the registry or the claim, rather than to
  pattern-match a sibling.
- **Retaining D6's superseded recommendation beneath the owner's decision was worth the
  lines.** Its "fix all four together" reasoning is what made the fifth site a defect
  rather than a nice-to-have when the reviewer found it.
