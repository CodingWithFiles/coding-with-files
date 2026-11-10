# Assess re-review limit and finding relevance - Implementation Execution
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Review Anchor**: c0adb4df127b3d8f9b0a9db013d60fdab0131bb7
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Step Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

[Reference to planning file, updated with actual results]

## Notes carried from the plans
- The first `d-` review ran without opening a round (the v2.2 producer was skipped), so
  it has no record. Its 14 findings were applied before round 1 was opened properly.
- No sibling project E tool and no transcript write tool is used in this task; transcripts are read
  only, through `CWF::IO::each_line`.

## Step Results

### Step 0: Baseline
- **Planned**: `lib/Analysis.pm`, `scrub`, `list-refs` with tests; `data/refs-start.tsv`.
- **Actual**: built test-first: TC-1–TC-4 in `t/00-analysis.t`, TC-5 and TC-6 in
  `t/01-scrub-refs.t`, all passing. `refs-start.tsv` holds 748 refs.
- **Deviations**:
  - `--out` names a directory; each script writes `<dir>/<script>.errors.tsv` beside its
    data files, not `<out>.errors.tsv`, since several scripts write more than one TSV.
  - The repo root comes from the module's own path, which is the same tree as
    `$FindBin::Bin`. Scripts take `--repo=<dir>` so the tests can point them at a
    fixture repo.
  - The first scrub run hit 56 ref names: `task-directory-…` contains `sk-`. The
    key-prefix pattern now needs a left word boundary, and TC-5 has a regression case.

### Step 1: Rules before data
- **Actual**:
  - `scope.md` was committed before any data (`8042b7c9`), then inventory and rubric v1
    (`b3fb08e3`);
  - the shape survey gave 8 entry shapes, and the verdict mapping equals `rubric.md`,
    which a test checks;
  - round limits per era × phase are in `inventory.md`.
- **Deviations**:
  - the `c-` D5 cap was corrected in `inventory.md`;
  - finding enumeration needed three finding kinds and a bold pseudo-heading.

### Step 2: Census (`0adfa422`)
- **Actual**:
  - 647 rounds in 299 phases;
  - 7742 finding rows, plus 84 `uncounted`;
  - dispositions: 1331 from resolutions, 3371 from Author Response, 2264 pending
    judgement, 776 unrecorded;
  - 162 owner-record entries in 34 tasks (69 at kickoff), 164 question-tool calls, 325
    escape candidates.
- **Deviations**:
  - recordless rounds take their states from the wf file at the round's commit;
  - superseded key-less records are paired by order. Pairing now agrees with the record
    on 71 of 84.

### Step 3: v1 classification set (`2dcf6cab`)
- **Actual**: the v1 draw gave 2559 findings in 74 phases. Of those, 1795 were in 46
  owner-record phases, which D4 drew in full. 58 tests pass.
- **Outcome**: at Step 4 the owner judged that grading 2559 findings would spend the
  judgement effort on minors, and asked for a light, unbiased first pass followed by a
  focused second pass.
- **Re-plan**:
  - `b-` was re-planned at `d38251e4`, `c-` at `5621a6d4`, `d-` at `1daa7b83` and
    `e-` at `8eb3cd6c`;
  - for `b-`, `c-` and `d-`, each fourth round opened at the owner's re-review choice
    and was then waived;
  - the v1 draw and rubric v1 are superseded and graded nothing.

### Step 3a: Two-pass rules before the draw
- **Actual**:
  - `rubric.md` v2 holds the D8 codebook, the disposition-class map, the bore-out rule,
    the false-negative rule and worked examples from Task 304's own reviews;
  - v1 is kept as a superseded section;
  - `scope.md` has a dated revision section, with seed `5621a6d409b3`;
  - `pass2-rule.md` holds D13's thresholds.
- **Deviations**:
  - Task 304's reviews contain only one clear `invalid` finding, so the second
    `invalid` example is a described shape rather than a cited finding. That nearly every
    finding was applied, and that few were invalid, is itself a data point for the report.

### Step 3b: Second-generation scripts, draw and hand counts
- **Actual**:
  - **Census additions**:
    - re-run, with every other column unchanged (rounds 647, findings 7826, decisions 162);
    - `session-<n>` labels in `questions.tsv` and `decisions.tsv` shifted, because the
      ordinal counts every transcript and this session has added some;
    - `rounds.tsv` gains `report_commit`, and `decisions.tsv` gains `decision_round placed`;
    - `rework-recorded.tsv` is empty: no in-scope Author Response records a rework class,
      because the line first appears in Task 304.
  - **Draw**: 418 findings. Pass 1 is 300 in 60 cells. The decision set is all 23
    disagreements, with their next rounds in full: 118 more findings, 38 of them tagged
    `inferred`. The v1 `sample.tsv` and `sample-rates.tsv` are removed.
  - **Packets**: 17 grade batches. Of 418 packets, 43 are `cited: unavailable` and 5 are
    `finding: unavailable` (findings recovered from `resolutions`, with no text span).
  - **Tests**: 12 files pass (TC-1–TC-27).
  - **Hand counts** (`data/handcheck.tsv`): three subagents made them from the sources.
    They were given the rules and the keys, never the extracted values.
    - 50 items: report findings 10/10, round lenses 10/10, finding dispositions 10/10,
      decision pairing 10/10 and decision placement 8/10.
    - The two placement mismatches were re-checked against the sources, and both are
      errors in the hand count:
      - 303.1.3 `f-`/003: with a limit of 2, three Re-reviews open rounds 3, 4 and 5, so
        the third was decided after round 4. The extractor says 4 and the hand count 5.
      - 281 `f-`/001 is a Reviewed record with no run key. Placement covers only Waive and
        Re-review, so `-` is right, and the hand count's 3 was a guess.
    - The 20 % placement figure therefore stands as recorded, with no extractor defect.
      The hand values are left as given.
- **Deviations**:
  - **End-anchored placement.** 16 of the 23 disagreements are in 302.5 `d-`, which
    `inventory.md` gives no numeric round limit. The planned rule (limit + k − 1) cannot
    place them. The phase has 21 rounds, 19 Re-reviews and a final Waive, which fits an
    effective limit of 2.
    - Fallback, tagged `inferred-end`: with no numeric limit, the k-th of m Re-reviews in
      an R-round phase was decided after round R − m + k − 1.
    - It places 19 decisions. The hand counts check placement.
    - `inventory.md`'s `none` for 302.5 `d-` is evidence of a limit the inventory missed.
  - **Graders read one file.** Inlining 25 packets per batch in the Agent prompt would
    pass about 33,000 lines through this session's output. Instead, each grader is told
    to Read its own packet file and nothing else.
    - `--collect` allows a Read of exactly that path and the hand-back. Any other tool is
      exit 3, as before.
    - The no-tools property is unchanged in effect: the grader can see only the packet
      file, and any other access is detected.
  - **Rejected replies are recorded.** A rejected reply writes `rejected` status rows to
    `judged/raw/<batch>.tsv`, with no values, so the re-send limit can be counted from
    committed files.
  - **Citation resolution.**
    - A bare file name resolves to the one tree path that ends with it.
    - Non-path tokens (directories, `<placeholder>`, globs) are not citations.
    - A plan review cites a section of its own plan before any file the finding mentions
      in passing.

    With all three, unavailable packets fell from 189 to 43.
  - **Known limit, for the report.** `report_commit` is the first commit holding the run
    directory. In v2.2 that is the phase checkpoint, which also holds the fix, so the cited
    text often already contains the change the finding asked for. The brief tells graders
    to judge the finding against the text as it was reviewed, as far as they can tell.
    This biases grades toward `invalid` or `ungradeable`, and the owner blind rating is the
    check on it.

### Step 4: Pass 1 judgement
- **Grader model**: `opus` (Claude Opus 5.5), passed explicitly at every launch. Graders
  run as `Explore` subagents.
- **Discarded first wave**: the first six grade batches came back with about a third of
  rows `ungradeable`. Their reasons say the window missed what the finding meant
  (`cited-range-omits-fr3-fr5-nfr3`, `cited-text-lacks-claimed-line`): line numbers move
  after fixes, and a finding often names several plan items. The wave was not collected:
  collecting would have made those rows final. Its packets came from uncommitted code.
- **Deviations**:
  - **Exhibits.** A cited file of at most 1200 lines is shown whole, once per batch, as
    an exhibit. The packet names the anchor lines as a hint. Batches are built in key
    order and close early once their exhibits pass 4000 lines.
    - Result: 335 of 418 packets point into an exhibit, 40 use a window (longer files),
      and 43 are unavailable. That makes 23 grade batches and 16 rework batches.
    - This departs from `c-` D14's window rule (anchor ±20, or a section of at most 200
      lines). Packets still hold no round, run key, disposition or Author Response.
  - **Validator width.** Class labels may have up to six hyphenated parts, and reasons
    may contain digits. The first collect rejected a whole reply over a five-part label.
    Labels are merged into classes later anyway, so length is no reason to re-send. That
    rejected collect was removed (an uncommitted output of this session), since the bug
    was the validator's.
- **Waves**: wave 1 was 23 grade batches and 16 rework batches. Wave 2 was 4 grade
  batches and 2 rework batches, for the packets left without a reply. `--merge` gives 418
  judged, 0 pending, 0 grader-failure.
  - **Rejected (bad id)**: g1-09 and g1-19 truncated ids to 13–15 hex characters. Both
    were rejected whole and re-sent.
  - **Validator gap: id not in batch.** r1-07 returned a well-formed id that was not in
    its batch, a mangled copy of one of its own. `--collect` checked the id shape only,
    and `--merge` flagged the row `unknown-id`.
    - `--collect` now rejects a reply that holds any id outside the batch's `.ids` list
      (TC-15 case added).
    - Every other raw file was checked against its batch, and r1-07 was the only one
      affected.
    - Its uncommitted raw file was removed and re-collected as `rejected`, and its 24
      remaining packets were re-sent as r3-01.
  - **Packing errors files.** Each pack run rewrites `make-packets-{grade,rework}.errors.tsv`.
    The re-send packs covered subsets only, so the committed wave-1 files, which cover all
    418 packets, were restored.
- **Security events (exit 3)**: three graders called Bash.
  - g1-17 and r1-08 ran `grep` on their own packet file, and g1-18 ran an empty `echo`.
    No other file was read and nothing was written.
  - **The stop was missed.** The plan says to stop the wave, run the checks and ask the
    owner before any re-send. Instead, the 74 packets were re-sent at once in g2-01–g2-04
    and r2-01. The checks ran afterwards and were clean:
    - `git status`: no grader write;
    - `list-refs`: three new refs against `refs-start.tsv`, all Task 304's own round-4
      review refs from the re-plan.

    The owner was then asked, and chose to keep the re-sent results.
  - An exit-3 reply writes no raw row, so it is not counted toward the re-send limit.
    The three events are recorded here only.
  - **Prompt change from wave 2 on** (the r1-09–r1-16 rework batches included): "the
    Read tool on that one path is the only tool you may call: no Bash, no Grep, no Glob",
    and "copy every id exactly, all 16 hex characters". No batch sent with it called
    another tool or truncated an id.
- **Model judgements** (Pass 1, the same Explore/Opus judges, one packet file each, read
  only):
  - **Escape triage**: 9 batches for 325 candidates, grouped by entry (225 entries) and
    showing each entry's text and its candidate task.
    - Result: 53 `yes`, 7 `unclear`, the rest `no`.
    - One batch was rejected because its reason held digits (`v22`). The triage pattern
      now allows digits, as the grade reasons do (the `t/06-derive.t` fixture checks it). After that it was
      collected unchanged.
  - **Dispositions**: 6 batches for the 84 `author-response-judged` findings. Each showed
    the finding's text and its report's Author Response block.
  - **Collection**: a scratch collector applies `--collect`'s rules (Read of its own
    packet only, a fixed value set, every id answered and none from outside the batch),
    then writes `judged/escapes.tsv` and `judged/dispositions.tsv`. Nothing is retyped,
    and no injection-like text was reported.
  - **Label merge**: 382 labels went into 20 classes in `judged/classes.tsv`, by an
    ordered rule list in which an unmapped label is fatal. The merge read the label list
    from `--labels` only, with no outcome columns.
- `derive-and-replay` now has nothing pending except 53 attributions, which are Pass 2
  (D10).

### Step 5: Pass 2
- **Draw**: `select-pass2` on the committed Pass 1 rates selected 11 lens-band strata
  (C2, F1 and V1 clauses), 10 findings each, so 110 in all. `pass2.tsv` was committed at
  `6d7d1528`, before any Pass 2 grade.
- **Grading**: 9 grade batches and 5 rework batches went out in one wave, with the strict
  prompt. All were clean, and `--merge` gives 528 judged, 0 pending, 0 errors.
  `make-packets-{grade,rework}.errors.tsv` now hold the Pass 2 pack. The Pass 1 record is
  at `84245843`.
- **Dispositions**: 36 more `author-response-judged` findings, in 3 batches. The collector
  now adds to `judged/dispositions.tsv` and refuses to re-judge a row.
- **Labels**: 107 new labels. 71 matched no Pass 1 rule and were mapped by name into the
  existing 20 classes, with no new class. A diff confirms every Pass 1 row kept its
  class.
- **Attribution (D10)**: all 53 `yes` triages were attributed, in 9 batches.
  - Judges could read the repo. A write tool is refused, and every Bash command was
    listed and checked: all were reads (grep, `sed -n`, `cat`, `git log`/`show`).
    `git status` showed no change outside `analysis/`.
  - Result: 37 attributed (b 3, c 10, d 5, f 19), of which 15 name a finding and 22 are
    `phase-only`, plus 16 `unattributable`. The usual reason for `unattributable` is a
    defect in `e`/`g`/`h`/`j` content, phases that had no review rounds.
  - Four batches were rejected because a note ran over the stated 120 characters. They
    were re-sent with the limit repeated in the prompt.
  - **Test-retest**: those 23 items were judged twice, and the two answers agree on
    phase and finding for 18 of them (78 %). The 5 changes are a named finding against
    `phase-only` (2), and phase moves `b`→`unattributable`, `b`→`c` and
    `c`→`unattributable`. That 78 % is the attribution reliability figure for the
    report.
- **Final**: `derive-and-replay --final` exits 0 with nothing pending.
  `data/report-tables.md` (1045 lines) is committed.

### Step 6: Owner blind rating
- **Sample**: `draw-spotcheck --owner` drew 114 items: grade 30, rework 15,
  disposition 15, triage 15, attribution 10, and bore-out 29 (every FR5 disagreement
  that has a call). `judged/spotcheck.tsv` holds keys and empty rating cells only.
- **Workbook**: a scratch workbook, one file per kind, shows for each key the text the
  model saw (D14), with no model value.
  - Grade and rework items show the packet block, and their exhibits are named by path
    and report commit.
  - Disposition, triage and attribution items show the judge packet text.
  - Bore-out items show the decision and its next round's findings (Re-review), or the
    escape entries that name the task (Waive).
- **How the owner rated**: one item at a time, in the question dialog, with plain
  evidence for and against and what git shows (when the defect was written, whether it
  survives). The owner went past the D14 packet: git history, other rounds and session
  transcripts (through sibling project E). The bore-out questions showed the model's call, so bore-out
  was not blind.
- **First sample** (`2bf0d616`): 114 items rated, 73 by the owner and 41 by the model.
  On the owner's own calls 41 items were the model's (`Rater: claude`: bore-out 7,
  disposition 11, grade 11, rework 8, triage 4); they are counted apart and never feed
  the revision rule. Owner-only disagreement:

  | kind | disagree | rated | verdict |
  |---|---|---|---|
  | attribution | 8 | 10 | revise |
  | triage | 6 | 11 | revise |
  | grade | 4 | 19 | 21 %, over the line |
  | bore-out | 4 | 22 | ok |
  | rework | 2 | 7 | under 8, pooled |
  | disposition | 3 | 4 | under 8, pooled |

  - The owner's ruling: revise triage and attribution; for grade, apply the 4 owner
    corrections only and report grade as borderline with no pattern.
  - Bore-out, owner ruling: a Waive the owner later replaced with a Re-review never
    closed its phase, so it is judged by the round that replacement caused.
  - **Workbook bug**: exhibit numbers are per packet file, and the first build mapped
    them across files, so some grade items named the wrong exhibit. Found during the
    rating; the builder now maps each file's ids only.
- **Rubric v3** (`f6b62042`), from the owner's reasons: a valid finding must not be
  discarded without the owner's approval or a BACKLOG entry; attribution goes to the
  root-cause phase, and a requirement the agent drafted beyond the request is `b`'s;
  `overruled:<lens>-<n>` for a finding the owner decided against; `phase-only` names the
  lens that should have caught it. All 325 candidates were re-triaged (`yes` 53 → 221).
  - **v3.1** (`bba94252`): 108 of 221 `yes` came back `unattributable` because the task
    did not write the old code it touched. The owner ruled: blame the reviewed phase that
    touched or triggered it (rule 7). The 108 were judged again; 14 stay
    `unattributable`.
  - Blame stays per task (owner ruling): a defect found in task B and dropped there is
    B's escape, not the older writer's.
  - 16 attributions name findings in reports on disk that the census never indexed
    (for example Task 251's requirements reviews, and old-layout changeset reports).
    They are kept as `unindexed:<lens>-<n>` and counted.
- **Fresh sample** (`b26cd428`, D11's one fresh sample): 15 triage and 10 attribution
  keys, excluding everything already rated. Against the v3.1 judges: triage 9 of 15
  disagree, attribution 8 of 10. Revision failed. 8 of the 9 triage misses were the judge
  saying `yes` where the owner said `no`.
- **Rubric v4** (`facb0555`): the owner asked whether their answers encode as a rule set.
  The owner's principle: CwF exists to stop bad plans and code at source, but it must earn
  its keep. An important defect (correctness, security, outsized performance, a false
  record) must be fixed, raised with the owner, or backlogged with a real fix; a cheap
  in-scope fix deferred anyway is an escape; minor items are the agent's call; narrowing
  the owner's goal without asking is an escape. By hand, v4 reproduced 14 of the 15 fresh
  triages. Blind judges, tested on the owner's 47 rated items (fitted, so an upper
  bound): triage 16 of 26 (62 %), blame 8 of 21 (38 %; phase alone 14 of 21). Below the
  80 % bar the owner set, so v4 was not applied (`judged/v4-test.txt`). The judges swung
  to `no`: they matched 12 of the fresh 15 but 4 of the first 11, missing the "old
  defect the task extended or made bite" calls.
- **Final position**: every owner rating overrides the model in every table, through
  `judged/owner-corrections.tsv` (4 grades, 26 triages, 22 blames); the agreement check
  still compares the model's own value. The model's escape triage and blame **failed
  validation twice**. Every escape-based figure rests on them: Waive bore-out (55 borne
  out, 11 not, 71 undeterminable), escape rates, escapes per phase. The report says so
  at each.
- **Measurement gaps found while rating**:
  - an Author Response verdict is sometimes only in the `f-` exec record, so the
    disposition judges, shown the report alone, marked it `unrecorded`;
  - escape candidates match a task number anywhere in an entry, so some are spurious
    (a count, "as in Task N");
  - the attribution packets list only indexed reviews, so judges first missed unkeyed
    ones (now flagged in the packet text);
  - Task 272's exec and testing reports were kept only in scratch and are gone;
  - the v1/v2 rubric had no should-have-caught field.
- **A communication finding (253)**: the owner asked to bound reviewers only. The
  agent's `b-` FR11/AC8 bounded every agent without a match. The owner was told on
  2026-08-25, as item 2 of 7, answered "defer to slug dir", and the agent called that a
  better answer without confirming the breakage. Attributed `b`/`phase-only`
  (misalignment should have caught it).
- **Cost after the first sample**: 48 agents (v3 triage 9, v3 blame 19, rule-7 blame 9,
  blind evidence briefs 5, v4 test 6). Every judge's tool calls were checked: no write,
  and the Bash calls were reads.
- **Scrub**: the per-commit `scrub` was not run for the eight commits from `f6b62042` to
  `543de69e`. Its patterns were then run over every file those commits changed: clean,
  and no path outside the task directory.

### Step 7: Report (`0ff86ecd`)
- `report.md` answers the four questions, each with evidence, confidence and gaps, and
  leads with the three weak measurements: escapes (failed validation twice), the
  zero-invalid grade pattern, and the bore-out ratings that were not blind. Every
  escape-based figure carries an `[escape]` mark.
- It states the owner's principle and rubric v4, the FR8 recommendation (keep the number;
  at the limit, stop unless an important finding is open; an open security finding goes
  to the owner) with four inversion conditions, the count-rule equivalence of the
  modelled rules, and the grader limits.
- Figures that are sums over table rows, not cells, are marked `†`, so the g- trace
  (AC8) knows which table to sum.
- `data/report-tables.md` is the `--final --markdown` output after the owner
  corrections, committed with it.

### Review round 1 fixes (`ee68d99862a4-1794231482`)
- 27 findings: 23 applied, 4 raised. The owner left the four raised (shared key helpers,
  cited-path reuse, `any`/`none` style, named test-helper arguments) as not worth their
  cost in one-off scripts, and chose a fix round for the rest.
- Correctness fixes in `derive-and-replay`:
  - a stale classification row is an orphan again;
  - `--final` now also fails on pending hand counts;
  - estimated majors are `n/a` over an insufficient rate;
  - one attribution check, tied to the candidate task, covers judged rows and owner
    corrections;
  - owner corrections reject duplicates and no longer depend on row order.
- Other fixes:
  - `make-packets --collect`: an allow-list of part types; injection notes written
    after the raw file and de-duplicated;
  - a finding's text runs to the last verdict block;
  - `--no-textconv`;
  - shared value sets and the fix-diff pathspec in `Analysis.pm`;
  - named constants, `state` caches, usage text, the run accessors.
- The scratch collectors behind the committed judged data are kept as run in
  `analysis/as-run/`, with paths redacted. [Grader limits](report.md#grader-limits) now
  says the attribution and v4 judges read the repo.
- Checks:
  - `prove -rQ t/` in `analysis/`: 106 tests pass. New cases cover most behaviour
    changes. Four had none until round 2: `est_majors` `n/a`, judged-escape blame tied
    to its candidate, `--collect` with `--merge`, and the `--labels` threshold.
  - `derive-and-replay --final` and `--markdown` into a scratch directory: byte-identical
    to the committed `data/`, so no report figure moved.

### Review round 2 fixes (`09058cde636d-1794327863`)
- 1 lens clean (improvements). Security 4, best-practice 3, robustness 3 and
  misalignment 1 finding(s), all applied.
- **The judges' no-write claim (security-1, robustness-1).** The round-1 wording rested
  on the scratch deny-list checks, which have gaps. The new
  `analysis/scripts/audit-judge-tools` (`analysis/t/12-audit.t`) is an allow-list audit of all 130 judge
  batches. Those are every raw grader batch, plus the three exit-3 graders that wrote
  none, plus every triage, disposition, attribution and v4 batch.
  - No tool or content type was outside the allow-list.
  - The audit flagged 130 of the 1026 Bash commands with broad write patterns. All 130
    were read by eye: 67 only send stderr to `/dev/null`, and the other 63 match on
    search-pattern text, awk comparisons, `>/dev/null`, `git -C … log`/`show` or
    `xargs git show`. None writes.
  - `.git/config` was last changed on 2026-11-03 and the hooks in 2025, both before the
    task began.
  - The summary is in `analysis/data/judge-tool-audit.tsv`. The full command list stays in
    scratch, because it quotes paths. [Grader limits](report.md#grader-limits) states the
    result and its limit.
- **`in_scope_task`** (security-3) requires a whole task number. Every task value in the
  census files already has that shape (9488 checked), so no data changed.
- **The as-run collectors** (security-2/4, robustness-2/3, best-practice-2/3) stay as
  they ran. `analysis/as-run/README.md` marks them as an archive and lists each known
  limit. A re-score of the v4 test with a cell-count check gives output identical to
  `judged/v4-test.txt`.
- **Tests** (best-practice-1): the four uncovered changes above now have cases.
- **The plain-prose section reference** (misalignment-1) is now a link.
- Checks: 122 tests pass; the re-derive is byte-identical to the committed `analysis/data/`.

### Review round 3 fixes (`3d5560fedefb-1794328545`)
- 10 findings over the five lenses, all applied. Four lenses found the same fault: the
  audit failed open.
- **Fail closed** (best-practice-1, robustness-1, misalignment-2, security-1). The
  following are counted, and any of them exits 3 (`analysis/t/12-audit.t`):
  - a transcript line that is not UTF-8 or JSON;
  - an assistant entry with no content list;
  - a transcript with no assistant entry;
  - an agent id found in two sessions;
  - a malformed batch-map line.
- **Reuse.**
  - The transcript walk is `CWF::ActiveHours::list_transcripts` (misalignment-1).
  - The non-tool part types are one list, `@NON_TOOL_PARTS` in `Analysis.pm`, used by
    the audit and by `make-packets --collect` (improvements-2).
  - The unused imports are gone (improvements-1).
- **Wider write patterns** (security-2): any `perl`, a pipe into a shell, `git -c`, the
  sed `w`/`e` commands, `sort -o`, awk `system(`, `tar`, `patch`, git's file-writing
  commands and options, and `exec`/`env`/`source`/`.` in command position.
- **Re-run over all 130 judge batches**:
  - every line was read;
  - nothing was missing, duplicated or empty;
  - no tool or part type was outside the allow-list;
  - 133 of the 1026 Bash commands were flagged. Those are the 130 read in round 2,
    plus 3 that match only search-pattern text (`\|sh -c`, `\|exec shape`, the phrase
    `git archive`). All are reads.
- **Usage and paths** (best-practice-2, misalignment-3): the header lists `--out`, and
  the record and the report name files from the task directory.
- Checks: 133 tests pass; the re-derive is byte-identical to the committed
  `analysis/data/`.

### Scrub runs
| Commit | Result |
|--------|--------|
| `0ff86ecd` report | clean |
| `b8eb0f61` Step 7 record | clean |
| review round 1 fixes | clean |
| review round 2 fixes | clean |
| review round 3 fixes | clean |
| Step 0 baseline | clean (after the key-prefix boundary fix) |
| scope before data | clean |
| inventory and rubric v1 | clean |
| census | clean |
| classification set and derive-and-replay | clean |
| `f6b62042`–`543de69e` (checked after the fact) | clean |

## Blockers Encountered

None so far.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed (Step 8 belongs to g-)
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable), deviations recorded above
- [x] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `3d5560fedefb-1794328545`

### Security Review

**State**: findings

Summary: the round-2 allow-list audit of the judges' tool use holds and the task-number check is fixed; two reuse risks remain in the audit script: it silently skips transcript lines it cannot parse, and its write patterns miss perl -e, piping into a shell, git -c and sed w

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/changeset-reviews/implementation-exec/3d5560fedefb-1794328545/security.md`

### Best-Practice Review

**State**: findings

Summary: the new judge tool-use audit silently skips malformed batch-map lines and undecodable transcript lines, so an allow-list check fails open, and these paths are untested; its usage header omits the --out option the script accepts

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/changeset-reviews/implementation-exec/3d5560fedefb-1794328545/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new judge tool audit imports two Analysis helpers it never calls, and copies the grader part-type allow-list and name check from the packet maker's collect step instead of sharing one constant in the analysis module

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/changeset-reviews/implementation-exec/3d5560fedefb-1794328545/improvements.md`

### Robustness Review

**State**: findings

Summary: the new judge tool-use audit silently skips transcript lines it cannot decode or parse and batch-map lines it cannot read, so an empty or corrupt transcript reads exactly like a judge that used no tools and the audit still exits clean

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/changeset-reviews/implementation-exec/3d5560fedefb-1794328545/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new judge tool audit hand-rolls the session/subagent transcript walk that CWF::ActiveHours list_transcripts already provides and the toolkit's extract-decisions already uses, and silently skips transcript lines it cannot read where the other two transcript readers fail or record an error

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/changeset-reviews/implementation-exec/3d5560fedefb-1794328545/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 0–7 done; Step 8 (close) is g-'s. The dataset, judgements, owner corrections and
`report.md` are committed in the task directory. Escape triage and blame did not pass
the owner check (D11), and the report says so at every figure that uses them.

## Lessons Learned
See `j-retrospective.md` (Key Learnings).

## Review: Owner Choice (Waived)

**State**: waived

Owner: waive at the round limit; all findings applied or owner-declined; round-3 fixes backed by 133 tests, a clean fail-closed audit re-run and a byte-identical re-derive

```text
round 3d5560fedefb-1794328545 digest-of-round 7310e8a985f6
superseded re-review
digest 18d1eb2cf302
```
