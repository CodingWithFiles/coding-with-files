# Privacy reviewer and privgrep pre-commit hook - Testing Execution
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: fe6565a7e910335b435c6c867414449e5aa0f2f8
- **Reviewers launched**: security,best-practice,privacy

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
Each TC is a `prove` case unless marked owner. The suite was green at `1a9fab5f`
(190 files, 3,926 tests).

| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1.1 | `t/privacy-scanner-contract.t`, `t/cwf-privgrep.t` | PASS | |
| TC-1.2 | `t/cwf-privgrep.t` | PASS | an entry for a clear finding is ignored and reported (was: unexemptable rule) |
| TC-1.3 | `t/cwf-privgrep.t` | PASS | updated: baseline refuses every clear finding, including own locations |
| TC-1.4–1.9 | `t/privacy.t` | PASS | TC-1.9 extended: the local settings layer counts (owner decision) |
| TC-1.10 | `t/privacy-commit.t`, `t/report-preserve.t` | PASS | |
| TC-2.1 | `t/report-preserve.t`, `t/privacy-round.t` | PASS | |
| TC-2.2 | `t/privacy-commit.t`; owner terminal half | PASS | terminal half: the owner's `--baseline` run echoed 45 entries and recorded them on `accept 45` |
| TC-2.3 | `t/trust-files.t` | PASS | plus `--reseal-broken` denied |
| TC-2.4–2.9 | `t/privacy-commit.t` | PASS | AC1 also live: a commit message with a location was refused on this branch |
| TC-3.1–3.3, 3.5 | `t/privacy-round.t`, `t/task-state.t`, roster tests | PASS | |
| TC-3.4 | `t/privacy-round.t`; owner terminal half | PASS | terminal half: on a throwaway round holding a location, the owner's run named the report (no text), took the typed phrase, recorded `discarded`, removed the run directory and staged it; exit 0 |
| TC-4.1–4.4 | `t/history-scrub.t` (14 subtests) | PASS | adds ref and tag names with a two-word label, and another home in history listed while ORIGIN's own is fixed |
| AC6 rehearsal | owner, clone of this repository | PASS | below |

**AC6 rehearsal** (owner-run, `scrub-rehearsal.sh`, ORIGIN this repository, DEST a
clone, `--reseal-broken` for the two records the owner named): 23,850 objects
rewritten, refs moved, no stop. Listed: resealed-broken 2, unsealed-record 7,
rehashed 7, binding-failed-before 16, forward-reference 36, unresolved 1,963
(abbreviated names quoted in text that name no object). `verify` passed: history scan
clean outside the acceptance record, every acceptance line checked against the
ledger, every remapped name resolves, every binding verifies, no old object remains,
`git fsck` clean. DEST HEAD tree holds no home path and no numbered agent base.
On a clone of DEST, after `fix-security` (a fresh checkout is wider than the
recorded ceilings): validate OK, statuses read, and `prove -rQ t/` PASS at the task
tip (190 files, 3,926 tests) and at `main`'s tip (183 files, 3,850 tests). Task 107's
slug came out with spaces from a two-word label, its directory and Branch line out
of step with its branch name; fixed in `da100e43` (owner decision: hyphenate in
slugs). Re-run on `da100e43`: 23,855 objects, same listings, `verify` passed; task
107's directory, Branch line and branch all read `…-sibling-project-E-mem`, no path
in HEAD holds a space; on a fresh clone, validate OK, every task's status read, and
`prove -rQ t/` PASS at the task tip (190 files, 3,928 tests) and at `main`'s tip
(183 files, 3,850 tests).
Before the rewrite, a read-only scan of history against the record found no
unaccepted ambiguous finding; the clear ones (own home 6,100, its dashed form 3,173,
agent base 2,622, listed terms about 14,000) are all fixed by rule.

### Non-Functional Tests
- **AC7 (NFR1)**: `cwf-privacy-check --staged` with `BACKLOG.md` and `CHANGELOG.md`
  staged in a temp index: 1.54 s. PASS.
- **AC8**: `sub private_locations` is defined once (`CWF/ReportPreserve.pm`). PASS.
- **AC5 / AC8 tree scan**: 45 ambiguous findings (fixtures and examples), reviewed one
  by one and baselined by the owner. The clear findings left in the tree (the owner's
  own locations and listed terms, about 6,270) are fixed by the history rewrite after
  the task, which cleans the tip tree too; the owner chose that over `--fix-tree`.
- **NFR4 (HOME isolated)**: `prove -rQ -j16 t/` with `HOME` an empty temp dir:
  190 files, 3,926 tests, PASS; the temp home held nothing afterwards; `git status`
  before and after differed only by an edit I made to a test file during the run.
  PASS.
- **Usability (NFR2)**: refusals state a fix or that the owner may accept; the
  baseline's refused findings are summarised per rule and id.

### Size against plan
- **Expected size**: 4000 (d-)
- **Measured size**: 5151 production edit-lines (f-, 1c1bfdc..fe6565a)
- **Outcome**: within

## Test Failures
Found by the rehearsal and owner review in g-, each fixed with a test (`3e283c25`,
`1a9fab5f`):
- **Sealed records the rewrite cannot reseal**: added the unsealed-record route, and
  `--reseal-broken` for named records (owner route; TrustFiles denies it to the agent).
- **Author Response body bound**: the fixer read past the region's end.
- **Ref name with a space**: a label holding a space broke `update-ref`; ref and tag
  names are now transformed per component and checked with `check-ref-format`.
- **Location classification** (owner decision "classify by match"): a location match
  is clear only when it is the user's own location; other homes are ambiguous. The
  scrub's pre-check judges own locations by ORIGIN's.
- **Agent base** `/tmp/claude-<n>` → `/tmp/claude-{uid}` by rule (owner decision).
- **Home with no trailing boundary**: at a path boundary → `~`, glued to more name →
  `{homedir}` (owner decision; reverses Task 316's near misses).
- **Ledger trust**: the sandbox enabled in the local settings layer counts (owner
  decision).
- **Fault text**: a trailing newline printed as `\x{a}`.
- **Baseline output**: printed as lines; refused findings summarised.
- **A label with spaces in a slug** (rehearsal): task 107's directory and Branch line
  took the label's spaces, its branch name hyphens; `redact` now joins the label's
  words with `-` in a slug, path or file name (owner decision; `da100e43`).
- **A committed report made private by a rule change stopped every round**: the g-
  round would not open (exit 6) on this task's own b- report, whose sealed body
  quotes the bare agent base, clear since the `{uid}` change. The privacy step now
  treats a preserved report unchanged since it was committed as the commit check
  does (FR1d): reported, left for the history rewrite; a new or changed report still
  stops (owner decision; `t/privacy-round.t`). Doing so found that the intact check
  compared the whole report with the recorded body bound, so a report whose Author
  Response was filled in, every closed round's, never counted as intact, at commit
  time too; it now checks the sealed body through `author_response_region`, and the
  test's report has a filled Author Response.

## Coverage Report
Every b- AC maps to a case above. TC-2.8's "stack unchanged" had no case: the
`t/privacy-commit.t` fixture closes a phase that does not end the task, so the stack
is never popped. Added `t/taskstack-end.t` C8: closing the last phase on top of the
stack, a refusing `commit-msg` hook leaves the status In Progress and the task back
on the stack; checked to fail with the push-back disabled. AC10 is checked at j-.

## Review: testing-exec

Run key: `409215cd6bb9-1796599783`

### Security Review

**State**: no findings

Summary: last round's fix holds; the limit text for the privacy trust-file deny now says it matches only the name as written and lists relative, dot-segment and parent-directory routes, and no deny logic changed

### Best-Practice Review

**State**: no findings

Summary: last round's two fixes hold: the trust-file deny's header comment is re-wrapped, and the redact boundary test loop checks the exit status again with test names that no longer contain a newline; nothing new diverges

### Privacy Review

**State**: no findings

Summary: the changeset names no people, hosts, accounts, private services or internal URLs and copies no local tool output; the home path is a generic tilde path and the test data is a placeholder variable and a label

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- Every TC passes; the AC6 rehearsal passed twice on a clone. `cwf-manage validate` OK.
- Six review rounds; round 6 clean on all three lenses.

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 9fc56dbcd5d2-1796598565 digest-of-round d83021c72c22
superseded re-review
superseded re-review
digest e832126423f2
```
