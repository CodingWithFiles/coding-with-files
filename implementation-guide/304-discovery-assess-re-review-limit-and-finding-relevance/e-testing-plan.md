# Assess re-review limit and finding relevance - Testing Plan
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Review Anchor**: c0adb4df127b3d8f9b0a9db013d60fdab0131bb7

## Goal
Show that the scripts compute what `c-` specifies before they touch the real corpus, and
that the committed analysis meets AC1–AC10. A wrong count in a discovery report is a
wrong finding, so the tests target the counting and joining rules, not the plumbing.

**Revised 2026-11-07** for the two-pass judgement:
- TC-1 to TC-11 stand. They pass, and are in `analysis/t/00`–`05`.
- TC-12 to TC-18 are replaced by TC-12 to TC-27 below, which test `d-` Step 3b's
  scripts.
- AC2, AC4 and AC9 follow the revised `b-`.

## Test Strategy
### Test Levels
- **Unit**: each script against the fixture corpus, with known counts (`analysis/t/*.t`).
- **Integration**: the full pipeline on the fixtures, from survey to `--final` and
  `--markdown`, run twice with the output compared byte for byte.
- **Acceptance**: AC1–AC10 checked on the real run (g-), each against a named artefact.

### Test Coverage Targets
- At least one fixture case each for:
  - every reason code and every D6 precedence rule;
  - every D8 outcome cell;
  - every D9 rule with its `undeterminable` path;
  - every bore-out branch;
  - every `--collect` reject path and every `--merge` state.
- No line-coverage target: these are one-off analysis scripts, and the target is rules
  covered, not lines.
- Regression: `prove -rQ t/` stays green and untouched (AC10).

## Test Environment
### Setup Requirements
- `analysis/t/fixtures/`: a small synthetic corpus with no real transcript or report
  text. It holds:
  - two tasks, each with a plan and an exec phase;
  - a pre-302.4 run with no `round` record, and a v2.2 run with `round` and
    `resolutions`;
  - an older over-cap waiver with no run key (current, and superseded with `from`);
  - Author Response blocks in each surveyed shape, plus one prose-only block;
  - an unreadable record, a non-UTF-8 report, a symlinked report, and an empty cell;
  - a transcript excerpt holding a question-tool call with a `(Recommended)` option,
    one with no recommendation, one unanswered, a non-hash JSON line and an
    unused entry type;
  - synthetic grader transcripts (Agent output-file shape), each with no real text:
    - a clean one, ending in one `SubagentHandback`;
    - one with a `Bash` call before the hand-back;
    - one with a malformed row;
    - one with a free-text cell holding a fence opener;
    - one with an `injection-like` row;
    - one on a different model;
  - findings that cite a valid path, a `../` path, a leading-`-` path, a path absent at
    the commit, and an anchor outside the window;
  - "Rework class" lines in each surveyed shape, plus one unparseable line.
- A fixture git repository built by each test in a temporary directory (refs, a
  `cwf-project.json` history), never the real repo.
- `git config user.name` is set inside the fixture repo, and unset for the scrub test.

### Automation
- `prove analysis/t/` from the task directory, run before each commit that changes a
  script. It is not in `prove -rQ t/` and not in CI: the scripts are task-local.

## Test Cases
### Functional Test Cases

**Shared module and scrub (Step 0)**
- **TC-1**: TSV writer
  - **Given**: rows in random order, floats and a free-text cell holding a tab
  - **When**: written through `lib/Analysis.pm`
  - **Then**: output is sorted on its key, numbers are in the fixed format, and the
    tab cell is `field-invalid:<column>`
- **TC-2**: fatal threshold
  - **Given**: 11 of 100 attempted records failing with one code; separately, 4
    `library-croak` failures
  - **When**: the run ends
  - **Then**: both exit 1 with `[304] ERROR:`; the errors file is written; no data file
    is written; 10 of 100 and 3 croaks exit 0
- **TC-3**: falsy die
  - **Given**: a wrapped call that dies with `0`, and one with an empty `$@`
  - **When**: caught by the success-flag form
  - **Then**: both are recorded as `library-croak`
- **TC-4**: `--out` bound
  - **Given**: `--out` pointing outside `analysis/`, including via `..` and via a
    symlink
  - **When**: any script starts
  - **Then**: it is refused with `fatal()`, and nothing is written
- **TC-5**: scrub
  - **Given**: staged fixtures holding a key prefix, a PEM header, an email address,
    an absolute home path and the fixture `user.name`; a staged path outside the task
    directory; a hook-written review record holding a home path; the script itself
  - **When**: `scrub` runs
  - **Then**:
    - it exits 1 and lists each hit by file and line, never by content;
    - the outside path is a hit;
    - the review record is not checked;
    - the script does not match itself;
    - an unset or empty `user.name` is fatal
- **TC-6**: `list-refs`
  - **Given**: a fixture repo whose refs include this task's branch, its
    `-checkpoints` ref, a remote ref and `refs/stash`
  - **When**: run twice, with only the two task refs moved between the runs
  - **Then**: the outputs are identical; the two task refs never appear

**Census (Step 2)**
- **TC-7**: rounds
  - **Given**: the fixture runs
  - **When**: `extract-rounds` runs
  - **Then**:
    - the round count matches the fixture's known count;
    - the recordless run takes its lens set and states from the wf file at its
      commit (`lens_source=wf-file`);
    - the present-but-unreadable record is logged as an error and its round is still
      emitted;
    - `round_limit` comes from the era × phase table;
    - an absent optional record is not an error
- **TC-8**: read failures
  - **Given**: a non-UTF-8 report, a symlink and an oversize file
  - **When**: read
  - **Then**: the reason codes are `invalid-utf8`, `symlink` and `oversize`, exactly
    as `CWF::IO` gives them
- **TC-9**: disposition precedence (D6)
  - **Given**: one finding each with a `resolutions` flag, a surveyed Author Response
    line, a prose-only Author Response, an owner Waived record only, and nothing
  - **When**: extracted
  - **Then**: the sources are `resolutions`, `author-response`,
    `author-response-judged` (pending), `owner-record` and `unrecorded`, in that order
    of precedence; a flag matching no finding is `orphan-flag`
- **TC-10**: decisions (D7)
  - **Given**: the transcript excerpt and the owner records
  - **When**: `extract-decisions` runs
  - **Then**:
    - each record pairs with the question in its round window, one-to-one;
    - the run-key-less waiver uses its `window`/`from` commit;
    - the cases come out as `no-recommendation`, `no-answer` and `not found`, as
      given by the fixture;
    - an unverified record is tagged `unverified`;
    - the non-hash line is `unparsed`;
    - the unused entry type is skipped;
    - a used entry with a key removed stops the run
- **TC-11**: escapes
  - **Given**: BACKLOG and CHANGELOG fixtures naming earlier tasks
  - **When**: `list-escapes` runs
  - **Then**: candidates are listed with their attribution columns absent from the
    generated file

**Census additions (Step 3b)**
- **TC-12**: census columns
  - **Given**: the fixture runs and decisions
  - **When**: the census is re-run
  - **Then**:
    - `report_commit` is the first commit holding each run directory;
    - `decision_round`/`placed` is `run-key` for a keyed record and `inferred` (limit +
      k − 1) for a key-less one;
    - every other column is byte-identical to the previous output;
    - each recorded rework shape parses to its per-finding classes, and the unparseable
      line goes to the errors file

**Sample, packets and grading (Steps 3b–5)**
- **TC-13**: Pass 1 and decision-set draw
  - **Given**: a census with known cells and decisions, and a fixed seed
  - **When**: `draw-sample` runs twice
  - **Then**:
    - the draws are identical;
    - each non-empty cell gets 5, or all if fewer;
    - `uncounted` rows are never drawn;
    - a disagreement's next round is drawn in full;
    - agreement, `not found` and `no-recommendation` decisions draw nothing;
    - an `inferred` placement is drawn and tagged;
    - a finding in both sets appears once, with both tags
- **TC-14**: packets (D14)
  - **Given**: the cited-path fixtures
  - **When**: `make-packets` runs
  - **Then**:
    - the valid path's packet holds the anchor line ±20 at `report_commit`;
    - the `../`, leading-`-` and absent paths are `field-invalid:cited_path` and
      `cited: unavailable`;
    - the out-of-window anchor is `cited: unavailable`;
    - no packet contains a run key, round number, disposition or Author Response
      text;
    - the ids are stable across runs, and so are the batch ids, which match
      `\A[0-9a-z-]{1,40}\z`
- **TC-15**: `--collect`
  - **Given**: the grader transcripts
  - **When**: each is collected
  - **Then**:
    - the clean one writes its rows and model to `judged/raw/<batch>.tsv`;
    - the `Bash` one exits 3, printing the tool name only, and writes nothing;
    - the malformed one and the fence-opener one are rejected whole, and write
      nothing;
    - the `injection-like` row goes to `data/injection-like.tsv`, and the rest of that
      reply is kept;
    - a `--batch` value off the pattern is refused
- **TC-16**: `--merge`
  - **Given**: raw batches covering:
    - a round-1 finding with a grade;
    - a round-3 finding with only its grade so far;
    - a duplicate (id, kind);
    - an unknown id;
    - an id missing from a collected batch;
    - a packet not yet sent;
    - a packet past two re-sends;
    - two batches on different models
  - **When**: merged
  - **Then**, in that order:
    - one judged row;
    - `pending`;
    - an error;
    - an error;
    - listed for re-send;
    - `pending`, not an error;
    - `ungradeable (grader-failure)`;
    - an error
- **TC-17**: judgement join (v2)
  - **Given**: `judged/classification.tsv` holding an orphaned row, a duplicate key, an
    out-of-set `grade`, a `class` with a bidi character, and unjudged rows
  - **When**: `derive-and-replay` runs, then runs with `--final`
  - **Then**:
    - `orphan`, `duplicate-key`, `field-invalid:grade` and `field-invalid:class`;
    - the unjudged rows are `pending`, which is fatal only under `--final`
- **TC-18**: outcome table (D8): one fixture row per cell (3 grades × 3 disposition
  classes), plus `unrecorded` giving `underivable`.
  - The escape column is set only by a named attribution.
  - A security-lens row is outside the invalid, minor and gold-plating rates.
  - A changeset-family record (Halted, Deferred, a round-less waiver) fills no finding
    disposition.
- **TC-19**: rates (D4)
  - **Given**: era cells of unequal census size with known graded counts
  - **When**: rates are computed
  - **Then**:
    - the pooled rate equals the hand-computed census-weighted value, and the Wilson
      interval is on the Kish n;
    - a pooled cell with n < 10 is `insufficient`;
    - decision-set rows are excluded
- **TC-20**: stopping rules (D9)
  - **Given**: phases with known per-round, per-lens counts and fixed p values
  - **When**: replayed
  - **Then**:
    - the count rules match hand-computed values;
    - the modelled rules give hand-computed values of ∏(1 − p)^n at each θ and each
      end of the interval, labelled `modelled`;
    - an `insufficient` p, or a `capture-absent` lens, makes the round
      `undeterminable`;
    - rework share never stops after round 1;
    - security misses are counted unweighted
- **TC-21**: bore-out, one case per branch:
  - a Re-review borne out by a major, and by a security finding;
  - not borne out, with all graded and neither present;
  - `undeterminable` for: an ungradeable finding with no major; an unplaced decision;
    no later round; a non-terminal lens;
  - a Waive borne out;
  - a Waive `undeterminable` for an `unclear` triage, an `unattributable` `yes`, and an
    incomplete window
- **TC-22**: false negatives and cost
  - **Given**: a phase with an `old-code` finding in round 3, and rounds with known
    numstat and next-round rework
  - **When**: derived
  - **Then**:
    - the miss is charged once to rounds 1–2 of its lens;
    - the cost proxies are shared equally over the round's applied findings;
    - a round with no `report_commit` gives `n/a`
- **TC-23**: Pass 2 selection (D13)
  - **Given**: a `rates.tsv` where some intervals straddle C1, C2, C3, V1 or F1 and
    others do not
  - **When**: `select-pass2` runs
  - **Then**:
    - exactly the straddling strata are selected, each with its clause;
    - 10 are drawn per stratum, spread across eras by census count, with none already
      graded;
    - the total is ≤ 160;
    - a second run with `data/pass2.tsv` committed refuses;
    - a `draw-sample` re-run leaves the Pass 2 rows intact
- **TC-24**: `injection-like` log
  - **Given**: a report path with a valid line, an unknown path, a line of 0, a known
    packet id, an unknown packet id, and a reason outside the set
  - **When**: `derive-and-replay` runs
  - **Then**: the valid rows are counted; the others are `field-invalid:<column>`; none
    counts toward the threshold
- **TC-25**: hand-check and owner samples (D11)
  - **Given**: a judged set
  - **When**: `draw-spotcheck --hand` and `--owner` run
  - **Then**:
    - `--hand` gives 10 per count kind, placement included;
    - `--owner` gives the per-kind sizes, with every FR5 disagreement's bore-out
      included;
    - the owner file contains no model value;
    - both are identical on a second run;
    - a hand-count kind over 10 % mismatch is reported as an extractor defect
- **TC-26**: owner comparison
  - **Given**: owner ratings that disagree in one kind-and-lens class with ≥ 8 rows by
    more than 20 %, and in a class with < 8 rows
  - **When**: compared
  - **Then**:
    - the first class is flagged for revision;
    - the second is pooled into its kind and is not flagged on its own;
    - every disagreement is listed
- **TC-27**: label list
  - **Given**: graded rows with outcomes
  - **When**: `derive-and-replay --labels` runs
  - **Then**: the output lists the labels with their counts and no grade, disposition or
    outcome column

### Non-Functional Test Cases
- **Reproducibility (NFR3, AC8)**: the integration run executes twice on the fixtures,
  and the outputs and `--markdown` are identical byte for byte.
- **Security (NFR4)**: TC-4, TC-5, TC-6, TC-14, TC-15 and TC-24. The grep test
  (`07-security.t`) covers the new scripts: no shell spawn, and no write open.
- **Reliability (NFR5)**: TC-2, TC-3, TC-8, TC-16 and TC-17: every failure is counted
  or fatal, never silent.
- **Performance (NFR1)**: no test; the real run's wall time is recorded in `f-` for
  interest.

## Acceptance Validation (g-)
- **AC1**: `inventory.md` lists every FR1 source with coverage and gaps, and the eras
  with a task and date each. The straddle count is present.
- **AC2**: `git log` shows:
  - the `scope.md` commit before the first census commit;
  - the "two-pass rules" commit (`scope.md` revision, `rubric.md` v2, `pass2-rule.md`)
    before the v2 draw and before the first `judged/raw/` file;
  - every graded row's key is in `classification.tsv` or `pass2.tsv`, and every
    `pass2.tsv` row names its clause.
- **AC3**: all 162 owner-record entries are in `decisions.tsv` (69 was the kickoff
  count; the census found 162). The agreement rate has the `not found` count beside it,
  and bore-out has the `undeterminable` count per cause.
- **AC4**:
  - each `rubric_version` commit precedes the first raw batch carrying it;
  - no packet holds a round, run key, disposition or Author Response (TC-14, re-run on
    the real packets);
  - every graded row has a grade, moot, class and outcome, and after round 1 a rework
    class;
  - the false-positive and false-negative rates carry intervals or `insufficient`.
- **AC5**:
  - `replay.tsv` has every rule with its observed and censored figures, a separate
    security count, and the `modelled` basis on the grade rules;
  - `report.md` names one rule with its inversion conditions and its count-rule
    equivalence.
- **AC6**: `eras.tsv` holds the rates, the `unattributable` count, effort where it
  exists and the exposure caveat. `cost.tsv` gives each class's proxies beside its
  major rate.
- **AC7**: each of the four questions in `report.md` has an answer, its evidence,
  confidence and gaps.
- **AC8**: the `--final` re-run diff is empty, and every count in `report.md` is in
  `report-tables.md`.
- **AC9**:
  - `handcheck.tsv` gives a match rate per count kind;
  - `spotcheck.tsv` carries the owner's ratings for each FR11 kind, with an agreement
    rate per kind;
  - each correction is in the final judged files;
  - any codebook revision and re-check is recorded;
  - every `--collect` exit 3 event is in `f-` with the owner's answer.
- **AC10**:
  - the NUL-split name list since `71898e1b` holds only task-directory paths;
  - the `list-refs` comparison is empty, or each difference carries an owner-recorded
    exception;
  - `f-` states that no sibling project E or transcript write tool was used;
  - every scrub run is recorded clean.

## Validation Criteria
- [ ] `prove analysis/t/` passes, with every TC above present
- [ ] The fixture integration run reproduces byte for byte
- [ ] `prove -rQ t/` passes, unchanged
- [ ] AC1–AC10 each checked against its artefact in `g-`

## Decomposition Check
No signal beyond `d-`'s one (independent extractors). No subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase finished; see the phase content above and `j-retrospective.md` (Variance Analysis).

## Lessons Learned
See `j-retrospective.md` (Key Learnings).
