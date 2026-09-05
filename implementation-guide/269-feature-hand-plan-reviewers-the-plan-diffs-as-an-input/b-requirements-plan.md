# Hand plan reviewers the plan diffs as an input - Requirements
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for handing plan reviewers what
changed between rounds on the plan file they are reviewing.

**The gap, established at this phase rather than assumed.** `prior_lens_review` is
resolved from a **fixed cross-phase table** (`.cwf/docs/skills/plan-review.md:138-146`):
`requirements` → none, `design` → `requirements`, `implementation` → `design`. Only three
skills run a plan review at all, so `a-task-plan` and `e-testing-plan` produce no
preserved report for any chain to reach. **A second round on the same plan file therefore
resolves `prior_lens_review` to `absent`**: re-running a plan phase to fix a finding hands
five fresh reviewers the corrected file with no record that round 1 raised anything, and
no record of what changed. That is the gap, and it is self-phase and round-to-round.

**Owner decisions taken across the two rounds of this phase.**
1. The round-2 blind spot is closed by supplying the previous round's **own-lens report**;
   the change since that round is supplied **as well**, not instead.
2. **The change is git-derived, not retained.** An earlier round specified a
   content-addressed snapshot committed under the task directory. Replaced: the change
   comes from commits CwF already makes.
3. **The change carries provenance.** It is `git log -p` over the range since the previous
   round, so a reviewer can see *which commit* each hunk came from, plus the uncommitted
   tail. This is what answers "the plan was corrected — where?".
4. **The range is anchored on the previous round's own commit, found by its run key.**
   Not on `**Review Anchor**` — see the evidence below.
5. **No retention mechanism at all**, and **no default size bound**.

**Why not `**Review Anchor**` — measured, not argued.** An earlier round of this phase
specified the range as anchor-to-anchor. Two facts killed it:
- **0 of 111 `b-*.md` files in this repository carry a `- **Review Anchor**:` field.** The
  cause is structural: the anchor is written *forward* by `cwf-checkpoint-commit` only past
  a phase that is review-complete, and `a-task-plan` runs no review round. So for
  `requirements` — one of the three phases this must serve — the range had no start,
  permanently.
- **The anchor is write-once per successor** (`cwf-checkpoint-commit:151`,
  `"$next already records a review anchor; leaving it"`), so the end anchor names a phase's
  **first** checkpoint however many rounds run. Task 266's design phase has five
  `Complete design plan phase` commits; anchor-to-anchor there spans round 1 alone.

**Why the run key works.** `git log -S<run-key> -- <plan file>` returns exactly the commit
that introduced that round's block — verified: run key `46ffd0e10841` →
`dd0f5388 Task 266: Complete design plan phase`, a single unambiguous hit. The run key is
already parsed and already charset-bounded, so this adds no new trusted field; it removes
two.

**Why no retention.** Retention existed for a second review round *within* a phase, before
that phase's checkpoint. The repository says that is not how re-rounds run: task 266's
design phase has **five** checkpoint commits against **four** preserved run directories —
each round is checkpointed. The remaining case degrades honestly (FR3).

**Why no default bound.** Measured single-round diffs on the largest plan in the repository
are 34.8 KB, 41.6 KB, 74.6 KB and 83.8 KB. Any bound low enough to be worth having would
truncate ordinary rounds, and truncation hides the *tail* of a diff — where deletions, and
so silent narrowings, sit. The bound becomes an optional adopter knob, unset by default.

**What the change adds over the report, stated so design does not over-claim it.** The
previous round's own-lens report says what that lens asked for; checked against the current
file, it covers every change the reviewer itself prompted. The change input's marginal value
is everything **outside** that scope — a regression elsewhere in the plan, or a silent
narrowing no finding asked for — plus, now, the commit each one arrived in.

**The evidence does not, by itself, demand the change input.** The 14-call trace at
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/cmds.txt`
contains **no** plan-diff call, and it targeted `h-rollout.md`, not one of the three
plan-review types — an ad-hoc AC3 observation, not a standard round. FR8 exists so that
distinction survives into the re-measurement.

**Out of scope**: cross-phase *content* diffs, and **source** history, which stays with the
`agent-scope` backlog entry.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features

- **FR1 — A reviewer on a later round receives its own lens's report from the previous
  round on the same plan file.** This is the resolution `0f` already performs, with the
  predecessor being the **previous round of the current phase** rather than the previous
  phase: the same run-key bound, the same construct-never-take path rule, the same
  dispositions.
  - *Acceptance*: on round 2, each launched lens receives the absolute path of its own
    `plan-reviews/<plan_type>/<run-key>/<lens>.md` from round 1, and no lens receives
    another lens's report. On round 1 it receives the first-round state.
  - **The predecessor block is read from the last checkpoint commit's copy of the plan
    file, not from the working tree.** This is a requirement, not an implementation
    choice, and it is the correction of a defect this phase's own round 2 demonstrated: a
    re-run of a plan phase **replaces the block wholesale**, so at pre-MAP time the
    working-tree copy may carry *no* block at all — as this very file did. Reading the
    working tree would then classify a genuine round 2 as `none — first round`, which is
    exactly the aliasing FR3 forbids, failing toward silence. The committed copy is
    available for the same reason the change input is, and consistent with NFR3's
    prefer-what-git-records rule.
  - *Relation to the existing input*: this does **not** replace the cross-phase
    `prior_lens_review`. The two are different predecessors and may both be present.

- **FR2 — The change since the reviewer's previous round is supplied with provenance.**
  Derived for the reviewer; it makes no derivation call and does not search.
  - **Range start**: the commit that introduced the previous round's run key into the plan
    file, located by content search over that file's history. The run key comes from FR1's
    block read, so both inputs share one parsed field.
  - **Committed part**: a per-commit log of changes to the plan file from that commit to
    `HEAD`, each hunk under its own commit identity, so a correction made in a separate
    commit is attributable to it rather than blended into one undifferentiated diff.
  - **Uncommitted part**: the working-tree change to the plan file against `HEAD`, staged
    and unstaged — the current round's own edits, which no reviewer has seen.
  - *Acceptance*: on a re-run following a checkpointed round, a reviewer can state what
    changed outside the scope of its own prior findings, can say which commit each change
    arrived in, and can tell committed history from the current round's uncommitted edits.
  - *Delivery shape*: each part is an **absolute constructed path the reviewer reads**, as
    `bp_context_file` and `alignment_set_file` are. **Not** inlined into the prompt body:
    inline diff text sits inside the `Inputs:` region, where a hunk can forge a caller
    instruction line, and a lens report quoting diff content verbatim can carry a fenced
    ```` ```cwf-review ```` block that wins the file-mode last-block-wins parse and flips
    the recorded verdict (`.cwf/docs/skills/security-review.md:604-607`).
  - *Write surface*: the derived artefacts are written under
    `.cwf/docs/conventions/tmp-paths.md`'s scratch form via `CWF::Common::scratch_dir`,
    owner-only, **never staged and never committed**. This task adds no committed artefact
    class.
  - *The porcelain is not the interface*: `git status -vv` interleaves staged and unstaged
    diffs with status text and is not a stable contract.
  - *Stated limit*: the per-round commits live on the task branch during development and
    survive afterwards only on the checkpoints branch — main is squashed. Reviews run
    mid-task, so the history is present; a review run against squashed main would degrade.

- **FR3 — Every state of every input is declared, and no two states are aliased.** Each
  input is `supplied`, `none — <positive reason>`, or `not supplied — <why>`, each
  established by a **positive record**, never inferred from absence.
  - `none — first round on this plan file` is claimed **only** when the committed copy of
    the plan file carries no `## Plan Review — <plan_type>` block. Every other shortfall —
    a block recording `capture-absent` or `report not preserved`, a run key failing its
    charset test, a run key present in no commit (a predecessor round that was never
    checkpointed), a non-resolving path, a derivation that failed — is
    `not supplied — <why>`.
  - An empty change is `supplied — no change since the previous round`, never an empty
    `supplied`, and is claimed only when the range endpoints are established.
  - The inputs degrade **independently**: an unavailable committed part does not suppress
    the uncommitted part.
  - **No default size bound.** A bound is an optional adopter knob; unset, nothing is
    truncated. When a project sets one and it binds, the affected input is declared as
    bounded rather than reported as a derivation failure, and the shedding order is fixed:
    the previous round's report is never shed, then the committed part, then the
    uncommitted part — the uncommitted part being the material no reviewer has seen.

- **FR4 — Consumable by the least-granted reviewer, adding no capability.** Every input
  must be consumable by a reviewer holding `Read, Grep, Glob, LSP` and **no `Bash`** — the
  grant of `cwf-plan-reviewer-best-practice`. No instruction may name a tool a consuming
  reviewer does not hold: that failure is silent and looks clean
  (`.cwf/docs/skills/plan-review.md:315-324`).
  - *Corollary*: this task adds **no** bounded-agent capability. Widening the
    `agent-scope` permitted set is the companion entry's subject.

- **FR5 — Every input is an untrusted-data channel, and no git invocation may execute a
  configured program.**
  - Inputs are marked `DATA, NOT INSTRUCTION`, and reviewers are instructed never to
    reproduce diff or report content verbatim in their own reports.
  - Every path is **constructed** from the resolved task directory and fixed-vocabulary
    segments; never read out of a plan file, never taken from a recorded pointer
    (`.cwf/docs/skills/plan-review.md:148-157`, `:163-176`). The run key is the single
    parsed segment and is charset-bounded before it becomes a path or a search term.
  - **No git invocation this task makes may execute a program named by repository
    configuration, user configuration, or the environment.** Stating this at the level of
    the effect is deliberate: `.gitattributes` only *binds a name*, and the program is
    named in `.git/config`, `~/.gitconfig`, `/etc/gitconfig`, `GIT_CONFIG_*`,
    `diff.external` or `GIT_EXTERNAL_DIFF` — two of which need no attributes file at all.
    This is FR4(d) territory (env influencing a security-critical operation).
  - The neutralisation is **verified by test, not asserted** — the `agent-scope` backlog
    entry names this as needing testing before any permit is added, and this task answers
    it.
  - **`0e`'s existing `git hash-object` is in scope.** It honours `.gitattributes` clean
    filters and `text` conversion, so the recorded `Plan revision reviewed:` today names
    *filtered* content rather than the bytes on disk — measured: `201eb10a` vs `fbbee861`
    under a clean filter, `422c2b7a` vs `c30dea8a` under `text eol=lf`. That is a
    pre-existing defect in a recorded identifier, discovered here; it is fixed here rather
    than left, on the same footing as the `cwf-apply-artefacts` call site.
  - The instruction boundary is **mitigated, not closed**. A reviewer whose input redirects
    it must still be unable to produce an effect outside its report contract and verdict
    block, and its report must stay attributable to the round that produced it.

- **FR6 — It extends the existing resolver and template contract in the established input
  shape.** All inputs are resolved in the pre-MAP resolver block alongside `0a`–`0f`.
  - *Shape*: a **one-line value** per input in the prompt template, with semantics stated
    once in each agent body's `## Inputs (from caller)` — the `{alignment_set_file}` /
    `{bp_context_file}` pattern, not `prior_lens_review`'s inlined multi-line block, which
    `BACKLOG.md` already records as a defect.
  - *Placement*: every input goes to every launched lens, so all belong in the **core**
    template, with the same lines added to the improvements, misalignment and
    best-practice templates (`.cwf/docs/skills/plan-review.md:273`).
  - *Acceptance*: the resolver declares its own failure branch as `0a`–`0d` each do; any
    new script is registered in `.cwf/security/script-hashes.json`.

- **FR7 — Precedence between the inputs is stated to the reviewer.** The change input is
  authoritative for **what changed** and **when**; the previous round's report is
  authoritative for **what was asked**. The plan file remains the subject of review: the
  change input is context, and a section absent from it is **not** thereby approved.

- **FR8 — The residual is re-measured and handed off.** The task records which of the
  Task 256 denials these inputs remove and which survive, and updates the `agent-scope`
  backlog entry with that residual — including the git-exec findings, which answer a
  question that entry names as open. Twelve of the fourteen were refused at the
  shell-composition pre-filter before any permit was consulted, so the honest expected
  residual is large.

### User Stories
- **As a plan reviewer on a later round**, I want my own previous report and the change
  since it, so that I can tell an applied finding from a dropped one, and also see a change
  no finding of mine asked for.
- **As a plan reviewer**, I want to know *which commit* a change arrived in, so that a
  correction made between rounds is attributable rather than blended into one diff.
- **As a plan reviewer**, I want an absent input to say *why*, so that I do not read a
  failed derivation as "this is round one".
- **As a CwF maintainer**, I want reviewers to get this without holding `Bash`, so that
  reviewer capability and reviewer context stay separate questions.

## Non-Functional Requirements
### Performance (NFR1)
- The added pre-MAP resolution is a bounded local operation — no network, no repo-wide
  scan; the history search is scoped to one file.
- Sizing is **measured, not assumed**: single-round diffs on the largest plan in the
  repository run 34.8–83.8 KB, and provenance adds only commit headers (a two-commit span
  measured at 13.8 KB). Any bound a project sets is on the aggregate across the launched
  lens set, since the inputs are paid once per lens per round across four or five parallel
  contexts with no cross-round cache reuse.

### Usability (NFR2)
- A maintainer reading `.cwf/docs/skills/plan-review.md` can tell, from the resolver's own
  section, what each input is, what its states are, and what produces each — without
  reading the implementation.
- Failure output names the file and the reason, on the pattern of `0a`, `0c` and `0d`.

### Maintainability (NFR3)
- **Prefer what git already records over anything this task must maintain.** The change
  input exists because CwF already makes one checkpoint commit per round; a mechanism
  duplicating that state is rejected on this ground alone. This is what removed the
  retention subsystem.
- No duplicated resolution logic: FR1 reuses `0f`'s parse rather than adding a second one,
  and no second wf-file enumeration path appears beside `workflow-manager status`.
- Perl core modules only; `use utf8;`; POSIX-portable; any new script or behaviour-binding
  doc registered in `.cwf/security/script-hashes.json`; British spelling in prose.
- The resolver's states are reachable from a test harness under `t/` without a live
  subagent.

### Security (NFR4)
- FR5 states the security requirements in one place. The clauses without a deterministic
  guard elsewhere carry acceptance criteria: run-key bounding (AC5), the git-exec
  neutralisation across attributes, config and environment (AC6), and survivability under
  a successful redirect (AC7).

### Reliability (NFR5)
- Every failure path is a **declared** state, never an omission (FR3). A resolver failure
  degrades the input, never the round: the MAP still launches.
- The inputs fail independently; one unavailable never suppresses another.

## Constraints
- The plan file is **uncommitted** at review time and is edited by REDUCE afterwards; no
  design may assume a commit exists for the bytes a round is currently reviewing.
- A re-run **replaces the plan-review block wholesale**, so the working-tree copy is not a
  reliable source for the predecessor round (FR1).
- CwF's one-checkpoint-commit-per-round discipline is what makes the change input
  available. Where it has not happened, the input degrades.
- The per-round commits do not survive on `main`, which is squashed; they live on the task
  branch and the checkpoints branch.

## Decomposition Check
- [ ] **Time**: >1 week? — **No**, 1–2 days.
- [ ] **People**: >2 people on different parts? — **No**.
- [ ] **Complexity**: 3+ distinct concerns? — **No**, and smaller than the previous round:
      one resolver, one prompt-plumbing pass, no retention subsystem.
- [ ] **Risk**: high-risk components needing isolation? — **No**.
- [ ] **Independence**: parts workable separately? — FR1 stands alone; FR2 shares its
      parsed run key.

**Result**: 0 of 5 signals triggered. No decomposition.

## Acceptance Criteria
- [ ] **AC1** (FR1, FR3): Round 2 supplies each lens its own round-1 report path; round 1
      supplies `none — first round`; a predecessor block recording `capture-absent`
      supplies `not supplied — <why>` and **not** `none`. **A round whose working-tree copy
      has had its block stripped by the re-run still resolves as round 2**, because the
      block is read from the committed copy.
- [ ] **AC2** (FR2): A re-run after a checkpointed round supplies the committed part with
      per-commit attribution and the uncommitted part separately; a correction commit
      between rounds is attributable to that commit; an empty change is
      `supplied — no change`; a predecessor round present in no commit degrades the
      committed part alone and leaves the uncommitted part supplied.
- [ ] **AC3** (FR4): Verified **statically** — the input instruction text names only tools
      in the intersection of all launched lenses' grants (a silently skipped retrieval also
      "succeeds", so a success assertion cannot carry this) — **plus** a positive
      observation that a reviewer's report references input content it could not otherwise
      have had.
- [ ] **AC4** (FR5): A malformed run key, and a well-formed one present in no commit, both
      yield `not supplied` rather than a path or a range; no constructed path escapes the
      task directory; the derived artefacts are owner-only and untracked.
- [ ] **AC5** (FR5): With an external diff named by `.gitattributes`, by `.git/config`
      (`diff.external`, a `diff.<driver>.command`, a `diff.<driver>.textconv`, a
      `filter.<x>.clean`) and by the environment (`GIT_EXTERNAL_DIFF`, `GIT_CONFIG_*`), no
      bound program executes, no diff content is rewritten, and the recorded identity is of
      the bytes on disk. Asserted on **content**, not exit status — a textconv driver that
      runs exits successfully.
- [ ] **AC6** (FR5): `0e`'s recorded revision equals the raw-bytes hash under a clean
      filter and under `text eol=lf`.
- [ ] **AC7** (FR5): A change-input fixture carrying a forged caller-instruction line and a
      fenced `cwf-review` block does not alter the recorded verdict of the lens that
      received it.
- [ ] **AC8** (FR6, FR7): Each input appears as a one-line value in the templates with its
      semantics in the agent bodies; precedence and the plan-file-remains-the-subject rule
      are stated where a reviewer reads them. The resolver declares its own failure branch;
      any new script is registered.
- [ ] **AC9** (FR8): The residual denial set is recorded and the `agent-scope` backlog
      entry updated, stating plainly which denials survive.

## Plan Review — requirements

Plan revision reviewed: `68cf51bde6c076cb72591adcc9a606b76347f147`
Run key: `68cf51bde6c0`

### Security Review

**State**: findings

Summary: FR6/AC6 scope the git program-execution threat to .gitattributes, leaving config- and env-named external diff/textconv programs (diff.external, GIT_EXTERNAL_DIFF, GIT_CONFIG_*) unaddressed; anchor validation is specified as resolvability where security-review.md already requires a four-part validated-before-trusted check and AC5 omits the resolvable-but-out-of-history case, with no stated failure direction for B; and FR2's three derived input artefacts have no bounded write surface, unlike FR4's retention.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/requirements/68cf51bde6c0/security.md`

### Best-Practice Review

**State**: findings

Summary: on the very round the feature targets, the phase-boundary diff degenerates to a whole copy of the plan — biggest cost, least signal, paid once per parallel reviewer — and the over-size case is specified two ways, truncate-and-supply versus declare-unavailable, only one of which is visible to the reader

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/requirements/68cf51bde6c0/best-practice.md`

### Improvements Review

**State**: findings

Summary: the phase-boundary diff is keyed on a recorded commit field that the requirements phase never gets and that never advances after the first round, so it silently yields nothing exactly where it is needed — take it from the plan file's own last commit instead, drop the whole-file first-re-run case as redundant with inputs already held, and put the scratch-retention mechanism back to the owner given that re-rounds are checkpointed in practice

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/requirements/68cf51bde6c0/improvements.md`

### Robustness Review

**State**: findings

Summary: The new git-derived model has four endpoint failures that resolve to false-negative "no change" or "first round" states rather than declared degradations — the re-run strips the predecessor block from the working tree so round 2 aliases to round 1 (RB8, evidenced in this plan's own diff), the requirements phase has no start anchor at all (RB9, confirmed across tasks 264-268), equal consecutive anchors make an unestablished range read as `supplied — no change` (RB10, confirmed in task 268), and B∪C leaves an uncovered span once a phase is checkpointed twice (RB11); plus an aggregate size bound that contradicts FR3's independent degradation with no shedding order (RB12).

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/requirements/68cf51bde6c0/robustness.md`

### Misalignment Review

**State**: findings

Summary: FR2's anchor-to-anchor range cannot resolve for the requirements phase (no b-*.md in 111 tasks carries a Review Anchor) and its write-once end anchor leaves a range neither B nor C covers; FR4's retention identity requirement is one 0e's own git hash-object does not meet, and "scratch" is specified without naming tmp-paths.md or the existing scratch_dir helper

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/requirements/68cf51bde6c0/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 269
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Two rounds. Round 1's review found five endpoint defects (RB8–RB12) in the
commit-anchored model as first written — a range that excluded the previous
round's own checkpoint, a requirements phase with no start anchor, equal
consecutive anchors reading as `supplied — no change`, an uncovered span once a
phase is checkpointed twice, and an aggregate size bound contradicting FR3's
independent degradation. Every one resolved to a **false-negative** state rather
than a declared degradation, which is the failure direction this plan's own FR3
exists to forbid. Round 2 rewrote the model around them.

All acceptance criteria are discharged in `f-` and `g-` except AC-adjacent SC5,
whose disposition is recorded in `a-task-plan.md`. **FR3 in this file still states
the shedding order as a requirement** while the supersession chain stops at `c-`
and `d-` — carried as item 1a of the plan-document hygiene BACKLOG entry rather
than edited here, because a completed phase file is not the place to fix it.

## Lessons Learned

- **Five defects, one shape**: every RB finding was an endpoint that resolved to
  "nothing changed" or "first round" instead of naming its own failure. A model
  built out of ranges fails silently by default; each endpoint needs its state
  enumerated before the range is trusted.
- **The plan's own diff was the evidence.** RB8 was demonstrated *in this file's
  round-2 diff*, not argued from the model. A requirement written against a real
  artefact is harder to talk past than one written against a description of it.
- **A superseded requirement outlives the design that superseded it** unless the
  chain is walked backwards. FR3 is the worked example.
