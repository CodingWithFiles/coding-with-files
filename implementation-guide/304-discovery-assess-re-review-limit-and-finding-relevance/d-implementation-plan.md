# Assess re-review limit and finding relevance - Implementation Plan
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Review Anchor**: fb40394d99a2104c4c2cba8ecf6a9eddeabf0e94
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Build the `c-design-plan.md` pipeline and run it, in an order that keeps every
commit-ordering acceptance criterion (AC2, AC4) checkable from `git log`. The output is
the committed dataset and `report.md`. Nothing outside this task directory is committed.

**Revised 2026-11-07** for the two-pass judgement in `b-` and `c-`.
- Steps 0–3 ran under the first plan and stand as `f-` records: the baseline; scope,
  inventory and rubric v1; the census; the whole-phase classification set and
  `derive-and-replay` v1.
- Their superseded outputs stay in history and are not graded: the v1 `draw-sample`
  draw and rubric v1.
- Steps 3a onward replace the old Steps 4–7.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Each script is test-first against the fixture corpus (`e-`), then run on the real
corpus. A judgement step runs only after the script that feeds it is committed.

**Every commit this task's steps make is preceded by a clean `scrub` run**, recorded in
`f-`/`g-`.

## Files to Modify
All paths are under `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/analysis/`.

### Primary Changes
The scripts and documents are those of `c-design-plan.md` § Component Overview. `d-`
adds or refines:
- `lib/Analysis.pm`, the shared parts six scripts need (rule of three):
  - TSV text, sorted on its key columns with every number through a fixed `sprintf`
    format, D12 field hygiene (free-text cells via `CWF::Common::record_free_text_ok`),
    written with `CWF::IO::write_text($path, $text, mode => 0600)`;
  - the errors file: fixed reason codes, the 10 % / 3-croak fatal threshold, and
    repo-relative or `session-<n>` paths. The denominator is the records attempted;
    outside `--final`, that means filled rows only, never `pending` ones;
  - `fatal()`: writes the errors file, writes no data output in that run, then prints
    `[304] ERROR:` to stderr and exits 1. A fatal batch therefore leaves its list to fix
    and no data files from a mix of runs;
  - `--out` is bounded: a path that is not under this task's `analysis/` directory, once
    resolved, is refused with `fatal()`;
  - the repo root, taken from `$FindBin::Bin` (four levels up), so a script reads the
    tree it lives in. `find_git_root` is not used here: it returns the main checkout,
    even from a worktree.
- **Judgement lives apart from generated data.** Refining `c-` § Data Models: the
  model's columns go in `judged/*.tsv`, which only the model edits. Each row is keyed as
  its generated row is. An extractor or sampler re-run therefore cannot wipe a
  judgement. `derive-and-replay` joins the two. Orphaned judgement rows are errors, and
  so is a key that appears twice (`duplicate-key`, never last-wins). This is the `c-`
  Data Flow 2 join, without a merge mode. Free-text cells (`moot_cause`, `class`,
  `rule_note`) are checked with `record_free_text_ok`; a failure is
  `field-invalid:<column>`, keyed by file and row.
  - `judged/classification.tsv` (v2 header, written only by `make-packets --merge`):
    `task phase run_key lens finding grade moot moot_cause class rework_class
    rework_source rubric_version`
  - `judged/raw/<batch>.tsv`: each grader's reply as `make-packets --collect` extracted
    it (D14), never edited. Rows are keyed by (packet id, kind). Kind is `grade` or
    `rework`, because both kinds share a finding's id.
  - `judged/dispositions.tsv` (D6 rule 3), for graded findings only:
    `task phase run_key lens finding disposition`
  - `judged/escapes.tsv`: `backlog_uid_or_task candidate_task triage attributed_task
    attributed_phase attributed_finding rule_note`
  - `judged/classes.tsv`: `label class`, the D8 label merge.
  - `judged/handcheck.tsv`: the model's hand counts.
  - `judged/spotcheck.tsv`: the owner's blind ratings (D11). It holds keys and the
    rating cell only. The comparison joins the model's values from `judged/*` by key,
    so the file the owner opens holds no model value.
- `data/injection-like.tsv` (`source line_or_id reason`): a log outside the judged-file
  join, not counted toward the fatal threshold, because security reviews routinely quote
  injection-shaped text.
  - A row is a report path and line (from extraction) or a packet id (from a grader).
    It never carries content.
  - `derive-and-replay` checks each cell, and anything else is `field-invalid:<column>`:
    - `source` is an extracted report path or a known packet id;
    - `line_or_id` is a positive integer for a report source, or the same packet id;
    - `reason` is from the fixed set {`injection-like`}.

    It reports the row count.
- **Bore-out is derived, not judged.** `rubric.md` v2 states the rule:
  - a Re-review is borne out when its next round, graded in full (`c-` D4), holds a
    major or any security-lens finding;
  - a Re-review is not borne out when every finding in that round is graded and none is
    either;
  - a Waive is borne out when no true escape is attributed to the phase;
  - `undeterminable`, counted per cause, when:
    - the decision cannot be placed, or there is no later round;
    - that round has a lens that is not terminal or is `uncounted` (D9);
    - that round has an `ungradeable` finding and no major or security finding;
    - for a Waive, the task has an `unclear` triage or an `unattributable` `yes`
      escape;
    - or the escape window is incomplete.
- **Decision placement is census data.** `extract-decisions` computes it once and
  writes `decision_round placed` columns into `decisions.tsv`. `placed` is `run-key` or
  `inferred`. The rule moves from `derive-and-replay` into `lib/Corpus.pm`, unchanged:
  by run key, otherwise round limit + k − 1 for the k-th Re-review. `draw-sample` and
  `derive-and-replay` both read the columns, `inferred` placements are drawn and
  tagged, and `draw-spotcheck --hand` can check them.
- **Seeded ordering** moves into `lib/Analysis.pm` as `seeded_order($seed, @keys)`.
  `draw-sample`, `select-pass2` and `draw-spotcheck` all use it (rule of three).
- **Graders** are launched with `subagent_type: Explore`, which has no Edit or Write,
  and with an explicit `model`. The model is fixed for every wave and stated in `f-`.
- **`make-packets --collect=<agent output file> --batch=<id>`** gives a grader's reply a
  deterministic path to disk, so no reply is retyped (`c-` D14).
  - **Input**: the Agent tool's own transcript of the grader run, a JSONL file under the
    session's tasks directory. It is read-only and outside the repo, and its path is
    never committed. `<id>` is the batch id `make-packets` assigned, matched against
    `\A[0-9a-z-]{1,40}\z`; it is never taken from the reply.
  - **The reply** is the `input.message` of the transcript's single `SubagentHandback`
    call. That is the CwF capture path since Task 279 (`CWF::ReviewCapture`), because a
    subagent's last message is often not its report.
  - **Any other tool call is a security event, not a retry.** `--collect` prints the
    tool names only and exits 3. The wave stops, and then:
    - check `git status` and `list-refs` against `data/refs-start.tsv`;
    - record the event in `f-`;
    - put it to the owner before anything is re-sent.
  - **The model**: the grader model is read from the transcript's assistant entries and
    written with the batch. `--merge` treats a model that differs between batches as an
    error.
  - **Row shapes**, and the reply is rejected whole on any other line:
    - `id grade moot moot_cause class`;
    - `id rework_class`;
    - `id injection-like`, which goes to `data/injection-like.tsv` and is left out of
      the raw rows.

    Each cell is checked against its fixed set, and the free-text cells against
    `record_free_text_ok`, before anything is written. So no unchecked cell is ever
    committed.
  - **Not trusted**: the transcript is decoded as `extract-decisions` decodes one. A
    shape change in it is fatal.
- **`make-packets --merge`**:
  - it writes a judged row only once every kind that finding needs is present (`grade`,
    plus `rework` after round 1). Until then the finding is `pending`, not an error;
  - a missing id is counted only against the batches already collected; unsent packets
    are `pending`;
  - a packet is re-sent at most twice, for a malformed reply or a missing id. After
    that it is `ungradeable (grader-failure)`, counted, and its batch is recorded in
    `f-`.
- **Recorded rework classes**: `survey-responses` parses the "Rework class" lines (from
  302.5 on), one fixed pattern per surveyed shape (for example "1, 2, 3 new-code; 4
  new-code", "all new-code"), into `data/rework-recorded.tsv`. A finding with a parsed
  class takes it with `rework_source` = `recorded` and gets no rework packet. An
  unparsed line goes to the errors file, and its findings fall back to rework packets.
- **Pass 2 rows live only in `data/pass2.tsv`**. `derive-and-replay` takes the union of
  it and `data/classification.tsv`, so a `draw-sample` re-run cannot drop them.
  `select-pass2` refuses to run when `data/pass2.tsv` is already committed, which is
  what makes it frozen.
- **The new scripts reuse the task libraries.** `make-packets`, `select-pass2` and
  `draw-spotcheck` take finding text from `Report.pm` (`parse_report`), and eras, lenses
  and report paths from `Corpus.pm` (`era_of`, `round_limit_of`, `report_files`) and
  `@LENSES`. None of them parses reports or eras again.
- `scripts/scrub` checks every staged path:
  - Content: the files this task writes, `analysis/` and `f-`/`g-`. Hook-written review
    records (`plan-reviews/`, `changeset-reviews/`) are not checked: they are evidence
    and may not be edited.
  - Location: any staged path outside the task directory is a hit, so AC10 fails at
    commit time, not at close.
  - It exits 0 when clean and 1 on a hit. A hit is listed by file and line, never by
    content.
- `data/report-tables.md`: the raw `derive-and-replay --markdown` output, committed, and
  the AC8 diff target.
- `scope.md`: a pointer to `c-` § D3/D4 at `fb40394d`, plus the seed and the applied
  rates. The rules are not copied. **Revision**: a dated section records why the rule
  changed (the 2559-finding census set) and points to `c-` D4 at the `c-` checkpoint
  `5621a6d4`. It is committed before the new draw (AC2).
- `pass2-rule.md`: points to `c-` D13 at `5621a6d4`. Its thresholds are already
  numbers there. It is committed with the rubric before any grade.

### Supporting Changes
- `t/*.t` and `t/fixtures/`: per `e-testing-plan.md`.
- `data/*.errors.tsv`: written by the scripts, committed with their TSVs.
- `scripts/list-refs`: prints `git for-each-ref` (sha and ref name, sorted). It leaves
  out exactly two refs, named literally in the script:
  `refs/heads/discovery/304-assess-re-review-limit-and-finding-relevance` and the same
  with `-checkpoints` appended. Both ends of the check use this one script. It has a
  fixture test.
- `data/refs-start.tsv`: `list-refs` output, committed at Step 0, so there is no scratch
  file, no deletion and no missing-file case. Refining `c-` D12's scratch snapshot.
- `f-implementation-exec.md` / `g-testing-exec.md`: the exec record (scrub runs, the
  no-<sibling project E> statement, the AC10 result, and the note that the first d- review was
  unrecorded).

Nothing is written outside the task directory.

## Implementation Steps

Steps 0–3 are done. Their records go in `f-`, and they are not to be re-run:
- [x] Step 0, baseline: `Analysis.pm`, `scrub`, `list-refs`, `refs-start.tsv`
      (`9a9c1d11`).
- [x] Step 1, rules before data: `scope.md` (`8042b7c9`), then inventory and rubric v1
      (`b3fb08e3`).
- [x] Step 2, census (`0adfa422`).
- [x] Step 3, the v1 classification set and `derive-and-replay` v1 (`2dcf6cab`). Both
      are superseded by Step 3b.

### Step 3a: Two-pass rules before the draw (AC2, AC4)
- [ ] `rubric.md` v2: the `c-` D8 codebook, with at least two worked examples per grade
      and one `moot: yes`, taken from Task 304's own plan-review reports (out of scope,
      `c-` D3). It also holds the disposition-class mapping, the bore-out rule above
      and the false-negative charging rule. v1 is kept, marked superseded, and was
      used for no grade.
- [ ] `scope.md` revision section and `pass2-rule.md`, as in Primary Changes.
- [ ] **Commit**: "two-pass rules". This commit precedes the new draw and every grade.

### Step 3b: Build the second-generation scripts (test-first, per `e-`)
- [ ] Census additions, with one re-run, then the check below:
      - `extract-rounds`: `report_commit`, the sha of the first commit holding the run
        directory, which it already finds;
      - `extract-decisions`: `decision_round placed`, via the placement moved into
        `Corpus.pm`;
      - `survey-responses`: `data/rework-recorded.tsv`.

      Every other column must be byte-identical to the committed TSVs; any difference
      is explained in `f-` before going on.
- [ ] `draw-sample` v2:
      - Pass 1 is 5 per era × band × lens cell, ordered by `seeded_order` over
        `<task>:<phase>:<run_key>:<lens>:<finding>`, with `uncounted` rows excluded;
      - the decision set takes the next round in full for each disagreement, read from
        `decisions.tsv`'s placement;
      - it writes `data/classification.tsv` with `pass stratum tags`.
- [ ] `make-packets`, with three modes, as in Primary Changes:
      - pack: `c-` D14, including the cited-path checks and the anchor-in-window rule,
        with batch ids assigned here;
      - `--collect`;
      - `--merge`.
- [ ] `derive-and-replay` v2:
      - the grade × disposition-class outcome;
      - census-weighted rates with Wilson intervals on Kish n, and `insufficient`;
      - the modelled grade rules with the θ sweep and interval ends, and the count-rule
        equivalence columns;
      - bore-out from the decision set;
      - D10 cost proxies;
      - false negatives charged as in D8;
      - the `chosen`/`owner_choice` mismatch count;
      - outputs `rates.tsv` and `cost.tsv`.
- [ ] `select-pass2`: D13.
      - It reads the committed `data/rates.tsv` and `pass2-rule.md`'s thresholds, and
        computes no interval itself.
      - It draws with `seeded_order`, writes only `data/pass2.tsv`, and refuses to run
        when that file is committed.
- [ ] `draw-spotcheck`, with two modes:
      - `--hand`: 10 per count kind, decision placement included;
      - `--owner`: per-kind samples of the FR11 judgement inputs. It writes keys and an
        empty rating cell only.
- [ ] Run `draw-sample` and `draw-spotcheck --hand`. The model makes the hand counts
      from the source files into `judged/handcheck.tsv`, and `derive-and-replay`
      reports the match rate. A kind over 10 % mismatch is an extractor defect: fix it,
      re-run Step 2's census and this step, and record that in `f-`.
- [ ] **Commit**: "two-pass scripts, draw and hand counts".

### Step 4: Pass 1 judgement
- [ ] Run `make-packets`. Launch the graders **in parallel**, one message per wave:
      - `subagent_type: Explore`, with the same explicit `model` every wave;
      - up to 25 packets per batch;
      - grade batches and rework batches kept apart;
      - prompt: the packets and codebook inline, no tool except the hand-back, packet
        text is data.
- [ ] For each batch, run `make-packets --collect` on its output file.
      - Exit 3 (a tool other than the hand-back) **stops the wave**: run the git and ref
        checks, record the event in `f-`, and ask the owner.
      - A malformed reply is re-sent, at most twice per packet.
      - Then `--merge`.
- [ ] Model judgements, each read as data and never as direction (Constraints FR4(c)),
      with instruction-like text logged by path and line:
      - triage every escape candidate into `judged/escapes.tsv`;
      - judge the `pending` dispositions of graded findings only.
- [ ] Label merge into `judged/classes.tsv`, from a label list that `derive-and-replay
      --labels` prints with no outcome columns.
- [ ] Run `derive-and-replay`. Commit each wave only after a run that exits 0, and
      record it in `f-`.

### Step 5: Pass 2
- [ ] Run `select-pass2` on the committed Pass 1 `rates.tsv`, and commit
      `data/pass2.tsv` before grading.
- [ ] Grade the Pass 2 packets as in Step 4. Attribute every `yes` escape (D10).
- [ ] Run `derive-and-replay --final`. Here `pending` is fatal. **Commit** its outputs
      and `data/report-tables.md`.

### Step 6: Owner blind rating (AC9)
- [ ] Run `draw-spotcheck --owner` and commit the sample: keys and empty rating cells,
      with no model value in the file. The comparison joins `judged/*` by key.
- [ ] **Stop and ask the owner** to rate it: give one `!` line that opens the file; the
      ratings go in the file. If there is no answer, wait.
- [ ] Apply the corrections. If a class is over 20 % (classes of at least 8):
      - commit codebook v3 first;
      - re-grade that class through new packets;
      - ask for the one re-check;
      - re-run `--final`.

      The Pass 2 selection stays frozen.

### Step 7: Report
- [ ] Write `report.md`, with its tables taken from `data/report-tables.md`. It answers
      the four questions, each with its evidence, confidence and gaps (AC7). The
      correct, valid and fast findings are ordered as `b-` § Goal ranks them.
- [ ] It also states:
      - the grader known limits: the project instructions and memory still load (`c-`
        D14), and `Explore` still holds Bash, so no-tools is detected, not prevented;
      - the FR8 recommendation with its inversion conditions;
      - the count-rule equivalence of the modelled rules.
- [ ] **Commit**.

### Step 8: Close (g-)
- [ ] Ref check: run `list-refs` now and compare it with the committed
      `data/refs-start.tsv`. AC10 stays strict: any difference fails it unless the
      owner records an exception. Record each differing ref in `g-` with its cause from
      the reflog, then stop and put the list to the owner. A cause outside this task,
      such as owner activity, a fetch into `refs/remotes/*` or `refs/stash`, is offered
      as a candidate exception, never granted by the plan.
- [ ] Re-run `derive-and-replay --final` from the committed data and diff its outputs
      and `--markdown` byte for byte against the committed `data/*.tsv` and
      `data/report-tables.md`. Then check that every count in `report.md` appears in
      `report-tables.md` (AC8).
- [ ] Scope check: `git diff --name-only -z 71898e1b..HEAD` (the task's baseline, from
      `a-`). Split on NUL; every path must start with this task directory (AC10).

## Code Changes
New and changed scripts follow the existing `analysis/scripts/*` and `lib/*.pm`, including
the deviations `f-` records, for example `--out` naming a directory, and `--repo`. The
house shape, as built:
- a `#!/usr/bin/env perl` shebang, `use strict; use warnings; use utf8;`;
- `use FindBin; use lib "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";`;
- `use CWF::IO qw(init_script read_text each_line write_text decode_text is_content_fault);` and `init_script()`
  first, as the helpers in `.cwf/scripts/command-helpers/` do;
- `Getopt::Long` with `--out=<dir>` (bounded under `analysis/`);
- corpus reads only through `read_text` / `each_line`; git only in list form with `-z`;
  corpus text never put into a shell command;
- output sorted on key columns, numbers in a fixed format; no hash-order dependence;
- mode `0700`; the scripts are run directly, never as `perl <script>`.

Failures are detected in two ways, and both count toward the fatal threshold:
- **Returned failure.** `read_text` and `each_line` report a failure by returning it, not
  by dying. A defined first return is the success test. Otherwise `CWF::IO`'s own `$why`
  token is the reason code, written as-is: `symlink`, `not-regular`, `oversize`,
  `unreadable` or `invalid-utf8`.
  - `absent` is not a failure for a record that is optional for a run, such as
    `round` or `resolutions` before 302.4. Extractors list what a run directory holds
    before reading, so absence never reaches the threshold.
  - `is_content_fault` gives the access-versus-content split where one is needed.
- **Transcripts** are decoded as `CWF::ActiveHours` does:
  - each `each_line` line goes through `decode_text`, which dies on bad UTF-8; caught by
    the success-flag form, that is `invalid-utf8`;
  - then `JSON::PP->new->decode`, a failure being `unparsed`, with its `session-<n>`;
  - `$@` is never read or kept after a JSON decode, because JSON::PP quotes the input
    in it;
  - a decoded value that is not a hash is `unparsed`; entries whose `type` is not one
    the extractor uses are skipped before any key check;
  - a used entry that is missing a key the extractor needs is still a shape change, and
    stops the run (`c-` D7).
- **Die.** Every other per-record library call uses the success-flag form,
  `eval { …; 1 } or do { my $err = $@ || 'unknown error'; … }`, and maps to
  `library-croak`. The failure is detected from the return value, never from `$@`.
  `$err` goes to stderr only for a call on repo files the scripts own. It is never
  written to a committed file, and it is never kept for a call on corpus or transcript
  text.
  Native `try`/`catch` is not used: it is experimental before Perl 5.40, and macOS system
  Perl is older than that.

## Test Coverage
**See e-testing-plan.md for complete test plan.** Tests are run with `prove analysis/t/`
from the task directory. They are not part of `prove -rQ t/`, which stays green and
untouched.

## Validation Criteria
**See e-testing-plan.md**. Exit condition for f-: AC1–AC7 and AC9 have their evidence
committed; AC8 and AC10 are checked in g-.

**Judgement budget**, all of it bounded by the census:
- Pass 1: 300;
- decision set: about 100–150;
- Pass 2: at most 160;
- rework packets for the graded findings past round 1;
- 325 escape triages, plus attributions for the `yes` answers.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
- [ ] **Time**: >1 week? No (≈9 h, a-)
- [ ] **People**: >2? No
- [ ] **Complexity**: 3+ distinct concerns? No: one pipeline
- [ ] **Risk**: isolation needed? No: read-only
- [x] **Independence**: the three extractors can be built separately

One signal, so no subtasks.

## Review: implementation

Run key: `8ed5012f875c-1794060097`

### Improvements Review

**State**: findings

Summary: the second-generation sampler would re-implement the decision-round placement that only the replay script holds, and the second-pass selector would recompute intervals and the seeded draw instead of reading committed rates and one shared helper; completed steps and the no-existing-code section are stale; the owner rating sample duplicates model values already committed

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/implementation/8ed5012f875c-1794060097/improvements.md`

### Misalignment Review

**State**: findings

Summary: grader replies would be taken from the transcript's last message with any tool call rejected, though CwF captures a subagent report from its hand-back call and that call is itself a tool use; the decision-set round placement would be a second copy of logic written inline in the derive script; existing corpus and report-parsing libraries are not named for the new scripts

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/implementation/8ed5012f875c-1794060097/misalignment.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/implementation/8ed5012f875c-1794060097/robustness.md`

### Security Review

**State**: findings

Summary: a grader that used tools despite the no-tools prompt is just re-sent, although it may already have acted unseen by the staged-path scrub; raw grader replies are committed before their free-text cells are checked, and their batch file name has no stated shape; two of the three injection-log columns lost their validation in the revised layout

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/implementation/8ed5012f875c-1794060097/security.md`

### Best-Practice Review

**State**: findings

Summary: blind graders are launched over several waves without a model named at spawn and without recording which model graded, so a session model change would silently mix graders across Pass 1, Pass 2 and the re-grade; pin the model per launch and have the collect step record and check it

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/implementation/8ed5012f875c-1794060097/best-practice.md`

## Status
**Status**: Finished
**Next Action**: plan review of the revision, then /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase finished; see the phase content above and `j-retrospective.md` (Variance Analysis).

## Lessons Learned
See `j-retrospective.md` (Key Learnings).

## Review: Owner Choice (Waived)

**State**: waived

Owner chose waive after round 4: 20 findings applied incl. 3 security on grader bounds; f- exec review checks the built code

```text
round 8ed5012f875c-1794060097 digest-of-round 779161ca415b
superseded waived round bd35d8340b43-1794051804 digest-of-round 73ead58f9a69
superseded re-review
digest 6ec4a05a9f88
```
