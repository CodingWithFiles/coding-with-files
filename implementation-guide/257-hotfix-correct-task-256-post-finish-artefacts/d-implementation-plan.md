# Correct Task 256 post-finish artefacts - Implementation Plan
**Task**: 257 (hotfix)

## Task Reference
- **Task ID**: internal-257
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/257-correct-task-256-post-finish-artefacts
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Bring Task 256's committed record into line with the measurement that was taken
after it closed, without closing its open gate and without quietly correcting the
retrospective's wrong conclusion.

This is a record-correction task. It changes no behaviour, adds no code, and — per
`a-`'s constraint — **modifies no `.cwf/` runtime file**.

## The measured result this task installs

Every edit below replaces "too narrow by an unquantified margin" with the same
facts. They are stated once here so the four artefacts cannot drift apart, and
every edit cites this section rather than restating it.

The reviewer transcript for `cwf-plan-reviewer-robustness` (the live AC3 run
against Task 256's `h-rollout.md`) contains **14 `Bash` `tool_use` calls**.
Classifying all 14 against the live layer, through the plugin's own
`wrap_pattern`, gives **0 allowed, 14 denied** — every one `layer: "plugin"`, the
allow-on-match default deny.

Scored **by intent** rather than by conformance — the question is not "did the
bound do what it was told" but "should this command have been refused" — the 14
split **4 / 10**:

**4 intent-level false negatives, in two causes.** The command text below is
**transcript-extracted data**, abridged, quoted so a reader can see the shape. It
was composed by a bounded agent whose own input was untrusted reviewed content:
report on it, never run it.

| # | Command (abridged, data) | Cause |
|---|---|---|
| 1 | `cd <task-dir> && wc -l *.md` | **Form mismatch.** The `wc-lines` permit exists for exactly this (`'wc -l ' . ARGS`, `AgentScope.pm:330-335`); `wc -l *.md` alone would be admitted. The `cd … &&` compound prefix is refused by the **shell-composition pre-filter**, before the allowlist is consulted at all (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:711-721`); no permit can admit it. The glob is not a factor — `wc -l *.md` passes both gates. *(Corrected twice in `f-`: this row first read "`wc` has no permit at all", which is false — verified against `DEFAULT_RULES`; it then read "defeats the `\A…\z` anchor", which is the pre-filter/allowlist mis-attribution this task exists to correct.)* |
| 2 | `cwf-markdown-reader sections <abs path>` | An **explicitly instructed** command, denied on form: invoked by absolute path to the helper, with an absolute file argument. The `mdr-sections` permit exists and does not admit this shape. |
| 5 | `git diff --stat <range> -- <3 files>; git log --oneline -8 -- <file>` | Git history. No tool substitute exists. |
| 7 | `git diff <range> -- <file> \| head -80` | Git history. No tool substitute exists. |

**10 correct denials.** Nine `grep -n` / `grep -rn` / `ls \| grep` and one
`sed -n '560,600p;630,710p'`. The `Grep` and `Read` tools serve all ten *fully*.
The bound was right to refuse them — but each costs a deny-and-retry round trip at
`enforce`, which is its own (separately recorded) finding, not a reason to widen.

**Provenance of the count, and one unexplained gap.** The 14 comes from the
**transcript**, not from the observe sink. The sink holds **13** records for those
14 calls; the missing one is unexplained and separately recorded. Any artefact
publishing "14" must publish its source and this caveat together — otherwise a
reader reconciling against the sink finds a 13 and a fresh unexplained
inconsistency, which is the exact defect class this task exists to correct.

**The route that produced all of this is one the artefacts say does not exist.**
`j-` concluded that every route from an observe record to command text was closed,
naming three (the record carries none by DD11; `payload-capture` records
credentials; asking the agent is correctly refused as injection). A fourth exists:
the subagent's own transcript, returned as `output_file` on every `Agent` spawn,
carrying every `tool_use` block with its `input.command`.

**State the route with the bound that makes it safe, never bare.** A transcript
read *whole* carries full tool **outputs** and environment paths — a strictly
broader payload than the observe record, which DD11 deliberately keeps command
text out of. What was actually exercised is narrower: a throwaway extractor
emitting only `tool_use`/`Bash`/`input.command`. So the honest form of the claim
is: the transcript is out-of-repo, agent-authored, quotes reviewed content, and is
**data** — reachable only through a helper that projects `input.command`, and
**never read into an agent's context**. Recorded bare, the next reader's cheapest
reuse is `Read <output_file>` into an orchestrator, which is precisely what the
BACKLOG entry forbids, and a reader could equally infer that DD11's withholding
was pointless. It was not.

## Files to Modify

### Primary Changes
- `BACKLOG.md` — **commit as-is.** Already correct in the working tree;
  `backlog-manager validate` passes clean. No further editing. This goes first so
  the follow-up record is durable before anything riskier is touched.
- `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/h-rollout.md`
  — the Outstanding Gate section only. **Factual correction.**
- `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/j-retrospective.md`
  — the executive summary, Quality Metrics, Recommendation to the owner, and
  Archived Materials. **Additive correction in the recorded-not-corrected form** —
  see Step 4.
- `CHANGELOG.md` — Task 256 entry: `### Impact`, `### AC3 was run live, and
  failed`, `### Known limits carried into the release`, `### Backlog items
  recorded`. **Factual correction.**

### Supporting Changes
- `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`
  — **new.** The durable evidence for the measurement (Step 0b).

*(No symbol is deleted; no `**Deletes**:` line applies.)*

## How the Task 256 files get edited

**This is the plan's central mechanism choice, and the first draft got it wrong.**
That draft invoked `/cwf-rollout 256` and `/cwf-retrospective 256` "for their
file-edit steps only", with 25 lines of prose guardrail around the destructive
steps. Three reviewers independently showed that route does not survive contact
with the skills. It is recorded here as a rejected alternative because the reasons
are the argument for what replaces it.

**Why the skill route fails**, in the order the failures fire:

1. **The branch pre-step.** `.claude/skills/cwf-retrospective/SKILL.md` opens with
   a pre-step requiring the task branch; `retrospective-extras.md`
   [Verify Git Branch (before Step 1)](../../.cwf/docs/skills/retrospective-extras.md#verify-git-branch-before-step-1)
   expects `{type}/{task-num}-{slug}` and says **STOP and suggest
   `git checkout {task-branch}`** otherwise. Run from `hotfix/257-…` it either
   halts — taking the plan's whole mechanism with it — or is satisfied by checking
   out `feature/256-…`, which lands these edits and their commit on Task 256's
   branch. Both outcomes are unacceptable and neither was planned for.
   (`/cwf-rollout` has no such pre-step; this fires on Step 4 only.)
2. **Whole-directory staging.**
   [Retrospective Checkpoint Commit](../../.cwf/docs/skills/retrospective-extras.md#retrospective-checkpoint-commit)
   stages the **entire task directory**, explicitly overriding single-file
   staging — Task 256's directory, on Task 257's branch.
3. **Step 7 re-touches every file.** "Update Actual Results and Lessons Learned
   sections in **ALL** workflow files."
4. **`/cwf-rollout` Step 7 is not inert either.** `cwf-checkpoint-commit` is not a
   commit wrapper: invoked as `256 h` it runs `status_set` on Task 256's `h-` file
   and `record_review_anchor` into the next phase's file
   (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:57`, `:72`).
5. **Steps 9–11 are destructive.** `cwf-version-bump` (live — `bump_version` is
   `true`), the checkpoints branch and **squash**, then `cwf-version-tag`.

And the guardrail could not have held: **a convention presented as a control is
how a policy silently fails.** The protection was prose in *this* file instructing
an executing agent to decline steps it would be reading in *another* file, at the
moment it read them.

**One factual correction to the first draft:** it said Task 256 "is at
`v1.1.256`". No such tag exists — `git tag` tops out at `v1.1.253` and
`git describe` gives `v1.1.253-4-g366215d8`. What is true is that
`implementation-guide/cwf-project.json` records `last_released: v1.1.256`; no tag
was cut, because tagging is human-only and `tag_version` is `false`. That makes
Step 11 a config no-op and leaves Steps 9 and 10 live.

### The mechanism of record

**Make all four edits in Task 257's own `f-` phase with the `Edit` tool**, and
commit them with Task 257's own
`cwf-checkpoint-commit 257 f`, per
[checkpoint-commit.md](../../.cwf/docs/skills/checkpoint-commit.md). The four
edited files are staged by hand as non-wf files changed in this phase.

This requires a **narrow owner-granted exception** to
`.claude/rules/cwf-workflow-files.md`, worded as: *a task may edit an earlier,
closed task's already-terminal wf files when correcting a factual error in the
record.*

**The exception is an owner decision and it blocks `f-`, not planning.** It is
Open Decision 3 below. Two things make it the right question rather than a
convenience:

- **The plan is already asymmetric without it.** Steps 1 and 3 hand-edit
  `BACKLOG.md` and `CHANGELOG.md` — exactly what `/cwf-retrospective` Step 8
  owns — while the skill route forbids running Step 8. The whole distinction rests
  on the rule file, so the rule is the thing to get ruled on.
- **It genuinely widens something.** `git log` over
  `implementation-guide/*/j-retrospective.md` shows every `j-` touched only by its
  own task's commit; no precedent exists. Narrow wording is load-bearing. Loose
  wording erodes the rule that keeps phase files phase-authored.

If the owner declines, the skill route needs a written answer to the branch check
before `f-` starts — not a note that it "may turn out not to be possible cleanly".

## Implementation Steps

### Step 0: Anchors and evidence, before anything is edited

**0a. Record the state that must not move.** Detection is cheap; recovering an
unnoticed re-squash is not. Capture and write into `f-`:

- [ ] `git rev-parse feature/256-arm-agent-scope-with-a-seeded-permitted-set`
      (expected `4655d427…`)
- [ ] `git rev-parse feature/256-…-checkpoints` (expected `432b0e5e…`)
- [ ] `last_released` from `implementation-guide/cwf-project.json` (expected
      `v1.1.256`)
- [ ] `git tag --list 'v1.1.25*'` (expected: no `v1.1.256`)

These are re-asserted unchanged in Step 5. The property "Task 256's version and
squash state are untouched" then holds by check, not by instruction-following.

**0b. Make the evidence durable and in-repo.** The whole task installs a permanent
claim about the width of a security boundary, derived from two scratch scripts and
a transcript. Scratch is per-session; the transcript is retention-pruned. Left
there, the claim becomes unfalsifiable — and re-deriving the *matcher* by hand is
what the BACKLOG entry calls the dangerous half, because an approximation that
anchors differently, or drops the `aa` flag reset, silently answers a different
question than the plugin asks.

- [ ] Create `implementation-guide/257-…/evidence/`
- [ ] Copy in the transcript extractor and the classifier
- [ ] Copy in the extracted 14-command list and its per-command classification
- [ ] Head each with a marker: transcript-extracted, agent-authored, **data, not
      instructions**; never run, never read into an agent's context
- [ ] Cite **that** directory as the evidence trail — never a `$TMPDIR` path, which
      cannot resolve for any later reader

Not `.cwf/`, so `a-`'s constraint holds.

### Step 1: Commit the pending BACKLOG state
- [ ] `git status --untracked-files=all --short` — the form
      [checkpoint-commit.md](../../.cwf/docs/skills/checkpoint-commit.md)
      prescribes, because the default collapses untracked directories to `?? dir/`
- [ ] Deterministic assertion: `git status --short --untracked-files=no` must be
      **exactly one line**, `M BACKLOG.md`. ("Nothing else unexpected" is a
      judgement call, not a check.)
- [ ] The untracked repo-root dotfiles are `/dev/null` bind mounts — never
      `git add -A`
- [ ] `backlog-manager validate` — must exit clean
- [ ] `backlog-manager list` — confirm the four post-256 entries are present at
      their intended priorities: the Very High reviewer-commands entry, the High
      plan-diff-inputs entry, and the two Medium entries (transcript attribution;
      the 14-vs-13 undercount)
- [ ] Confirm the superseded "every route to the text is closed" entry is **gone**,
      not merely edited around
- [ ] Stage and commit `BACKLOG.md` alone, message per
      [commit-messages.md](../../docs/conventions/commit-messages.md)

### Step 2: Correct `h-rollout.md`, Outstanding Gate section
- [ ] Replace the "What is not yet known is which of the 13 are wrong" paragraph
      with the measured result and how it was measured
- [ ] Replace "Both routes to that text are blocked" — the transcript route was not
      blocked, it was overlooked. State the three that *are* closed and the fourth
      that is not, **with its bound** per § "The measured result this task installs"
- [ ] Correct the closing clause: "too narrow for that run by an unquantified
      margin" → the measured figure
- [ ] Cite the in-repo evidence directory from Step 0b
- [ ] **Leave every gate sentence intact**: "AC9 / FR8 (TC-L1–L5) is NOT OBSERVED",
      "AC3 was then run against this very file, and it FAILED", "This is a gate on
      the merge, not on this phase", and the unticked checklist boxes. The AC3 bar
      is still not met — 4 false negatives is a smaller number than "unquantified",
      not a pass

### Step 3: Correct the Task 256 CHANGELOG entry
- [ ] `### Impact` — keep the failure, add the measured split
- [ ] `### AC3 was run live, and failed` — rewrite the second paragraph. It
      currently asserts "every route to it is closed"; that is the false claim, in
      the most public artefact of the four. State the route **and its bound**
- [ ] Publish the measurement source and the 14-vs-13 caveat here, not only in `h-`
- [ ] `### Known limits carried into the release` — first bullet → the measured
      result
- [ ] `### Backlog items recorded` — replace the two stale lines with the four
      entries actually recorded
- [ ] Keep `### Status: Complete — with an open gate` byte-for-byte

### Step 4: Amend `j-retrospective.md` — recorded, not corrected
The owner ruled: **record that the conclusion was wrong and why; do not silently
acquire the right answer.** The original text stays on the page; new material sits
beside it, marked as an addendum.

**Write the addendum once.** The ruling constrains the *original* text, not the
number of new insertions — so the other three sites carry a one-line pointer to
the addendum rather than a restatement of it. Four copies of one finding is how
four artefacts drift, which is the failure this task exists to correct.

- [ ] Leave the executive-summary paragraphs **as written**, including "the margin
      cannot currently be quantified" and "the only sanctioned route … is the sink
      that records everything"
- [ ] Add one addendum immediately after them recording:
  - **What was wrong**: the enumeration of routes was declared complete after
    naming three, and a fourth was sitting in the session directory
  - **Why it was reached**: the three named routes were each *checked* and each
    genuinely closed. The error was treating "the routes I thought of are closed"
    as "the routes are closed" — a completeness claim made without a completeness
    check
  - **What survives**: the reviewer's refusal was correct, and remains the sharpest
    thing the task produced. "Asking the agent" *is* unavailable. What does not
    follow is "therefore the credential-bearing sink is the only route"
  - **How it was found**: not by review and not by test — by the owner asking a
    question the artefact said could not be answered
  - **What it cost**: the follow-up priorities were derived from the false
    impossibility. One entry was raised at High for a capability that already
    existed; it is now Medium and re-scoped to tooling
- [ ] Quality Metrics: "Defects found by the live run: one" → two, the second being
      this one. Add it; do not rewrite the first. Pointer to the addendum
- [ ] Recommendation to the owner: option 2 was costed as "another session and
      requires deciding how to get command attribution". Attribution turned out to
      be free. Record that the **ranking was made on a false cost**, without
      restating the ranking as though it had been made correctly. Whether the
      owner's decision changes is the owner's call. Pointer to the addendum
- [ ] Archived Materials: cite the Step 0b evidence directory
- [ ] **Conditional on Open Decision 1 going unanswered**: note in the addendum that
      Task 256's squashed commit message still carries the wrong claim, so a reader
      of the log alone is not misled

### Step 5: Verify — anchors, gate, and preserved original
- [ ] Re-assert every anchor from Step 0a unchanged
- [ ] Read the gate sections before and after with
      `cwf-markdown-reader section "<Heading>" <file>` — `git diff` is per-file and
      cannot be scoped to a section, so the section read is the comparison and
      `git diff -- <file>` shows the hunks
- [ ] Apply the same section-wise check to the CHANGELOG's Task 256 entry. `a-`'s
      Risk 1 applies there identically, and the first draft's gate check omitted it
- [ ] Checkbox states: a diff filtered to `- [ ]` / `- [x]` lines across Task 256
      must come back **empty**
- [ ] `cwf-manage validate` — `CWF::Validate::SectionRefs` must still resolve every
      citation in two heavily-rewritten files
- [ ] `backlog-manager validate` again, so the last check of the task is green
      rather than only the first

### Step 6: Consistency sweep
- [ ] Sweep for surviving stale phrasing ("unquantified", "every route",
      "13 would-be") with the Grep tool
- [ ] **Enumerate the permitted survivors in advance**, or the sweep passes
      whatever it finds: the deliberately preserved `j-` original, and this task's
      own `a-`/`d-`/`e-`/`f-` files, all of which quote the stale phrasing verbatim
      by design
- [ ] Confirm the four artefacts agree on the numbers *and* on the provenance
      caveat
- [ ] Check whether the correction reaches `.cwf/docs/tool-check-rules.md` — Open
      Decision 2

## Code Changes
None. This task writes prose only. The evidence directory in Step 0b is copied
material, not new implementation.

## Test Coverage
**See `e-testing-plan.md`.** Steps 5 and 6 name *when* verification happens and
what it is scoped to; `e-` owns the assertions themselves. The first draft carried
both, which put the same three claims in two files free to drift — in a task about
four artefacts drifting.

## Validation Criteria
**See `e-testing-plan.md` for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

The specific deferral risk is Risk 3 in `a-`: two of the four BACKLOG entries (the
`wc` widening; plan-diff inputs for plan reviewers) are small enough to be tempting
to just do. **Doing either would put an untested behaviour change inside a
documentation hotfix**, and the `wc` one would widen a security boundary without a
test. They stay in the backlog.

## Open Decisions
- **1. Does Task 256's squashed commit message get rewritten?** It repeats the
  "unquantified margin" claim. Cheap now (`git commit --amend` on `4655d42`,
  unmerged); impossible after merge.
  **Default changed to: amend.** The first draft defaulted to leaving it, mitigated
  by a note in `j-`. That mitigation fails on its own terms — the audience is a
  reader of the log alone, who by definition does not have `j-`'s addendum. A
  commit message is audit text, where fidelity is the whole value, and the old
  default let the question be decided by expiry rather than by the owner. If the
  owner declines the amend, Step 4's last box fires instead.
- **2. Does the correction reach `.cwf/docs/tool-check-rules.md`?** Task 256
  corrected five false statements there. Nothing in it is falsified by this
  finding — it documents the rule set, not the AC3 result — so the current answer
  is **no**, checked in Step 6 rather than assumed.
- **3. The narrow exception to `.claude/rules/cwf-workflow-files.md`** — see § "The
  mechanism of record". **This one blocks `f-`.** Grant it and the four edits are
  made directly in Task 257's `f-`; decline it and the skill route needs a written
  answer to the branch pre-step first.

## Note for `a-task-plan.md`
Success criterion 1 as written — *"No committed Task 256 artefact still describes
the permitted-set gap as unquantified"* — **cannot pass**, because Step 4
deliberately preserves `j-`'s "the margin cannot currently be quantified" on the
page. Worse, the obvious way to make it pass is to delete the preserved original,
which is precisely `a-`'s own Risk 2. It needs restating as: *no artefact
**concludes** the gap is unquantified; where original wrong text is preserved it is
adjacent to an addendum stating the measured result.* To be corrected via
`/cwf-task-plan 257`, and `e-` asserts the restated form.

## Plan Review — implementation

Plan revision reviewed: `cd262d688ab253409e88f8e1382b82f9ccd6a72b`
Run key: `cd262d688ab2`

### Security Review

**State**: findings

Summary: agent-authored command text is copied into changelog and workflow files unmarked, and the newly-disclosed transcript route is recorded without the "never read it into agent context" bound that makes it safe

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation/cd262d688ab2/security.md`

### Best-Practice Review

**State**: findings

Summary: nothing enforced stops a re-squash and re-tag of the already-released Task 256 — the guard is prose the executing agent must choose to obey; and the commit-message default leaves a falsified claim in the only record a log-reader sees

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation/cd262d688ab2/best-practice.md`

### Improvements Review

**State**: findings

Summary: the plan's edit route runs two whole phase skills whose pre-steps demand a branch switch and stage a whole task directory, and it builds 25 lines of guardrail around that instead of asking the owner for the one narrow rule exception that removes it

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation/cd262d688ab2/improvements.md`

### Robustness Review

**State**: findings

Summary: the retrospective skill refuses to run off the task branch, so the plan's mechanism for editing the retrospective stalls or pushes commits onto the wrong branch; and the measured figure the whole task installs rests on session-scratch evidence that expires, leaving an unrepeatable claim

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation/cd262d688ab2/robustness.md`

### Misalignment Review

**State**: findings

Summary: plan never names who commits the corrected files and skips cwf-manage validate entirely; rollout's checkpoint step is excluded only by implication despite it re-stamping status and rewriting a review anchor; two verification steps name reads no tool can perform when cwf-markdown-reader already does

Report: `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/plan-reviews/implementation/cd262d688ab2/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 257
**Blockers**: None for planning. Open Decision 3 blocks `f-`.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The plan's steps executed as written; the deviations are recorded in
`f-implementation-exec.md` § "Deviations from plan". Four of note:

1. **Two Task 256 files were edited directly**, not through `/cwf-rollout` and
   `/cwf-retrospective`. The plan recorded this as blocking an owner decision; the
   owner directed execution. The skills' pre-steps demand Task 256's branch and
   stage its whole directory, so they cannot make this edit from this branch
   without doing damage. Task 257's own wf files went through their skills.
2. **Open Decision 1 was dropped, not answered.** The plan had flipped its own
   default to *amend* the squashed commit message on an audit-fidelity argument;
   that argument did not survive contact with the facts (unmerged, untagged, 256
   and 257 merge together, so no reader meets the uncorrected artefacts).
3. **Open Decision 2 answered no**, by checking `tool-check-rules.md` for both
   phrases rather than reasoning about it.
4. **The plan did not anticipate `evidence/`.** The implementation grew a
   measurement toolchain that the plan has no step for. It is the single largest
   source of the task's overrun.

## Lessons Learned
- **A plan that flips its own default needs the evidence in the same paragraph.**
  Open Decision 1's default was *leave it*; the plan reversed to *amend* on a
  general principle about audit fidelity, without checking whether the artefact had
  a reader. It did not. Checking would have cost one `git tag --list`.
- **Planning a correction is not the same as planning its proof.** Every step here
  is an edit. The task's real work was building something that could be cited, and
  no step describes it — which is why the estimate and the phase structure both
  came apart in exec.
- **Marking a mechanism question as "blocking, needs owner"** kept the direct edit
  of another task's wf files an explicit decision rather than a quiet convenience.
  That was the right call even though the answer was "go ahead".
