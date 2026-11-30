# find repeated helper sequences in cwf skills - Implementation Plan
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Review Anchor**: c2723b8f32792418d9261a2d0e62f12f8131024c
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Build and run the scratch pipeline that `c-design-plan.md` designs, and write its results
into `f-implementation-exec.md`. Nothing outside this task's phase files is changed.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends this task's analysis time (Efficient), and buys a ranked,
  evidence-backed candidate list (Useful) whose counts can be traced and re-run
  (Correct). It ships no code, so it adds no maintenance.
- **Expected size**: 0
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- This task's `f-implementation-exec.md`: the method record, the counts and the result
  tables (b- AC1–AC6).
- This task's `g-testing-exec.md`: the test results (e-).

### Supporting Changes (scratch only, never committed)
All of these live in the task leaf that `CWF::Common::scratch_dir(315)` returns. Each
is deleted once, at the point given:
- **End of f-** (c- D8 lifetime; the extracts only): `extract.tsv`, `store.tsv` (if
  Step 3b ran), `extract-counts.txt`, `runs.tsv`, `report.txt`, and the fixture's
  generated outputs.
- **End of g-**: any extract g- regenerates by a bounded re-run (e-).
- **After the scan of the squash commit's message** (j-, the last commit): the scripts
  (`extract.pl`, `analyse.pl`, `deny-scan.pl`), `deny-list.txt`,
  `names.tsv`, `reference.tsv`, and the fixture with its expected outputs. None but
  the deny-list holds private data, and keeping them lets g- test exactly what f-
  validated.
- The fixture holds hand-written synthetic transcripts and no session data.
- **Records before commits**: each deletion's record is written into its phase file
  before that phase's pre-commit scan and commit. The deletion itself follows the
  commit, so the deny-list is still present for the scan that covers its own record.

## Implementation Steps
### Step 0: Preflight
- [ ] **Baseline**: `200d4d3549c9be8ced097769ee4012ef2f99f1ad`, the Baseline Commit
      that a- records. It is the parent of the task's first commit. Steps 1, 5 and 8
      use it.
- [ ] **Memory store**: ask the owner whether to grant read-only access (c- D2).
      - "No": record "source unavailable"; no query is attempted.
      - No answer: stop and wait (`.claude/rules/cwf-owner-questions.md`). Silence is
        not a no.
      - "Yes": run Step 3b.
- [ ] The scratch checks are made by each script before it writes (c- Interface Design).
      There is no separate preflight check. A failed check exits 1; fix its cause, re-run
      on the fixture, and record it in f-.

### Step 1: Name sets (c- D4)
- [ ] From the baseline commit's tree, list:
      - the helpers under `.cwf/scripts/` and `.cwf/scripts/command-helpers/`;
      - the `cwf-*` skills under `.claude/skills/`;
      - the agents under `.claude/agents/`.
- [ ] For each helper that dispatches on a subcommand, read its dispatch at the baseline
      and record the words it compares its first argument against. Write
      `names.tsv`, and record in f- how many helpers have the subcommand form.

### Step 2: Fixture (written before the scripts)
- [ ] Hand-write a small synthetic main-session `.jsonl`, plus a subagent file, covering
      every case e- lists. Write the expected `extract.tsv` and the expected run
      sequences by hand.

### Step 3: extract.pl
- [ ] Build it on `ActiveHours` (`list_transcripts`, `cwd_confined`,
      `plain_abs_path`) and `CWF::IO` (`each_line`, `decode_text`).
- [ ] Add the shape check, the name sets, the quote-aware Bash tokeniser, error
      linking, mis-shaped marker rows and the counts file (c- D1, D4).
- [ ] Run it on the fixture until its output equals the expected `extract.tsv`.
- [ ] Just before the full run, take one upper cut-off timestamp and record it in f-.
      extract skips rows whose `ts` is later than it; the NFR1 lower date cut uses the
      same rule. Any re-run (after an exit-2 fix, or in g-) therefore reads the corpus
      f- counted, rebuildable from the committed record, and a half-written last line
      is always past the cut. Record the per-source row and session counts at the cut:
      a re-run that finds fewer (a transcript since removed) reports the shortfall as a
      mismatch, never a skip.
- [ ] Run it on the full corpus in the background (about 6 minutes). Record the counts
      in f-.
- [ ] **Stops**:
      - Exit 2: fix the shape rule, re-run on the fixture and then on the corpus, and
        record it in f-.
      - If extract would overrun the f- budget (b- NFR1), cut the corpus by session
        date and record the cut for AC1.

### Step 3b: Memory store (only if the owner granted access)
- [ ] Show the owner the exact read-only query (c- D2), and run it only after their
      approval.
- [ ] Filter the output to the D8 fields. Count the excluded rows, and drop sessions
      whose ids match local transcripts, counting them.
- [ ] Keep the remaining rows in their own `store.tsv`. `analyse` reads it alongside
      `extract.tsv` on every f- run, so a re-run of extract loses none and the query is
      never repeated. Record the per-source counts for AC1. `store.tsv` is an extract
      and goes at the end of f- (c- D8), so g- checks the local-source counts only and
      takes the store counts from f-'s record.

### Step 4: analyse.pl, pass 1
- [ ] Segment runs (c- D3):
      - `entry_uuid` de-duplication;
      - start merging;
      - owner-prompt ends;
      - compaction ends;
      - the zero-call guard.
- [ ] Mine (c- D5): the projection with `cwf:other` breaks, exact n-grams of length 2–8,
      near matches at distance 1, minimum support, the maximal rule, turns and calls,
      baselines, and cross-skill pooling.
- [ ] Rank (c- D6): non-overlapping occurrences, the rate, a threshold of 1.0, and
      overlap marks.
- [ ] Run it on the fixture until it matches the expected sequences. Then run it on
      `extract.tsv` and write `report.txt`.
- [ ] **Stop**: if the zero-call guard halts mining, fix the D3 boundary rule, re-run on
      the fixture and then on the corpus, and record the share and the fix in f-.
- [ ] **No top candidate**: if nothing reaches the threshold, skip Steps 5 and 6. f-
      records "no controller recommended", with the best rates below the threshold,
      and no caller audit runs.

### Step 5: Analyst work (c- D7)
- [ ] For each top candidate:
      - write the prescribed order for its skills into `reference.tsv`, from the
        current SKILL.md and the docs it defers to;
      - name the glue between its helpers, and mark each item deterministic or
        judgement;
      - find the change date from the checkpoints branch, or from the squash commit,
        with that caveat.
- [ ] For each merge candidate, run a `git grep` caller audit over every
      `dead-code-audit.md` caller category. Record whether the helper is on the
      advertised surface.

### Step 6: analyse.pl, pass 2
- [ ] Re-run it with `reference.tsv`, for the adherence and currency splits.

### Step 7: Write f-
- [ ] Record in f-:
      - the method (b- AC6) and the baseline sha;
      - the corpus and its counts (AC1);
      - the per-skill sequences and baselines (AC2);
      - the ranked candidates (AC3);
      - the glue, adherence and currency (AC4);
      - the leak-control record (AC5): deny-list size, path-only count, read-failure
        counts, and any accepted hits by file, line and class.
- [ ] Copy only numbers and allowlisted identities into f-, never text from
      `report.txt` outside that vocabulary.

### Step 8: deny-scan (c- D8)
- [ ] Build `deny-list.txt` from every transcript's `cwd` values, applying the
      path-only rule and adding the tool-name entries. Record its size, its path-only
      count and its read-failure counts.
- [ ] Scan once over the task's commits since the baseline (`200d4d35…`, Step 0).
- [ ] **Before every later commit of this task**: scan the staged diff and the commit
      message. These commits are the f- checkpoint after its review round, g-, j-, and
      the j- squash commit, whose message is the one that lands on main. Record each result
      in the phase it gates. Any hit outside the owner-accepted classes blocks that
      commit.

### Step 9: Commit
- [ ] Commit the f- checkpoint after the f- review round and the Step 8 pre-commit
      scan.

### Step 10: Clean-up
- [ ] For each deletion point under Supporting Changes, write the record into the
      phase file before its scan and commit. Delete the files after that commit.
- [ ] The last deletion follows the scan of the squash commit's message. Its record is
      already in j-, written before the squash.

## Code Changes
None to the repository. The scripts are scratch-only (b- NFR3), so there is no before
and after to show. Their behaviour is specified in c- D1–D8, and their tests are in e-.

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

## Review: implementation

Run key: `5a40e9afcbb9-1795968212`

### Security Review

**State**: no findings

Summary: the leak scan now also covers the final squash commit's message with the private-name list kept until then, memory-store rows stay in the private scratch directory and are deleted with the other extracts, and nothing is added to the repository

### Best-Practice Review

**State**: findings

Summary: the memory-store rows file is deleted at the end of exec although the plan says every later analysis run reads it, so a testing-phase re-run cannot reproduce exec's counts when store access was granted

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/implementation/5a40e9afcbb9-1795968212/best-practice.md`

### Improvements Review

**State**: findings

Summary: the plan freezes the transcript corpus with a scratch-only table of per-file byte lengths beside an existing date cut; a single recorded cut-off timestamp on rows already shape-checked does the same job, survives into the committed record, and avoids counting a half-written last line as malformed

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/implementation/5a40e9afcbb9-1795968212/improvements.md`

### Robustness Review

**State**: findings

Summary: the fixed-corpus bound does not say what happens to a log line cut by the byte limit or to a bounded file that has since gone, and the memory-store rows are deleted after the exec phase, so the testing-phase re-run still cannot match the exec counts

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/plan-reviews/implementation/5a40e9afcbb9-1795968212/robustness.md`

### Misalignment Review

**State**: no findings

Summary: the byte-bounded corpus re-read fits the existing line reader's early-stop callback, the separate memory-store row file and the moved deletion points duplicate no existing helper, and scratch use stays in the shared per-task directory routine

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps 0–10 executed; 5 and 6 skipped by their own branch. See f- § "Step Results".

## Lessons Learned
Plan the leak control as two checks from the start: an observed-value deny-list and a fixed prefix search.
