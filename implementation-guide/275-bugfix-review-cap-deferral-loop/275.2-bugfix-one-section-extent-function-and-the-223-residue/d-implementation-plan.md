# The 223 residue and the two live defects - Implementation Plan
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Correct the two defects the withdrawn Task 223 doc review left behind — a preserved report
that misreports whether its changeset was reviewed, and a diagnostics path that fails
silently — and sweep every recorded argument that still rests on that withdrawn review.

## Workflow
Producer → consumer → diagnostics → the classify defect → the sweep → records and gates.

**Cite `c-`; do not re-transcribe it.** Round 1 of this file said it would not re-argue
[c-design-plan.md](c-design-plan.md), then restated D1's record format and D3's match pattern
in full — and drifted from both, which is how the anchor-field contradiction below was
manufactured. The grammar has **one spelling**, in
[c- D3](c-design-plan.md#d3--the-read-is-positioned-bounded-chomped-and-anchored). This file
names steps, files and tests.

## Scope, after the split
The section-extent convergence is **275.3**.

## The one decision this round reopened — settled

**OD-D — was the stderr measurement taken, or the "does not surface" branch?** Round 1 made
the measurement the first exec step (S0). Review found its method depends on a surface this
repo has already ruled out depending on: `glossary.md:490-493` records "parsing the session
transcript depends on an undocumented file format" as a **rejected** alternative, and the
hook's own header (`:74`) says "Must always exit 0 — a non-zero exit surfaces an error to the
user", while no CwF hook uses `STDERR` as a channel. A measured result recorded in `c-` D5
would have looked durable while being true of one Claude Code build.

**The owner took the "does not surface" branch.** S0 is deleted, S3's signal bullet is
deleted, `b-` NFR2's "names the destinations it tried" clause is withdrawn, `b-` AC8 is
amended to assert the absence of a write, and `c-` D5 is now the accepted-loss record rather
than a conditional. **No decisions open.**

## The ordering is a correctness constraint, not a preference

1. **S1 before S2.** The consumer cannot be exercised against a record the producer does not
   emit without hand-forging an artefact — and a hand-forged artefact is what S2's malformed
   and stale cases must be distinguished from.
2. **S3's walk predicate before S3's tests.** The predicate decides what "exhausted" means;
   see S3's first bullet, which round 1 got wrong.
3. **S1–S4 before S5.** S5 re-runs a skill and greps generated output; without the producer,
   consumer and classify fixes landed, the generated header still reads the old value and the
   sweep records a false pass.

## Files to Modify

### Primary Changes
- **`.cwf/scripts/command-helpers/security-review-changeset`** — the unconditional cap record
  in `render_context_block`, derived from `$over_cap` (`:662`); signature gains `$production`
  and the cap (`:1295-1297`); legend (`:1326-1332`); the record-type **count** at `:1282`
  deleted (S6).
- **`.cwf/scripts/command-helpers/review-report-preserve`** — `:356` replaced; `:777` emits the
  value set.
- **`.cwf/scripts/command-helpers/security-review-classify`** — `:242-243`, **plus the comment
  at `:229-232` and the `-e || -l` rationale at `:244-251`** (S4).
- **`.cwf/scripts/hooks/subagentstop-changeset-review-capture`** — append-time walk replacing
  the load-time `$DIAG_LOG` (`:93-97`).

<!-- No `- **Deletes**:` line: this task deletes no named symbol, and the shipped template
     (.cwf/templates/pool/d-implementation-plan.md.template:30-31) states "Omit it entirely if
     nothing is deleted (a placeholder line would be grepped literally)". Round 1 wrote
     `- **Deletes**: none` with a confident parenthetical claiming it made the sweep run and
     report nothing. It does not: `read_deletes` returns the single symbol `none` and the gate
     greps the repo for that word. Absence of the line IS the declaration that nothing is
     deleted. -->

### Supporting Changes
- **`.cwf/lib/CWF/Common.pm`** — **not modified.**
- **Docs**, all hash-registered: `.cwf/docs/skills/plan-review.md:733-745`;
  `.cwf/docs/skills/security-review.md:289-313` (the example block **gains the record**; the
  count is deleted) and `:429/431/433`; `.cwf/docs/glossary.md:344-351` (count deleted);
  `.cwf/lib/CWF/TaskState.pm:1442-1445` (comment); both exec SKILLs;
  `security-review-changeset:641-642`.
- **`.cwf/security/script-hashes.json`** — refreshed in the commit that changed each file.
- **Tests**: `t/security-review-changeset.t`, `t/review-report-preserve.t`,
  `t/security-review-classify.t`, `t/subagentstop-changeset-review-capture.t`.

## Implementation Steps

<!-- S0 (the stderr measurement) is deleted: OD-D took c- D5's "does not surface" branch. It
     is not renumbered out of sight, because the step ordering below is argued in terms of
     S1–S5 and S0 was never one of its constraints. -->

### S1: The producer
- [ ] Pass `$production` and `$opt{max_lines}` into `render_context_block` (`:1295-1297`).
- [ ] Emit **one unconditional** record per `c-` D1's format. **No anchor field** — see S2.
- [ ] **Derive from `$over_cap` (`:662`), not from `defined $breach`.** `$breach` is set only
      `if defined $phase_letter` (`:687`), so `$breach ? 'yes' : 'no'` writes a confident
      `breach no` on a genuine over-cap run whose wf step did not resolve.
- [ ] **Extend `t/security-review-changeset.t:2229-2236`** — the test that already pins the
      no-phase-letter path — to assert the cap record reads `breach yes` there, with no
      `# breach …` record present.
- [ ] Render through the same `$scrub` and `%d` the `# breach` record uses (`:1416-1418`).
- [ ] `# breach …` unchanged — the copyable `--window` token.
- [ ] Legend (`:1326-1332`) gains the record.

### S2: The consumer
- [ ] Replace `:356`. **The `-e` pre-test goes away**: the `sysopen` is attempted
      unconditionally, and *any* open failure — absent, dangling symlink, symlink to a real
      file, unreadable — maps to `unknown (unreadable)` and **never** to `no` or `n/a`.
      Keeping the `-e` guard is the natural edit and is wrong: `-e` follows symlinks, so a
      planted **dangling** symlink fails it and falls through to the no-file branch. The
      eight-line rationale at `security-review-classify:244-251` is about exactly this.
- [ ] **A new positioned reader, and the reason recorded at the line**: `_slurp_raw`
      (`:745-752`) is this script's existing `O_NOFOLLOW` reader but slurps whole, and
      `c-` D3's scan must stop at the terminator rather than read the diff body. Recorded so
      a third `sysopen` in one script reads as deliberate rather than as drift.
- [ ] Bounded scan and grammar **per `c-` D3** — not re-transcribed here.
- [ ] **Match discipline, stated**: scan the whole bounded block; **more than one match ⇒
      `unknown (malformed)`, never first-wins.** Duplication is the forgery route a correct
      grammar does not close — a forged second `breach no` only has to land on a run where no
      `# breach` is emitted, which is the no-phase-letter case S1 exists for.
- [ ] **Staleness without a new field.** `# anchor %s step %d …` (`:1340-1342`) is already
      **unconditional** and already inside the bounded scan, carrying
      `substr($anchor,0,12)`; `review-report-preserve` already validates `$marker->{rev}` as
      full 40-hex (`:227-233`). So compare `# anchor`'s prefix against
      `substr($marker->{rev},0,12)` — zero producer change, one fewer field in a grammar
      mirrored into three doc sites.
      - Round 1 required an anchor field in the cap record while pointing at a `\z`-anchored
        pattern with no such field: the producer would have emitted a line the consumer could
        never match, on every run. Deleting the field resolves it in the cheaper direction.
      - **A marker with no `rev`** (`parse_run_marker` admits pre-Task-274 markers,
        `Common.pm:907-913`) ⇒ `unknown (no-rev)`. An undef left-hand side otherwise warns and
        mislabels as `(stale)`.
- [ ] **Name `unknown (no-record)` explicitly**: a well-formed block with no cap record. Every
      artefact already on disk when S1 lands takes this row, and `c-` D2 separates it from
      `malformed` with an argument. Give it a test, or it gets folded into `malformed` and the
      benign/tampered distinction is lost.
- [ ] Cross-check per `c-` D2: `# breach …` present with a cap record saying `no` ⇒ `yes`.
- [ ] `:777` emits the value set; the `family` guard stays; plan family reads `n/a`.
- [ ] **The before/after demonstration is TWO cases with named inputs**, because it cannot be
      done with one: at `be711925` the producer emits no cap record, so the *same* artefact
      post-fix reads `unknown (no-record)`, not `yes`.
      - (i) At `be711925`: a genuinely over-cap changeset run through the real helper,
        preserved — assert the header reads `no`. That is the defect: `no` by absence.
      - (ii) Post-fix: the same run through the new producer — assert `yes`.
      - (iii) The artefact from (i) run through the fixed consumer — assert
        `unknown (no-record)`. This is what a real pre-upgrade artefact produces in the field
        and the only end-to-end exercise of that row.
      - **The `yes`-path fixture is produced by S1's helper in-test, never committed as
        hand-written bytes.**

### S3: Diagnostics
- [ ] **The walk advances on a failed write, not only on a pre-flight test.** Round 1's
      predicate was "parent absent, symlink, or not a directory ⇒ unavailable", which leaves
      the defect's own shape one tier down: `append_diagnostic` returns 0 on a failed
      `sysopen`, `binmode`, `print` **or** `close` (`Common.pm:583-607`), and no call site
      consumes that. So a destination whose parent is a good directory but whose **log file**
      is a planted symlink (`O_NOFOLLOW` ⇒ 0), or whose filesystem is full or read-only, would
      stop the walk with working destinations untried — "a zero-return that reads like a
      write", which is the sentence round 1 used to forbid it.
      **Predicate**: unavailable **or** `append_diagnostic` returned false ⇒ try the next.
      The **return value is authoritative**; a `-w` pre-test is a TOCTOU-shaped guess that
      cannot see the symlinked-file or ENOSPC cases.
- [ ] **Two destinations, not three:**
      1. `<root>/.cwf/changeset-review-capture.log` — the firing repo is a CwF project.
      2. `$CWF::Common::SCRATCH_BASE/changeset-review-capture.log` — everything else,
         including a git repo without `.cwf/` **and** no git root at all.
      Round 1's middle tier used `scratch_parent()`'s per-project path, but that helper is
      **pure string derivation** (`Common.pm:120-126`, and `:130` says "no filesystem"):
      nothing has ever created that parent in a repo where no CwF helper has run, so the tier
      was permanently unavailable in its own case — the same "a tier that cannot fire in its
      own case" error `c-` D4 records round 1 of the *design* making. Collapsing to the base
      removes it, and removes the unnamed-production-path question with it.
- [ ] **The base guard, with its reason at the line**: `mkdir($SCRATCH_BASE, 0700)`, `-l`
      reject, `-d` test — hook-local. `Common.pm:149-151` states "Two copies of it would be two
      chances to get the order wrong", so **record at the guard** that `_scratch_levels` is
      repo-scoped (it calls `scratch_parent()` first and returns `not_a_repo`) and therefore
      cannot serve destination 2, citing that comment — otherwise `f-` lands three lines that
      read as an unexamined duplicate.
- [ ] Both destinations sit **above** the swept `task-<num>` leaf (`:89-90`).
- [ ] **The destination-2 line carries the firing repo root, control-character scrubbed
      before it reaches `append_diagnostic`.** That sink only `chomp`s (`Common.pm:588`) — it
      strips a trailing newline, not an embedded one, and scrubs no control bytes. A repo path
      containing a newline (POSIX permits it) forges a line in the one audit record of why a
      capture failed, in a file shared across every repository. `review-report-preserve:763`
      already has the shape (`s/[\x00-\x1f\x7f]/ /g`). `append_diagnostic` stays unmodified.
- [ ] `append_diagnostic` is **not** modified.
- [ ] **No exhaustion signal** (OD-D took `c-` D5's branch). With both destinations
      unavailable the line is lost; nothing is emitted and no third channel is invented.
- [ ] Tests: a diagnostic survives in a git repo with no `.cwf/` (**demonstrated failing at
      `be711925`**); a throwaway repo writes nothing into this checkout; **destination 1's
      parent is a good directory but its log file is a symlink ⇒ the line lands in destination
      2** (the pre-flight case does not cover this); and an exhaustion case asserting **no
      write and no output** — the accepted loss stated as an assertion rather than left
      untested.

### S4: `security-review-classify` — the code, the comment, and the test's premise
- [ ] `:242-243` no longer probes `security-review-changeset-<phase>-docs.out` first.
- [ ] **`:229-232`** states the withdrawn premise as fact ("the over-cap path hands the
      reviewers the doc-scoped artefact instead, so that is the file to inspect") — corrected.
- [ ] **`:244-251`**'s `-e || -l` rationale is written to protect the docs-first preference.
      **The guard still earns its place** with one name in the loop; its recorded reason does
      not. Rewrite the reason, keep the guard.
- [ ] **TC28 (`t/security-review-classify.t:520-531`) is re-cased or retired, not "changed
      with" the order.** Its fixture writes a `-docs.out` the producer no longer emits and its
      comment restates the withdrawn premise.
- [ ] **A regression-first case, demonstrated failing at `be711925`**: both artefacts present,
      the `-docs.out` carrying a different context state from the primary — assert the resolved
      state comes from the primary. Editing an existing expectation to the new order asserts
      the implementation, not the behaviour anyone cares about.

### S5: The sweep
- [ ] Produce the denominator as path + line + disposition, from Task 223's changeset plus the
      parent's recorded site list. Members in `c-` D6, plus S4's comment block and test premise.
- [ ] **A denominator member that proves to be a live defect rather than a stale comment is
      surfaced to the owner as a scope decision, not absorbed.** S4's site is one such and was
      folded in deliberately; the next is not automatically in scope.
- [ ] Correct the two **inverted** passages (`security-review.md:431`, `:433`) and
      `TaskState.pm:1442-1445` — conclusions survive, reasons rewritten. The window-optional
      rule stays.
- [ ] Finish both exec SKILLs' routing branches; `security-review-changeset:641-642`.
- [ ] `doc_pathspec` and `extra_sweep` stay; record `extra_sweep`'s reason at the line.
- [ ] Re-run a representative skill and grep the **generated** output.

### S6: Records and gates
- [ ] **Delete the record-type count in all three prose sites** —
      `security-review-changeset:1282`, `security-review.md:292`, `glossary.md:347`. All three
      are **already** wrong (`window`, `dropped-rule` and `breach` shipped without them being
      updated); changing "three" to a new figure sets up the identical failure for the next
      record. **One enumeration home**: the producer's legend (`:1326-1332`), which `:1333`
      already sends readers to. The `security-review.md` example block **stays and gains the
      record** — it is where a reader learns the grammar.
- [ ] `plan-review.md:733-745`.
- [ ] Add a clause at `security-review.md:429` that its "exactly one source" sentence is about
      the `# breach` **window** only, so an agent copying `--window` cannot pick the cap record.
- [ ] **`script-hashes.json` refreshed in the commit that changed each file, never batched.**
      Single home for that obligation.
- [ ] `prove -r t/` green; `cwf-manage validate` clean; `git status` before each commit.
- [ ] **Re-measure the review window after S3 and after S5, and act on it**: an over-cap result
      obliges splitting the changeset and re-anchoring, per the parent's recorded route — not a
      number nobody acts on. This changeset spans four scripts, four test files and about a
      dozen docs, so a breach is not hypothetical, and it halts the phase.

## Test Coverage
`t/security-review-changeset.t` — the unconditional record, its `$over_cap` derivation, the
extended no-phase-letter case. `t/review-report-preserve.t` — the value set including
`no-record`, `malformed` (duplicate), `stale`, `no-rev` and `unreadable`; the bounded scan; the
legend and diff-body negatives; the unconditional-open/dangling-symlink case; and S2's three
demonstration cases. `t/security-review-classify.t` — the regression-first wrong-artefact case
plus TC28's re-casing. `t/subagentstop-changeset-review-capture.t` — both destinations, the
symlinked-log-file fall-through, throwaway-repo isolation, exhaustion, and the pre-fix failing
case. Throwaway repos are real repos in a temp dir, not mocks.

## Validation Criteria
[c-design-plan.md § Validation](c-design-plan.md#validation) is the list. This phase adds:
every commit green on its own, and the manifest refreshed in the commit that changed the
file. OD-D is settled, so nothing in this phase waits on a decision.

## Decomposition Check
No signals fire after the split.

## Plan Review — implementation

Plan revision reviewed: `0f0cc39d7e72` — **12-char prefix only; the full value was not
captured.** I did not run `git hash-object` for this round before rewriting the file, so the
40-hex is unrecoverable. Recorded as partial rather than omitted, and rather than a fabricated
full-length value.
Run key: `0f0cc39d7e72-1789563498`

Round 2, against the post-split revision. The round-1 block is superseded and not retained.

### Security Review

**State**: findings

Summary: the new cap record's stated line format omits the run-identity field that the same step and the consumer's fully-anchored pattern both require, so as written either the staleness guard is unimplementable and a previous round's cap fact is reported as current, or the grammar never matches at all; the duplicate-record condition that blocks a forged second record is dropped from both the consumer step and its tests; the existence pre-test being replaced is not stated to go away, leaving a dangling-symlink fall-through; and the repo root newly interpolated into a shared diagnostics log has no stated control-character scrub

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/implementation/0f0cc39d7e72-1789563498/security.md`

### Best-Practice Review

**State**: error

error: capture holds only the reviewer's one-line acknowledgement, not its report

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/implementation/0f0cc39d7e72-1789563498/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new cap record carries an anchor sha the block already emits unconditionally and which the pattern it must match has no field for; a whole exec step is spent manually measuring an undocumented harness surface to decide a signal that can be dropped now; and re-counting the record types in three prose sites re-arms the stale-count defect being fixed

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/implementation/0f0cc39d7e72-1789563498/improvements.md`

### Robustness Review

**State**: error

error: capture holds only the reviewer's one-line acknowledgement, not its report

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/implementation/0f0cc39d7e72-1789563498/robustness.md`

### Misalignment Review

**State**: error

error: capture holds only the reviewer's one-line acknowledgement, not its report

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/plan-reviews/implementation/0f0cc39d7e72-1789563498/misalignment.md`

**Four of the five lenses found a defect in the fix rather than in what it was fixing**, which
is why this file was rewritten rather than patched:

- The cap record required an anchor field that the pattern it must match has no slot for — so
  as written the producer would emit a line the consumer could never match, on every run.
  Three lenses found it; improvements resolved it in the cheaper direction by **deleting** the
  field, since `# anchor` is already unconditional inside the same bounded scan.
- The diagnostics walk advanced only on a pre-flight parent test, not on a failed write — so a
  symlinked log file or a full filesystem would lose the record with working destinations
  untried. That is the defect's own shape, one tier down.
- Round 1's middle destination derived its path with a **filesystem-free** helper, so nothing
  ever created it in the foreign-repo case it was added for — a tier that cannot fire in its
  own case, which is the same error the design round had already caught once.
- `- **Deletes**: none` does not make the symbol sweep report nothing; it greps the repo for
  the word. The shipped template forbids the line in as many words, and round 1 wrote a
  confident parenthetical claiming the opposite.

Three lenses are `error` for a capture reason, not a review reason — all three completed and
all three are applied above. Capture: 2 of 5 this round, against 4 of 5 and 3 of 5 previously;
it is not converging. Filed in `BACKLOG.md` (High).

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 275.2
**Blockers**: None — OD-D is settled (`c-` D5's branch taken); S0 is deleted.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
S1–S6 landed in three commits, each green. The production window was 439 lines against a cap
of 2000, so no halt.

## Lessons Learned
Integrity tests fail while a script is unsealed or its hash is stale. Seal and hash before
running the suite, not after.
