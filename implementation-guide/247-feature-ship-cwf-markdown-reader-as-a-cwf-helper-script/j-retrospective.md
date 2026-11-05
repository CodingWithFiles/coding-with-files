# Ship cwf-markdown-reader as a CwF helper script - Retrospective
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-21

## Executive Summary
- **Duration**: 2 days (2026-08-20 → 2026-08-21), against a 1–2 day estimate. On estimate.
- **Scope**: Delivered as scoped, plus one addition the owner authorised mid-flight (a
  manual security review) and one adjacent fix taken on sight (permission drift on nine
  agent files). Nothing descoped.
- **Outcome**: The capability ships and works. **One acceptance criterion is not
  discharged**: AC7's independent code review, because the changeset breached the review
  size cap at both exec phases. That is the honest headline, and it is a process outcome
  rather than a technical one.

## Variance Analysis

### Time and Effort
Phase-level day estimates were never made — the plan estimated the task as a whole, which
for a 2-day task is the right granularity. Actual shape:

| Phase | Actual |
|---|---|
| a–e (plan through testing plan) | Day 1 |
| f, g (exec) | Day 2, the bulk |
| Manual security review (unplanned) | Day 2 |
| h–j | Day 2 |

**Variance: none against the estimate, which is the least interesting fact here.** The
estimate was accurate about elapsed time and silent about the thing that actually went
wrong. A 1–2 day estimate and a 1475-production-line changeset are not in tension in any
model the planning phase applies, so nothing flagged.

### Scope Changes
- **Addition — manual line-by-line security review** (owner-directed). The changeset
  breached the cap at both exec phases, so the vendored script reached no reviewer; only
  its audit record did. Found two defects. Rationale: a vendoring event shipping wholly
  unreviewed is not acceptable, and something was better than nothing.
- **Addition — `use strict`/`use warnings` preamble rule** in `PerlConventions.pm`. Small,
  in-theme (the vendored file had to satisfy conventions; the convention was not machine-
  checked), covered by a new test case.
- **Addition — permission drift fix** on nine `.claude/agents/*.md` files at `0400`
  against a recorded `0444` floor. Pre-existing, unrelated, taken on sight per standing
  guidance. Restored by hand, **not** via `fix-security` — that helper computes
  `actual & recorded` and cannot raise a bit.
- **Removals**: none.
- **Impact**: the additions cost roughly half of day 2 and are the reason the task landed
  at the top of its estimate rather than the bottom. All three were worth it; the first
  found real defects and the third was a red test.

### Quality Metrics
- **Suite**: 87 files, 1389 tests, PASS. `t/cwf-markdown-reader.t` contributes 13 subtests,
  all fixtures built in-test.
- **Integrity**: `cwf-manage validate` OK.
- **Defects found during the task**: 5 in the shipped helper — 3 by the changeset reviewer
  at phase f (CRLF input silently dropping headings; a truncated trailing multibyte lost
  at exit 0; unchecked stdout writes) and 2 by the manual pass (invalid JSON escaping;
  lenient `@ARGV` decode). All 5 fixed. Plus 1 in the *pristine* copy that the fork
  corrects (fence length), and 1 pre-existing repo defect surfaced and filed rather than
  fixed (`CWF::MarkdownParser`).
- **Defects escaped**: unknown, and that is precisely the cost of AC7.

## What Went Well

- **The changeset reviewer earned its keep three times over on the docs half.** All three
  of its phase-f findings were the same class: content corruption or read failure arriving
  disguised as exit 1 "nothing matched" — the one status the shipped guidance tells callers
  to trust. It found them from the *documentation* diff, not the code, which is a stronger
  result than it sounds.
- **Claims were probed rather than argued.** The load-bearing `--title-pcre` disposition
  rests on "user-supplied patterns cannot execute code". Rather than reasoning about it,
  both `(?{ system(...) })` and the deferred `(??{ ... })` form were run: both refused at
  compile time, caught by the block `eval`, exit 2, and neither created its marker file.
  Same for `$!`-after-readline, run across every tracked `.md` in the repo (1.5 MB, zero
  false positives). Measurement is cheap at this scale and settles arguments permanently.
- **The record was corrected repeatedly rather than defended.** TC-2/3/4 passed against
  the pristine copy (the indent defect belongs to `CWF::MarkdownParser`, not the origin
  reader); TC-6 passed by accident; the plan's `require_order` was wrong and `permute` was
  right; "clamped" was the wrong verb for a restore. Each correction was cheaper than the
  wrong belief it replaced.
- **Fork-not-mirror was decided explicitly, in advance.** The plan named upstream
  divergence as a high-priority risk and the design spent a decision on it rather than
  leaving it implied. That is why the maintenance phase has a *non*-obligation to record
  instead of a sync process to build.
- **Two tests earned their place on first run.** TC-31a immediately found real drift
  (`--json` accepted but undocumented in POD), and TC-42's first draft was caught passing
  for the wrong reason (exit 2 came from the usage check, not the decode check) and fixed
  to assert the bytes.

## What Could Be Improved

- **The decomposition check answered the wrong question — and answered it correctly.**
  It returned 0 of 5 signals and "no decomposition", which was defensible against every
  signal it has. But the five universal signals are time, people, complexity, risk and
  independence, and **none of them is about whether the resulting changeset can pass the
  project's own review gate**. The gate exists, the cap is enforced, and its documented
  remedy is a smaller changeset — yet nothing upstream of exec asks whether the planned
  work will produce one. That is a gap, not a carve-out: `decomposition-guide.md` §"When
  NOT to Decompose" disclaims nothing of the sort. Filed as a backlog item.
- **The breach was reported at f and not acted on until after g.** The contract was
  followed exactly — deferral recorded, docs reviewed, `**State**: deferred` written — and
  then the same breach happened again at g and was recorded again. Recording a breach twice
  without changing anything between is following the letter of a contract whose whole point
  is to provoke a smaller changeset. The right moment to split was after the first
  deferral.
- **A misdiagnosis was one step from being accepted, twice.** Four clone-based test files
  failed with `Failed to clone file:///…`, which reads unmistakably as sandbox trouble. It
  was not: the helper sat above its recorded permission ceiling with a stale digest, so
  `validate` failed *inside every cloned install*. Both times the environmental
  explanation was available, plausible, and wrong. It is recorded in the phase record and
  the maintenance runbook because the next person will see the same output.
- **The manual security review is not a substitute and should not be read as one.** It was
  performed by the author of the code. It lacks exactly the independence the changeset
  reviewer would have brought — an author re-reading their own work shares the blind spots
  that put the defects there. It found two real defects, which is evidence it was worth
  doing, not evidence that it closed the gap.

## Key Learnings

### Technical Insights
- **The absence of something is a different detection problem from the presence of it.**
  Both defects the manual pass found — incomplete JSON escaping, a missing `CHECK` on a
  decode — are missing code. A token-level audit that greps for dangerous constructs
  (`system`, `eval`, two-arg `open`) structurally cannot see them, and the phase-f audit
  that returned "no findings" was not wrong about what it looked for.
- **One invariant, not one behaviour, is what seven callers depend on.** The exit ladder —
  exit 1 means read correctly and no match; every read failure is 2 or higher — is the
  property that must never change. Every defect in this task was a violation of it, in a
  different place each time: CRLF handling, truncated multibyte, unchecked stdout, argv
  decode. Naming the invariant made the fifth one findable.
- **Deliberate duplication needs a warning where someone would remove it.** Three copies of
  a fence rule now exist; two converge and one — `security-review-classify`'s, at a trust
  boundary — must stay independent, because a verifier sharing an implementation with what
  it verifies is not independent evidence. The reasoning belongs in the reference doc; the
  warning belongs in the maintenance list, because the person who will delete it is reading
  a chore list, not an architecture note.
- **"What reaches an existing install?" is a code question.** The design said the helper
  ships with the subtree. It did not say whether the *derived* Bash allowlist entry does —
  a different artefact with a different delivery path. Reading `cwf-manage:555` showed
  `update` already re-runs the settings merge, so it does; and the residual gap turned out
  to be somewhere I had not been looking (the manual-copy install path).

### Process Learnings
- **A verdict must come from disk, never from what an agent said about its own work.** The
  classify-from-disk reconcile is the only thing that can distinguish a clean review from a
  review that never happened. This task is a live demonstration of why: the deferred state
  is *recorded*, so AC7's non-discharge is visible in the record months from now instead of
  being an absence nobody notices.
- **Estimates that are accurate can still be uninformative.** 2 days against 1–2 days is a
  perfect estimate and told us nothing about the only thing that went wrong.
- **A checklist that cannot say no is decoration.** Three pre-deployment boxes are unticked
  and one of them gates the merge. The value was entirely in being willing to leave them
  unticked.
- **Re-run the gates *after* the retrospective's own edits, not before.** The suite was
  green before Step 8 and red after it: `t/backlog-roundtrip-live.t` failed on the
  CHANGELOG entry this very phase had just written. Had the retrospective reported the
  earlier green run, it would have recorded a false result about itself. The phase that
  edits `CHANGELOG.md` and `BACKLOG.md` is not exempt from the gates it reports.
- **Record non-obligations as loudly as obligations.** "Vendored code needs a sync process"
  is a reflex true often enough to reassert itself. The design paid a decision to avoid it;
  without that written down as an explicit non-obligation, the burden gets reinvented.

### Risk Mitigation Strategies
- **Effective**: naming upstream divergence as a high-priority risk in planning forced an
  explicit fork-not-mirror decision in design, which is why maintenance is cheap.
- **Effective**: "verify by invoking, not by inspecting the installer" (AC5) — the phase-g
  tests fork and exec the real script rather than testing a library.
- **Missed**: the plan's medium-priority "integrity-gate breakage" risk was correctly
  identified and correctly mitigated ("verify with a clean `validate` run, not by
  assumption") — and the failure mode it predicted still cost time twice, because the
  *symptom* (clone failures in unrelated tests) does not resemble the risk as written. A
  risk is easier to act on when its mitigation names what going wrong will look like.
- **Unforeseen**: that the review gate itself would be the binding constraint. No risk in
  the plan mentions reviewability.

## Recommendations

### Process Improvements
- **Add a reviewability signal to the decomposition check** (backlog item filed). If
  planned work will plainly exceed the changeset review cap, that is a decomposition
  signal on the same footing as the other five — the cap's own documented remedy is a
  smaller changeset, and the check that should produce one does not consider it.
- **Treat the first over-cap deferral as a decision point, not a note.** The contract
  produces a correct record either way; what it does not do is stop the second breach.

### Tool and Technique Recommendations
- **Probe load-bearing security claims with a marker file.** A three-line test that proves
  code did *not* execute is worth more than any amount of reasoning about a regex engine,
  and it stays true after the reasoning is forgotten.
- **When a test passes, check it passed for the reason you think.** TC-42 passed on its
  first draft via the usage check rather than the decode check. A green test asserting the
  wrong thing is worse than a red one.

### Future Work

Attribution evidence added to the existing item **"t/backlog-roundtrip-live.t CHANGELOG
round-trip fails"** (Task 239). The CHANGELOG at `dc16f55` round-trips byte-identical, so
that failure does not reproduce from the file alone and the environment-sensitivity
hypothesis is unsupported. What *does* reproduce deterministically is different:
`serialize_tree` normalises away a blank line between a `### Heading` and its first body
line. Every existing subsection happens to conform, so the constraint had never bitten
until this phase wrote one that did not. That is an undocumented, unenforced formatting
constraint on a file humans edit by hand, whose only feedback is a failure in an
unrelated-looking test.

Filed to `BACKLOG.md`:
1. **Reviewability as a decomposition signal** (chore) — the gap above.
2. **`Devel::Cover` as a discovery instrument** (discovery) — coverage as a way to find
   untested branches in helpers, not as a gate with a target number.
3. **`Perl::Critic` under `xt/`** (feature) — `--theme "security || certrec || certrule"`,
   author-tests only so it never gates a user's install.
4. **Recorded-modes upper-bound-vs-floor asymmetry** (discovery) — `validate` treats
   recorded permissions as a ceiling, `t/cwf-manage-fix-security.t` TC-8 asserts them as a
   floor. Both are defensible; together they mean drift *below* the recorded mode is
   invisible to the tool users run and visible only to a test they do not. That is how nine
   agent files sat at `0400` since 17 August.
5. **Integrity demos should run against a throwaway clone** (chore) — several verification
   steps in this task operated on the live helper.

Carried as open owner decisions, not filed:
- **AC7**: split the code out for one independent review pass before merge, or accept a
  vendoring event that shipped without one.
- **`--title-pcre`**: the fork-not-mirror position retires the compatibility argument for
  keeping the file's only `eval`. Bounded meanwhile by the reference doc's rule that no
  agent-facing instruction may build the pattern from `{arguments}`, task text or file
  content.
- **A pointer comment in `CWF::MarkdownParser.pm`**: the module asserts a property the
  design measured false, but a comment would break the "no diff in MarkdownParser"
  validation criterion.
- **TC-39** (fresh session) and **TC-34 write path** (outside the bind mount): both
  structurally un-executable from the authoring session.

## Status
**Status**: Finished
**Next Action**: Task complete — owner to decide AC7, then merge
**Blockers**: None for the retrospective. AC7 gates the merge.
**Completion Date**: 2026-08-21
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Workflow files: `implementation-guide/247-feature-ship-cwf-markdown-reader-as-a-cwf-helper-script/a-` … `j-`
- Shipped artefacts: `.cwf/scripts/command-helpers/cwf-markdown-reader`,
  `.cwf/docs/reference/cwf-markdown-reader.md`, `t/cwf-markdown-reader.t`
- Checkpoint commits: `1696582` (a) … `ebff89d` (i), preserved on the checkpoints branch
- Review reports: `## Changeset Review — Code (Deferred)` sections in `f-` and `g-`;
  manual pass recorded in the reference doc §"Second pass"
- Gates at close: `prove -r t/` 87 files / 1389 tests PASS; `cwf-manage validate` OK
