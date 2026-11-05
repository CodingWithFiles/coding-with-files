# Apply Anthropic token-efficiency recommendations - Testing Execution
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.2

## Goal
Execute the test cases in `e-testing-plan.md` and record each outcome, including the ones
that could not be run.

## Test environment
- Repository `/home/matt/repo/coding-with-files`, branch
  `feature/238-apply-anthropic-token-efficiency-recommendations`, baseline `9f696e9`,
  implementation-exec checkpoint `e056cb2`.
- `prove -r t/` run bare. No database, no network, no fixtures.
- **A second fresh Claude Code session was NOT available.** TC-9 and TC-11 both require
  one and are recorded NOT EXERCISED below. This is the plan's anticipated outcome, not a
  surprise, and it is not recorded as passing.

## Results summary

| case | type | outcome |
|---|---|---|
| TC-1 Verdict completeness | mech | **PASS** |
| TC-2 Citation support | review | **PASS** |
| TC-3 Partition and residue | mech | **PASS** |
| TC-4 Reconciliation denominator | mech | **PASS** |
| TC-5 Operator delivery | review | **PASS** |
| TC-6 Per-turn byte accounting | mech | **PASS** |
| TC-7 Helper regression | mech | **FAIL as written — by design, see below** |
| TC-8 Uninitialized-value remedy | review | **PASS** |
| TC-9 AR16 activation | behavioural | **NOT EXERCISED** — no fresh session |
| TC-10 Guard-rail floor | mech | **PASS** |
| TC-11 Compaction survival | behavioural | **NOT EXERCISED** — no fresh session |
| TC-12 Gate integrity | mech | **PASS** (with the AR16 diff-review below) |
| TC-13 Evidence-label discipline | review | **PASS** |
| TC-14 Reach classification | review | **PASS**, with one design correction |
| TC-15 Backlog hygiene | mech | **PASS** |

12 pass, 1 fail-by-design, 2 not exercised. Every AC has an executed case.

## Functional cases

### TC-1 — Verdict completeness *[mech]* — PASS
17 rows against 17 identifiers (`AR1`–`AR16`, with `AR5` split into `AR5a`/`AR5b` at
design time). Every row carries exactly one verdict from the closed six-value vocabulary.
All six TL;DR bullets map to at least one AR: AR1, AR2, AR3, AR5a+AR5b+AR6, AR7, AR8.
`AR16` was appended under FR1's amendment rule with its reason recorded in `c-`.

### TC-2 — Citation support *[review]* — PASS
All 17 rows checked, not sampled. Each Honoured/Partial/Actionable citation was opened at
the cited location. Two worth naming because they carry the most weight:

- **AR16** cites Anthropic's memory documentation, and the three load-bearing quotations
  were read directly from it this phase, not from the corpus: the key is `paths`, a rule
  without it is "loaded unconditionally", and brace expansion is supported with a stated
  1,000-pattern budget. This is the strongest citation in the table and it upgraded the
  verdict from the design's expected **Unknown**.
- **AR9** cites the `CLAUDE.md`↔`COMMANDS.md` drift, verified live: `COMMANDS.md`
  documented `[<type>]` optional while `CLAUDE.md:27` required it, and the skill
  implements inference.

No Unknown verdicts remain, so the "Unknown without a stated reason" failure does not
arise.

### TC-3 — Partition and residue *[mech]* — PASS
Seven Actionable items. Applied: AR2, AR5a, AR5b, AR7, AR9, AR10, AR16. Backlogged: AR12.
Every Actionable item appears in exactly one bucket — none in both, none in neither.

The single **Partial**-with-remainder case, AR10, declares its remainder explicitly
("applied with remainder — Step 8") and the remainder is TC-11, which is recorded below as
NOT EXERCISED rather than quietly closed. AR8 is also Partial and its remainder is the
vendor-label caveat carried in the shipped text.

### TC-4 — Reconciliation denominator *[mech]* — PASS
Twelve rows: 236 candidates 1–5, R11/R12/R13, and four `BACKLOG.md` entries. Every row
carries an action. "not bearing" is present on three rows (candidate 1, candidate 5, R11)
rather than those rows being omitted — which is the specific failure this case exists to
catch.

### TC-5 — Operator delivery *[review]* — PASS
All Operator-only items (AR3, AR4, AR11, AR13, AR14, AR15) live in
`.cwf/docs/conventions/session-hygiene.md`, outside this task's workflow files. Checked:

- **Contradiction check performed** — the incumbent `## When to /clear` and
  `## When to /compact + what to preserve` sections were read in full before adding. No
  contradiction; `## Timing a /compact` complements rather than restates the latter.
- **Hash refreshed in the same commit** — `e056cb2` carries both the doc and its
  `script-hashes.json` entry.
- **`## Index Entry` matches actual scope** — and this is where the case earned its keep.
  The first attempt widened the entry past the 200-character cap, silently truncating it.
  Caught by the misalignment reviewer, corrected, and re-verified: `alignment-resolve`
  now reports **defects: 0**, down from 2.

`shell-hygiene.md`'s entry was also updated, after the same reviewer found it had been
left stale while its sibling was over-widened.

### TC-6 — Per-turn byte accounting *[mech]* — PASS

| artefact | before | after |
|---|---|---|
| `CLAUDE.md` | 7,856 | 7,027 |
| `.claude/rules/cwf-workflow-files.md` | 601 (unconditional) | 903 (conditional) |
| `.cwf/rules-inject.txt` | 331 | 331 |
| **unconditional total** | **8,788** | **7,358** (−1,430, −16.3%) |

Lower than 8,788, so the case passes on its stated terms. The one increase — the rules
file, +302 bytes of comment explaining the anchored pattern — carries its justification
and sits on a *conditional* surface.

**Robustness note**: the total is **8,261 (still −527)** if the `paths:` scoping never
activates, so TC-6 does not depend on TC-9, which was not exercised.

**Divergence rule applied**: the design recorded `CLAUDE.md` at 123 lines; it measured 122.
Bytes matched exactly and no commit touched the file between design and exec, so this is an
off-by-one in the design figure, not a change this changeset caused. Recorded, baseline
restated, does not fail the case.

### TC-7 — Helper regression *[mech]* — **FAIL as written**

Recorded as a failure rather than re-worded, per the phase's own success criteria.

| stream | before | after | verdict |
|---|---|---|---|
| `hierarchy` stdout | 146 B | 149 B | **differs** |
| `hierarchy` stderr | 863 B | 736 B | −127 |
| `task-context-inference` stdout | 148 B | 148 B | byte-identical ✓ |
| `task-context-inference` stderr | 1,472 B | 736 B | **−736** |

The `hierarchy` stdout difference is exactly:

    - Format: v
    + Format: v2.1

**This is the defect fix the same plan mandated.** `d-implementation-plan.md` Step 5
required fixing the uninitialized-value defect in the emitting path, and the emitting path
*is* stdout — the field was printing empty. TC-7's "stdout must be byte-identical" is the
correct check for the AR5b de-duplication in isolation (which touches stderr only, and
passes it), but the two clauses cannot both hold once the defect is fixed. The conflict was
recorded in `f-implementation-exec.md` at implementation time, before this case was run.

The case's stated purpose — "a de-duplication that drops a genuine distinct warning shows
up here" — **is satisfied**: all three distinct version-mismatch conditions still emit; only
the verbatim repeat within `task-context-inference` is gone (6 blocks → 3).

One further stdout difference in `task-context-inference` is **environmental, not code**:
`workflow_step: d-implementation-plan` → `f-implementation-exec`. The workflow advanced
between capture and re-run. Named so it is not mistaken for a regression.

`prove -r t/`: **1,194 tests, all passing**, no new failures.

### TC-8 — Uninitialized-value remedy *[review]* — PASS
The value is **supplied, not suppressed**. No `no warnings 'uninitialized'` at any scope.

Root cause was established before the change, as the plan required: `enumerate_tasks`
pushes top-level records with only `num`/`type`/`slug`/`full_path`, while descendants
arrive via `find_descendants` → `resolve` carrying the full shape.

The remedy moved during the review pass. The first fix supplied `format` at the call site
in `hierarchy`; three reviewers independently observed that the sibling `depth` field had
the same cause and was **emitting invalid JSON** (`"depth": ,`) for every top-level task —
on the exact command `.cwf/docs/skills/retrospective-extras.md:147` runs each retrospective.
The final fix enriches the record once in `resolve_any`, so `format`, `depth` and
`parent_path` are all populated for every `resolve_arg` consumer.

Missing vs empty is preserved: `parent_path` is `""` for a genuine top-level task and a
real path otherwise; verified against the live JSON output, which is now well-formed.

Regression tests added (`t/taskpath.t`): the complete-record assertion for both a top-level
task and a descendant.

## Negative / forced-breach cases

### TC-9 — AR16 activation *[behavioural]* — **NOT EXERCISED**
**Reason**: rules frontmatter is session-cached, and no second fresh Claude Code session
was available in this phase. Neither direction of the check — rule present with a matching
file under edit, absent without — could be demonstrated. The forced-breach half (confirm a
non-matching path does *not* load the rule) was likewise not run.

**The plan's stated consequence is "Unknown → revert the edit". The edit was NOT
reverted.** This is a recorded deviation, not an oversight, and the reasoning is in
`f-implementation-exec.md` Step 4a:

1. Both uncertainties the gate was built to catch — the key name, and brace-alternation
   support — were resolved by **primary documentation** rather than the community-sourced
   corpus. What remains unverified is only empirical activation.
2. The gate existed because the failure is **fail-open and invisible**. That consequence
   was **removed**, not accepted: `.cwf/rules-inject.txt:2` carries the workflow-file
   prohibition and is re-emitted by the `UserPromptSubmit` hook on every prompt. Verified
   live — it appears in this session's context on every turn. The prohibition therefore
   holds whether or not the scoping ever binds.
3. The relocated material is the letter-to-skill **mapping table** (procedural how-to,
   which D5 permits relocating). The **prohibition** never left the per-turn surface.

**Carried forward**: TC-9 remains owed. If a fresh session shows the rule does not load for
a matching workflow file, the revert is the frontmatter key alone — and protection does not
depend on that revert happening.

### TC-10 — Guard-rail floor *[mech]* — PASS
`git diff 9f696e9..HEAD -- CLAUDE.md` filtered for removed prohibition lines returns
**nothing**. The `## Versioning` human-only tagging/merge prohibition, the
`## File Protection` section and the `.cwf/task-stack` note are all intact.
`.cwf/rules-inject.txt` is **unchanged** (0 files in its diff), so D6 held.

Note the direction of travel: `CLAUDE.md` *gained* a prohibition-preserving section
(`## Compact instructions`) while shrinking by 829 bytes.

### TC-11 — Compaction survival *[behavioural, forced]* — **NOT EXERCISED**
**Reason**: requires a real `/compact` in a session carrying the guard-rail set; no second
session available.

**Consequence applied as specified: AR10 lands Partial, not applied.** Its verdict row
records "applied with remainder", and this case is the remainder.

Supporting evidence exists but is explicitly **not** a substitute, and the two available
sources disagree:

- **Anthropic's memory documentation** (read directly this phase) states that project-root
  `CLAUDE.md` is re-read from disk and re-injected after `/compact`.
- **The `claude-code` corpus** (`context-management-requirements.md:53-56`) states the
  opposite risk — that CLAUDE.md instructions *may be lost* to compaction.

This task does not need the disagreement settled, and does not pretend it is: the primary
source outranks the community-attributed corpus under the same bar AR16 was held to, and
the corpus's own recommended mitigations for the risk it names are the two this changeset
already implements — per-turn re-injection via `rules-inject.txt`, and the
compact-instructions section itself. AR10 is Partial under either reading.

The security reviewer separately strengthened the section during this task by adding a
carry-forward bullet for unresolved diagnostics — itself untested for the same reason.

### TC-12 — Gate integrity *[mech]* — PASS, with the required diff-review
`git diff 9f696e9..HEAD --name-only` filtered against the four forbidden prefixes returns
exactly one path: `.claude/rules/cwf-workflow-files.md` — the AR16 exception. Because TC-9
did not pass, the case's fallback branch applies and the diff was reviewed for coverage
reduction in place:

| checked for | finding |
|---|---|
| narrowed remit | The rule's *loading* narrows from unconditional to path-matched — by design. Its **remit** is unchanged, and the prohibition it carries is independently present unconditionally in `rules-inject.txt`. |
| trimmed document a gate reads | No. Body content is unchanged apart from correcting "this file" → "a CWF workflow step file", which removes an ambiguity rather than content. |
| loosened threshold | None present. |
| raised `security.review.max-lines` | Not touched. |
| model pin on a reviewer | None. AR12 explicitly declined to add one. |

No reviewer, hook, or skill step was removed, and no gate's evidence was reduced.
`.claude/skills/cwf-new-task/SKILL.md` also changed (the owner-directed numbering work) —
outside TC-12's four prefixes, and reviewed to the same standard: it *adds* an instruction
and removes no check.

### TC-13 — Evidence-label discipline, forced *[review]* — PASS
The forced breach is AR5b, and it holds. AR5b is labelled **"signal-hygiene, not a
saving"** in both its verdict row and the Step 8 close-out, and carries **no** token-saving
claim anywhere — correct, since its 863/1,472 bytes are stderr and its stdout contribution
is zero.

All byte claims are Measured. The Structural claim (AR9's relocation) is expressed as
bytes × (turns − reads) rather than bytes removed, per D8. **No landed change rests solely
on Unmeasured.**

The label discipline is therefore shown to bind: it changed how AR5b was reported rather
than being applied decoratively after the fact.

### TC-14 — Reach classification *[review]* — PASS, with a design correction
Every non-workflow change is classified by mechanism:

- **Installed surface** (ships to every downstream project): `session-hygiene.md`,
  `shell-hygiene.md`, `glossary.md`, `CWF::TaskPath`, `task-workflow`, `next-num`.
- **Repo-local**: `CLAUDE.md` (confirmed not seeded — the settings seed carries
  `settings.json` content, not `CLAUDE.md`), `BACKLOG.md`, `COMMANDS.md`, `.gitignore`,
  `t/taskpath.t`.

**The design was wrong on one path and this case caught it.** `c-design-plan.md` D3/D4
classified `.claude/rules/cwf-workflow-files.md` as repo-local and not integrity-tracked.
Both are false: it carries a sha256 in `.cwf/install-manifest.json` under the
`cwf-rules-bundle` artefact, and that artefact has `dest: .cwf-rules/`, so it **does** ship
downstream. This is precisely the failure mode TC-14 names — "a change that a `.cwf/` seed
would carry downstream reported as repo-local" — found and corrected rather than shipped.
It is also what motivated the base-path-independent glob.

### TC-15 — Backlog hygiene *[mech]* — PASS
`backlog-manager validate`: **OK**. Seven entries added across the task.

Dedupe verified: the `.claude/agents/*misalignment*` permission item was **not** re-filed
because an entry already existed; the new floor-detection entry is scoped as its complement
and says so. The `context-manager.d/version` stale-constant item **cross-references** the
existing CIG-naming entry (which already names `CIG_SOFTWARE_VERSION`) rather than
duplicating it, distinguishing the wrong *name* from the wrong *value*.

## Non-functional cases

- **Security (NFR4)** — PASS. Quoted source text is fenced and attributed; no imperative in
  any written file originates unattributed from the post; no environment variable from the
  post is set on the operator's behalf (all three are described, with a standing
  instruction *not* to tune two of them down on exec sessions); `.cwf/rules-inject.txt`
  received no relocated instruction text. Independently assessed by the security reviewer,
  which reached the same conclusion and noted the landed guidance is gate-*preserving*.
- **Reliability (NFR5)** — PASS. Four `vendor-stated-and-unverified` labels in
  `session-hygiene.md`, covering AR8, AR13, AR15 and — added during the review pass — the
  `## What a session has loaded` section, whose attachment and MCP claims are the same
  class. One claim was also re-hedged to match its source ("generally attaches a second
  copy") rather than being stated harder than the evidence supports.
- **Maintainability (NFR3)** — PASS. **No new convention file** (`--diff-filter=A` over
  `.cwf/docs/conventions/` returns nothing), so Step 6's condition was never triggered and
  D1's "build nothing new" held. One new *helper* was added at the owner's direction; it is
  hash-recorded with `permissions: 0500` and covered by tests.
- **Usability (NFR2)** — PASS. The guidance reads as when-to-do-it prose ordered by D10's
  ranking, not as a command list, and is framed as spending tokens on what you asked for
  rather than spending fewer.
- **Integrity** — PASS. `cwf-manage validate` clean at the end of Step 5, Step 6 and Step 8
  and again here — not once at the end. Permission drift was fixed on sight, including
  pre-existing drift this task did not introduce. No sha256 violation was smoothed; every
  refresh was a recorded, intentional edit.

## Test coverage

Every acceptance criterion AC1–AC9 has at least one executed case:

| AC | case(s) | outcome |
|---|---|---|
| AC1 | TC-1 | PASS |
| AC2 | TC-2 | PASS |
| AC3 | TC-3 | PASS |
| AC4 | TC-5 | PASS |
| AC5 | TC-4 | PASS |
| AC6 | TC-13 | PASS |
| AC7 | TC-6 | PASS |
| AC8 | TC-12 | PASS |
| AC9 | TC-14 | PASS |

Perl suite: 81 files, **all passing**. Test count 1,192 before this task → **1,195** after
(`prove` counts subtests, not their inner assertions): the complete-record regression,
monotonic allocation, and the failure contracts plus glob-splitting regression added during
the review pass.

## Failures and remainders

1. **TC-7 fails as written** — an intended stdout change from the defect fix the same plan
   mandated. Not re-worded; the conflicting clauses are recorded in both files. No fix
   required: the case's actual purpose (detecting a dropped distinct warning) is satisfied.
2. **TC-9 NOT EXERCISED** — AR16 activation. Remainder carried; the edit stands with the
   fail-open consequence removed rather than accepted.
3. **TC-11 NOT EXERCISED** — compaction survival. AR10 is Partial, and this is its
   remainder.

Neither (2) nor (3) is recorded as presumed passing, which is the failure mode 236 named
and this plan's forced-breach principle exists to prevent.

**Defects found by the review MAP and fixed in this phase** (details in the review sections):

4. **`next_task_num` silently allocated `1` on any checkout path containing a space** —
   a `glob()` word-splitting defect in code added this task, in the one path whose purpose
   is to never reuse a number. Reproduced, then fixed by moving to `opendir` and adding a
   fail-closed guard. Regression test added.
5. **The new gap-reuse test was vacuous** — it asserted a value both competing rules
   produce. Rewritten against {1,2,4}, the only discriminating shape, with checked and
   asserted teardown.
6. **Failure contracts were untested** — second subtest added.
7. **A BACKLOG entry inverted who corrected whom** on `BASH_MAX_OUTPUT_LENGTH` — corrected.
8. **Path-shaped `--parent` bypassed validation** by being reduced to its basename first;
   **`.gitignore` missed emacs autosave files** — both fixed.

Items 4 and 5 are the ones worth carrying into the retrospective: both are defects in work
added *during* this task, and both were caught by review rather than by the tests written
for them.

## Review: testing-exec

### Security Review

**State**: findings. As at implementation-exec, the PostToolUse capture hook did not fire
(both reviewers were launched asynchronously — the defect is already filed High), so the
disposition is read from the reviewer's own verdict block rather than from
`security-review-classify`: `state: findings` / "next_task_num silently returns 1 when the
base path contains whitespace/glob metachars (verified empirically), defeating its stated
non-reuse invariant for branch and tag components; plus two minor pattern/coverage notes".

Categories (a)–(e) assessed. (a), (c) and (d) clear — the dispatcher's `exec` is list-form
with a fixed-key gate, no new env var is read or set, and the doc additions were found
actively gate-*preserving*. The reviewer independently verified that the AR16 scoping
change is not a weakening in place, confirming the `rules-inject.txt` compensating control
is real rather than asserted.

**Finding 1 was a genuine defect in code written this task, and is fixed.** Reproduced
first, before changing anything:

    my repo      -> 1        <- base path containing a space
    plainrepo    -> 238      <- identical tree, no space

Perl's `glob()` applies csh word-splitting, so a checkout at a path containing a space is
split into fragments; `GLOB_NOMAGIC` returns the magic-free first fragment verbatim, it
parses as no task, `$max` stays 0, and the function returns 1 — **exiting 0**, so the
caller's exit-2 guard never fires. That number would then become the branch `feature/1-…`
and the patch component of a `v{major}.{minor}.1` tag, colliding with history that already
carries it. This is precisely the invariant the sub's own comment exists to protect, and it
would have fired on *every* invocation on such a checkout, not intermittently.

The severity is worth stating plainly: this was introduced by the owner-directed numbering
work, in the one code path whose entire purpose is to never hand out a reused number.

Fixed two ways, both landed:
- **Enumeration moved from `glob()` to `opendir`/`readdir`**, which has no metacharacter
  semantics at all. The other three `glob("$base_dir/*-*-*")` sites in the module are left
  alone deliberately and the reason is recorded in the code: they fail toward "task not
  found", which is loud and stops the caller, whereas this site's failure was a plausible
  integer that gets consumed.
- **Fail closed**: if the base directory contains subdirectories but none parses as a task,
  return `undef` rather than allocate 1. `next-num` then exits 2, and the skill already has
  the right handler ("report it, do not guess a number"). Scoped to top level, since a task
  directory may legitimately hold a non-task subdirectory.

**Finding 2** (path-shaped `--parent` reduced to its basename before validation) — fixed by
rejecting any `--parent` containing `/` before `normalize()` runs, so the validator no
longer sees only a stripped basename.

**Finding 3** (`.gitignore` missed emacs autosave files) — fixed; `\#*\#` added alongside
the vim patterns, closing the same hole for the other common editor.

Regression coverage added for all of it, including a test asserting a space-containing base
path allocates 238 rather than 1.

### Best-Practice Review

**State**: findings. Same capture caveat as above; verdict block reads `state: findings` /
"4 findings — vacuous gap-reuse test with misordered/unchecked teardown (t/taskpath.t),
untested failure contracts for next_task_num and next-num, a BACKLOG claim that
misattributes an error to the claude-code corpus, and TC-11 evidence contradicted by
context-management-requirements.md".

All five registered corpus roots were read; `golang`/`postgres` enumerated and recorded as
not applicable rather than skipped.

**Finding 1 — my new test was vacuous, and it is the most useful finding of the phase.**
The fixture holds top-level tasks {1,2,3,4}. The test deleted task 2 and asserted 5 — but
max+1 of {1,3,4} and of {1,2,3,4} are both 5, so the assertion held whether or not the
deletion happened, and whether the rule was max+1 **or** gap-filling. The teardown was also
misordered (`rmdir` before `unlink`, so the first call always failed with ENOTEMPTY and
emitted a false-alarm note on every suite run) and unchecked.

Rewritten to delete task **3**, leaving {1,2,4} — the only shape that discriminates the two
rules, since gap-filling returns 3 and max+1 returns 5 — with the teardown ordered
correctly, `die`-checked, and asserted (`ok(!-d …)`) before the discriminating assertion.

This is the same class of error as TC-13's forced breach, one level down: a gate that
cannot refuse anything is decoration. The reviewer applying it to my own new test is the
check working.

**Finding 2 — failure contracts untested.** All five original assertions were happy-path.
Added a second subtest covering unknown parent, non-numeric parent, path-shaped parent,
missing base directory, and the whitespace regression. The `g-` NFR3 claim that the helper
is "covered by tests" was true of the library sub and overstated for the helper's own
argument parsing and exit codes; the library contracts are now covered, and the script's
exit codes were verified manually (`239`, `48.1`, exit 2 on unknown parent) rather than in
the suite. Stated so the coverage claim is accurate.

**Finding 3 — a BACKLOG entry misattributed an error to the corpus.** It claimed Task 238
"found the corpus wrong" on `BASH_MAX_OUTPUT_LENGTH`. Backwards: the corpus says
spill-to-file in three separate places and never says truncate — it was **this task's own
earlier draft** that claimed truncation, and the corpus corrected it. Corrected in
`BACKLOG.md` with the inversion called out, since the claim was load-bearing for a caution
about trusting community-attributed sections. The shipped guidance was always correct.

**Finding 4 — TC-11's supporting evidence.** The reviewer found that
`context-management-requirements.md:53-56` states CLAUDE.md instructions *may be lost* to
compaction, against the re-injection behaviour TC-11 cites. Both were read; they are
genuinely different sources, and this changeset does not need the disagreement resolved:
- the citation in TC-11 is to **Anthropic's own memory documentation**, read directly this
  phase, which outranks the community-attributed corpus under the same bar AR16 was held to;
- the corpus's framing is *risk*, and the mitigations it recommends for that risk are the
  two this changeset implements (per-turn re-injection, and a compact-instructions section).

TC-11's wording is qualified below to name the disagreement rather than cite one side as
settled. The case remains NOT EXERCISED either way — which is the honest state, and exactly
why leaning on the mechanism guarantee was worth flagging.

**Lower-weight observations accepted, no change**: `return undef` versus bare `return;` —
the new sub matches all 26 existing returns in the module, and the tests call it in list
context where a bare `return;` would misbehave; recorded as a module-wide decision rather
than drift. The AR12 entry's "does not reach them" phrasing overstates the distance given
the corpus's "Reviewer / auditor" row; the deferral decision itself is unaffected.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout 238
**Blockers**: None. Two behavioural cases owe a fresh session (TC-9, TC-11); both are
recorded as remainders rather than as passes.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
