# Subagent cache-write TTL and prefix sharing - Implementation Execution
**Task**: 240 (discovery)

## Task Reference
- **Task ID**: internal-240
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/240-subagent-cache-write-ttl-and-prefix-sharing
- **Template Version**: 2.2

## Goal
Execute the two-stage pipeline from `c-design-plan.md` and land four tiered verdicts
(V1–V4), plus the reconciliations FR7 names.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Nine steps, all executed. Step 7 (the induced probe) executed to a *decision not to
probe*, on the plan's own stated grounds — recorded below rather than skipped.

## Run context

Recorded before any figure was read, per Step 1.

| Field | Value |
|---|---|
| Date | 2026-08-15 |
| Harness | `claude --version` → `2.1.233 (Claude Code)` |
| Billing | subscription (`ANTHROPIC_API_KEY` unset) |
| `ENABLE_PROMPT_CACHING_1H` | **unset** |
| `service_tier` | `standard` on 11,622 of 11,624 records |
| Corpus | `/home/matt/.claude/projects/-home-matt-repo-coding-with-files` — 10 main-loop transcripts, 232 subagent transcripts, 9 sessions |
| Records | 11,624 usage-bearing (26,780 lines, 242 files, **0 malformed**) |
| Instruments | `~/.cwf-analysis/240/` mode `0700` |

**S3 probe budget, pre-registered before any probe** (Step 1): maximum 3 agent
invocations, maximum 15 minutes wall-clock. Actual spend: **0 invocations** — see Step 7.

**236 store: present.** Path checked: `/home/matt/.cwf-analysis/236/`. All four instruments
the plan named (`xcheck` + `xcheck-fixture/`, `06-attribute-agents`, `08-ttl.sql`,
`09-negative-control.sql`) survive, plus `store-guard` and the `.out` files. Reported to the
owner as 236 asked. Disposal is now unblocked so far as this task is concerned.

## Actual Results

### Step 1: Pre-register bounds and confounds
- **Planned**: record probe budget, per-observation context, create store and scratch.
- **Actual**: all recorded above, before any capture ran. `store-guard` (adapted from 236,
  path substitution only) verified both store levels as real directories, uid-owned, mode
  exactly `0700`.
- **Deviations**: none.

### Step 2: Reuse audit, then capture
- **Planned**: audit `~/.cwf-analysis/236/` for reuse before writing anything; pin the corpus
  path; capture the allowlisted projection.
- **Actual**:

  | 236 instrument | Disposition | Reason |
  |---|---|---|
  | `store-guard` | **reuse (adapted)** | Path `236`→`240` is the only change; the symlink/uid/mode checks are unchanged. |
  | `06-attribute-agents` | **reuse (technique)** | Its `agent-<id>.meta.json` → `agentType` join is lifted directly into `capture-subagent-usage`. This gave a second, *independent* attribution surface alongside the in-record `attributionAgent`. |
  | `xcheck` + `xcheck-fixture/` | **not reused, with reason** | Deliberately scoped to *two scalar totals* over a fixed window (its own header says so). It cannot express a per-agent TTL split. Its reading discipline — explicit UTF-8 layer, line-at-a-time, checked `open`/`close`, literal globs — is carried over verbatim. |
  | `08-ttl.sql`, `09-negative-control.sql` | **not reused, with reason** | Both query the LMM Postgres ingest. This task walks the transcript JSONL directly, which is a *different implementation over a different corpus* — that independence is what makes the reproduction below meaningful rather than circular. `08-ttl.out` is retained as the baseline to reproduce **against**. |

- **Deviations — one material, and it is good news.** `d` fact **I-B** said subagent traffic
  "lives in reapable tmp" and treated the corpus as perishable. **That is wrong.** The
  `/tmp/.../tasks/*.output` entries are *symlinks*; their targets are
  `~/.claude/projects/<project>/<session>/subagents/agent-<id>.jsonl`, which is durable and
  covers **9 sessions and 232 subagent runs**, not just this session's fifteen. The corpus
  is therefore neither perishable nor small, and `capture-subagent-usage` was pointed at the
  durable path. I-B's *consequence* (capture precedes analysis) was kept anyway — it costs
  nothing and the claim it rested on had just been shown unreliable.
- Corpus pinning held as planned: `$ROOT` is the literal project directory, and every path
  is re-checked with `realpath` against it after globbing. No sibling project appears in any
  artefact.
- Field census run first (`--keys`) to confirm names against the live corpus **before**
  trusting the projection. It confirmed I-C (`attributionAgent`, 4,737 records; `agent_type`
  absent) and surfaced one field the plan had not listed: `message.usage.speed`. Because
  fast mode is part of the cache key, `speed` was added to the allowlist and to the confound
  filter.

  **The precedent that widening sets, stated so it is not misread.** The allowlist is a
  data-minimisation control, so "this field turned out to be analytically useful" is the
  wrong reason to widen it on its own. `speed` was admitted only after checking it is a
  short structural enum carrying no free text — its only observed values across 11,624
  records are `standard` and absent. The rule to carry forward is **widen only after
  confirming the field is content-free**, never on relevance alone.

### Step 3: S2a — static prefix composition
- **Planned**: enumerate the ten agent definitions' per-agent tool grants, record the
  divergence point in request order, produce the actionable recommendation, tier honestly.
- **Actual**: `d` fact **I-D** is confirmed exactly. No `model:` is pinned on any of the ten,
  so all inherit the session model — one fewer cache-key divergence.

  | Grant | Agents |
  |---|---|
  | `Read, Grep, Glob, LSP` | `cwf-plan-reviewer-best-practice`; `cwf-{best-practice,improvements,misalignment,robustness}-reviewer-changeset` |
  | `Read, Grep, Glob, LSP, Bash` | `cwf-plan-reviewer-{improvements,misalignment,robustness,security}`; `cwf-security-reviewer-changeset` |

  **Both MAPs are 4:1 splits, and in each the odd one out is a different agent.** The
  plan-review MAP diverges on `cwf-plan-reviewer-best-practice`; the changeset MAP diverges
  on `cwf-security-reviewer-changeset`.

  Body composition: every one of the ten *references* `.cwf/docs/skills/cwf-agent-shared-rules.md`
  rather than inlining it, but each body's **first line after the frontmatter is its own
  `# CWF Plan Reviewer — <lens>` title**. The bodies therefore diverge at their very first
  token, so no shared body prefix exists to cache today even between tool-identical agents.

- **Tiering**: the plan tiered the request-order claim T3 pending Step 6. **Step 6 returned
  T1 for it** (`tools`, `system`, `messages`, quoted below), so V3 is no longer conditional.
- **Deviations**: none.

### Step 4: S2b — TTL mix and reads-per-write
- **Planned**: aggregate per-class TTL split and reads-per-write, subagent vs main loop,
  apply the confound filter, report its effect.
- **Actual** (`ttl-mix --by-agent`, 11,624 records, idle-gap 3600s):

  ```
  === A. All records (no confound filter) ===
  population    records   cache_write     cache_read   ephem_5m   ephem_1h  pct_1h  reads/wr
  main             6887      36179899     1153251894          0   36179899   100.0      31.9
  subagent         4737      38557039      190590222   38557039          0     0.0       4.9

  === B. Confound-filtered ===
  main             6834      29524748     1152863303          0   29524748   100.0      39.0
  subagent         4501      34809982      190033858   34809982          0     0.0       5.5

  excluded: start=242 compact=0 model=5 effort=9 speed=0 idle=35   (289 of 11624 records)
  ```

  **The categories sum to 291, not 289, and that is correct**: a record can carry more than
  one confound (a stream's first record that also changed model counts under both `start`
  and `model`), so the category tallies over-count by the number of doubly-flagged records —
  two, here. The 289 is a distinct count of excluded records, and it reconciles against the
  per-arm deltas independently: 6887→6834 is 53, 4737→4501 is 236, and 53 + 236 = 289.
  Annotated because an unexplained 291-vs-289 reads as an instrument bug, and a future
  reader re-deriving it would file a defect against a correct instrument — the inverse of
  this record's own "broken must never read as clean" principle.

  **Every** main-loop cache write is 1h; **every** subagent cache write is 5m. Not
  "predominantly" — the `ephem_1h` column for the subagent arm is literally `0` across
  4,737 records, 232 runs and 13 agent types. Per-agent-type breakdown (Table C, in
  `~/.cwf-analysis/240/` run output) shows `pct_1h = 0.0` for all thirteen without exception,
  including the non-CwF `Explore`, `general-purpose` and `claude-code-guide` agents.

  **This reproduces 236's `08-ttl.out` T2 table** (CwF rows: main `100.0` / 39.4 reads-per-write,
  subagent `0.0` / 3.1) through a different implementation over a different corpus — a Perl
  JSONL walk versus a Postgres query. Reads-per-write here is 39.0 / 5.5 against 236's
  39.4 / 3.1; the subagent figure moved because this corpus is a later and reviewer-heavier
  window. The *split* is identical.

- **Deviations**: the confound filter needed a correction that only the controls exposed —
  recorded under Step 5, because the figures above are the post-correction ones.
- **Scope note honoured**: this step re-derives a known descriptive fact at T2. It does not
  and cannot answer V1's "is it *settable*"; that needed Step 6.

### Step 5: Two controls — the gate
- **Planned**: negative control must yield zero; positive control must match an
  independently-known value. Neither figure believed until both pass.
- **Actual — the controls did their job, and caught a real defect.**

  **Negative control**: `ttl-mix --agent=cwf-plan-reviewer-nonexistent-xyzzy` → `records: 0`,
  printed as an explicit "ZERO RECORDS … NOT an observation" rather than an empty table.

  **Positive control A**: `ttl-mix --agent=cwf-plan-reviewer-security` → 386 records,
  non-zero. Together with the negative, this rules out the I-C failure class (a dead
  instrument returns zero for *every* predicate and would pass the negative control alone).

  **Positive control B — failed first, and the failure was informative.** The plan's
  predicate was "main-loop record count for one session equals that `.jsonl`'s line count".
  Run against *this* session: instrument said 229, `grep -c cache_creation_input_tokens` said
  248. Rather than accept either number, both sides were examined:
  - the loose grep over-counts, because this session's transcript quotes the instrument's own
    source text, which contains the field name; and
  - the live session is being appended *while the comparison runs* — the same grep returned
    255 a few minutes later.

  Both defects are in the **control**, not the instrument. Re-specified as an anchored
  predicate (`"cache_creation":{"ephemeral_5m_input_tokens"`) against a **closed** session:
  loose and anchored agree (1088 = 1088) on the closed session, and the instrument returns
  **exactly 1088**. Control B passes, with implementation diversity preserved (grep vs a
  JSON decode).

  **Defect the controls exposed in the instrument**: control A's first run charged **228 of
  386** records to a `speed` confound, in a corpus where `speed` is `standard` wherever it
  appears at all. Cause: `speed` is recorded on ~59% of records and `effort` on ~75%, and a
  naive `ne` comparison read every *present → absent* transition as a cache-key switch.
  Absence is not a change. Fixed by carrying the last known value forward and comparing only
  when both sides are populated; `speed` exclusions fell 228 → 0 and the totals in Step 4 are
  post-fix. Uncaught, this would have inflated the excluded count more than sevenfold and
  made Table B look far more heavily filtered than it is.

- **Deviations**: control B's predicate was re-specified mid-run, as described. The
  re-specification was recorded before the passing number was read, not after.

### Step 6: Seek T1, bounded by the clock
- **Planned**: origin-allowlisted fetch, full URL and retrieval date, three-valued outcome,
  silence yields no tier.
- **Actual**: [docs.claude.com prompt-caching](https://docs.claude.com/en/docs/build-with-claude/prompt-caching),
  retrieved 2026-08-15. It 302-redirects to
  [platform.claude.com](https://platform.claude.com/docs/en/build-with-claude/prompt-caching).
  Outcome: **found**.

  **Admissibility rule, stated as what actually justifies it.** The **final** URL's host
  must itself be on the origin allowlist — `platform.claude.com` is under `claude.com`,
  which Step 6's allowlist names. An earlier draft of this line justified it as "the
  redirect is server-supplied from an allowlisted origin", which is the wrong rule: it is
  open-redirect-shaped, and would make any allowlisted host that can be induced to 302 a
  laundering route for arbitrary content into a T1 slot. The check is on the destination,
  never on the referrer. (Immaterial to the outcome here, since the final host is
  allowlisted and the quotes are independently corroborated by the T2 corpus — but the rule
  as first written would not have been safe to reuse.)

  Three affirmative quotes, all bearing directly on a verdict:

  1. *"By default, the cache has a 5-minute lifetime."* and *"If you find that 5 minutes is
     too short, Anthropic also offers a 1-hour cache duration at additional cost"*, selected
     per-request via `"cache_control": {"type": "ephemeral", "ttl": "1h"}`.
     → **The TTL is a documented caller-set request parameter, not a service constant.**
  2. *"Cache prefixes are created in the following order: `tools`, `system`, then `messages`.
     This order forms a hierarchy where each level builds upon the previous ones."*
     → **T1 for the request-order claim** that Step 3 had tiered T3.
  3. *"Modifying tool definitions (names, descriptions, parameters) invalidates the entire
     cache."*
     → **T1 that a tool-grant difference breaks prefix sharing outright.**

  **Subagents: not addressed.** The page contains no mention of subagents, sub-agents or
  nested/child agent requests. Per the evidence standard this yields **no tier** — it is not
  evidence that subagent TTL is unsettable, and it is not used as such below.

- **Deviations**: none. One fetch, well inside the clock bound.

### Step 7: S3 — induced probe
- **Planned**: probe only what S2 left unresolved; budget priority to the prefix question;
  never probe a `*-reviewer-changeset` agent; do not author a new agent definition expecting
  it to run this session.
- **Actual**: **no probe ran.** 0 of the 3 pre-registered invocations spent. Two independent
  reasons, both from the plan itself:
  1. The prefix question S3 was reserved for was **settled observationally** — Step 4's
     corpus contained a natural experiment better than anything a probe could induce (below).
     The plan's own rule is "hold a T1/T2 verdict → record and stop".
  2. The one genuinely open sub-question — *would front-loading identical body text extend
     the shared segment?* — requires a **changed agent definition**, and design prior P4
     (agent definitions are session-cached at session start) means a definition written now
     is inert in this session. Probing it here would have produced a confident null from an
     unloaded file. It is recorded as `unresolved` with a next step instead.
- **Consequence for TC-12**: no probe means no probe-written report. The scratch report set
  is unchanged by this step, so the "delete only files absent from the pre-probe set" gate
  is satisfied vacuously and **no glob sweep was run**.
- **Deviations**: none — this is the plan's stop rule firing, not a descope.

### Step 7a: The natural experiment (why no probe was needed)
Not a separate planned step; recorded separately because it carries V3 and V4.

Ordering each subagent run's **first** request by timestamp isolates cross-agent prefix
sharing exactly: a non-zero `cache_read` on a run's first request can only come from a prefix
written by an *earlier* request — one that is still live, i.e. written within the subagent
arm's 5-minute TTL.

**That earlier request need not be a sibling in the same MAP.** Any tool-identical subagent
inside the 5-minute window qualifies, including one from a preceding MAP. The rule is stated
this way deliberately: it is the likeliest explanation of the otherwise-odd
`cwf-plan-reviewer-best-practice` 4/29 below, whose grant shape is identical to the four
*changeset* reviewers, so a recent changeset MAP can feed it across MAP boundaries. V4's
conclusion is unaffected — the tool grant is still the discriminator — but a future re-run
should not read a cross-MAP hit as an anomaly.

Two consecutive real MAPs from this task's own plan-review phases:

```
plan-review MAP                       cache_write   cache_read     tool grant
22:23:26  cwf-plan-reviewer-improvements     16219            0     +Bash  (launched first)
22:23:29  cwf-plan-reviewer-misalignment     12547         4074     +Bash
22:23:31  cwf-plan-reviewer-robustness       12179         4074     +Bash
22:23:33  cwf-plan-reviewer-security         12249         4074     +Bash
22:23:35  cwf-plan-reviewer-best-practice    14742            0     no Bash   <-- reads NOTHING

changeset MAP
20:51:52  cwf-security-reviewer-changeset    16418            0     +Bash    (launched first)
20:51:54  cwf-best-practice-reviewer-changeset 15038          0     no Bash  (first of its group)
20:51:56  cwf-improvements-reviewer-changeset 12435        2407     no Bash
20:51:57  cwf-robustness-reviewer-changeset   12555        2407     no Bash
20:51:59  cwf-misalignment-reviewer-changeset 13161        2407     no Bash
```

Same MAP, same second, same plan file, same model, same effort — the **only** difference is
the tool grant, and the tool-divergent agent's first-request cache read is exactly **zero**
in both families. Across all 232 runs the pattern holds: `cwf-plan-reviewer-security` reads
on 28/28 first requests, `cwf-plan-reviewer-best-practice` on 4/29.

The shared segment size identifies itself: **4074 tokens** with Bash granted, **2407**
without. The 1,667-token difference is the `Bash` tool schema. The shared prefix **is the
tool-definition block and nothing more** — consistent with Step 6's quote 2 (tools come
first) and quote 3 (differing tools invalidate the whole cache), and with Step 3's finding
that the bodies diverge at their first line.

### Step 8: Verdicts

### V1 — Is the subagent cache-write elapsed-time TTL settable by CwF?
- **Verdict**: **not settable** *for the per-request `cache_control` mechanism* —
  **with one named clause `unverified`** (the `ENABLE_PROMPT_CACHING_1H` environment
  lever). The two mechanisms are recorded separately because they are different surfaces
  and only one of them was actually varied.
- **Evidence**: **T1 + T2**.
  T1 — [Anthropic prompt-caching documentation](https://platform.claude.com/docs/en/build-with-claude/prompt-caching),
  retrieved 2026-08-15: *"By default, the cache has a 5-minute lifetime"*, with 1h selected
  per-request via `"cache_control": {"type": "ephemeral", "ttl": "1h"}`. The TTL is a field
  on the API request. CwF composes no API request — the harness does — so no CwF-reachable
  surface sets **that field**. T2 — 4,737 subagent records across 232 runs, 13 agent types,
  2 models, 3 effort levels and both tool-grant classes yield
  `ephemeral_1h_input_tokens = 0` **without exception**, while the main loop in the same
  sessions, same process and same billing is `100.0%` 1h.
  **Not resting on the page's silence about subagents** — that silence yields no tier and is
  excluded from this verdict. The negative rests on the affirmative quote plus the
  reproduced observation.
- **`ENABLE_PROMPT_CACHING_1H` — `unverified`, not `inapplicable`.** `b` FR1 required this
  variable be resolved to applicable / inapplicable / **unverified**, and design prior P1
  warned that treating P1 as settling FR1 was "the single most likely way this task closes
  on evidence that never addressed it". It was **unset on 100% of the corpus**, so it was
  never varied — and invariance under a held constant is not invariance. The tempting
  resolution is `inapplicable`, on the corpus statement that the variable raises API-key
  sessions to the hour that subscriptions already have; but that statement is about the
  **session** cache and is silent on subagent writes, which is the exact scope error this
  task was commissioned to avoid. So the clause is recorded `unverified`, and the V1
  negative above is scoped to the `cache_control` mechanism only.
- **Population / corpus**: all subagent runs under
  `/home/matt/.claude/projects/-home-matt-repo-coding-with-files`, 9 sessions, 232 runs,
  4,737 usage-bearing records.
- **Recorded at**: 2026-08-15 — harness `2.1.233` — billing subscription —
  `ENABLE_PROMPT_CACHING_1H` unset.
- **If positive — sizing**: n/a (negative verdict).
- **If unresolved — next admissible step**: for the `unverified` clause — export
  `ENABLE_PROMPT_CACHING_1H=1`, run one plan-review MAP in a fresh session, and re-read the
  subagent arm's `ephemeral_1h_input_tokens`. Non-zero would make this the largest measured
  saving in the task and would reverse the practical conclusion. It costs one MAP, well
  inside the pre-registered probe budget of which 0 of 3 invocations were spent — it was not
  run here because the budget was reserved for the prefix question under `d` Step 7's
  priority rule, and by the time V4 resolved observationally the reservation had not been
  re-examined. That is an execution miss, not a scoping decision, and it is recorded as one.

**Note on the commissioning prior.** The task was commissioned with "Claude Code hard codes
these TTLs and there's nothing we can do about it". The practical conclusion holds; two
refinements matter because they change what a follow-up would ask.
1. The TTL is **not** hard-coded at the API — it is a documented per-request parameter. It
   is fixed *by the harness*, which sets 1h for the main loop and 5m for subagents.
2. "Hard codes" is stronger than the evidence. No harness source was read; the inference is
   from invariance plus the API documentation. The harness demonstrably exposes *some*
   cache-TTL configuration (`ENABLE_PROMPT_CACHING_1H` exists), which is why the clause above
   is `unverified` rather than closed. The supportable statement is "the harness sets it and
   exposes no knob CwF has been shown to reach", not "the harness hard-codes it".

A follow-up is therefore a harness feature request with a case to make, not a patch to a
constant — and it should run the one-MAP experiment above first.

**This also refines a claim in the source corpus.** `.cwf/docs/conventions/session-hygiene.md:62`
and the two analysis-corpus entries behind it frame the 5m/1h split as *billing-mode*
determined ("an hour on subscription plans, five minutes on API-key auth"). The T2 data
refutes that as a complete account: same subscription, same process, main loop 100% 1h and
subagents 0% 1h. The split is main-loop-versus-subagent **as well as** subscription-versus-
API-key. Filed as a backlog entry to drop the now-stale `vendor-stated-and-unverified` label
and rewrite the sentence, since AC7 bars this task from editing `.cwf/`.

### V2 — Is the subagent cache-key identity (model, effort, fast mode) CwF-controlled?
- **Verdict**: **controlled but not exercised** — and the non-exercise is deliberate and
  load-bearing.
- **Evidence**: **T2**. `model:` is a per-agent, definition-level field, so it **is** a
  CwF-controlled cache-key component; `b` FR1 said as much ("a subagent pinned to a
  different model writes to a different cache entirely and that *is* a CwF-controlled
  choice in the agent definition"). All ten definitions decline to set it, so the session
  model is inherited; `effort` and fast mode are absent from every definition and track the
  session. In the corpus the subagent arm carries `effort` `high`/`medium`/absent and
  `speed` `standard`/absent, and the confound pass over 11,624 records found only 5 model
  and 9 effort changes in total, none attributable to a CwF-set field.
  **An earlier draft recorded this as "not controlled", which was wrong**: observing
  non-exercise is not evidence of non-control, and by this task's own FR3 a negative needs
  a source affirmatively stating the behaviour. The corpus states the opposite — an agent
  with no explicit model runs on the session's model, and pinning one is the documented
  lever.
  The non-exercise is what keeps the ten agents cache-key-identical to each other, which is
  a precondition for the V4 sharing that does occur. A *partial* pin would be the worst
  case: it would give the pinned agents a different cache key and destroy that sharing on
  top of the tool-grant divergence. Cross-referenced into the open
  `BACKLOG.md` "Reviewer subagent model pinning — evidence recorded, decision open"
  (Task 238 AR12) rather than re-derived here.
  **Owner's decision, not a reviewer recommendation**: the corpus ranks model/effort
  selection *above* cache breakage in its own priority order, so the lever left unpulled is
  the higher-ranked one. CwF's standing position that quality gates are not a token budget
  cuts the other way. That tension is what makes it an owner call.
- **Population / corpus**: as V1, plus `.claude/agents/*.md` (10 files) at `812980c`.
- **Recorded at**: 2026-08-15 — harness `2.1.233` — billing subscription — `ENABLE_PROMPT_CACHING_1H` unset.
- **If positive — sizing**: n/a (negative verdict).
- **If unresolved — next admissible step**: n/a (resolved).

### V3 — Do the MAP's reviewer prefixes compose identically, and where do they diverge?
- **Verdict**: **divergent**
- **Evidence**: **T1 + T2**.
  T1 — same page, retrieved 2026-08-15: *"Cache prefixes are created in the following order:
  `tools`, `system`, then `messages`"* and *"Modifying tool definitions (names, descriptions,
  parameters) invalidates the entire cache"*. This retires the T3 caveat `c` and `d` carried
  on the request-order claim.
  T2 — the 4:1 grant split in `.claude/agents/*.md` (Step 3 table) puts the divergence in the
  **first** segment of the prefix, so nothing downstream can be shared. Independently, each
  body's first post-frontmatter line is its own lens-specific title, so even tool-identical
  agents share no body prefix.
- **Population / corpus**: the ten `.claude/agents/*.md` at commit `812980c`, plus the 232-run
  corpus.
- **Recorded at**: 2026-08-15 — harness `2.1.233` — billing subscription — `ENABLE_PROMPT_CACHING_1H` unset.
- **If positive — sizing**: n/a (this block records divergence; the sizing sits in V4).
- **If unresolved — next admissible step**: n/a (resolved).

### V4 — Do the reviewers in fact share a cache entry, and could CwF make them?
- **Verdict**: **shared** (partially, today) **and `shareable`** (more, by a CwF change)
- **Evidence**: **T2**, from the Step 7a natural experiment — 232 runs, with two same-second
  MAPs quoted in full. Tool-identical siblings read **4074** tokens (Bash-granted) or **2407**
  (not) on their first request; the tool-divergent sibling reads **0**, in both MAP families
  and in both directions of the split. Corroborated across the corpus:
  `cwf-plan-reviewer-security` 28/28 first requests with a cache read,
  `cwf-plan-reviewer-best-practice` 4/29.
- **Population / corpus**: as V1; the two quoted MAPs are this task's own plan-review and
  changeset-review phases.
- **Recorded at**: 2026-08-15 — harness `2.1.233` — billing subscription — `ENABLE_PROMPT_CACHING_1H` unset.
- **If positive — sizing**: **small but free.** Aligning the odd agent's grant moves **4,074
  tokens per plan-review MAP** and **2,407 per changeset MAP** from cache-write price to
  cache-read price. At the multipliers on the cited page — cache write `1.25×` base input,
  cache read `0.1×` — the differential is `1.15×`, so ≈ **4,685** and ≈ **2,768**
  base-input-token equivalents per MAP respectively.

  Stated against **both** denominators, so neither can be quoted selectively:

  | Denominator | Plan MAP | Changeset MAP |
  |---|---|---|
  | MAP's **first-request** cache write (67,936 / 69,607 tokens → 84,920 / 87,009 base-equiv) | **≈ 5.5%** | **≈ 3.2%** |
  | MAP's **total** cache write, all turns (≈ 831,000 tokens for five runs) | **≈ 0.5%** | **≈ 0.3%** |

  An earlier draft of this block said "≈ 1.2% against a MAP's ≈ 65,000 total first-request
  cache write". That was wrong twice over — the arithmetic did not follow from its own
  numbers (4,685 / 65,000 is 7.2%, not 1.2%), and it labelled a first-request figure as a
  total. The whole-run figure is the smaller one and it is stated above.

  236's offensive-margin caveat is carried forward in full: this is a saving in the weeks
  where the cap did **not** bind, and it does not touch the weeks where it did. It is worth
  doing because it is free and removes a latent inconsistency in the fleet's own security
  posture, **not** because it is large.
- **If unresolved — next admissible step**: one half remains open. Whether making the first
  *N* lines of every reviewer body byte-identical would extend the shared segment beyond the
  tool block is **unresolved**. It is not settled here because it requires editing agent
  definitions and observing the result, and per design prior P4 definitions load at session
  start, so an edit made now is inert in this session — a probe would have returned a
  confident null from an unloaded file. **Next admissible step**: in a *fresh* session, make
  the five plan reviewers' bodies share an identical leading block (grants aligned first),
  run one plan-review MAP, and measure the first-request cache reads. A rise above 4074
  measures the gain directly.

  **Reconstruction recipe**, so this step does not depend on `~/.cwf-analysis/240/`
  surviving — the store is uncommitted and in `$HOME`, and this same phase reports 236's
  store as now disposable, which is the exact class of loss `d` records as having killed
  236's predecessor analysis: walk
  `~/.claude/projects/<project>/*/subagents/agent-*.jsonl`; per record project
  `message.usage.{cache_creation_input_tokens,cache_read_input_tokens}` and
  `message.usage.cache_creation.{ephemeral_5m,ephemeral_1h}_input_tokens`, plus `timestamp`,
  `sessionId`, `attributionAgent`, and `agentType` joined from the sibling
  `agent-<id>.meta.json`; group by agent id, take each run's earliest record by timestamp,
  and read its `cache_read_input_tokens`. Non-zero on a first request is a shared prefix.

### Step 9: Reconcile
- `BACKLOG.md:2109` — **retired** via `backlog-manager retire` (transactional, to
  `CHANGELOG.md`). Not `delete`, which drops history; not a hand edit. The question it posed
  is answered: TTL **no**, prefix **partially yes, and improvable**.
- **Replacement added**: a chore to align the odd tool grant in each MAP family, carrying
  V4's corrected sizing (both denominators) and its explicit "small but free" framing so a
  future reader is not sold a large win. Post-review it also records that the two directions
  are **not symmetric** — read-only is the default and granting `Bash` needs justification —
  and that whichever way it goes, the five definitions carrying the "**Bash is intentionally
  withheld**" paragraph and the `t/exec-changeset-reviewers.t:76-77` assertion must move with
  `tools:`. That assertion checks the paragraph is *present*, not that it agrees with the
  frontmatter, so the add-`Bash` direction would otherwise complete green with the fleet
  contradicting itself.
- **A duplicate entry was added and then withdrawn.** The `d` phase filed a
  `plan-mechanical-check` false-positive entry without checking for an existing one.
  `BACKLOG.md:1814` (Task 225) already covered the same defect at the same two code sites,
  more precisely. Withdrawn via `backlog-manager delete`; the Task 240 evidence — six
  findings, six false positives, and the cries-wolf argument — folded into `:1814` instead,
  along with its re-argued Low→Medium priority and the fact that Task 240's proposed
  *narrowing* pulls against `:1814`'s proposed *widening*. That tension is now the open
  decision on that entry rather than two entries disagreeing silently.
  **Correction carried with it**: the withdrawn entry claimed the `path:line-range` form was
  unsanctioned. It is sanctioned — `docs/conventions/cross-doc-references.md:19` and `:34`.
  The Task 240 plan files that "normalised" their own conformant range citations did so on a
  false premise.
- **`BACKLOG.md` "Reviewer subagent model pinning" (Task 238 AR12)** — cross-referenced, per
  V2. It records the non-pinning as a fact; V2 hands it the consequence it lacked, that a
  *partial* pin destroys the sharing V4 measured. Amended in place rather than re-derived.
- **New entry filed**: drop the stale `vendor-stated-and-unverified` cache-TTL label in
  `.cwf/docs/conventions/session-hygiene.md:62` — see V1's closing note. Filed rather than
  applied because AC7 bars this task from touching `.cwf/`.
- **`BACKLOG.md:1622` (hoist the shared `cwf-review` verdict block, de-dup five changeset
  reviewers)** — *not raced, and now materially informed*. It proposes hoisting shared body
  text, which is exactly the lever V4's unresolved half is about. Two facts it must carry:
  hoisting only helps caching if the shared block is **leading** (the bodies currently diverge
  at their first line), and it helps **nothing** until the tool grants match, because the
  divergence is upstream in `tools`. Cross-referenced rather than merged: `:1622`'s primary
  motive is maintainability, which stands on its own.
- **`BACKLOG.md:142` R12 (size-gate reviewer fan-out)** — distinct. R12 is about *how many*
  reviewers run; this is about making the ones that do run share a prefix. No overlap.
- **`.cwf/docs/conventions/session-hygiene.md`** — **first discharged too narrowly, then
  corrected.** The initial pass tested only whether a verdict *contradicts* a label, found
  none, and flagged nothing. But `c`'s reconciliation targets map T1 ≙
  `vendor-stated-and-unverified` and T2 ≙ verified-by-observation precisely so a label that
  has become *verified* also gets retired — the label is a debt marker, not a permanent
  disclaimer, per
  `implementation-guide/238-feature-apply-anthropic-token-efficiency-recommend/i-maintenance.md:45`.
  `session-hygiene.md:62` is now both T1-quoted and T2-corroborated, **and** refined (the
  split is not purely billing-mode). Backlog entry filed accordingly.
- **236 store survival reported to the owner**: present (see Run context).

### Correction owed to earlier phases (AC7's gate)
`b` AC7, `d` § Validation Criteria and `e` TC-14 all state the diff must touch only
`implementation-guide/240-*` and `BACKLOG.md`. That set is **wrong**: Step 9 correctly used
`backlog-manager retire`, which is transactional *into* `CHANGELOG.md`, so `CHANGELOG.md` is
in this changeset by design. As written the gate fails benignly — and AC7 is the *only*
mechanical assertion that nothing reached `.cwf/`, `.claude/` or a hash-tracked path, so a
gate that gets hand-waived asserts nothing. This is the same "cries wolf" argument this task
filed against `plan-mechanical-check`, turned on itself.

Not fixed by editing `b`/`d`/`e` from this phase — those are prior-phase wf files. The gate
is *executed* in `g-testing-exec` (TC-14), so the corrected form is recorded there as a
stated deviation: express it as a **denylist** — no path under `.cwf/`, `.claude/`, `docs/`
or `t/` — so only a genuine leak can turn it red, rather than an allowlist that must be
edited every time a helper legitimately writes somewhere new.

## Blockers Encountered

None. Two things went wrong and both were caught by design rather than luck:

1. **`d` fact I-B was wrong about the corpus being perishable** (Step 2). Because the plan
   required *verifying the pattern resolves to files and recording the count* rather than
   assuming, the error surfaced as a 232-file corpus where fifteen were expected. A plan that
   had merely asserted the path would have captured one session and reported it as the
   population.
2. **The confound filter miscounted absence as change** (Step 5). Caught by the *positive*
   control, not the negative — precisely the gap `e` TC-1 was written to close after 236's
   `09-negative-control.sql` covered only the negative side.
3. **V1 closed a verdict over a lever that was never varied**, and V4's sizing percentage was
   wrong by ~6× (both Step 8). Caught by the changeset-review MAP, not by anything in this
   phase's own procedure. Worth naming as a gap rather than a save: the controls in Step 5
   gate the *instrument*, and nothing in the plan gated the *arithmetic* or checked that each
   FR's required three-valued fields were actually populated. Both errors were in the
   durable artefact and would have shipped.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: V4's open half is recorded as `unresolved` **with** its FR6 next
      admissible step, which `d` Scope Completion names as a legitimate completed outcome.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Changeset Reviews

All five reviewers launched in one parallel MAP and all five returned `findings`.
Dispositions classified by `security-review-classify --dir <scratch> --phase
implementation-exec --expect security,best-practice,improvements,robustness,misalignment`
(the async/SubagentStop capture path, per Task 239).

Every finding below was **verified against the repo before acting** — none was accepted on
the reviewer's word. All accepted findings are applied above; the corrections they forced
are recorded in place rather than only listed here.

## Review: implementation-exec

### Security Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/security-review-output-implementation-exec.out`

No defect in categories (a) bash injection, (b) Perl/untrusted-input handling, or (d)
environment variables; no code ships. Four findings, all on the record rather than the work:
AC7's gate omitting `CHANGELOG.md` (**accepted** — correction recorded above, applied in
`g`); the redirect admissibility rule being open-redirect-shaped as written (**accepted** —
restated in Step 6); the field-allowlist widening precedent (**accepted** — clause added to
Step 2); and TC-3/TC-4 having no recorded result while the Deferral Check is ticked
(**accepted, deferred to `g`** — with its point that both predicates must run over
`usage.tsv` and `first-req.tsv` in scratch, which neither AC7 nor `cwf-manage validate`
covers). The reviewer independently verified the no-content-leakage claim empirically —
21 columns × 11,624 rows, zero values over 60 characters — rather than taking Step 2's word.

### Best-Practice Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/best-practice-review-output-implementation-exec.out`

Three findings. V2's label contradicting the corpus on per-agent `model:` (**accepted** —
V2 relabelled *controlled but not exercised*; this was a real reasoning error, not a wording
quibble: observing non-exercise is not evidence of non-control, and the task's own FR3 bars
a negative without an affirmative source). `ENABLE_PROMPT_CACHING_1H` never resolved to one
of FR1's three values (**accepted** — see V1; resolved `unverified` rather than the
`inapplicable` this reviewer proposed, because its cited source is scoped to the *session*
cache and silent on subagents, which is the scope error the task exists to avoid). The
corpus's billing-mode framing of the 5m/1h split being refuted without being named
(**accepted** — named in V1 and filed as a backlog entry).

### Improvements Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/improvements-review-output-implementation-exec.out`

Three findings, all on the backlog additions rather than the analysis. The duplicate entry
against `BACKLOG.md:1814` (**accepted** — withdrawn and folded, see Step 9; verified
directly, and the reviewer was also right that the withdrawn entry misstated the
`path:line-range` convention). V2 re-deriving `BACKLOG.md`'s model-pinning entry without
cross-referencing it (**accepted** — amended in place). The grant-alignment entry
reproducing V4's derivation with no path citation (**partly accepted** — the path citation
is added, but `docs/conventions/cross-doc-references.md:22` exempts `BACKLOG.md` entries
from the citation-form rules, so that half is style, not a violation; the entry stays
self-standing by design).

### Robustness Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/robustness-review-output-implementation-exec.out`

Six findings, and it caught the worst error in the changeset. V4's sizing percentage off by
~6× and replicated into `BACKLOG.md` (**accepted** — recomputed against both denominators;
the reviewer's arithmetic was right and mine was not). V1 closing "not settable" over a lever
held constant across 100% of the corpus (**accepted** — this is the trap design prior P1
named in advance, and the record had walked into it; V1 now scopes its negative and carries
an `unverified` clause with a costed next step). The grant-alignment chore completing green
while leaving five definitions self-contradictory (**accepted** — verified
`t/exec-changeset-reviewers.t:76-77` and the five bodies directly; recorded in the entry).
The 289-vs-291 confound sum (**accepted** — annotated). V4's next step depending on an
artefact with no reconstruction path (**accepted** — recipe inlined in V4 and in the backlog
entry). Step 7a's inference rule not covering cross-MAP hits (**accepted** — tightened, and
it explains the record's own unexplained 4/29).

### Misalignment Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-240/misalignment-review-output-implementation-exec.out`

Alignment set complete — `sources: 17 entries: 7 dropped: 0 skipped: 0 defects: 0
filtered: 10`, no degradation to state. Four advisory divergences. Backticked destination
URLs against `docs/conventions/cross-doc-references.md:20,29` (**accepted** — converted to
markdown links in `f`; the bare hostnames in the origin allowlist stay backticked, correctly,
as identifiers rather than references). The new backlog entry misstating that convention's
sanctioned `path:line-range` form (**accepted** — corrected, and the unhedging of defect 1's
fix carried into `:1814`). The documented AC7 gate using `$(…)` against
`.cwf/docs/conventions/shell-hygiene.md:30-34` (**accepted, deferred to `g`** — folded into
the same TC-14 restatement as the security reviewer's `CHANGELOG.md` finding, since both
change that one command). The session-hygiene reconciliation discharged more narrowly than
`c` and 238's `i-maintenance.md:45` require (**accepted** — this was the softest-weighted
finding and it was correct; entry filed).

Its non-finding observation is worth carrying: the `CHANGELOG.md` hunk's blank-line changes
in the Task 238/239 entries are `backlog-manager retire` normalising on write, not a hand
edit — and that writer is the subject of the pre-existing `t/backlog-roundtrip-live.t`
failure carried over from Task 239, so this diff is a free data point on it.

## Lessons Learned
Five reviewers ran on this changeset and all five returned `findings`. Two of those findings
were record-level defects that no test covered and no test would have covered:

- **V1 closed over an unvaried lever.** `ENABLE_PROMPT_CACHING_1H` was unset on 100% of the
  corpus, so invariance under it proves nothing, yet the verdict first read `n/a (resolved)` —
  the exact failure design prior P1 named in advance. Now scoped to the `cache_control`
  mechanism, with the clause recorded `unverified` and a one-MAP costed next step.
- **V4's sizing was wrong by ~6×**, and had already been copied into a backlog entry. The
  label also conflated first-request write cost with total. Both denominators are now stated
  explicitly, and TC-15 regression-tests the arithmetic.

A third, from the best-practice reviewer: **V2 was mislabelled "not controlled"** when
`model:` is a per-agent definition field and therefore is CwF-controlled — just not exercised.

The general lesson is that fan-out review and testing fail on disjoint sets. The tests found
instrument defects; the reviewers found defects in what the instruments' output was said to
*mean*. Neither mechanism would have found the other's, and a discovery task's deliverable is
the meaning, not the instrument.

Two smaller ones: absence is not a change (a field recorded on only part of a corpus reads as
a state transition to any naive differ — carry the last observed value forward), and a
redirect-admissibility rule must test the *final* URL's host against the allowlist, not the
origin that issued the redirect.
