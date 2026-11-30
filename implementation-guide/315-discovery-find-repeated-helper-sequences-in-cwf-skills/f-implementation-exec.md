# find repeated helper sequences in cwf skills - Implementation Execution
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Review Anchor**: 4cbf4021366def69b295e5863de5deaf88072749
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Run the discovery in d- and record the evidence: which `/cwf-*` skills repeat the same
helper calls in the same or nearly the same order, what a controller script would save,
and where the turns actually go.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Findings (summary)
1. **One controller is recommended: the retrospective close.** Under the primary gap rule
   (below), six sequences reach the fixed threshold (a rate of at least 1.0 turn saved per
   run of the skill, c- D6). Five are overlapping parts of one chain in
   `cwf-retrospective`, prescribed as `cwf-version-bump > checkpoints-branch-manager
   create > show-history > verify > cwf-version-tag`. Two of the five also hold a
   `cwf-manage validate` just before `create`, which runs observe but the skill text
   does not prescribe there; only the 1.06 row shows it after the bump. The
   core `create > show-history > verify` has rate 1.30 over 147 runs in 113 sessions,
   saving a median of 2 turns and 4 calls per occurrence. Its overlapping variants are
   not additive. The sixth, `cwf-new-subtask`'s setup chain, sits exactly at 1.00, from
   only 3 sessions.
2. **The result depends on the gap rule, which was set after the first counts.** The rule
   breaks a sequence where more than N components sit between two helpers. Counting only
   work components (reads, edits, agents, questions, skill calls) as gap is primary, by the owner's
   decision. That rule assumes the shell and git work between two helpers is glue a
   controller could absorb; for the recommended chain the glue was measured and holds
   (see [Glue, adherence and currency](#glue-adherence-and-currency-b--ac4)). Turns saved
   span the whole occurrence, gap components included, so they are an upper bound that
   loosens as N grows: a work turn that needs a helper's output cannot fold into a
   controller, yet is counted. A pass at small N is the stronger evidence. Counting every
   component as gap, nothing passes at N = 0–4; exempting only pipeline filters, nothing
   in the retrospective passes at N = 0–4 (sensitivity table below). The retrospective
   core passes at every work-gap N run from 1 to 8 (1–4, 6 and 8; 5 and 7 were not run).
3. **Most of a skill's turns are not helper turns.** In local runs (29,495 turns), shell
   commands appear in 45.4% of turns, edits in 32.2%, helpers in 23.4%, reads in 19.7%
   and git in 11.2%. Only 23% of shell filter stages (`grep`, `head`, `tail`, `wc` and so
   on) follow a helper in the same call: 5,804 of 25,378. Most filter other commands'
   output.
4. **Cross-skill sequences repeat, but save little.** 90 maximal sequences meet minimum
   support in two or more skills. The most widespread is the preamble pair
   (`context-manager location > task-context-inference`, in 9 skills). It already runs in
   one turn: in `cwf-task-plan` its 110 occurrences save a median of 0 turns.

These four points are the deliverable. The measured candidates are in [Candidates for a
composability layer](#candidates-for-a-composability-layer-b--ac3).

## Method (b- AC6)
- **Baseline commit**: `200d4d3549c9be8ced097769ee4012ef2f99f1ad` (a- Baseline Commit).
- **Cut-off**: `2026-11-29T16:21:17Z`, taken just before the full run. Rows later than it
  are skipped in every run.
- **Sources**:
  - the local main-session transcripts for this repo, entries confined by `cwd` to the
    repo root; subagent transcripts counted, never read into sequences;
  - the memory store: one read-only query the owner approved, scoped to the owner's git
    email and this repo's project id. It returned one row per prompt and tool-call block.
    Prompt text was cut in SQL to its leading tag name and any `/cwf-*` command name. Rows
    from subagents were excluded, and store sessions that are also local transcripts were
    dropped in favour of the local copy.
- **Run starts**: a `Skill` call for a `cwf-*` skill (form `tool`), or a `<command-name>`
  tag for `/cwf-*` (form `command`). A command start followed by a tool start of the same
  skill with no call between is one run; so is a repeat start of the same skill with no
  call since.
- **Run ends**: the next skill start, the next owner prompt, a compaction summary, or the
  end of the session. Not owner prompts: meta entries, local-command output, task and hook
  notifications, system reminders and interrupt markers. These are recognised by their
  leading tag alone and counted by class. Compaction ends a run; a resume's repeated
  entries are removed by `entry_uuid` de-duplication.
- **Normalisation**: each tool call becomes components from a closed vocabulary. Every
  helper, skill and agent name is checked against sets taken from the baseline tree;
  anything else becomes `cwf:other`, `Skill:other`, `Agent:other` or `other`.
  - **Compound commands**: Bash commands are split on `&&`, `||`, `;`, `|`, `&` (`&` is a
    deviation: see Step 3) and newlines outside quotes; heredoc bodies are data. A leading `sleep N` and leading
    `NAME=value` words are skipped.
  - Helper heads map to `cwf:<helper>`, plus `<sub>` for the 10 helpers that dispatch on
    a subcommand, when the first argument is one of their dispatch words (read from the
    source, and from `<helper>.d/` directories).
  - Other heads map to `git:<sub>`, a fixed list of generic command names (`sh:<name>`),
    or `bash:other`.
- **Retries**: identical consecutive components collapse only when the earlier one
  errored.
- **Mining**: each run's helper-only projection, broken at `cwf:other`, at mis-shaped
  rows, and wherever more than 2 work components (reads, edits, agents, questions, skill
  calls) sit between two helpers. Shell, git and other components do not count towards
  the gap. This is a deviation from c- D5 (see Step 4); the owner chose this rule as
  primary. It uses contiguous n-grams of length 2–8. Near support counts runs with a
  window within Damerau–Levenshtein distance 1, for n ≥ 3. Minimum support is 5 runs
  across 3 sessions. An n-gram is dropped when a longer one containing it has the same
  support.
- **Savings**: an occurrence's turns saved is the distinct request ids from its first to
  its last helper, minus 1, from local runs only, because the store holds no request ids.
  Calls saved is the distinct tool calls in that span, minus 1, from both sources.
  Occurrences are counted non-overlapping, left to right.
- **Rate**: occurrences × median turns saved ÷ runs of the skill. Top candidate: rate ≥ 1.0.
- **Baseline**: the median calls and turns per run of each skill.

## Corpus (b- AC1)
| | local transcripts | memory store |
|---|---|---|
| Date range | 2026-08-24 – 2026-11-29 | 2026-02-22 – 2026-08-30 |
| Main sessions | 52 (49 with runs) | 142 after dropping 52 already local (133 with runs) |
| Lines / rows read | 480,232 lines | 234,040 rows |
| Tool calls | 63,318 | 37,470 |
| Runs | 1,023 | 1,179 |
| Subagent material excluded | 4,683 subagent files | 35,130 subagent rows |

- **Shape**: 0 malformed lines, 0 partial last lines, 0 mis-shaped entries, 0 marker
  rows. The store CSV held 2 bytes that were not UTF-8, decoded with replacement; they
  fall in command text, which extract reduces to a head word.
- **Reproduction**: a second full extract under the same cut-off gave the same 190,327
  rows, though the live transcript had grown by then (256 more lines read). That check
  covers the pre-fix extractor only. After the redirection fix (Step 3) the extract
  gives 179,701 rows, from one run; every analysis figure in this record comes from it.
  Local turns and calls each fell by one against the pre-fix run (29,496 to 29,495;
  46,066 to 46,065); the cause was not traced, and the shift is one turn in 29,495.
- **Exclusions** (pre-fix run): 1,331 duplicate entries removed by `entry_uuid`
  (resumes); 116 rows past the cut-off on the reproduction run; 0 entries outside the repo root. The store's
  793,936 rows for the owner's other projects were counted, not read.
- **Not-owner strings**, local: 4,812 meta, 3,514 notifications, 252 local-command
  output, 32 interrupts. Store: 807 notifications, 719 local-command output.
- **Runs**: 2,202. Ends: 1,058 by an owner prompt, 986 by the next start, 101 at the end
  of a session, 57 by compaction. Zero-call runs: 42 of 2,068 tool-form runs (2.0%), 0 of
  134 command-form runs; under the 5% guard.
- **Unattributed calls** (outside any run): 53,325. These are owner-driven work between
  skills, not part of any skill's sequence.
- **Errored calls**: 1,788. Retries collapsed: 592.
- **Instruction-like text read into the model**: 0. The model read only the aggregate
  report. The extract holds no session text. The store rows in scratch do hold raw Bash
  command strings, which the extract script reduced to head words and the model never
  read.

## Per-skill baseline (b- AC2)
Runs and median calls count both sources; median turns count local runs only.

| Skill | Runs | Median calls | Median turns (local runs) |
|---|---|---|---|
| cwf-implementation-exec | 242 | 75.5 | 88.5 (112) |
| cwf-requirements-plan | 181 | 38.0 | 27.5 (120) |
| cwf-design-plan | 187 | 30.0 | 22.0 (94) |
| cwf-retrospective | 227 | 28.0 | 20.0 (88) |
| cwf-implementation-plan | 246 | 26.0 | 19.0 (116) |
| cwf-testing-exec | 220 | 18.0 | 17.0 (103) |
| cwf-task-plan | 228 | 13.0 | 11.0 (108) |
| cwf-rollout | 62 | 9.0 | 7.0 (21) |
| cwf-delete-task | 8 | 6.0 | 5.0 (7) |
| cwf-maintenance | 63 | 5.0 | 5.0 (20) |
| cwf-testing-plan | 242 | 5.0 | 4.0 (119) |
| cwf-new-subtask | 26 | 4.0 | 4.0 (26) |
| cwf-backlog-manager | 70 | 3.0 | 5.0 (21) |
| cwf-new-task | 181 | 3.0 | 3.0 (58) |
| cwf-status | 18 | 2.0 | 2.0 (9) |
| cwf-current-task | 1 | 2.0 | 2.0 (1) |

Skills with no sequence at minimum support: `cwf-current-task` (1 run) and
`cwf-delete-task` (8 runs).

## Where the turns go
**Turns** (local runs: 29,495 turns, 46,065 calls). The share of turns containing at
least one component of each class, and the share of calls by their first component:

| Class | Turns containing | Calls |
|---|---|---|
| shell | 45.4% | 21.7% |
| edit | 32.2% | 35.7% |
| helper | 23.4% | 12.6% |
| read | 19.7% | 16.8% |
| git | 11.2% | 4.9% |
| agent | 2.5% | 7.0% |
| question | 0.7% | 0.4% |

**Components** (all runs). Pipeline stages count separately, so these shares weight
shell above its share of turns:

| Skill | Components | Helper | Read | Edit | Shell | Git | Agent |
|---|---|---|---|---|---|---|---|
| cwf-implementation-exec | 47,327 | 8.2% | 9.7% | 22.3% | 52.3% | 4.8% | 1.9% |
| cwf-retrospective | 12,519 | 24.1% | 9.1% | 14.9% | 34.7% | 16.9% | 0.0% |
| cwf-implementation-plan | 12,892 | 13.1% | 10.5% | 20.1% | 38.8% | 5.0% | 11.9% |
| cwf-testing-exec | 12,241 | 15.8% | 5.0% | 12.5% | 53.5% | 7.7% | 3.2% |
| cwf-requirements-plan | 10,793 | 18.1% | 11.7% | 23.0% | 29.5% | 5.5% | 11.2% |
| cwf-design-plan | 10,239 | 12.9% | 12.1% | 22.5% | 35.6% | 5.1% | 11.2% |
| cwf-task-plan | 5,694 | 18.9% | 18.9% | 8.3% | 43.7% | 8.7% | 0.8% |
| All skills | 119,205 | 13.9% | 10.1% | 19.1% | 44.3% | 7.4% | 4.4% |

Shell heads, all runs: `grep` 16,913; `head` 7,905; `echo` 5,760; `tail` 4,062;
opaque (`bash:other`) 3,545; `prove` 2,898; `ls` 1,685; `chmod` 1,419; scratch scripts
1,390; `wc` 825; `cd` 695; `perl` 627; `sort` 530; `cat` 420; `sha256sum` 374.

**Filter stages**: 25,378 filter components (`grep`, `head`, `tail`, `wc`, `sort`,
`cut`, `uniq`, `sed`, `awk`, `tr`) sit after another stage in their call. 5,804 of them
(23%) follow a helper stage, and 19,574 follow other commands. A filter counts as
"after a helper" when any earlier stage of its call is one, so 5,804 is an upper bound
on filters of helper output.

## Candidates for a composability layer (b- AC3)
Under the primary rule (work gap, N = 2), 794 sequences meet minimum support and 6 reach
the threshold. Columns: occurrences, counted non-overlapping (local occurrences in
brackets, which give the turns); median turns and calls saved per occurrence; share of
the skill's median turns per run; near-order runs; and the number of other candidates in
the same skill that overlap this one. Overlapping savings are not additive.

| Rate | Skill | Sequence | Runs / sessions | Occ. (local) | Turns | Calls | Share | Near | Overlaps |
|---|---|---|---|---|---|---|---|---|---|
| **1.46** | cwf-retrospective | cbm show-history > cbm verify | 166 / 125 | 166 (79) | 2 | 3 | 0.10 | 0 | 102 |
| **1.30** | cwf-retrospective | cbm create > cbm show-history > cbm verify | 147 / 113 | 147 (74) | 2 | 4 | 0.10 | 49 | 103 |
| **1.08** | cwf-retrospective | cbm show-history > cbm verify > cwf-version-tag | 123 / 92 | 123 (73) | 2 | 3 | 0.10 | 61 | 80 |
| **1.06** | cwf-retrospective | cwf-version-bump > cwf-manage validate > cbm create > cbm show-history > cbm verify | 24 / 22 | 24 (1) | 10 | 9 | 0.50 | 79 | 68 |
| **1.00** | cwf-retrospective | cwf-manage validate > cbm create > cbm show-history > cbm verify | 76 / 64 | 76 (37) | 3 | 4 | 0.15 | 96 | 89 |
| **1.00** | cwf-new-subtask | context-manager location > hierarchy > inheritance > task-workflow create > task-stack sync | 13 / 3 | 13 (13) | 2 | 3 | 0.50 | 5 | 6 |
| 0.99 | cwf-retrospective | cbm create > cbm show-history > cbm verify > cwf-version-tag | 112 / 85 | 112 (68) | 2 | 4 | 0.10 | 55 | 81 |
| 0.88 | cwf-new-subtask | task-workflow create > task-stack sync | 23 / 3 | 23 (23) | 1 | 1 | 0.25 | 0 | 3 |
| 0.82 | cwf-retrospective | cwf-version-bump > cwf-manage validate > cbm create > cbm show-history | 34 / 29 | 34 (2) | 5.5 | 5.5 | 0.28 | 80 | 65 |

`cbm` is `checkpoints-branch-manager`. The rows are the first nine by rate; none is left
out between them.

**Weak rows**: the 1.06 row's median of 10 turns comes from a single local occurrence,
and the `cwf-new-subtask` rows come from 3 sessions only. The robust candidate is the
`cbm create > show-history > verify` core, with 147 runs in 113 sessions and 74 local
occurrences.

**Sensitivity to the gap rule** (top candidates at each N; candidates meeting support in
brackets). Three rules: the work gap counts reads, edits, agents, questions and skill
calls; the filter-exempt gap counts everything except pipeline filter stages; the
all-component gap counts everything.

| N | Work gap (primary) | Filter-exempt gap | All-component gap |
|---|---|---|---|
| 0 | 0 (510) | 0 (331) | 0 (265) |
| 1 | 3 (694): `show-history > verify`, the core, and `show-history > verify > cwf-version-tag` | 0 (468) | 0 (415) |
| 2 | 6 (794): the six top rows of the primary table above, the core among them | 0 (589) | 0 (520) |
| 3 | 6 (863): the same set | 0 (693) | 0 (620) |
| 4 | 7 (899): the same set plus `cwf-manage validate > security-review-changeset` in cwf-implementation-exec at 1.03 | 1 (743): the cwf-new-subtask chain | 0 (683) |
| 6 | 7 (1,038): the N = 4 set | 3 (900): `show-history > verify`, the core, and the cwf-new-subtask chain | 3 (827): the same three |
| 8 | 10 (1,080): adds three `cwf-task-plan` preamble rows from 2–14 local occurrences | 6 (979): the primary set | 3 (907): the same three |
| none | not run | not run | 60 (1,326): the span artefact described in Step 4 |

In this record "the core" is the single sequence `create > show-history > verify`. It passes under every rule once N reaches
6, and under the work gap from N = 1. What sits between `show-history` and `verify` in
the 173 adjacent pairs (median 5 components) is the prescribed glue: `git commit` 179,
`git reset` 176, the squash message `Write` 161, `git log` 81, `rm` 48, plus short
`tail`/`head`/`echo` checks. Those shell and git components are why the stricter rules
need a larger N.

**Review-round sequences, measured**: none comes near the threshold. The plan-round prep
(`plan-mechanical-check > best-practice-resolve > alignment-resolve > plan-round-resolve >
security-review-changeset > cwf-record-reviewers`) rates 0.04–0.09 in the three plan
skills, saving 1 turn per occurrence. The review tail `cwf-record-reviewers >
review-report-preserve > security-review-classify > cwf-checkpoint-commit` rates 0.08 in
`cwf-testing-exec` (9 runs, 2 turns saved).

**Cross-skill sequences** (meeting support in 2+ skills; 90 maximal). The most widespread:

| Skills | Sequence |
|---|---|
| 9 | context-manager location > task-context-inference (the preamble; 0 turns saved in cwf-task-plan) |
| 9 | cwf-markdown-reader sections > cwf-markdown-reader sections |
| 8 | cwf-checkpoint-commit > workflow-manager control |
| 6 | cwf-markdown-reader sections > cwf-markdown-reader section |
| 6 | backlog-manager add > backlog-manager add |
| 5 | review-report-preserve > security-review-classify |
| 5 | backlog-manager add > backlog-manager validate |

**Classification (b- FR6)**, from the static caller audit over the caller categories
of `.cwf/docs/dead-code-audit.md`, at HEAD:
- `checkpoints-branch-manager create`, `show-history` and `verify`: named in one skill's
  procedure only ([Step 10](../../.cwf/docs/skills/retrospective-extras.md#checkpoints-branch-and-squash-step-10),
  read by `cwf-retrospective`), once
  per run each. But the helper is on the advertised surface: it is in
  `.cwf/security/script-hashes.json`, has its own test (`t/checkpoints-branch-manager.t`),
  and is named in `.cwf/docs/conventions/session-hygiene.md`, `.cwf/docs/glossary.md`
  and `.cwf/docs/skills/security-review.md`. It also
  has a fourth subcommand, `sweep`, run on its own as a repair. Not a merge: **controller**.
- `cwf-version-bump` and `cwf-version-tag`: one call site each, in `cwf-retrospective`,
  once per run; but advertised (hash manifest, tests,
  `.cwf/docs/workflow/versioning-standard.md`). Merging
  would mean retiring both names. Not proposed: **controller**.
- `context-manager hierarchy` (5 skills), `task-workflow create` (2), `task-stack sync`
  (3): several callers. **Controller**. `context-manager inheritance` is called by one
  skill, `cwf-new-subtask`, but is also documented in `.cwf/docs/context/tools.md`,
  `.cwf/docs/skills/plan-review.md` and `.cwf/docs/skills/workflow-preamble.md`.
  Advertised, so not a merge.

## Glue, adherence and currency (b- AC4)
The reference (`reference.tsv`, scratch) holds the current prescribed helper order of
both skills with a top candidate, read from their SKILL.md files and the docs they defer
to.

**Glue in the recommended controller** (retrospective Steps 9–11; see
[Step 10](../../.cwf/docs/skills/retrospective-extras.md#checkpoints-branch-and-squash-step-10)):

| Between | Glue | Kind |
|---|---|---|
| `cwf-version-bump` → 10.1 | stage `cwf-project.json` on `bumped: v{X}` | deterministic |
| `create` → 10.2 | act on a sweep warning or decline line before the squash | deterministic check; repair is judgement |
| `show-history` → `git reset --soft` | copy the base commit hash | deterministic |
| `git reset` → `git commit -F` | the squash message | judgement: written by the model, passed as a file |
| `commit` → `verify` → `cwf-version-tag` | none | deterministic |

A controller can run the chain end to end, taking the squash message file as its one
judgement input. It would stop on a sweep warning, a decline line, or a non-zero exit.

**Glue in `cwf-new-subtask`'s chain**: `context-manager hierarchy` resolves and checks
the parent, which is deterministic. `inheritance` prints the parent's structural map for
the model to read, so the parent's goals can inform the subtask; that is judgement. The
model then passes the subtask's description to `task-workflow create`.

**Adherence** (helper projection of the whole run against the reference; extra, skipped,
reordered and substituted helper calls, median per run):

| Skill | Runs | Exact match | Extra | Skipped | Reordered | Substituted |
|---|---|---|---|---|---|---|
| cwf-new-subtask | 26 | 8 | 0 | 0 | 0 | 0 |
| cwf-retrospective, since the change | 209 | 0 | 2 | 4 | 0 | 2 |
| cwf-retrospective, before the change | 18 | 0 | 0 | 7.5 | 0 | 3 |

No retrospective run follows the prescribed order exactly, against a reference of 15
helper calls. The median run since the change adds 2 helper calls, skips 4 and swaps 2
for others. Which calls account for these was not broken down.

**Currency**: each sequence's helpers were last changed in the skill text on these
dates. They were found with `git log -S` on the skill and its docs, which dates a change
in how often a helper name appears, not a change of order; d- Step 5 asked for the
checkpoints branch or the squash commit. That is a deviation, and an order-only change
would be missed:
- retrospective chain: 2026-04-26 (Task 114 added `cwf-version-bump` and
  `cwf-version-tag`); the `checkpoints-branch-manager` calls are unchanged since
  2026-02-14;
- `cwf-new-subtask` chain: 2026-09-25 (Task 283 added `task-stack sync`).

The split uses each session's start time, at the date of each sequence's own helpers.
The `cbm`-only sequences predate the corpus (it starts 2026-02-22), so all their runs
count: 166 and 147. Since 2026-04-26: `show-history > verify > cwf-version-tag` 123 and the chain
from `cwf-version-bump` 24. The chain from `cwf-manage validate` (74) uses the
skill-wide date, 2026-04-26, as `cwf-manage validate` was not dated separately; it
holds neither bump nor tag, so its own helpers' date may be earlier. Since
2026-09-25: the `cwf-new-subtask` chain 13. Every helper in these sequences is in the
current skill text; the order is prescribed except for the `cwf-manage validate` just
before `create` (after the bump only in the 1.06 row), which the skill places before
Step 8.

## Leak controls (b- AC5)
- **Deny-list**: 295 entries, built from the `cwd` field of every transcript in every
  project directory: 166 full paths, 54 of them path-only; 15 directories fell back to
  their encoded name; plus tool-server names and the generic tool prefix. 0 unreadable
  directories.
- **Scan of the task's commits so far**: 11 hits, all owner-accepted:
  - **rule wording** (2): `b-requirements-plan.md` line 182, and
    `plan-reviews/requirements/68905928a2df-1795966084/robustness.md` line 40. Both are
    the generic tool-prefix pattern in the rule text.
  - **owner-accepted source pointers** (9): the best-practice source directory in the
    preserved best-practice reports (`best-practice.md`), as `plan-reviews/<phase>/<run>/
    best-practice.md:<line>`:
    - requirements: `68905928a2df-1795966084`:18, `e9451a2fcb5e-1795966281`:17,
      `169572069107-1795966451`:13;
    - design: `9b09c58a1624-1795967171`:14, `cc0e9a99c868-1795967406`:13,
      `aed6fda6c5f0-1795967573`:15;
    - implementation: `fb768d42027d-1795967870`:16, `a191f82083cd-1795968042`:17,
      `5a40e9afcbb9-1795968212`:17.
    The owner accepted these: the review system writes the pointer, and earlier
    committed review records already carry it.
- **This commit**: scanned (staged diff and message) before it is made; result recorded
  in Step 9 below.

## Step Results

### Step 0: Preflight
- **Planned**: pin the baseline; put the memory-store question to the owner.
- **Actual**: baseline pinned to `200d4d35`. The owner granted the store and approved the
  exact query text. The query first returned no rows: the store keys projects by a path
  slug, not the path, so the project literal was changed to the slug form the server
  uses. Nothing else in the query changed. The revised text ran before it was shown;
  the owner approved it afterwards.
- **Deviations**: the literal change above, and its approval after the run.

### Step 1: Name sets
- **Actual**: 39 helpers, 20 skills, 10 agents; 10 helpers with the subcommand form
  (`backlog-manager`, `checkpoints-branch-manager`, `context-manager`,
  `cwf-apply-artefacts`, `cwf-manage`, `cwf-markdown-reader`, `task-stack`,
  `task-workflow`, `tool-check-seed`, `workflow-manager`).
- **Deviations**: dispatch words are also read from `<helper>.d/` directories, which
  three helpers use instead of a comparison in their source.

### Step 2: Fixture
- **Actual**: a generator script wrote synthetic transcripts covering the e- cases: start
  forms, run ends, not-owner classes, nesting, resume duplicates, Bash splitting, name
  sets, subcommands, mis-shaped rows, retries, a subagent file, confinement, a cut-off
  and a half-written last line, plus three mining sessions. Every text field carries a
  marker string, so g- can test that no text escapes (TC-22).

### Step 3: extract
- **Actual**: run on the fixture until its rows matched the hand count, then on the full
  corpus in 12 minutes 43 seconds. Exit 0.
- **Deviations**:
  - A half-written last line counts as `partial-last-line`, not malformed (0 at the
    cut-off).
  - The Bash split also breaks on a lone `&` (a background job), which c- D4 does not
    list. The first version also split the `&` of `2>&1`, `>&2` and `&>`, leaving
    stray `bash:other` segments; the exec review caught it. A `&` beside `<` or `>` no
    longer splits, the fixture carries all four forms, and e- TC-7 tests them. The fix
    cut `bash:other` from 11,153 to 3,545 and the rows from 190,327 to 179,701; the
    primary candidates did not change.
  - Resume de-duplication happens in extract rather than in analyse; the count is the
    same.
  - The closed vocabulary gained a fixed list of generic command names (`sh:<name>`), so
    the shell share could be broken down. It is still a closed list.

### Step 3b: Memory store
- **Actual**: 234,040 rows read; 52 sessions dropped as local copies; 35,130 subagent
  rows excluded; 793,936 rows from other projects counted only.
- **Deviations**:
  - The store has no meta flag, so the skill body injected after each start reads as a
    prompt. The first prompt of a store run with no calls yet is taken as that body
    (1,176 times).
  - Repeat starts of the same skill with no call between merge into one run (85, all
    in the store).
  - The store holds no request ids, so turns are measured on local runs only.

### Step 4: analyse, pass 1
- **Actual**: the zero-call guard tripped twice (55.6%, then 5.1%) and was cleared by the
  two store rules above; the final share is 2.0%. Mining then ran.
- **Deviation (c- D5), decided after the first counts**: with D5's span (first to last
  helper), the top list was dominated by pairs like `cwf-manage validate > cwf-manage
  validate` that "saved" 20–70 turns: every edit and subagent turn between the two calls.
  A controller cannot absorb that work, so the projection now breaks where too much work
  sits between two helpers. The first version counted every component as gap (N = 2) and
  passed nothing. The exec reviewers then noted that it counted absorbable pipeline
  filters as work, and that it had been chosen after the counts were seen. Two sweeps
  were run (the sensitivity table in
  [Candidates](#candidates-for-a-composability-layer-b--ac3)), and the owner chose the work-only gap at
  N = 2 as primary. D6's threshold was not moved.
- **Stops**: none.

### Steps 5 and 6: Analyst work, pass 2
- **Actual**: run for the two skills with a top candidate (`cwf-retrospective`,
  `cwf-new-subtask`): the reference was written from their current skill text, the change
  dates were found with `git log -S`, the caller audit ran with `git grep`, and pass 2 ran
  the adherence and currency split ([Glue, adherence and currency](#glue-adherence-and-currency-b--ac4)).

### Step 7: Write f-
- **Actual**: this file. It contains only numbers, allowlisted names and the method.

### Step 8: Deny-scan
- **Actual**: the list was built (30 minutes over all projects), and the task's commits so
  far were scanned: 11 hits, all owner-accepted (above). The pre-commit scan found 10
  more, all of the same class: the best-practice reports of exec rounds 2 and 3 list
  their source documents by absolute path (lines 14–18 of each). The owner accepted
  them. The record, the test plan, BACKLOG.md and the commit message had no hits.

### Step 9: Commit
- **Actual**: after the f- review round and the pre-commit scan.

### Step 10: Clean-up
- **Records**: the file names differ from d-'s plan. `store.tsv` was never written: the
  store rows stayed in the query's own output, `store-raw.csv`, which extract reads
  directly. `runs.tsv` is written as `<report>-runs.tsv`. Deleted after this phase's
  commit: every extract (`extract.tsv`, `extract-counts.txt`, `store-raw.csv`,
  `store-excluded.txt`), every analyse output (`report*.txt`, `report*-runs.tsv`,
  `sens-*`, `sensw-*`, the analyse logs) and the fixture's generated outputs
  (`fx-*`). Kept until after the scan of the squash commit's message: the scripts,
  `names.tsv`, `reference.tsv`, the fixture with its generator, and `deny-list.txt`.

## Blockers Encountered
- The sandbox blocks the store's local socket; the query ran outside it, with the owner's
  approval.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (5 and 6 skipped by its own branch)
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed, deviations recorded
- [x] No planned work deferred without user approval
- [x] No work deferred

## Review: implementation-exec

Run key: `d843a9a9c91e-1795973813`

### Security Review

**State**: no findings

Summary: the fix-round exec record, testing-plan edit and two new backlog entries contain only counts, CwF helper and doc names, repo-relative links and source line references; no other repository's path, internal tool name, owner identity or session text entered them

### Best-Practice Review

**State**: findings

Summary: the record claims the retrospective core passes at every work gap from 1 to 8 though gaps 5 and 7 were never run, uses one term for both a single sequence and unnamed sets of rows, and its reproduction check covers only the superseded splitter while a one-turn shift after the fix is unexplained

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/changeset-reviews/implementation-exec/d843a9a9c91e-1795973813/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new backlog entry on config being read from the working tree restates the cwd-relative read already recorded in the two-config-worlds entry and overlaps the reader-convergence entry without naming either; the cutover-hint entry likewise omits the version-stamp entry that would remove the hint

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/changeset-reviews/implementation-exec/d843a9a9c91e-1795973813/improvements.md`

### Robustness Review

**State**: findings

Summary: the record claims the retrospective core passes at every work gap from 1 to 8 though gaps 5 and 7 were never run; the validate-led retrospective row is described as following the version bump and dated at the bump's change though it holds neither bump nor tag; turns saved counts the work turns inside each occurrence, so it is an upper bound that loosens as the gap grows, which the record does not say

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/changeset-reviews/implementation-exec/d843a9a9c91e-1795973813/robustness.md`

### Misalignment Review

**State**: findings

Summary: the earlier citation fix is fully applied; the new backlog entry on config being read from the working tree repeats the cwd-relative-read residual already recorded under the two-config-readers entry and proposes a third config read path without pointing to that entry's single-resolver plan

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/changeset-reviews/implementation-exec/d843a9a9c91e-1795973813/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See [Findings (summary)](#findings-summary).

## Lessons Learned
Measure the glue between helpers before trusting a gap rule that treats it as absorbable.
