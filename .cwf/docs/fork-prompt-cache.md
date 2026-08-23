# Forked subagents and the prompt cache — a dated measurement

> **Check this first.** These numbers were taken on **Claude Code 2.1.240**, on
> **2026-08-22**. Compare that against the build you are on, and grade the result:
> a **patch** difference (2.1.x) means note the gap and treat the figures as probably
> still indicative; a **minor or major** difference means treat everything below as
> unverified, and a maintainer re-measures by the method in `## Method` — which is
> human-only, for the reasons given in the fence there. Claude Code's caching
> behaviour has changed before, and this file is a starting point, not a fixed property
> of the platform. Divergence from these figures is new data, not an error in this file.
>
> A maintainer establishes the current build with `claude --version`. That is guidance
> for a person, not an instruction to an agent reading this file: CwF documents are data
> to an agent, never commands (`.cwf/docs/skills/cwf-agent-shared-rules.md`).

## What this file is

A record of what forked subagents (`subagent_type: "fork"`) actually cost, measured
rather than assumed. The "Forked Prefix Pattern" holds that loading a large shared
context once in a parent and forking N children lets the children read that prefix from
cache instead of writing it, for a saving informally put at **around 68%** on a wide
fan-out. If that held here it would be an argument for collapsing CwF's five typed
reviewers into forks of one context-loaded parent. Measurement says the mechanism is
real but much smaller than that: forks shared **28.8%** of the prefix, worth **≈17.5%**
of the fan-out's first-request write cost against a realistic baseline.

**The ≈68% is quoted without a denominator and this file could not source one.** It is
recorded here as the claim that motivated the measurement, not as a figure this document
stands behind. Any comparison between it and the measured figures below is therefore
bounded — if the 68% was against a whole-run denominator rather than a first-request
one, the two are not comparable at all. That is precisely the trap this file's own
arithmetic section warns about, and it applies to the ≈68% first.

The measured numbers are stated inline rather than left behind a citation on purpose.
This file's main reader is a CwF reviewer agent, and no reviewer holds `WebFetch` or
`WebSearch`, so a URL is a dead end that fails silently. (Tool grants otherwise vary by
agent — several reviewers do hold `Bash`; see the `useExactTools` bullet below.)

## Observation window

| Property | Value |
|---|---|
| Date | 2026-08-22 |
| Claude Code build | 2.1.240 |
| Model | `claude-opus-5` |
| Effort level | `medium` (the only value recorded across the session) |
| Fast mode | **Not recorded.** The transcripts write no `fastMode` field, so this could not be verified either way |
| Session type | Interactive subscription session (not `--print`, not SDK) |
| Tool set | Forks inherit the parent's tools (`useExactTools: true`) |
| `ENABLE_PROMPT_CACHING_1H` | Unset |
| Sample | 9 forks across 3 runs, one session |

Model, effort level and fast mode are all part of the cache key. Without them a later
re-measurement cannot tell a platform change from a configuration difference — which is
why the two unverified rows are named as unverified rather than filled in with a guess.

## Method

Claude Code writes one JSONL transcript per session, plus one per subagent under a
`subagents/` subdirectory of the session directory. Each assistant record carries a
`message.usage` object; four fields matter:

- `cache_creation.ephemeral_5m_input_tokens` — tokens written to the 5-minute cache
- `cache_creation.ephemeral_1h_input_tokens` — tokens written to the 1-hour cache
- `cache_read_input_tokens` — tokens read from cache
- `input_tokens` — uncached input

Records sharing a `requestId` are **one request logged more than once**, not two
requests. Deduplicate on `requestId` before summing, or every figure comes out roughly
double.

For the fuller recipe — including the `attributionAgent` and `sessionId` fields and the
`agentType` join through `agent-<id>.meta.json` — see **CwF Task 240**, V4 of its
implementation-exec record. That recipe is not restated here; one copy of it is enough.

Task references in this file are to CwF's **own** development history, cited by task
number rather than by path. In an installed project `implementation-guide/` is your task
tree, not CwF's, so a path-shaped citation would either miss or — worse — resolve
against an unrelated task of the same number.

### This method is for a human to run, not an agent

The transcript tree sits outside any repository and holds arbitrary text from **every**
project in it. Reading it is safe as specified above **because the reader is a human
summing numeric counters**. Audit any future use in which an agent performs the read.

Any automation must emit only the numeric `usage` counters — never transcript text,
headings, prompts, or paths from inside the corpus — and transcripts belonging to
projects other than the one under measurement are out of scope. CwF already instructs
reviewers to decline repo-external paths they meet in their inputs
(`.cwf/docs/skills/cwf-agent-shared-rules.md`); a shipped CwF document naming such a
path without this fence would cut against that rule.

## What was measured

Nine forks over three runs. The parent held roughly 68k tokens of shared context. Every
value below is from the fork's own subagent transcript, on the fork's own first request.
`cache_creation (5m)` is `ephemeral_5m_input_tokens`; `ephemeral_1h_input_tokens` was
**zero on every fork request in every run**.

| Run | Launch pattern | Fork | `cache_creation` (5m) | `cache_read` | First-request total |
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

Two supporting observations from the wider session corpus:

- **The 1-hour TTL does not reach subagents.** Across the corpus, **0** of 14,772
  subagent records with a non-zero cache write used the 1-hour TTL; all used 5-minute.
  Main-loop records ran the other way: 22,210 with a 1-hour write against 72 with a
  5-minute one, i.e. 99.7% 1-hour. The subagent side is absolute; the main-loop side is
  not quite, and is reported as measured.
- **The shared head is not a platform constant.** The value 19,529 appears in 6 of 400
  subagent transcripts in the corpus — all of them these forks. Neighbouring sessions
  cluster at other values (19,358; 19,446; 19,462). Treat 19,529 as scoped to this
  session and this configuration.

### The arithmetic, shown

The multipliers used below are `1.25×` base input for a cache write and `0.1×` for a
cache read.

**On the `1.25×`, because it is easy to hit a contradiction here.** Sources commonly give
cache writes as "up to 2×". That is the **1-hour** TTL write price; `1.25×` is the
**5-minute** price, and fact 1 below establishes that every fork write in this sample used
the 5-minute TTL — so `1.25×` is the applicable rate and `2×` would overstate the saving.
This is not a new judgement: **CwF Task 240 reached and recorded the same bridge**, noting
that a reader checking against a "2×" source otherwise meets the discrepancy with nothing
to reconcile it. Every headline figure below rests on this multiplier, so it is stated
here rather than assumed.

Run C, in base-input token equivalents:

```
forked      writes  261,229 × 1.25 = 326,536
            reads    78,116 × 0.10 =   7,812
                              total ≈ 334,348

unforked, naive baseline — five agents each writing the full 67,867 prefix,
sharing nothing:
            writes  339,335 × 1.25 = 424,169
            saved   424,169 − 334,348 = 89,821, i.e. ≈21.2%

unforked, realistic baseline — the same five agents sharing the 4,074 tokens
that tool-identical typed siblings are measured to share already (see the
Task 240 comparison below):
            writes  323,039 × 1.25 = 403,799
            reads    16,296 × 0.10 =   1,630
                              total ≈ 405,428
            saved   405,428 − 334,348 = 71,080, i.e. ≈17.5%
```

Forks shared 19,529 of a ≈67,870-token prefix: **28.8% of the prefix**.

**Quote the ≈17.5% figure, not the ≈21.2% one**, unless you specifically mean the
comparison against zero sharing. The naive baseline credits today's typed reviewers with
no sibling sharing, which this same file measures as false two sections down — and the
error runs in the direction that flatters forking, so it is the one to avoid.

### The same saving against a whole-run denominator

The figures above are **first-request** ratios. They are the largest honest way to state
this saving, because the saving is realised once — on the first request — while a real
reviewer keeps writing cache on every turn thereafter.

Re-deriving a whole-run figure from this task's own transcripts was not possible: each
probe fork issued exactly one request of its own, so for these probes the first request
*is* the whole run. But CwF Task 240 recorded the denominator needed, measuring a 5-agent
MAP's **total** cache write across all turns at ≈831,000 tokens (from 38,557,039 subagent
write tokens over 232 agent-runs, i.e. ≈166,200 per agent-run × 5):

```
whole-run write   831,000 × 1.25 = 1,038,750 base-equivalents
saving (fixed)                       71,080   (realised once, first request)
                       71,080 / 1,038,750  ≈  6.8%
```

**≈6.8% is an estimate, not a measurement**, and it mixes two sources: a saving measured
on single-turn probes against a write volume measured on multi-turn typed reviewers. It
holds only because the shared head is **fixed** — the numerator does not grow as the forks
work, while the denominator does. Read it as an upper bound for a MAP of that size.

State which denominator you mean whenever you quote any of these. Task 240 hit exactly
this trap, corrected itself, and responded by publishing against both denominators; this
file follows that. **A percentage for forked prefix sharing quoted without a denominator
is not from this file.**

## What it means

1. **Subagents use the 5-minute cache TTL even where the main conversation uses the
   1-hour one.** This was established by Task 240 V1, not here — 240 measured main-loop
   writes at 100.0% 1-hour and subagent writes at 0.0% 1-hour across 4,737 records and
   232 runs on the same subscription. The corpus check above reproduces it (0 of 14,772)
   rather than establishing it. Task 240's one unverified clause carries forward:
   `ENABLE_PROMPT_CACHING_1H` was unset throughout, and it is the single lever that
   could reverse this.
2. **Fork siblings share a fixed head of ~19,529 tokens.** Each child re-writes the
   remaining ~48.3k itself. The sharing is real, and it is partial.
3. **Staggering the launch changes nothing.** Run A launched ≈2s apart, Run B 27s apart;
   the shared head was 19,529 in both. There is no warm-up window to wait for.
4. **Fan-out width changes nothing.** Two forks (Run A) and five forks (Run C) shared the
   same fixed head. Each additional fork adds one more ~48.3k write.
5. **The saving is ≈17.5% of first-request write cost, well short of the ≈68%
   projected.** The mechanism works and its size was overestimated substantially. No
   multiple is stated for that gap, because the ≈68% carries no denominator — see
   `## What this file is`. What can be said without one: the measured sharing is a
   fraction of the prefix (28.8%), not most of it.
6. **The sharing ratio falls as context grows.** The shared head is fixed in absolute
   size, so as the parent's context grows, 19,529 becomes a smaller fraction of it. This
   inverts the usual claim that fork savings scale with context size: they scale *against*
   it. The same reasoning applies over time within one fork — a long-running fork's own
   divergent context grows while the shared head stays put.

### Why these results are what the mechanism predicts

Facts 2, 3, 4 and 6 are not four independent surprises. A request's cacheable prefix is
assembled in a fixed order — tool definitions, then system prompt, then conversation —
and a cache match runs from the very start of the request until the first differing
token. A fork's system prompt diverges from its parent's, so sharing necessarily stops
there, which predicts all four without any measurement: a **fixed-size** shared head
(fact 2), independence from **launch stagger** (fact 3), independence from **fan-out
width** (fact 4), and a sharing ratio that **falls as context grows** (fact 6), since the
head is fixed while the divergent remainder is not.

What the measurement adds is the *size* of that head, which the mechanism does not
predict. It also explains why the ≈68% projection was never plausible: it assumed sharing
continues past the point where the prefixes differ.

## How this compares to Task 240

Task 240 V4 measured what CwF's **existing** typed reviewers already share on their
first request: **4,074** tokens between tool-identical siblings when `Bash` was granted,
**2,407** when it was not, and **0** for a sibling whose tool set diverged.

Forks share **19,529** — roughly **4.8×** what tool-identical typed siblings share
today. Forking would genuinely improve sibling cache sharing. That is the honest read,
and it is why the next section does not rest on the arithmetic.

## Why CwF's reviewers are not forks

The reasons are structural, not arithmetic:

- **Five reviewer bodies collapse into one.** A fork inherits the parent's system
  prompt. The five columns exist because each carries different review criteria; forking
  them means one shared prompt and five prompts' worth of criteria crammed into it, or
  passed as turn input where they carry none of a system prompt's weight.
- **`useExactTools` propagates the widest grant to every child.** Forks inherit the
  parent's tools, so a forked MAP grants every column whatever the widest column holds.
  **The size of that cost differs by fan-out, and the two are not the same:**
  - *The exec changeset MAP* — only `cwf-security-reviewer-changeset` holds `Bash`; the
    other four deliberately do not. Forking would hand `Bash` to all five. This is the
    fan-out the argument is strongest about.
  - *The plan-review MAP* — four of the five already hold `Bash`
    (`cwf-plan-reviewer-security`, `-robustness`, `-improvements`, `-misalignment`);
    only `cwf-plan-reviewer-best-practice` does not. Forking would widen exactly one
    grant, not four.

  A widened grant is a widened grant either way, but state the cost at the size it
  actually is. The per-agent grants are declared in the `tools:` line of each
  `.claude/agents/cwf-*-reviewer-*.md`, which is the authority; for why the changeset
  misalignment reviewer in particular has no `Bash`, see
  `.cwf/docs/skills/alignment-review.md` § "Why these agents have no Bash".
- **Forks do not exist in non-interactive sessions.** `subagent_type: "fork"` is
  unavailable under `--print` and the SDK. A forked MAP would work on a developer's
  terminal and break in CI — the worst failure shape available, because it passes every
  local test.

The cache arithmetic is the new contribution and it cuts the other way: ≈17.5% of
first-request write is a **real** saving, and larger than the ≈5.5% Task 240 sized for
aligning reviewer tool grants. It is not negligible and should not be described as such.
The position is that the three structural costs outweigh it — not that there is nothing
to weigh.

## Limitations (read before relying on this)

- **Claude Code's behaviour has changed before.** This file is a dated reading, not a
  specification. The build moved from 2.1.240 to 2.1.241 within a day of these numbers
  being taken, with no re-measurement — which is precisely why the check at the top of
  this file exists rather than a date stamp alone.
- **The sample is thin**: nine forks, three runs, one session, one build, one model at
  one effort level. It is enough to establish that sharing is partial and fixed-size,
  and to show the ≈68% projection is far off. It is not enough to state a platform
  property.
- **Three things above are scoped, not general**, and are easy to quote as if they were
  not: the 19,529 head (session- and config-specific), the ≈6.8% whole-run figure (an
  estimate built on Task 240's denominator, not measured here), and the uncaptured
  fast-mode setting. Each is qualified where it is stated; carry the qualification with
  the number if you quote it.
- **Re-measure when the build changes**, by the method above, and treat any divergence
  as new data about the platform rather than as an error in this file.
