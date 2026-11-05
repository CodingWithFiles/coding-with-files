# Document fork prompt-cache measurements - Testing Plan
**Task**: 250 (chore)

## Task Reference
- **Task ID**: internal-250
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/250-document-fork-prompt-cache-measurements
- **Template Version**: 2.2

## Goal
Define how a documentation-only change is validated when the repo's own integrity gate
is, by design, blind to the file being added.

## Test Strategy

### What is actually under test

This task ships one new prose file and one added sentence. There is no code, so the
`t/` suite is a **regression check only** — nothing in this changeset can make it fail,
and a green run proves only that nothing unrelated broke. The claims that can genuinely
fail here are of three kinds, and each needs its own check:

1. **Referential** — a path cited in a shipped file resolves to a real file.
2. **Arithmetical** — every percentage in the record follows from the table above it.
3. **Editorial** — the record says the things the owner asked for (date stamp, build
   stamp, caveat) and does not say things it must not (a second copy of the figures,
   verbatim corpus material, an unsourced percentage).

### The gate that does not apply, named so it is not mistaken for coverage

`cwf-manage validate` is allowlist-based (`.cwf/security/script-hashes.json`) and
**does not scan for unrecorded files**. Per D2 the new record is deliberately outside
the allowlist, so `validate` returns OK whether the record is correct, wrong, or
absent entirely. It is run in this plan as a **drift check on other files**, and a
green result is never cited as evidence about the record. This is the same
omission-is-the-carve-out property that makes an unrecorded runtime file invisible.

### Test Levels
- **Referential checks** (TC-1, TC-2): deterministic, shell-verifiable.
- **Arithmetic re-derivation** (TC-3, TC-4): recompute the record's own numbers from
  the record's own table; no external data required.
- **Editorial acceptance** (TC-5 – TC-9): read the shipped file against the owner's
  stated requirements and the plan's constraints.
- **Regression** (TC-10): `prove -r t/` and `cwf-manage validate` unchanged.

### Test Coverage Targets
- **Every path cited by a shipped file**: 100% resolved.
- **Every percentage in the record**: 100% re-derived from a table in the same file.
- **The three owner requirements** (time stamp, version stamp, caveat): 100% present.
- **Criterion 6 (stated once)**: mechanically checked, not asserted.

## Test Cases

### Functional Test Cases

- **TC-1**: The cross-reference resolves.
  - **Given**: `.cwf/docs/skills/plan-review.md` has been edited to cite the record.
  - **When**: `test -f .cwf/docs/fork-prompt-cache.md`, and the path string is read out
    of `plan-review.md` and compared to the actual filename character for character.
  - **Then**: the file exists and the cited path matches it exactly. A path that is
    close but wrong (`reference/` retained from the superseded D1) fails here — this is
    the check that catches the placement revision being applied to only one of the two
    files.

- **TC-2**: The record's own outbound citations resolve.
  - **Given**: the record cites `.cwf/docs/skills/alignment-review.md`,
    `.cwf/docs/conventions/subagent-tool-selection.md`, the Task 240 exec file, and
    `BACKLOG.md:3960`.
  - **When**: each cited path is tested for existence, and each `§ "Heading"` citation
    is confirmed present in the target with
    `cwf-markdown-reader sections <file>`.
  - **Then**: every path exists and every cited heading is a real heading. A citation
    to a section that has been renamed fails here rather than in a reader's hands.

- **TC-3**: The first-request saving re-derives from the record's own table.
  - **Given**: the record's `## What was measured` table and its stated multipliers
    (write `1.25×`, read `0.1×`).
  - **When**: run C's five rows are summed independently of the record's prose —
    writes `261,229`, reads `78,116` — and converted to base-input equivalents, then
    compared against a five-agent no-sharing baseline of `339,335` writes.
  - **Then**: the result matches the percentage the record states, to the precision the
    record states it. **This test fails the ≈1.5% figure** carried in the originating
    session, which is why the record must not contain it unsourced.

- **TC-4**: No percentage appears without its arithmetic.
  - **Given**: the finished record.
  - **When**: `grep -n '%' .cwf/docs/fork-prompt-cache.md` enumerates every percentage.
  - **Then**: each one either shows its own derivation inline or is explicitly
    attributed to Task 240 with 240's own denominator named. A whole-run figure appears
    **only** if exec re-derived it from transcripts with the arithmetic shown; otherwise
    the record states that it was not re-derived. Per D6 the acceptance rule is that no
    unsourced percentage ships.

- **TC-5**: Criterion 6 — the figures are stated once.
  - **Given**: the record and the edited `plan-review.md`.
  - **When**: `grep -rn "19,529" --include=*.md .cwf/` and the same for the
    first-request percentage.
  - **Then**: `19,529` appears only in the record; the percentage appears only in the
    record; `plan-review.md`'s added sentence carries **no** number. A number in the
    skill body fails this test — that is the perishable-copy defect the plan review
    raised.

- **TC-6**: The owner's three requirements are present.
  - **Given**: the finished record.
  - **When**: it is read for (a) the observation date 2026-08-22, (b) the Claude Code
    build 2.1.240, (c) a caveat stating that Claude Code's behaviour has changed before
    and that these numbers are a starting point, not carved in stone.
  - **Then**: all three are present, and (c) carries an instruction to act on
    (re-measure), not merely a warning. The build check must be positioned where it is
    read before the numbers, per D5.

- **TC-7**: The observation window records every cache-key variable.
  - **Given**: the record's `## Observation window` table.
  - **When**: it is checked for date, build, model, effort, tool set, session type,
    fast-mode state, and `ENABLE_PROMPT_CACHING_1H`.
  - **Then**: all eight are present. A missing one fails, because a future re-measurer
    getting different numbers could not then distinguish a platform change from a
    config difference — which is precisely what the record instructs them to do.

- **TC-8**: No verbatim corpus material ships.
  - **Given**: the record, which is derived from private session transcripts.
  - **When**: it is read for transcript excerpts, session IDs, agent prompt text, and
    project names or paths taken from the corpus.
  - **Then**: none are present. Only token counts and build/model identifiers appear.
    This is cheap at authoring time and awkward to retract after a tag.

- **TC-9**: The method is fenced as a human diagnostic.
  - **Given**: the record's `## Method`, which names `~/.claude/projects/**/*.jsonl` —
    repo-external transcripts containing arbitrary text from every project in that tree.
  - **When**: the section is read for the FR4(e)-shaped framing.
  - **Then**: it states that the procedure is safe as written because the reader is a
    human summing numeric counters; that any automation must emit only the numeric
    `usage` counters and never echo transcript text, headings, or paths into agent
    context; and that transcripts outside the project under measurement are out of
    scope. Without this, a shipped CwF doc names an unqualified repo-external path
    while `cwf-agent-shared-rules.md` tells reviewers to decline exactly such paths.

- **TC-15**: The hash cycle for site 1 completed in the same commit.
  - **Given**: `.cwf/docs/conventions/session-hygiene.md` is hash-registered
    (`permissions 0444`, `sha256 d29da13e…`) and this task edits it.
  - **When**: after the edit, `sha256sum` the file, compare to the entry in
    `.cwf/security/script-hashes.json`, run `cwf-manage validate`, and confirm with
    `git show --stat` that the doc edit and the manifest edit are in **one** commit.
  - **Then**: digests match, validate is clean, and both files are in the same commit.
    A commit containing the doc edit without the manifest update fails — it leaves the
    repo transiently reporting a content violation on a file nobody tampered with,
    which is exactly the signal that must stay meaningful.
  - **Also**: the file's mode is no more permissive than the recorded `0444` ceiling
    after the `chmod u+w` needed to edit it.

- **TC-11**: The TTL correction names both axes, at site 1.
  - **Given**: `.cwf/docs/conventions/session-hygiene.md:62` rewritten per D6.
  - **When**: the line is read, and `grep -rn "API-key auth\|on an API key" .cwf/` is
    run across the shipped tree.
  - **Then**: the line names **both** axes — main-loop versus subagent, and
    subscription versus API key — cites Task 240 V1 by path, and carries 240's
    unverified `ENABLE_PROMPT_CACHING_1H` clause. The grep returns no surviving in-repo
    statement that billing mode alone determines the TTL. A rewrite that drops the
    subagent axis fails: that axis is the whole reason the old sentence misleads.

- **TC-12**: The `Vendor-stated and unverified` banner was narrowed, not deleted.
  - **Given**: the banner at `session-hygiene.md:52–54` covers the whole
    `## Timing a /compact` section, but Task 240 measured only line 62. Lines 56–61
    (cache-clock reset, `/compact` timing) remain vendor-stated and unmeasured.
  - **When**: the section is read after the edit.
  - **Then**: the banner still covers lines 56–61 and no longer covers line 62.
    **Deleting the banner outright fails this test** — it would silently promote two
    unmeasured claims to measured, which is the same debt-marker abuse
    `implementation-guide/238-.../i-maintenance.md:45` warns about in the other
    direction.

- **TC-13**: All four sites corrected, and the three outside the repo are evidenced.
  - **Given**: sites 2–4 live in `~/analysis/claude-code-best-practice/` and cannot
    appear in this repo's diff or be covered by any CwF gate.
  - **When**: each of `GLOSSARY.md:49`, `session-token-economics.md:83` and
    `context-management-implementation.md:46` is read after the edit, and its
    before/after state recorded in `g-testing-exec.md`.
  - **Then**: each names both axes. **A clean CwF diff is not evidence for these** —
    the test passes only on the recorded before/after, because the backlog item's own
    complaint is that this reconciliation "was again discharged one site too narrowly",
    and an unevidenced claim of completion is how that recurs a third time.

- **TC-14**: The backlog retire hit the right item and left its neighbour intact.
  - **Given**: `BACKLOG.md:3960` retired via `backlog-manager retire`, while
    `BACKLOG.md:3948` belongs to a **different** open item (Task 240 V4's unresolved
    half, carrying its own reconstruction recipe).
  - **When**: `BACKLOG.md` is re-read after the retire, and the 240 V4 item located.
  - **Then**: the TTL item is gone from the open set, the 240 V4 item is present with
    its recipe paragraph intact, and `git diff BACKLOG.md` shows no edit outside the
    retired item's own block. A hand-splice that clipped the neighbour fails here.

- **TC-10**: Nothing else moved.
  - **Given**: the full changeset.
  - **When**: `git diff --word-diff .cwf/docs/skills/plan-review.md`, then
    `prove -r t/`, then `.cwf/scripts/cwf-manage validate`.
  - **Then**: the diff shows exactly one added sentence with the fan-out instruction,
    the column table, and every prompt template untouched; the suite passes; validate
    reports OK. Per the strategy note above, the validate result is read as a drift
    check on **other** files only — **except** for `session-hygiene.md`, which **is**
    hash-registered, so its edit does engage `hash-updates.md` and `validate` genuinely
    covers it. That file is the one place in this changeset where a green validate is
    real evidence.

### Non-Functional Test Cases

- **Security**: TC-8 and TC-9 are the security tests for this changeset. There is no
  authentication, authorisation, or data-protection surface — no code runs, no env var
  is read, no path is written at runtime, and no agent's tool grant changes. The real
  security properties here are "what does a shipped file disclose" and "what does it
  instruct a future agent to read", which is what those two cases cover.
- **Reliability / durability**: the record must stand alone. Verified by reading it with
  no other file open and confirming every number it states is present in its own tables
  — the failure mode being a record that silently depends on transcripts that have
  rotated away.
- **Readability under partial reads**: its primary reader is an agent with `Read`,
  `Grep` and `Glob` that reads by offset. Verified with
  `cwf-markdown-reader sections .cwf/docs/fork-prompt-cache.md` — every section title
  must be self-describing enough that a reader landing on it alone knows what it holds.
- **Performance**: not applicable. No code path changes.

## Test Environment

### Setup Requirements
- The repository at the task branch; no test database, no fixtures, no services.
- `cwf-markdown-reader` for structural reads of Markdown (per
  `.cwf/docs/conventions/subagent-tool-selection.md`; `sed`/`cat` scraping of Markdown
  is an anti-pattern here and trips the repo's own guard).
- TC-3 and TC-4 need no external data — they re-derive from the committed table in
  `d-implementation-plan.md` § "Step 0", which is why that data was captured into a
  committed file before this phase.

### Automation
- No new automated test is added. The checks above are one-off gates for a
  documentation change, and a permanent test asserting the content of a prose file
  would fail on its first legitimate re-measurement — the update this file exists to
  receive.
- **Considered and rejected**: a `t/` test asserting the cited path resolves. The
  repo has no general cross-reference gate (`t/cwf-manage-section-refs-guard.t` covers
  `#section` anchors only), and adding one for a single citation is a gate built for
  one caller. If broken cross-references become a recurring class, that is a backlog
  item for a general gate, not a bespoke test here.

## Validation Criteria
- [ ] TC-1 – TC-15 all pass.
- [ ] TTL claim corrected at all four sites, with sites 2–4 evidenced by recorded
      before/after rather than by a clean CwF diff (TC-11, TC-13).
- [ ] The `Vendor-stated and unverified` banner narrowed, not deleted (TC-12).
- [ ] `BACKLOG.md:3960` retired via the helper; the 240 V4 item at `:3948` intact
      (TC-14).
- [ ] Hash cycle for `session-hygiene.md` completed in the same commit (TC-15).
- [ ] Every percentage in the record re-derived (TC-3, TC-4); no unsourced figure ships.
- [ ] `19,529` and the headline percentage appear in exactly one file (TC-5).
- [ ] Date, build stamp, and actionable caveat all present (TC-6).
- [ ] All eight cache-key variables recorded (TC-7).
- [ ] No corpus material; method fenced as human-only (TC-8, TC-9).
- [ ] `prove -r t/` passes and `cwf-manage validate` reports OK, both read as
      regression evidence about **other** files (TC-10).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

TC-1 – TC-15 executed; results in `g-testing-exec.md`. Fourteen pass, TC-10 partially
fails (`prove -r t/` is red on a pre-existing contradiction unrelated to this changeset).
Five deviations recorded, four of them cases where a review finding superseded the test's
literal wording.

TC-3 did real work: re-deriving the arithmetic by script rather than by inspection found
two off-by-one figures (`405,429`/`71,081` where the true values are `405,428`/`71,080`,
from rounding components before summing).

## Lessons Learned

- **The strategy section's best paragraph was the one naming the gate that does *not*
  apply.** Writing down that `cwf-manage validate` is allowlist-based and would return OK
  whether the record was correct, wrong, or absent stopped a green validate being read as
  coverage. Ironically the owner then registered the record, so validate *does* now cover
  it — but the reasoning was right for the state at the time, and the file says which half
  of the changeset each gate covers.
- **Two verification greps were scoped to what I expected to find, and both missed.**
  TC-5 greps `19,529`; the number that got duplicated was `4,737`. TC-11's grep covered
  `.cwf/` and so could not reach a corpus site — where the fifth uncorrected site was.
  When testing "is this stated once", enumerate what could have been duplicated, not what
  you remember writing.
- **TC-7's "all eight present" was the right shape.** It passed on a table where two rows
  read "not recorded", which is the honest outcome — the row exists and tells a
  re-measurer the value is unknown. A test demanding eight *values* would have pushed
  toward inventing two.
- **Deciding in advance not to add a permanent `t/` test was correct.** A test asserting
  the content of a dated prose file would fail on its first legitimate re-measurement,
  which is the update the file exists to receive.
