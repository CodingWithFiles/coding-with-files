# Document fork prompt-cache measurements - Retrospective
**Task**: 250 (chore)

## Task Reference
- **Task ID**: internal-250
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/250-document-fork-prompt-cache-measurements
- **Baseline Commit**: 3d7e403
- **Template Version**: 2.2

## Summary

Recorded the measured prompt-cache behaviour of forked subagents in CwF's shipped docs,
so "why aren't the reviewers forks of one parent?" has a dated, sourced answer instead of
a projection. Folded in a stale cache-TTL correction by owner decision, and retired the
backlog item that filed it.

Delivered: `.cwf/docs/fork-prompt-cache.md` (297 lines, hash-registered), cross-references
from `plan-review.md` and `security-review.md`, the TTL correction at five sites, one
backlog item retired and one filed, and a correction to a latent bug in a neighbouring
backlog item.

## Variance Analysis

| Dimension | Planned | Actual | Variance |
|---|---|---|---|
| Effort | <1 day | <1 day | On estimate |
| Complexity | Low | Low mechanically, **high in adjudication** | The writing was easy; deciding what was true was not |
| Deliverables | 1 record + 1 cross-reference | 1 record + 2 cross-references + 5-site correction + manifest registration | Widened twice, both by explicit owner decision |
| TTL sites | 4 (per the backlog item) | **5** | The filed enumeration was short by one |
| Commits | — | 8 | 4 plan/fold, 4 exec/decision |
| Headline figure | ≈1.5% | **≈17.5%** first-request, ≈6.8% whole-run | The planned figure did not survive re-derivation |
| Reviewer findings | — | 10 (impl) + 8 (testing) acted on | Every reviewer returned findings in both MAPs |

### The figure that changed three times

`a-task-plan.md` recorded fact 5 as "≈1.5%". That number never reproduced:

1. **Plan phase** found it unreconstructible from the nine-fork table, which gives ≈21.2%.
   The plan responded correctly — it forbade any unsourced percentage from shipping and
   wrote an acceptance rule for exec.
2. **Exec** confirmed ≈21.2% but could not derive a whole-run figure, and said so.
3. **Testing** — via a reviewer finding — showed ≈21.2% was measured against a baseline
   crediting today's reviewers with *zero* sibling sharing, which this same record
   measures as false. Against a realistic baseline it is **≈17.5%**. The error ran in the
   direction that flattered forking, which `a-task-plan.md` had explicitly barred.
4. Chasing a separate reviewer complaint surfaced Task 240's recorded whole-run
   denominator, giving **≈6.8%** with arithmetic.

Four passes to get one number right, and each pass was triggered by a gate rather than by
someone re-reading. That is the process working, but it is also four passes.

## What Went Well

- **The plan's acceptance rule did its job.** Writing "no unsourced percentage ships, and
  if exec cannot re-derive the figure it says so" at plan time meant exec had a decision
  already made when the re-derivation failed. Without it, the pressure at that moment is
  to ship the number anyway.
- **Capturing the source data into a committed file before exec (Step 0).** The nine-fork
  table lived only in session context. Committing it first meant a fresh exec session
  could verify rather than trust — and it did verify, matching all nine values in the
  transcripts.
- **Both reviewer MAPs found real defects, not noise.** 5 reviewers on the changeset, 2 on
  testing; every one returned findings, and 18 were acted on. Two changed conclusions
  (the baseline, the `useExactTools` scope) rather than polish.
- **Verification before action.** Every reviewer claim was checked against disk before
  acting: the fifth TTL site, the deferral targets, the Perl precedence bug (executed, not
  reasoned about), the agent tool grants. One reviewer statement was wrong on a detail
  (attributing a disposition to the owner that was mine) and was not repeated.
- **The failing test was surfaced, not smoothed.** `prove -r t/` is red. `chmod 444` would
  have cleared it by raising permissions to satisfy a test — the exact inversion the
  security posture exists to prevent.

## What Could Be Improved

- **I filed a duplicate backlog item.** The TC-8 floor/ceiling contradiction was already
  filed in Task 245, with better analysis than mine. The check that would have caught it
  is one grep, before `backlog-manager add`, not after.
- **I reached for raw transcripts instead of CwF's own records.** The whole-run
  denominator I declared unobtainable was sitting in Task 240's backlog entry the whole
  time, along with the `1.25×` multiplier reasoning I had asserted unsourced. Found only
  because a reviewer pushed. Searching the repo's own history is cheaper than parsing
  JSONL *and* produces a citation.
- **I reasoned from a filename.** D1 originally placed the record in `.cwf/docs/reference/`
  by pattern-matching the shape of a helper doc. Later I argued the manifest tracks
  "scripts" because of its name. Both are the same error, and the second came after a
  memory entry telling me not to classify by filename.
- **Step 5's verification greps were scoped to what I expected to find.** The TTL grep
  covered `.cwf/` and so could not catch a corpus site. The duplication grep covered
  `19,529` and so could not catch `4,737`, which is the number that actually got
  duplicated. A test enumerating specific literals only tests the literals someone
  thought of.
- **The record needed four passes on its headline number.** Each pass was caught by a
  gate, which is good, but the first draft asserted a figure whose denominator nobody had
  written down.

## Key Learnings

### Process Learnings

- **Grep the backlog before filing.** Duplicate items cost review attention and split the
  history of a single problem across two entries.
- **Check the project's own records before reaching for raw data.** For anything CwF has
  measured before, `BACKLOG.md` and prior `f-`/`g-` exec files are both cheaper and
  citable. Raw transcripts are the fallback, not the first move.
- **State the denominator with every ratio, always.** Task 240 hit this, corrected itself,
  and published against both denominators. This task hit it anyway — twice. The record now
  carries the rule explicitly so the next reader inherits it.
- **A verification grep is only as good as its literal set.** When testing "is this stated
  once", enumerate what *could* have been duplicated, not what you remember writing.

### Technical Learnings

- **`script-hashes.json` tracks files carrying authority over behaviour, not scripts.**
  Owner ruling: a doc that is part of instructions is in effect a script. 111 entries,
  ~24 of them prose. `sandboxing.md` is the worked negative — describes a feature, binds
  nothing, untracked. The filename is a misnomer; renaming it would break installed
  projects, so the fix is documenting the criterion.
- **Records sharing a `requestId` are one request logged twice.** Any naive sum over
  transcript usage records roughly doubles every figure. Now in the shipped record's
  Method section.
- **Fork sharing is a fixed head, and the mechanism predicts it.** The cacheable prefix is
  ordered tool definitions → system prompt → conversation, and matching stops at the first
  differing token. A fork's system prompt diverges, so sharing is fixed-size, indifferent
  to launch stagger and fan-out width, and falls as a fraction as context grows. The
  measurement supplies the size (19,529), not the shape.
- **`file_perms & ~$recorded == 0` is a precedence trap.** `==` binds tighter than `&`, so
  it collapses to `perms & 0` — constant regardless of mode. Perl warns; `-MO=Deparse`
  confirms. It was in a backlog item as the recommended fix.
- **Path-shaped task citations break in installed projects.** `implementation-guide/` is
  the *consumer's* task tree. Shipped docs cite "Task N"; only this task's drafts had
  path-shaped citations, and both were corrected.

## Recommendations

1. **Before `backlog-manager add`, grep `BACKLOG.md`.** Cheapest possible check for the
   most annoying possible waste.
2. **Adopt "state both denominators" as a convention**, not a per-task rediscovery. Task
   240 and Task 250 both learned it independently; a third task will too.
3. **Document the registration criterion** and consider `cwf-manage register` (filed).
   While registration is a hand-edit with no documented criterion, unregistered is the
   default outcome rather than a decision — which is exactly how this task's record
   shipped unprotected until a reviewer caught it.
4. **Resolve the TC-8 floor/ceiling contradiction** (filed in Task 245, still red). The
   suite has a permanently failing test, which erodes the signal every future task reads.

## Follow-Up Items

- **Filed**: "Document which files script-hashes.json tracks, and add a register path"
  (chore, Medium).
- **Corrected in place**: the Perl precedence bug in the Task 245 TC-8 entry's recommended
  fix.
- **Retired**: "Drop the stale vendor-stated-and-unverified cache-TTL label in
  session-hygiene.md" → `CHANGELOG.md`.
- **Open and unresolved**: `prove -r t/` red on TC-8 (Task 245 item). Not caused by this
  task; not fixed by it.
- **Named but not actioned**: the corpus's cache-*write* multiplier still says "up to 2×"
  where the record uses `1.25×`. Reconciling it is a second claim beyond D6's authorised
  scope; the divergence is disclosed in the shipped record.

## Status
**Status**: Finished
**Next Action**: Suggest merge to main (human decision)
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**
