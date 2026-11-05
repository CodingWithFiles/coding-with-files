# Correct Task 256 post-finish artefacts - Testing Plan
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Template Version**: 2.2
- **Review Anchor**: 944e9ea173dd6ef13f58e8366ae324c89c8be4eb

## Goal
Define how the correction is verified.

Most of this task is text, and most of what follows is an assertion over the
resulting text and over repository state that must not have moved. `d-` names when
each check runs; this file owns what each check asserts and what counts as a pass.

**Correction (made in `f-`): this plan originally said "there is no code in this
task, so there is nothing to unit-test."** That was wrong — the task commits two
Perl scripts to `evidence/`, and they are the instrument the headline measurement
rests on. Declaring the task codeless is exactly why TC-3 asserted the evidence was
*present and reproducible* and never that the classifier was *correct*. One
negative case would have caught the defect that reached four artefacts. TC-10 is
that case, added after the fact and recorded as such.

## Test Strategy

### Test Levels
- **Unit / Integration / System**: **not applicable.** No component, no interface,
  no runtime behaviour changes. Recording this as "not applicable" rather than
  deleting it, so a reader can tell the levels were considered and excluded rather
  than overlooked.
- **Acceptance**: the whole of this plan. Every case maps to a success criterion in
  `a-task-plan.md`.
- **Regression**: two kinds, and the second is the one that matters here —
  (i) the repo still validates, (ii) **Task 256's open gate and released state are
  exactly where they were**. A documentation edit cannot break a test, which is
  precisely why the gate needs an explicit assertion rather than the suite's
  silence.

### Coverage Targets
Percentage coverage is meaningless for prose. The target is **one executable check
per success criterion**, plus one per irreversible thing this task could damage:

| Thing that could go wrong | Case |
|---|---|
| A committed artefact still asserts the false impossibility | TC-1 |
| The four artefacts disagree with each other | TC-2 |
| The measured claim becomes unverifiable | TC-3 |
| `j-`'s original conclusion gets silently corrected | TC-4 |
| Task 256's open gate reads as closed | TC-5 |
| Task 256's released state is disturbed | TC-6 |
| The follow-up record is lost | TC-7 |
| A citation stops resolving | TC-8 |
| A `.cwf/` runtime file was touched | TC-9 |
| The instrument disagrees with the plugin it models | TC-10 |

## Test Cases

### Functional Test Cases

- **TC-1 — No artefact still concludes the gap is unquantified.**
  - **Given**: Steps 2–4 complete.
  - **When**: `Grep` for `unquantified`, `every route`, `13 would-be` across the
    repo.
  - **Then**: every hit is in the **enumerated permitted-survivor set** and nowhere
    else. The set is: the deliberately preserved original in Task 256's
    `j-retrospective.md`, and Task 257's own `a-`/`d-`/`e-`/`f-`/`j-` files, which
    quote the stale phrasing verbatim by design.
  - **Note**: this is the restated form of `a-`'s success criterion 1. As
    originally worded ("no artefact still **describes** … as unquantified") the
    criterion cannot pass, because Step 4 preserves that exact phrase on purpose —
    and the obvious way to make it pass is to delete the preserved original, which
    is `a-`'s own Risk 2. The criterion is being corrected in `a-` via
    `/cwf-task-plan 257`; **this case asserts the corrected form**: no artefact
    *concludes* it, and preserved wrong text is adjacent to an addendum stating the
    measured result.

- **TC-2 — The four artefacts agree, on the numbers and on the provenance.**
  - **Given**: `BACKLOG.md`, Task 256's `h-` and `j-`, and the Task 256 CHANGELOG
    entry, all edited.
  - **When**: each is read at the corrected sections.
  - **Then**: all four state the same split (14 calls, 0 allowed, 4 intent-level
    false negatives in two causes, 10 correct denials) **and** all four state that
    the count came from the transcript, not the observe sink, **and** all four
    carry the 14-vs-13 caveat. Provenance is part of the assertion, not a nicety: a
    reader reconciling a bare "14" against a sink holding 13 finds a fresh
    unexplained inconsistency, which is the defect class this task exists to
    correct.

- **TC-3 — The measurement is reproducible from the repo alone.**
  - **Given**: Step 0b's evidence directory.
  - **When**: a reader with the repo and no session state opens it.
  - **Then**: the extractor, the classifier, the 14-command list and the
    per-command classification are all present and tracked; no artefact cites a
    `$TMPDIR` path as evidence; and the method is stated well enough to redo from a
    fresh transcript. **Fails if any citation points outside the repo** — scratch
    is per-session and the transcript is retention-pruned, so an external citation
    is a claim that expires.

- **TC-4 — `j-`'s original conclusion is still legible as originally written.**
  - **Given**: Step 4 complete.
  - **When**: the executive-summary paragraphs are read.
  - **Then**: "the margin cannot currently be quantified" and "the only sanctioned
    route … is the sink that records everything" are present **verbatim and
    unedited**, with the addendum *after* them, not replacing them. This is the
    owner's explicit ruling — *"the latter please"* — and it is the case most
    likely to fail by good intentions.
  - **And**: the addendum appears **once**. The other three sites carry a pointer,
    not a restatement.

- **TC-5 — The open gate is still open.**
  - **Given**: all edits complete.
  - **When**: the gate sections of `h-` and `j-`, and the Task 256 CHANGELOG entry,
    are read with `cwf-markdown-reader section`.
  - **Then**: "AC9 / FR8 (TC-L1–L5) is NOT OBSERVED", "AC3 was then run against
    this very file, and it FAILED", "This is a gate on the merge, not on this
    phase", and `### Status: Complete — with an open gate` are all intact.
  - **And**: a diff filtered to `- [ ]` / `- [x]` lines across Task 256 comes back
    **empty** — no success-criteria checkbox changed state.
  - **Rationale**: `a-`'s Risk 1. The AC3 correction sits *inside* the sections
    carrying the unmet record; 4-of-14 is a smaller number than "unquantified", not
    a pass.

- **TC-6 — Task 256's released state has not moved.**
  - **Given**: Step 0a's recorded anchors.
  - **When**: re-checked after Steps 2–4.
  - **Then**: `feature/256-…` still at `4655d427…`; `feature/256-…-checkpoints`
    still at `432b0e5e…`; `last_released` still `v1.1.256`; still no `v1.1.256`
    tag. **Exception**: if the owner grants Open Decision 1, the `4655d427` anchor
    changes by the amend and the new sha is recorded — a deliberate, owner-approved
    move, distinct from an accidental one.

- **TC-7 — The follow-up record is durable.**
  - **Given**: Step 1 complete.
  - **When**: `backlog-manager validate` and `backlog-manager list`.
  - **Then**: validate exits clean; the four post-256 entries are present at their
    intended priorities; the superseded "every route to the text is closed" entry
    is **absent**, not merely edited around; and the changes are **committed**, not
    merely on disk.

- **TC-8 — Citations still resolve.**
  - **Given**: two heavily-rewritten wf files and a rewritten CHANGELOG entry.
  - **When**: `cwf-manage validate`.
  - **Then**: `OK`. `CWF::Validate::SectionRefs` checks both the `§` and link forms,
    and this task replaces whole paragraphs containing citations.

- **TC-9 — No `.cwf/` runtime file was modified.**
  - **Given**: the full task diff against baseline `4655d427`.
  - **When**: `git diff --name-only` over the range.
  - **Then**: no path under `.cwf/`. This is `a-`'s hard constraint and the guard
    against Risk 3 — folding the `wc` widening or the plan-diff inputs into a
    documentation hotfix. Either would be an untested behaviour change, and the
    `wc` one would widen a security boundary without a test.

- **TC-10 — The classifier agrees with the plugin, including where a permit alone
  would not.**
  - **Given**: `evidence/classify.pl` and the committed layer.
  - **When**: two commands are classified — a positive (`wc -l README.md`) and a
    **negative carrying shell composition** (`wc -l a; rm x`).
  - **Then**: the positive returns `ALLOW wc-lines`; the negative returns `DENY`
    **at the composition pre-filter**, naming the plugin's own prefilter reason.
  - **Why this case and not another**: the negative is the one that distinguishes
    running the plugin's decision path from re-implementing its rule loop. The
    first classifier matched at pattern level and printed `ALLOW` for it, because
    `wc -l a; rm x` matches the `wc` permit token-for-token — composition is
    refused over the *command*, never inferred from pattern text
    (`t/agent-scope-lint.t:11-18`). That single omission is what mis-attributed 12
    pre-filter refusals to allowlist width across four artefacts.
  - **And**: `classification.txt` distinguishes the two deny reasons, so the
    12-vs-2 split is legible from the committed output rather than asserted.

### Non-Functional Test Cases

- **Security**: two properties, both from the plan review.
  (i) Every transcript-extracted command in a committed artefact is marked as
  agent-authored data, never as a command to run.
  (ii) No artefact describes the transcript route without its bound — out-of-repo,
  agent-authored, quotes reviewed content, **never read into an agent's context**.
  Recorded bare, the cheapest reuse is `Read <output_file>` into an orchestrator,
  which is exactly what the BACKLOG entry forbids.
- **Reliability**: `backlog-manager validate` runs at both ends of the task, so the
  last check is green rather than only the first.
- **Performance / Usability**: not applicable — no runtime, no user-facing surface.

### The one criterion no check covers
`a-`'s *"A reader of Task 256 alone, without this conversation, reaches the
corrected conclusions"* is a comprehension property and is **not mechanically
assertable**. It is verified by a deliberate read-through of the four artefacts in
`g-`, judged as a reader with no session context, and recorded as a judgement
rather than a pass. Stated here so its absence from the case list is a decision and
not an oversight.

## Test Environment
- **Setup**: none. The repository at this task's baseline is the fixture.
- **Data**: the evidence directory from Step 0b — the only test data, and the
  reason TC-3 exists.
- **Automation**: none, and none is warranted. `cwf-manage validate` and
  `backlog-manager validate` are the only executable gates; the rest are reads and
  diffs performed in `g-`. Building automation for a one-off prose correction would
  be a new moving part with no second user.

## Validation Criteria
- [ ] TC-1 … TC-10 all pass
- [ ] Both non-functional security properties hold
- [ ] `cwf-manage validate`: OK
- [ ] `backlog-manager validate`: clean, at both ends
- [ ] The comprehension read-through is done and recorded as a judgement

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 257
**Blockers**: Open Decision 3 in `d-` blocks `f-` — the narrow exception to
`.claude/rules/cwf-workflow-files.md`. TC-6's exception clause also depends on Open
Decision 1.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed over three passes in `g-testing-exec.md`. Final: **9 of 10 test cases pass,
plus both security properties; TC-2 FAILS AS SPECIFIED.**

TC-2's failure is a failure of *this file*, not of the artefacts it tests. The
artefacts are correct and mutually consistent; the pass condition at line 84 still
names the falsified "4 intent-level false negatives in two causes, 10 correct
denials" split. **This plan closes with four known-stale statements in it**,
deliberately, on the owner's instruction to close the task:

1. **TC-2's pass condition** (line 84) — should read 14 calls / 0 allowed / 12
   refused at the composition pre-filter / exactly one demonstrated width miss.
2. **TC-2's caveat clause contradicts TC-4.** Needs one canonical statement plus
   resolvable pointers.
3. **TC-1's enumerated survivor set** cannot accommodate true statements about the
   observe sink; TC-1's own Note ("no artefact *concludes* it") is the assertable
   form and the enumeration should go.
4. **Security property (ii)'s `grep -c "into an agent's context"`** is defeated by a
   line break at two sites that satisfy the property.

Recorded as outstanding in `g-`, `h-` and `BACKLOG.md`.

## Lessons Learned
- **A pass condition derived from the claim under test can only confirm it.** TC-2's
  expected split was taken from the very figure the task existed to check, so it
  could only agree with the wrong answer or disagree with the right one. It did the
  latter — which is the good outcome, but it is luck that the check was oriented so
  the disagreement was visible rather than reassuring. This is the task's own named
  defect class, reproduced inside the task.
- **`grep -c` is a fragile assertion over prose.** Property (ii) was written against
  a phrase that a line break splits. A property about meaning needs a check that
  survives reflowing, or it will report a violation where the text is correct.
- **Deferring a test-plan correction to a phase that runs before this one** is why
  `g-`'s Next Action pointed backwards to `/cwf-testing-plan`. Worth noticing that
  the workflow expresses "the spec is wrong" as a backwards edge, and that closing
  the task instead simply leaves the edge untravelled.
