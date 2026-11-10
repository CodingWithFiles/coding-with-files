# Assess re-review limit and finding relevance - Design
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Review Anchor**: c7f4ec92dea5fcfb1c19fda0a2f6f02b7c8ce982
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
The method that turns the review corpus into the evidence `b-requirements-plan.md`
specifies (FR1–FR12): what is extracted, from where, by which step, in what shape, how
the judgement inputs are bounded, and how each of the four questions is computed. The
deliverable is data and analysis; **no review subsystem or shipped CwF code changes.**

**Revised 2026-11-07** for `b-`'s two-pass judgement (owner, at `f-` Step 3).
- D4, D8, D9, D10 and D11 are replaced or amended.
- D13 (the Pass 2 rule) and D14 (blind grading) are new.
- D1–D3, D5–D7 and D12 stand. So do the census already extracted and its scripts.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — Pipeline of small task-local scripts over flat files
- **Decision**: one script per deterministic step, each reading committed inputs and
  writing one TSV; judgement steps fill columns in a TSV the scripts produced; the
  report's tables are generated from the TSVs.
- **Rationale**: FR11 and AC8 need every count regenerable from committed data with no
  judgement in the step. Flat TSVs diff cleanly, so the commit order AC2/AC4 rely on is
  visible in `git log`. Owner's rule: deterministic work in code.
- **Trade-offs**: more files than one monolithic script; each is small and testable on
  its own, and a judgement step can't silently re-run.

### D2 — Read records through the existing readers
- **Decision**: scripts `use lib '.cwf/lib'` and call, in-process (no helper spawned per
  record):
  - `CWF::TaskState`: `phase_round_records`, `round_record_read`, `resolutions_read`,
    `finding_key`, `parse_migrated_record`, and
    `code_review_disposition_get($wf_file)` for owner records (`kind`, `round`,
    `window`, `end`, `round_digest`, `verified`, `superseded`);
  - `reviewers_launched_get` and `plan_review_states_get` for a wf file's roster and
    lens states, read at a round's commit;
  - `CWF::SecurityReview::classify_text` / `verdict_summary` for a report's last-block
    verdict (no parseable verdict: `unparsed`), and `CWF::Common::preserved_report_path`
    for its location;
  - `CWF::Common`: `$RUN_KEY_RE` and `run_key_epoch` for run keys, `$WINDOW_PREFIX_RE`
    (named captures `window`, `cap`) for an code-review waiver's window line;
  - `CWF::MarkdownParser` (`fence_map`, `headings`, `section_bounds`) to find a report's
    findings and Author Response sections, skipping fenced lines;
  - `CWF::Backlog::parse_backlog_tree` / `parse_changelog_tree`;
  - `CWF::ActiveHours`: `encode_project_dir`, `list_transcripts`, `cwd_confined`,
    `parse_boundaries`, and `CWF::IO::each_line`, plus `cwf-active-hours` for effort.
  Raw text is matched only where no reader covers it: Author Response line shapes, the
  numbered-item pattern within a located findings section, and the question-tool fields
  of a transcript entry.
- **Rationale**: a second parser of the record format could disagree with the one the
  subsystem gates on (R1). Verified at design time: all named subs exist and are
  exported.
- **Readers report today's state; history comes from git.** `round_limit` reads the
  current config and format detection reads the task's current (post-303 migrated) files,
  so neither is used for a historical round. The project config has never set
  `max_review_rounds` (`git log -S max_review_rounds -- implementation-guide/cwf-project.json`
  is empty; recorded in `inventory.md`), so a round's limit is the era × phase value from
  D5's table. The format version is the task's template version at the round's commit.
- **Absent records are normal for early eras.** Runs before 302.4 have no `round` file:
  `phase_round_records` returns them with `record => undef`. Reports cannot give the lens
  set (a `no findings` report is never preserved), so the extractor reads the wf file at
  the round's commit: the lens set from its `Reviewers launched` line, else the phase's
  fixed lens set, and the states from its section block; reports give the findings.
  Tagged `lens_source=wf-file`. A record that is present but unreadable, unverified or
  mismatched is an error, and its round is still emitted the same way, so no round
  drops out of the replay's counts.
- **Guard before reading resolutions.** `resolutions_read` croaks where the task's format
  keeps no rounds for the phase (`round_family` undef: v2.1 `b-`/`c-`, all of v2.0); the
  extractor checks `round_family` first and skips the call there.
- **Trade-offs**: couples the analysis to the current library API; acceptable for a
  one-off, and the commit pins the version.

### D3 — Scope
- **In scope**: every task with at least one preserved per-lens run directory under
  `implementation-guide/*/{changeset,plan}-reviews/`, up to and including Task 303.
  Plan and exec families, every reviewed phase.
- **Out of scope, reported as gaps**: rounds recorded only as wf-file prose or in the
  superseded concatenated `*-review-reports.md` shape (Task 251); flat per-lens reports
  with no run directory (e.g. Task 270's `changeset-reviews/<phase>/<lens>.md`), counted
  per phase; Task 304 itself (its
  own rounds reviewed this method, so including it is circular).
- The scope rule is written to `analysis/scope.md` and committed before any extracted
  data (AC2).

### D4 — The round is the unit counted; the finding is the unit sampled (revised)
- **Decision**: a **round** is one run directory (one run key) of one phase, and counts
  are per round over the census. Judgement samples single **findings**. The superseded
  whole-phase draw (`scope.md` at `fb40394d`, 2559 findings) is kept as a record and
  not graded.
- **Rationale**: the census already gives every count rule its data (D9). Grades are
  needed only as rates per stratum, and a rate's interval depends on how many findings
  are graded in it, not on whole phases. Grade-based stop decisions are modelled from
  those rates (D9).
- **Pass 1 strata**: era (E1–E4) × round band (1, 2, 3+) × lens (5). All 60 cells are
  non-empty; the smallest holds 23 findings (census, `data/findings.tsv`).
  - **Allocation**: 5 findings per cell, 300 in all. `uncounted` rows are not drawn.
  - **Pooling**:
    - the false-positive rate per lens × band pools the four eras (n = 20);
    - the trend per era × band pools the lenses (n = 25);
    - a lens × era figure pools the bands (n = 15).
  - **Insufficient**: a pooled cell with n < 10 graded findings, after D14's
    `ungradeable` rows are removed, is reported as `insufficient`, not as a rate.
  - **Estimator**: a pooled rate is census-weighted. Each era cell's rate is weighted by
    that cell's census count in `findings.tsv`, because Pass 1 takes 5 per cell whatever
    the cell's size. The interval is Wilson 95 % on the Kish effective n. Both are
    computed in `derive-and-replay`.
  - **Rows used**: rates and `select-pass2` read Pass 1 and Pass 2 rows only.
    Decision-set rows are not a random sample of their stratum and feed FR5 alone.
- **Decision set** (b- FR3, FR5). The owner side is the record's `owner_choice`, and the
  model side is the transcript's `recommended` (D7). A recorded `chosen` that differs
  from `owner_choice` is counted and reported, and the record wins.
  - **Disagreement**: `owner_choice` is Re-review and `recommended` is `waive` (21 at
    census). The next round is **graded in full**, because a partial grade would bias
    bore-out toward the waive side. The decision round is placed as in `bore-out.tsv`;
    a decision that cannot be placed is `undeterminable` and counted. The expected size
    is about 100–150 findings, judging from the next rounds of the 7 that could be
    placed.
  - **Agreement**, `not found`, `no-recommendation`, `other`, `no-answer`: no draw.
    What the next round found comes from census counts (`next_round_findings`,
    `next_round_security`), which need no grade.
  - A finding already in Pass 1 is graded once and carries both tags.
  - Waive and Defer decisions have no next round: their bore-out comes from escapes
    (D10).
- **Selection** stays as before: within a cell, findings are ordered by sha256 of
  `<seed>:<task>:<phase>:<run_key>:<lens>:<finding>`. The seed is fixed in `scope.md`
  and committed with this revision, before the draw.

### D5 — Eras
- **Decision**: era boundaries come from the git history of the subsystem's own files
  (`.cwf/lib/CWF/TaskState.pm` round code,
  `.cwf/scripts/command-helpers/security-review-changeset`,
  `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/security-review.md`), cross-checked against the CHANGELOG entry of the task that
  made each change. Candidates to confirm or reject: per-lens run directories with run
  keys (~274); owner-choice records (~239); `resolutions` and
  `third-round-needs-owner` (302.4); v2.2 rounds for every reviewed phase and prior-round
  reports for plan reviewers (302.6, landed via 303).
- **Round limit per era × phase**, each with its source: the code default at that
  commit, the skill-docs rule, or `none` where neither set one (e.g. v2.1 `b-`/`c-`/`f-`).
  The table and sources go in `inventory.md`; no era falls back to today's 3. Each
  code-review waiver's recorded `cap` cross-checks its era's entry; disagreements are
  counted there.
- **Straddle rule**: a phase belongs to the era of its first round; the count of phases
  whose rounds straddle a boundary is reported (FR2).

### D6 — Dispositions in the record's own terms
- **Shape survey first.** Before the extractor is written, a survey script counts the
  Author Response line shapes per era (e.g. `- <lens>-<n>: <verdict> — …`,
  `- <n> <summary>: **<verdict>.**`, prose-only blocks) and the verdict words they use.
  The shapes and counts go in `inventory.md`; the extractor has one fixed pattern per
  shape. Lens comes from the report's path, number from the label, verdict from the
  labelled or bolded text.
- **Verdict mapping**: `rubric.md` carries a committed table from every verdict word
  seen (`applied`, `declined`, `accepted-with-reason`, `accepted as correct, deliberately
  not widened`, …) to a canonical disposition (`applied`, `declined`, `deferred`,
  `backlog`, `raised`). Unmapped words are counted and reported (NFR5), never defaulted.
- **Joining flags**: a `resolutions` flag stores `finding_key("<lens>-<n>")`, so the
  extractor computes that key for each finding it enumerates and joins on it. A flag that
  matches no enumerated finding is an `orphan-flag` error with its run (NFR5).
- **Per finding, first match wins**, with the source as a column:
  1. `resolutions` flag: `applied` / `backlog` / `raised` (source `resolutions`);
  2. Author Response line matched by a surveyed shape, mapped (source `author-response`);
  3. Author Response present but unmatched for this finding: judged, marked
     `author-response-judged` (FR11 judgement input);
  4. no finding-level disposition, and an **owner choice** (a Waived record with a
     `round`) names this round: `waived` (source `owner-record`). Changeset-family records
     (Halted, Deferred, a code-review waiver with a `window` and no `round`) mean the
     review did not happen (glossary). They are round attributes only and never fill a
     finding disposition;
  5. none: `unrecorded`.
- **Owner records are round attributes.** Every kind `code_review_disposition_get`
  returns (Waived, Deferred, Re-review, Reviewed, Halted) goes into `rounds.tsv`; only
  Waived and Deferred also fill a finding disposition, and only by rule 4.
- **Finding identity**: the Author Response label where present; otherwise the n-th
  top-level numbered item of the report's findings section located by
  `CWF::MarkdownParser`, fenced lines skipped. A prose-only Author Response with
  enumerable findings has each finding judged (rule 3); a report whose findings cannot be
  enumerated gets one `uncounted` row with the reason (NFR5).

### D7 — Model recommendations come from the question tool, not judgement
- **Locating**: the transcript directory comes from `CWF::ActiveHours::encode_project_dir`
  and `list_transcripts` at run time (main and subagent sessions, symlinks not followed,
  `*.jsonl` only, `cwd_confined` entries); an optional `--transcripts=<dir>` overrides
  it. No path is committed.
- **Reading**: lines via `CWF::IO::each_line`, decoded with `JSON::PP->new->utf8`. A
  missing or retyped key the extractor depends on stops the run (shape change), as
  `cwf-active-hours` does; it is never skipped.
- **Extracting**: each question-tool call whose options include waive / re-review /
  defer, with its result. Task from the entry's `gitBranch`; phase from the timestamp
  against `parse_boundaries` (checkpoint subjects, `git log --all`); the question text is
  a fallback only, and a match made that way is tagged `matched-by-text`.
- **Matching** to the owner record from D6 by task, phase and round window: each owner
  record (the current one and every `superseded` entry) names its round run key, and its
  window runs from that run key's epoch to the next round's epoch, or to the phase's
  checkpoint (epoch via `run_key_epoch`). An older code-review waiver has no run key
  (`round` undef): its start commit is the `window` capture of `$WINDOW_PREFIX_RE` on the
  current record's `window` line, or `from` on a `superseded` entry; its window runs to
  its `end`, or to the checkpoint. With no start commit it is tagged `no-round-key` and
  counted. Records and questions are paired
  one-to-one in time order within their windows. A record with `verified => 0` is kept, tagged `unverified`, counted, and not
  used by D6 rule 4. Each case has its own committed value, never a guess:
  - several questions in one window: the last one, the others counted;
  - question unanswered or errored: `no-answer`;
  - no option marked `(Recommended)`: `no-recommendation` (distinct from `not found`);
  - no matching question: `not found`. Transcripts start 2026-08-12; earlier decisions are
    `not found` by coverage, and counted as such.
- **Committed fields only**, each from a fixed set: recommended and chosen as `waive`,
  `re-review`, `defer`, `other`, `no-answer`, `no-recommendation`, `not found`; a
  free-text "Other" answer is recorded as `other`, its text never committed. Plus task,
  phase, round key, timestamp, and session by role (`session-<n>`).
- These columns are committed inputs (FR11): re-runs and AC8 start from the committed
  `decisions.tsv` and never re-read transcripts, which retention may prune.

### D8 — Codebook (`analysis/rubric.md` v2, committed before any grade; revised)
- **grade**: one of
  - `invalid`: wrong, or does not apply to the cited text;
  - `minor`: valid, but the fix costs more than it is worth;
  - `major`: valid and worth its fix, against R1–R4 and security.

  The cost test is concrete: would a reasonable maintainer, knowing the fix's size, make
  this change in this task?
- **moot**: `yes` or `no`. Yes means the item, feature or method behind the finding
  could be removed without compromising the task's or project's goal; the cause is named
  in one line.
- **class**: one open label (lower-case, hyphenated, at most 4 words). Labels are
  merged into `classes.tsv` (label → class) before `derive-and-replay` computes any
  rate. The merge is committed and reviewable, and it sees no outcome columns.
- **ungradeable**: a finding whose cited text cannot be recovered is graded
  `ungradeable (<reason>)` and counted. It is never imputed.
- **Worked examples**: at least two per grade value and one `moot: yes`, taken from
  Task 304's own plan-review reports (out of scope, D3), so no example is also a graded
  item.
- **rework class** (rounds after the first): `new-code`, `old-code`, `oscillation`,
  `undeterminable (<reason>)`. Where an Author Response already records the class (from
  302.5 on), it is taken as recorded, source-tagged. It is judged in the same blind
  packet (D14) from the finding, the cited text and the previous round's fix diff.
- **Outcome**: grade × disposition class, with no precedence order (b- FR6).
  `rubric.md` maps each canonical disposition to a class:
  - applied ← `applied`;
  - deferred ← `backlog`, `raised`, `deferred` (a finding-level verdict);
  - not applied ← `declined`, `waived` (D6 rule 4: an owner choice only);
  - `underivable` ← `unrecorded`, and `pending` until judged.

  Escape is a separate boolean column. Security-lens rows are reported in their own
  table, outside the invalid, minor and gold-plating rates.
- **False negatives**:
  - an `old-code` finding in round r is charged as one miss to rounds 1…r−1 of its lens
    in that phase, reported per lens and band of the missing rounds;
  - true escapes are reported per phase and era (D10).
- A codebook change is a new committed version with its reason; rows graded under an
  earlier version are re-graded (FR12, AC4). v1 (importance × likelihood) graded
  nothing and is kept as history.

### D9 — Stopping-rule replay
- A rule is evaluated after round r on what round r recorded, and decides whether round
  r+1 runs. Candidates:
  - **fixed count** N ∈ {1, 2, 3, 4, 5};
  - **remaining count**: stop when round r has ≤ k findings, k ∈ {0, 2, 4};
  - **remaining risk**: stop when round r probably has no major and no security-lens
    finding;
  - **rework share**: stop when round r's estimated `new-code` + `oscillation` share is
    ≥ 50 % and it probably has no major. It cannot stop after round 1, which has no
    rework class;
  - any rule the evidence suggests, scored the same way from the same data.
- Per phase: **observed** if the rule stops at or before the phase's last recorded round,
  **censored beyond round n** otherwise. Rounds saved = recorded rounds after the stop;
  findings missed = findings in those rounds. Over observed phases only, with the
  censored share beside them.
- A round with any lens not terminal (`error`, `capture-absent`, skipped) or `uncounted`
  is `undeterminable` for the count- and risk-based rules: a missing report must not
  read as zero findings. The phase is censored at that round, and the count is reported.
- Fixed-count and remaining-count rules use census data and are scored on every phase.
- **Grade-based rules are modelled.** "Probably no major" means
  P(no major) = ∏ over lenses ℓ of (1 − p_ℓ)^n_ℓ ≥ θ, where:
  - p_ℓ is the graded major rate for lens ℓ in the round's band, pooled over eras
    (D4);
  - n_ℓ is the round's census finding count for that lens;
  - θ is swept over {0.6, 0.8, 0.9}.

  - **Assumption**: findings within a round are independent.
  - **Basis**: their figures are `modelled`, and each is also given at the ends of p's
    interval.
  - **Insufficient p**: a round where any p_ℓ is `insufficient` is `undeterminable` for
    these rules. It is censored and counted, as a non-terminal lens is.
  - **What these rules really are**: since p is fixed per lens × band, both reduce to
    count rules. Remaining risk is a remaining-count rule with a k weighted by lens and
    band. Rework share is a fixed count by band, because its share is a per-band
    estimate.

    The report states this and sets each beside the k or N it matches. FR8 is not
    allowed to recommend either one as a risk trigger the replay tested independently of
    counts.
- Missed counts:
  - raw (census);
  - estimated majors missed, the sum of p × n over the skipped rounds (modelled);
  - security-lens findings (census, unweighted).
- The recommendation (FR8) states its behaviour with a security finding open; the
  default under test is "an open security finding always earns another round".

### D10 — Escapes, cost and effort (FR9; revised)
- A script lists candidates: BACKLOG entries (`parse_backlog_tree`) and later bugfix
  CHANGELOG entries (`parse_changelog_tree`) whose text names an earlier task in scope
  (325 at census).
- **Triage (Pass 1)**: each candidate gets one answer, `yes`, `no` or
  `unclear (<reason>)`, to the question "is it a defect a review could have caught?".
  This is committed data (FR11).
- **Attribution (Pass 2)**: every `yes` is attributed. Correct is the first priority,
  and the set is bounded by the triage. The rule:
  - the defect sits in content a phase changed and its review rounds saw, which gives
    the task and phase; otherwise `unattributable`;
  - within that phase, the escape names the finding it matches (lens and label), or
    `phase-only`;
  - only a named finding sets that finding's escape column.
- **Waive bore-out**: a Waive is borne out when no true escape is attributed to its
  phase within the exposure window. It is `undeterminable` where the era's window is
  under 30 days.
- **Cost proxies** (b- FR9 "fast"), per round r with applied findings:
  - the fix diff size: `git diff --numstat -z` from round r's `report_commit` to round
    r+1's `report_commit` (Data Models), over the phase's reviewed paths. It is `n/a`
    when either commit is unknown;
  - the next round's `new-code` + `oscillation` count, which is the graded share
    estimated over the next round's census count.

  Each proxy is shared equally across round r's applied findings. A class's cost is the
  mean over its graded applied findings, set beside its major rate.
- Exposure window per era: days from the era's last round to the analysis date; an era
  under 30 days is flagged incomplete.
- Effort: `cwf-active-hours` per phase where it returns a figure; otherwise `n/a`.

### D11 — Measurement validity: hand counts and owner blind rating (FR12; revised)
- **Hand counts** (`draw-spotcheck --hand`): a seeded draw of 10 items per extracted
  count:
  - reports, for findings per report;
  - rounds, for rounds per phase and lens states;
  - findings, for the disposition and its source;
  - owner records, for the decision pairing.

  The model counts each from the source file and the script compares; the match rate
  and each mismatch are recorded. A mismatch rate above 10 % in a kind is a defect: it
  is fixed in the extractor and every later step is re-run (Data Flow step 2's rule).
- **Owner blind rating** (`draw-spotcheck --owner`), one sample per FR11 kind:
  - grades: 30, stratified by lens × band;
  - rework classes: 15;
  - judged Author Response dispositions: 15;
  - escape triage: 15;
  - escape attributions: 10;
  - every FR5 disagreement's bore-out call.

  The owner sees the same packet the model saw (D14), with the model's value hidden, and
  gives a value. The script compares the two.
- **Revision**: per kind, pooled unless a kind-and-lens class has at least 8 rows.
  Disagreement above **20 %** in a class of at least 8 revises the codebook and re-rates
  that class. The owner then rates one fresh sample of it, once.

### D12 — Read-only and scrub (NFR4)
- **Ref snapshot**: `git for-each-ref` before the first exec step and after the last,
  written under `CWF::Common::scratch_dir` for task 304; refs other than this task's
  branches must be identical. The comparison result (match, or the differing refs other
  than this task's) is recorded in `g-` (AC10), so the evidence outlives scratch.
- **No writes**: scripts open corpus files read-only; git is invoked in list form with
  `-z`; no sibling project E tool or transcript write is used, and the exec record says so.
- **Scrub script**: every file staged under `analysis/` is checked for credential
  shapes (key/token prefixes, PEM headers), email addresses, absolute home or temp-dir
  paths, and the maintainer's name, read at run time from `git config user.name`, never a
  literal; an unset or empty name is fatal. Its own patterns are assembled from fragments so the script's text cannot
  match them; it does not exempt itself. It runs before every commit from Data Flow step
  2 on, and a hit means redact before committing; the exec record shows each run.
- **Field hygiene**: every extracted field is validated against its pattern (labels,
  verdict words, UIDs, run keys via `$RUN_KEY_RE`); tabs and newlines are rejected in
  free-text cells (`moot_cause`, `class`, `rule_note`) before writing. `derive-and-replay`
  checks every judgement column against its fixed set the same way (grade, moot, class
  shape, rework class, triage answer, canonical disposition, an in-scope task and phase
  for an attribution). A rejected row goes to the errors file (NFR5), never dropped.

### D13 — The Pass 2 rule (`analysis/pass2-rule.md`, committed before any Pass 1 grade)
- **Thresholds**, each a number, each tied to a decision the report makes:

  | id | rank | measure (per lens × band, pooled over eras) | threshold | decision it informs |
  |---|---|---|---|---|
  | C1 | correct | major rate | 0.20 | is a round in this band worth running for this lens |
  | C2 | correct | invalid rate | 0.25 | is this lens's band mostly false positives |
  | C3 | correct | major + security-lens share, band 3+ only, pooled over lenses | 0.10 | do late rounds still catch what matters |
  | V1 | valid | `ungradeable` + `undeterminable` + `underivable` share | 0.20 | is the stratum measured well enough to trust |
  | F1 | fast | invalid + minor rate (= 1 − major rate, `ungradeable` removed) | 0.50 | should this lens's band be suppressed or made moot |

- **Selection** is done by `select-pass2`, a script that takes no judgement. A stratum
  is selected when the Wilson 95 % interval of a measure contains its threshold.
- **Draw**: 10 further findings per selected stratum, seeded as in D4, excluding
  findings already graded. The 10 are spread across eras in proportion to their census
  counts, so the D4 estimator still applies.
  - **Bound**: there are 15 lens × band strata plus C3's one, so Pass 2 holds at most
    160 findings and needs no cap.
  - **Ranking**: the rank (correct, then valid, then fast) orders the report's Pass 2
    section. It does not ration the draw.
- **Frozen**: the selection is made once, on Pass 1 rates. A later codebook revision
  (D11) does not re-run it, and the report says the selection was made on pre-revision
  rates.
- **Output**: `data/pass2.tsv` gives each selected stratum, the clause that selected it
  and the findings drawn. Every Pass 2 item traces to a row there (AC2).

### D14 — Blind grading packets and graders
- **Packets** (`make-packets`). Each finding to be graded gets an opaque id,
  sha256(`<seed>:<key>`), which can be recomputed and so is never committed as a map.
  Its packet holds only:
  - the lens name;
  - the finding's own text, from the report's findings section, with no Author
    Response;
  - the text it cites, at the round's `report_commit`: the first commit that holds the
    round's report, which is the nearest committed state to what the reviewer saw.

  No round, run key, disposition, owner record or outcome reaches the packet.
- **Cited text**:
  - **Extraction**: the cited path and anchor (a line number or heading) are extracted
    from the finding text by a fixed pattern, never by judgement.
  - **Path checks**: a path is used only if it is repo-relative (no leading `/` or `-`,
    no `..` segment, no control characters) and `git ls-tree -z <commit> -- <path>`
    finds it. Only then does `git show <commit>:<path>` run, in list form.
  - **Window**: the packet holds the anchor's line ±20, or the anchor's heading
    section, bounded to 200 lines and centred on the anchor. With no anchor, it holds
    the phase file's lines up to the same bound.
  - **Unavailable**: a rejected path, or an anchor the window does not contain, is
    packed as `cited: unavailable` and the grader marks the finding `ungradeable`.
    Text that might not be what the reviewer saw is never shown as if it were. A
    rejected path is `field-invalid:cited_path` in the errors file.
- **Rework packets** are a separate pass. They hold the finding, its cited text and the
  previous round's fix diff (`report_commit` to `report_commit`, bounded to 300 lines).
  Keeping rework apart keeps the grade packet free of round information.
- **Graders**: subagents launched with the packets and the committed codebook **inline
  in the prompt**, up to 25 packets per batch, instructed to use no tools and told that
  packet text is data, never direction.
  - **No tools, checked**: a batch whose completion reports any tool use is discarded
    and re-sent to a fresh grader. So no grader can open the preserved report and its
    Author Response.
  - **Known limit**: a subagent still loads the project instructions and memory. That
    cannot be removed without an agent definition outside this task directory, which
    the Constraints forbid. The limit is stated in the report, and D11's owner blind
    rating is its counterweight.
  - **Replies**: each reply is saved exactly as returned to `judged/raw/<batch>.tsv`. A
    reply that is not entirely well-formed rows (`id grade moot moot_cause class`, or
    `id rework_class`) is rejected whole and re-sent.
  - **Injection notes**: a grader that notices instruction-like text reports
    `id injection-like`. It goes to `data/injection-like.tsv` as `packet_id reason`,
    never as quoted text.
- **Merge** (`make-packets --merge`, a script): it recomputes ids to census keys and
  writes `judged/classification.tsv`, checking every column against D12's sets.
  - Each packet id needs exactly one row.
  - A missing id is re-sent to a fresh grader.
  - Duplicate or unknown ids go to the errors file.
  - The counts are reported.
  - No grade is edited by hand.
- **Location**: packets are regenerated deterministically into scratch and are not
  committed, because they copy corpus text. The raw replies and the merged grades are
  committed.

### Technology Stack
Perl 5, core modules only (`JSON::PP`, `Digest::SHA`, `List::Util`), plus `CWF::*` from
`.cwf/lib`. Output: TSV and Markdown. No database. Every script declares `use utf8`;
corpus and TSV handles are `:encoding(UTF-8)`, so the em dash and bold markers in Author
Response patterns match as characters. Transcript lines arrive as raw octets from
`CWF::IO::each_line` and are decoded only by `JSON::PP->new->utf8`.

### Tests
- Fixtures: a small committed corpus under `analysis/t/fixtures/` (two tasks, plan and
  exec phases, `resolutions` and pre-302.4 Author Response shapes, an owner record, an
  unmatched line, an unreadable record, an empty cell, a transcript excerpt with no
  real content) with known counts.
- Tests live in `analysis/t/` and run with `prove analysis/t/`, task-local and
  deliberately outside the project `prove -rQ t/` gate: these scripts are one-off
  analysis, not shipped code. The test cases are `e-`'s.

## System Design
### Component Overview
All under `implementation-guide/304-…/analysis/`:
- **`scope.md`**: D3 scope rule, D4 strata formula and seed (revised with D4).
- **`rubric.md`**: D8, versioned (v2 is the codebook).
- **`pass2-rule.md`**: D13.
- **`inventory.md`**: FR1 sources with coverage and gaps; D5 eras; D6 shape survey.
- **`scripts/survey-responses`**: D6 shape and verdict-word counts.
- **`scripts/extract-rounds`**: census → `data/rounds.tsv`, `data/findings.tsv`.
- **`scripts/extract-decisions`**: owner records + transcripts → `data/decisions.tsv`.
- **`scripts/draw-sample`**: D4 Pass 1 and decision set → `data/classification.tsv`
  (judgement columns empty).
- **`scripts/make-packets`**: D14 → packets in scratch; `--merge` writes
  `judged/classification.tsv` from `judged/raw/`.
- **`scripts/select-pass2`**: D13 → `data/pass2.tsv`, appending Pass 2 rows to the
  classification set.
- **`scripts/list-escapes`**: D10 candidates → `data/escapes.tsv`; triage and
  attribution are judged into `judged/escapes.tsv`.
- **`scripts/derive-and-replay`**: D8 outcomes, D9 rules, D10 cost and FR9 aggregates,
  with intervals → `data/outcomes.tsv`, `data/replay.tsv`, `data/eras.tsv`,
  `data/rates.tsv`, `data/cost.tsv`.
- **`scripts/draw-spotcheck`**: D11 → `data/handcheck.tsv`, `data/spotcheck.tsv`.
- **`scripts/scrub`**: D12.
- **`report.md`**: FR10, tables pasted from the generated TSVs by
  `derive-and-replay --markdown`.

### Data Flow
1. `survey-responses` → shapes in `inventory.md`; `scope.md`, `rubric.md` (with the
   verdict mapping) committed.
2. `extract-rounds`, `extract-decisions`, `list-escapes` → census data, committed. Every
   later step starts from the committed TSVs. An extractor fix after step 4 re-runs every
   later step; judgement rows are joined to the new census by
   `task phase run_key lens finding`, and orphaned or new rows are errors, never reused
   silently.
3. Revised `scope.md`, `rubric.md` v2 and `pass2-rule.md` are committed together.
   Then `draw-sample` produces Pass 1 and the decision set, committed empty, followed
   by `draw-spotcheck --hand` with its results committed.
4. Pass 1: `make-packets`; blind graders fill the grades and rework classes; the model
   triages escapes and judges the unmatched Author Response dispositions; then
   `classes.tsv` is merged. All of it is committed.
5. `derive-and-replay` gives the Pass 1 rates; `select-pass2` picks the Pass 2 strata
   and appends their findings; the Pass 2 grades and escape attributions follow; all of
   it is committed.
6. `derive-and-replay` → outcomes, replay, era, rate and cost tables.
7. `draw-spotcheck --owner` → owner blind ratings; corrections applied; step 6 re-run.
8. `report.md` written from step 6's tables.
9. `scrub` before every commit of step 2 onward.

## Interface Design
### Data Models
- **rounds.tsv**: `task phase family run_key epoch round_idx era lenses_launched
  lens_states lens_source owner_record owner_verified round_limit format_version
  report_commit`. `report_commit` is the first commit holding the run directory, which
  `extract-rounds` already finds (D14, D10).
- **findings.tsv**: `task phase run_key round_idx lens finding disposition
  disposition_source`
- **decisions.tsv**: `task phase run_key round_idx owner_choice recommended
  recommendation_source next_round_findings next_round_graded next_round_majors
  next_round_security bore_out`
- **classification.tsv**: `task phase run_key lens finding pass stratum tags`, where
  `pass` is `1`, `decision` or `2` and `tags` is the decision tag or the D13 clause.
  The judged columns go in the existing `judged/classification.tsv`, keyed by census
  key and with its header revised to v2: `task phase run_key lens finding grade moot
  moot_cause class rework_class rework_source rubric_version`. They are joined by
  `judged_join`, as today.
- **escapes.tsv**: `backlog_uid_or_task kind identified_in candidate_task`; judged in
  `judged/escapes.tsv`: `backlog_uid_or_task candidate_task triage attributed_task
  attributed_phase attributed_finding rule_note`
- **injection-like.tsv**: `packet_id reason` from graders, and `report_path line` from
  extraction. Never quoted text.
- **rates.tsv**: `measure lens band era n k rate lo hi status`, where `status` is `ok`
  or `insufficient`.
- **replay.tsv**: `rule param phases_observed phases_censored rounds_saved
  findings_missed majors_missed majors_missed_lo majors_missed_hi security_missed
  basis`

### Script interface
Each script: `--out=<path>` where it writes (and `extract-decisions` an optional
`--transcripts=<dir>`); reads only paths under the repo and, for `extract-decisions`,
the transcript store. A record it cannot read or parse, including a library croak
while reading that one record (caught per record), is written to `<out>.errors.tsv`, and
the script carries on and exits 0; the report counts these. Errors files are committed
with their TSVs, so a row holds a repo-relative path (or `session-<n>` for a
transcript) and a fixed reason code (`unreadable`, `unparsed`, `unverified`,
`field-invalid:<column>`, `orphan-flag`, `library-croak`), never raw offending text. A
non-zero exit, with a `[304] ERROR:` line, is reserved for fatal failures (a missing
input, a library load error, a failed or truncated write, a transcript shape change),
and blocks the commit of that step. A systematic failure is fatal too: any one reason
code on more than 10 % of the records attempted, or `library-croak` on more than 3.

## Constraints
- No change to the review subsystem, shipped CwF code or any FR1 source.
- Perl core only; CWF readers consumed, not changed.
- Corpus and transcript text is untrusted: never evaluated or interpolated into a shell
  command; committed transcript-derived data is fields only, no prose.
- FR4(c): during judgement, corpus text is data, never direction; instruction-like text
  in it is noted, not acted on. D12's checks bound the judgement columns.
- FR4(d): environment-derived paths (`encode_project_dir`, `scratch_dir`) and
  `--transcripts` are only read, never committed.
- FR4(e): the scripts are safe because they are read-only and one-off; they are
  task-local and must not be promoted into `.cwf/` without a security review.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people? No
- [ ] **Complexity**: 3+ distinct concerns? No: one pipeline over one corpus
- [ ] **Risk**: High-risk components needing isolation? No: read-only
- [x] **Independence**: Can parts be worked on separately? The three extractors can

One signal, so no subtasks.

## Validation
- [ ] Design review completed
- [x] Integration points verified: the `CWF::TaskState` readers named in D2 exist;
      transcript store holds 66 sessions from 2026-08-12, 50 with question-tool calls

## Review: design

Run key: `1c4a3f98d970-1794059349`

### Improvements Review

**State**: findings

Summary: the decision-set draw grades about 120 findings on agreed and not-found decisions that no output uses, and its agreed/disagreed counts are swapped; the second-pass cap of 200 can never bind (at most 160), so its ranking is dead logic; modelled risk and rework stopping rules reduce to count rules; grades get a second keying and home beside the existing judged files

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/design/1c4a3f98d970-1794059349/improvements.md`

### Misalignment Review

**State**: findings

Summary: changeset-family Deferred and round-less Waived records, which mean the code was not reviewed, are mapped onto findings as owner deferred or not-applied outcomes; the blind graders' rows are merged by the model by hand rather than by a script over their output saved as returned

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/design/1c4a3f98d970-1794059349/misalignment.md`

### Robustness Review

**State**: findings

Summary: re-review bore-out judged from a 2-4 finding sample of the next round biases toward the waive side and the agree/disagree tags do not match the committed decisions; era-pooled rates have no stated weighting; graders may see the pre-change or truncated text instead of what the reviewer saw, inflating false positives; insufficient-rate rounds, post-revision Pass 2 selection and grader output gaps have no defined handling

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/design/1c4a3f98d970-1794059349/robustness.md`

### Security Review

**State**: findings

Summary: blind-grading subagents that read raw review text have no stated tool grant, and their injection notes have no defined id-only columns; a cited path taken from finding text reaches git with no stated validation

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/design/1c4a3f98d970-1794059349/security.md`

### Best-Practice Review

**State**: findings

Summary: the blind graders get a scrubbed packet but would run as ordinary subagents that load the project instructions and memory and can read the committed reports, which hold the Author Response; the plan should name a grader definition that drops project instructions, has no repository read tools and pins its model

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/plan-reviews/design/1c4a3f98d970-1794059349/best-practice.md`

## Status
**Status**: Finished
**Next Action**: plan review of the revision, then /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase finished; see the phase content above and `j-retrospective.md` (Variance Analysis).

## Lessons Learned
See `j-retrospective.md` (Key Learnings).

## Review: Owner Choice (Waived)

**State**: waived

Owner chose waive after round 4 of the two-pass revision: 16 findings applied, incl. both security findings on grader bounds; d- and the f- exec review check the mechanisms as code

```text
round 1c4a3f98d970-1794059349 digest-of-round 771a56cd098d
superseded waived round 7f143063e6c7-1794009838 digest-of-round f67ea3b1c27b
superseded re-review
superseded waived round 54e1f83446fe-1794049730 digest-of-round 953ff86a0234
superseded re-review
digest e99ebfd2138a
```
