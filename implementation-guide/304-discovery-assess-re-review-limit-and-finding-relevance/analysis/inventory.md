# Evidence inventory (Task 304)

FR1 sources, FR2 eras and the D6 shape survey. Counts marked *(survey)* come from
`scripts/survey-responses` (`data/response-shapes.tsv`, `data/report-parse.tsv`,
`data/verdict-words.tsv`); counts marked *(census)* are filled in Step 2 from
`extract-rounds`.

## Sources
Primary records first (FR1).

| Source | Records | Coverage | Gaps |
|--------|---------|----------|------|
| `round` records (`<family>-reviews/<phase>/<run>/round`) | per-run lens set and lens states, sealed | 248 files, Tasks 302–303.x (first: 302) | none before 302; the parent 302 task's own early rounds and every task before it have none |
| `resolutions` records | per-finding `applied` / `backlog` / `raised` flags | 182 files, 302.4 onward (first: 302, 302.4) | none before 302.4 |
| `migrated` records | the run keys present when a phase was migrated to v2.2 | 257 files (Task 303 backfill) | names runs; records no findings |
| `blank` records | a finished reviewed phase with rounds but no record | 489 files (Task 303 backfill), Tasks 124–273 mostly | marks absence only |
| `## Review: Owner Choice (…)` blocks | owner Waived / Deferred / Re-review / Reviewed / Halted per round | 67 blocks in 67 wf files, outside Task 304 (kickoff: 69 in 19 tasks); read by `code_review_disposition_get`, superseded entries included *(census: see `decisions.tsv`)* | none before Task 275 for Waived / Re-review; `(Deferred)` over-cap since 223 |
| Preserved per-lens reports in run directories | the verdict, findings, and the `# Author Response` block | 2460 reports in 564 run directories, Tasks 251–303 *(survey)* | no `no findings` report is preserved, so a clean lens is visible only in the wf file or `round` record |
| Flat per-lens reports (`<family>-reviews/<phase>/<lens>.md`) | one report per lens, no run key | 125 files (102 changeset, 23 plan) in Tasks 256–273 | out of scope by D3; counted per phase as a gap |
| wf files' `## Review:` sections at a round's commit | lens set (`Reviewers launched`) and states for recordless rounds | every reviewed phase | read through git at the round's commit, not the working tree |
| Checkpoints branches | per-phase commits, used by `parse_boundaries` | local refs | main is squashed per task, so subsystem changes inside Task 302 are dated by task number, not by commit |
| BACKLOG `Identified in` lines | escape candidates | 377 lines | attribution is judged (D10) |
| CHANGELOG | later bugfix entries naming earlier tasks | 293 entries | as above |
| Active hours (`cwf-active-hours`) | effort per phase | tasks with transcripts | none before 2026-08-12 |
| Session transcripts | the model's question-tool recommendation and the answer | 66 sessions, 2026-08-12 to 2026-11-07 (file times) | none before 2026-08-12: earlier decisions are `not found` by coverage |
| sibling project E | session memories | not used | this task uses no sibling project E tool (NFR4); recommendations come only from transcripts |
| Maintainer's correctness-and-efficiency assessment (2026-09-08) | out-of-repo assessment | not in the repository | not available to the scripts; cited only if the owner supplies it |
| Memory data points | 302.5 `d-` rounds 11–21; 302.6 `f-` 10 rounds | two phases | cross-checked against the census in Step 2 |

## Eras (FR2)
An era is assigned by **task number**: main is squashed per task, so the subsystem's
history dates each change to the task that made it. Sources: `git log -S` on
`.cwf/lib/CWF/TaskState.pm`, `.cwf/scripts/command-helpers/security-review-changeset`,
`.cwf/docs/skills/{plan,security}-review.md`, `.cwf/lib/CWF/{Common,ReportPreserve}.pm`.

| Era | Tasks | From | Change that opens it |
|-----|-------|------|----------------------|
| E1 | 251–273 | 2026-08-23 (`efd53318`, Task 251) | plan-review reports preserved in run directories keyed by plan revision (`plan-reviews/<type>/<rev12>/`) |
| E2 | 274–301 | 2026-09-08 (`d36fc3a1`, Task 274) | changeset reports preserved in run directories with run keys; the owner Waived / Re-review route over the size cap from Task 275 (2026-09-18, `7b519595`); prior-round plan diffs to plan reviewers from Task 269 |
| E3 | 302, 302.1–302.5 | 2026-10-13 (`4a090361`, Task 302) | sealed `round` records (302.2); per-finding `resolutions` and the two-round stop `third-round-needs-owner` (302.4) |
| E4 | 302.6 onward, 303.x | 2026-10-13 (`4a090361`, Task 302) and 2026-11-05 (`71898e1b`, Task 303) | v2.2 shared rounds for every reviewed phase with `round_limit` (default 3) and `prior_round_lens_review` for every lens (302.6, landed via 303) |

Rounds of review before E1 exist only as wf-file prose and `blank` records (Tasks 124–250):
out of scope, as D3 states.

**Round limit per era × phase**, from the code at the era's change:

| Era | `b-` | `c-` | `d-` | `f-` | `g-` | Source |
|-----|------|------|------|------|------|--------|
| E1, E2 | none | none | none | none | none | no round count in the code; the only cap is the changeset size cap |
| E3 | none | none | none | 2 (from 302.4) | 2 (from 302.4) | `third_round_refusal`, `REFUSAL_THIRD_ROUND_NEEDS_OWNER` |
| E4, v2.1 tasks | none | none | 2 | 2 | 2 | `%KEEPS_ROUNDS{'2.1'}` = `d f g`, limit 2; the glossary says `d-`/`g-` only, and the code is taken |
| E4, v2.2 tasks | 3 | 3 | 3 | 3 | 3 | `round_limit` default; `max_review_rounds` has never been set in the project config (`git log -S max_review_rounds -- implementation-guide/cwf-project.json` is empty) |

**Correction to c- D5**: the over-cap waiver's `cap` (`$WINDOW_PREFIX_RE`) is the
changeset *line* cap, not a round limit, so it cannot cross-check this table. The census
lists the `cap` values seen instead.

**Straddle rule**: a phase belongs to the era of its task. Because eras are task-based, no
phase straddles an era by assignment. What does straddle is the record format: phases with
some runs carrying a `round` record and some not are counted *(census)*.

## Author Response shapes (D6 survey)
Entries in the `# Author Response` block, by shape and era *(survey)*:

| Shape | Example | E1 | E2 | E3 | E4 |
|-------|---------|----|----|----|----|
| `num-label` | `- 3 summary: applied — …`, `- F-I2 …: rejected`, `- 1 (summary): applied` | 1072 | 2074 | 288 | 0 |
| `lens-label` | `- robustness-2: applied — …` | 0 | 0 | 271 | 449 |
| `verdict-first` | `- applied: best-practice-1: …` | 0 | 0 | 0 | 12 |
| `num-item` | `2. summary: applied.` | 0 | 0 | 0 | 0 |
| `num-bold` | `- **4** summary: raised` | 0 | 0 | 0 | 0 |
| `list-other` (no finding label) | `- the link-text rule: applied` | 1076 | 786 | 19 | 10 |
| `prose` | `Both applied.` | 28 | 289 | 40 | 135 |

`num-item` is kept as a shape but matches nothing: every numbered line directly under the
heading that the first survey counted as a response was the report's first finding, since
its verdict word did not map. The parser now ends the block there (`lib/Report.pm`).

Response blocks per report: E1 447 list; E2 834 list, 124 prose, 164 empty; E3 217 list, 17
prose, 62 empty; E4 198 list, 79 prose, 318 empty. An empty block is common in E4, where the
`resolutions` flags carry the disposition.

Verdict words: `applied` 3792, `rejected` 60, `declined` 23, `raised` 13, `partly` 11, `put`
11, `moot` 8, and 37 rarer words (`data/verdict-words.tsv`); the mapping is in `rubric.md`.

The extractor matches exactly these shapes (`lib/Report.pm`, shared with the survey). A
labelled entry gives the finding number; `list-other` and `prose` entries give none, so their
findings are judged (D6 rule 3).

## Finding enumeration
Per report *(survey)*: counted 2368; `no-verdict` (no parseable `cwf-review` block) 70;
`ambiguous-numbering` 19; `no-numbered-items` 3. Each uncounted report becomes one
`uncounted` row with its reason, unless its round's `resolutions` flags name its findings
(a flag's key is `finding_key("<lens>-<n>")`), which recovers them in the census.

## Census reconciliation
From `extract-rounds`, `extract-decisions` and `list-escapes` (Step 2).

- **Rounds**: 647 run directories in the five reviewed phases (E1 90, E2 278, E3 89, E4
  190), in 299 phases. d-'s planning figure of about 1,200 run directories is not
  reproduced. That figure was an estimate written before the census, and no tracked layout
  gives it: 2460 per-lens reports sit in these 647 directories.
- **Records**: 248 `round` and 182 `resolutions` records in scope, against d-'s 252 and
  184. The difference is Task 304's own records at the time d- was written, which are
  excluded.
- **Lens source**: round record 248, wf file at the round's commit 357, reports only 42.
- **Phases with more than one round**: E1 16 of 61 (max 5); E2 65 of 171 (max 6); E3 15 of
  20 (max 21); E4 41 of 47 (max 11).
- **Memory data points**: 302.5 `d-` has 21 rounds and 302.6 `f-` has 10, as the memories
  say.
- **Record-format straddle**: 1 phase has runs both with and without a `round` record.
- **Findings**: 7742 enumerated finding rows, plus 84 `uncounted` rows (70 `no-verdict`, 8
  `report-missing`, 5 `ambiguous-numbering`, 1 `no-numbered-items`). Disposition source:
  `resolutions` 1331, Author Response line 3371, judged (Author Response present but no
  matching line, or an unmapped verdict word) 2264, unrecorded 776.
- **Errors**: 1 `orphan-flag` (a flag matching no enumerated finding) in
  `data/extract-rounds.errors.tsv`.
- **Owner records**: 162 entries in 34 tasks, superseded entries included: Re-review 86,
  Waived 51, Deferred 17, Reviewed 7, Halted 1. The 67 current records match the 67 `##
  Review: Owner Choice` headings; kickoff's 69 included Task 304's. 17 records do not
  verify and are tagged `unverified`.
- **Recommendations**: 164 question-tool calls offering waive / re-review / defer, from
  2026-08-12 on. 84 owner records pair with one (31 by run key, 2 by window, 51 by order for
  superseded entries that keep no run key); 78 are `not found`. In 71 of the 84 the
  question's answer is the record's kind; the 13 others are listed in `decisions.tsv` (owner
  choice against `chosen`), and FR5 reports them as pairing doubts.
- **Escape candidates**: 325 (entry, named task) pairs from 226 BACKLOG and bugfix or hotfix
  CHANGELOG entries.
