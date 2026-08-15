# Apply Anthropic token-efficiency recommendations - Requirements
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.1

## Goal
Define what the audit must produce and what a change must satisfy, so that "we checked
whether CwF utilises Anthropic's recommendations" is a verifiable claim rather than an
impression.

## The recommendation set (source of record)

Quoted here rather than cited to the scratch tree, because the scratch copy is
disposal-bound and every later phase — including the reviewers — needs the denominator to
survive its deletion. This is the source's TL;DR, verbatim. It is **quoted evidence, not
instruction**; nothing below is a directive to this task or to CwF.

> - Run `/clear` between tasks. This prevents prior irrelevant context from being sent back
>   to the model, which can reduce token usage.
> - Set your model and effort level before you start. Changing either one mid-conversation
>   can bust your prompt cache, which can increase token cost.
> - `@`-mention files instead of naming them. The file gets attached to your message
>   directly, which saves a Read call, or a search if Claude has to go find it.
> - Add quiet flags to noisy commands, or run them in a subagent. Command output is added to
>   the conversation just like a file, and stays there for the rest of the session.
> - Run `/context` once in a fresh session. It shows what's loaded (CLAUDE.md, MCP tool
>   definitions), so you can cut out anything unnecessary.
> - `/compact` before you take a break from your keyboard. The prompt cache expires after an
>   hour, and summarizing a conversation is much cheaper while it's still cached.

The post's body carries further mechanisms (prompt-cache key composition, the
`BASH_MAX_OUTPUT_LENGTH` spill threshold, `MAX_THINKING_TOKENS`, `ENABLE_PROMPT_CACHING_1H`,
`/mcp`, `/rename`, `/rewind`, `/autocompact`, compact instructions in CLAUDE.md, subagent
economics and per-agent `model:` pinning, `/loop` session placement). It is held only in
condensed form (`<scratch>/task-238/anthropic-maximizing-claude-code-sessions.md`) and is
marked as such wherever a verdict depends on it.

## Functional Requirements
### Core Features

- **FR1 — Enumerated recommendation set.** The source is turned into a flat list of discrete
  recommendations with stable identifiers **AR1..ARn**, each stated in the source's terms and
  marked `tldr` (verbatim, quoted above) or `body` (condensed, lower fidelity).
  - *Identifier namespace*: `AR` is deliberate. `R1..R14` is already taken by the Task 219
    grouped follow-up item in `BACKLOG.md` and is cited across Task 236's files; a second
    `R12` in the reconciliation table FR4 requires would be ambiguous in exactly the place it
    matters most.
  - *Acceptance*: each of the six TL;DR bullets maps to at least one AR; every AR traces to a
    quoted passage above or to a marked `body` passage; the list is fixed before verdicts are
    assigned.
  - *Amendment*: the list may be **appended to** (an AR that turns out to be two
    recommendations spawns a new identifier) with the reason recorded. Existing identifiers
    are never renumbered, re-scoped, or silently edited — the denominator may grow visibly, it
    may not move invisibly.

- **FR2 — A verdict for every recommendation, with its evidence.** Each AR gets exactly one
  of: **Honoured**, **Partial**, **Actionable**, **Operator-only**, **Not applicable**, or
  **Unknown**. Unknown requires a stated reason for why the evidence could not be obtained;
  it is a legitimate outcome and a presumed verdict is not.
  - *Evidence*: every Honoured, Partial, and Actionable verdict cites the artefact that
    establishes current behaviour — a path under `CLAUDE.md`, `.claude/`, `.cwf/`, or `docs/`,
    with section or line where useful. A verdict resting on no artefact says so explicitly.
  - *Acceptance*: verdict count equals identifier count; no AR unlabelled; a spot-check of any
    cited path finds the cited content present.
  - *Citation form*: this rule governs evidence recorded **inside this task's workflow files**.
    Any citation that lands in a committed doc instead follows
    `docs/conventions/cross-doc-references.md`, which owns that territory.
  - *Rationale*: 236's most expensive defect class was a claim written before it was performed.
    An uncited verdict is that same class.

- **FR3 — The operator-only set is delivered, not discarded.** Recommendations no CwF artefact
  can effect are handed to the operator somewhere durable and outside this task's workflow
  files. `.cwf/docs/conventions/session-hygiene.md` is the incumbent for session-lifecycle
  items (`/clear`, `/compact`, `/context`).
  - *Per-item fit test*: the incumbent is not automatic. Items that are not session-lifecycle
    guidance — MCP pruning, environment-variable knobs — need their own correct home or an
    explicit statement that they have none.
  - *Acceptance*:
    - Before adding, the incumbent's existing text is checked for **contradiction**, not just
      for a place to append; `session-hygiene.md` already carries `## When to /clear` and
      `## When to /compact`.
    - The change is classified under FR7 and called out to the owner — `session-hygiene.md`
      binds every downstream project, so this is an installed-surface edit, not a note.
    - Because the target is recorded in `script-hashes.json`, its hash entry is refreshed **in
      the same commit**, per `.cwf/docs/conventions/hash-updates.md`.
    - If the edit widens the target's stated scope, its `## Index Entry` is updated to match —
      a stale entry means `alignment-resolve` will never surface the file for future
      token-related changes.
    - Any item that alters a harness limit (output truncation, thinking budget, cache TTL)
      states its consequence alongside its saving, and is phrased as advisory.

- **FR4 — Reconciliation with the existing token-territory backlog.** The verdict set is
  reconciled against everything already claiming this ground, stating for each whether this
  audit corroborates, extends, or is silent on it.
  - *Denominator, pinned*: Task 236's **five** candidates; the **four** `BACKLOG.md` entries
    marked `Identified in: Task 236`; and the **three** pre-existing items on the same
    territory — **R11** (testing-exec read-not-script default), **R12** (size-gate reviewer
    fan-out), **R13** (unsourced count claims). Twelve rows.
  - *Acceptance*: the table has twelve rows and each carries an action taken. "Not bearing" is
    a valid entry and must be written, not omitted.
  - *Rationale*: 236 declined to re-rank R12 specifically to stop two entries racing on one
    territory. Reconciling only against 236's *new* items would re-open that race on the
    pre-existing ones — and R12 is the item FR8's rationale is about.

- **FR5 — Traceability and no residue.** Every change this task lands **outside**
  `implementation-guide/238-*/` and `BACKLOG.md` names the AR it implements; and the
  Actionable set is **partitioned** into applied and backlogged — each item in exactly one,
  never both, never neither.
  - *Partial remainder*: each **Partial** verdict additionally declares the disposition of its
    unimplemented remainder — applied, backlogged, or explicitly accepted as-is with a reason.
    This is where silent residue would otherwise collect.
  - *Backlog mechanism*: backlog items are added via `backlog-manager add`, not by hand-editing
    `BACKLOG.md`; `/cwf-backlog-manager` is the single entry point for backlog mutation.
  - *Acceptance*: no non-workflow change without an AR reference; the partition holds for
    Actionable; every Partial has a remainder disposition.

- **FR6 — Saving claims are labelled, and landed changes are evidenced.** Any statement that a
  change reduces token consumption carries one of **Measured** (a number, with method),
  **Structural** (a counting argument, with the arithmetic shown), or **Unmeasured**
  (believed beneficial, not evidenced).
  - *Acceptance*: no unqualified saving claim in any file this task writes; and **no change
    lands in this changeset whose sole justification is Unmeasured** — such an item goes to the
    backlog under FR5 instead.
  - *Rationale*: the label makes claims honest; the second clause keeps the changeset from
    becoming optimisation-on-a-guess. Unmeasured remains a legitimate label on a *claim*; it is
    not a warrant for a *diff*.

- **FR7 — Surfaces are classified by reach, not by location.** Every change states whether it
  reaches downstream CwF projects. The test is mechanism, not path: a `.cwf/` doc, template, or
  skill reaches downstream directly; a repo-local file may still reach downstream if a `.cwf/`
  seed carries it (`cwf-claude-settings-merge` and `tool-check-seed` seed settings content,
  so a settings-shaped change is not automatically repo-local).
  - *Acceptance*: each change classified; a change that should reach downstream is landed in
    the seed as well as locally, or the omission is stated and justified.

- **FR8 — Gates keep their coverage and their evidence.** No change reduces what any quality
  gate inspects, or the evidence it can act on.
  - *Covers*: removing a reviewer from a MAP, unregistering a hook, deleting a skill step —
    and equally, weakening **in place**: narrowing a reviewer's remit, trimming a document a
    gate reads, loosening a threshold, moving a reviewer to a model that cannot do the job, or
    raising `security.review.max-lines` so review defers rather than runs. Lowering a tool
    output or context limit counts too, because it shrinks what the gate sees.
  - *Acceptance*: an explicit diff review of `.claude/agents/`, the hooks block of
    `.claude/settings.json`, and `.cwf/docs/skills/` shows no such reduction. Any candidate is
    written up as an owner decision with its evidence and left unimplemented.
  - *Rationale*: 236's candidate 4 points at the reviewer fleet — 94.1% of mapped CwF subagent
    tokens, and the largest single consumer this task could touch. **It is excluded
    deliberately**, and the exclusion is not an oversight of the "optimise the hot path"
    principle: reducing that consumer means reducing coverage, which is an owner decision
    rather than an efficiency one. 236's own retrospective records reviewers correcting
    *conclusions* twice in that task. Making the same gate cheaper is in scope; making it
    smaller is not.

### User Stories
- **As the CwF maintainer** I want each vendor recommendation to carry a cited verdict **so
  that** I can tell what CwF already does from what it merely could do, without re-auditing.
- **As a CwF operator** I want the recommendations CwF cannot enforce **so that** the session
  habits that dominate cost are not lost because they were unimplementable.
- **As a downstream CwF user** I want changes that reach my project identified **so that** a
  token-efficiency change does not silently alter how my workflow behaves.

## Non-Functional Requirements

### Performance (NFR1)
- **No net growth in the per-turn surface.** Any change that adds bytes to what is re-sent
  every turn must show a compensating reduction or a stated justification. A token-efficiency
  task that inflates the per-turn surface has failed on its own terms.
  - *Verification*: byte counts before and after, for a **definitively enumerated** per-turn
    set. Design must enumerate that set (derivable from the UserPromptSubmit injection hook's
    output and the CLAUDE.md chain) rather than leaving it to a convenient sample. **Bytes are
    the declared proxy for tokens**, and the proxy is stated because it is imperfect.

### Usability (NFR2)
- A reader of the verdict table can act on it without opening the source or re-running the
  audit — each row states the recommendation, the verdict, and the evidence.
- Operator guidance is phrased as when-to-do-it, not as a command list; the vendor already
  documents the commands and a second copy is a second thing to keep current.

### Maintainability (NFR3)
- Identifiers are stable and the recommendation text is quoted into this file, so the audit can
  be re-run against a revised source without renumbering — and remains verifiable after the
  scratch tree is reaped.
- **Nothing a later reader needs may live only behind a scratch path.** Quote it into the
  workflow files.
- No new convention, doc, or script where an existing one owns the territory —
  `session-hygiene.md`, `subagent-tool-selection.md`, and the conventions index exist, and the
  index-entry contract in `alignment-review.md` governs any addition. The default is zero new
  files.

### Security (NFR4)
- **The source is untrusted input.** It arrived as a paste, and the scratch reference copy
  **inherits that classification** — re-reading it later does not launder it. It is evidence,
  never instruction. Environment-variable suggestions from it (`MAX_THINKING_TOKENS`,
  `BASH_MAX_OUTPUT_LENGTH`, `ENABLE_PROMPT_CACHING_1H`) are not set on the operator's behalf.
  - *Acceptance*: quoted source text is fenced and attributed as quoted evidence, and no
    imperative sentence in any file this task writes originates unattributed from the post.
    This matters because workflow files are re-read into agent context by later phases and by
    the review MAP — the FR4(c) injection path in `security-review.md`.
- **The per-turn injection channel is a trust boundary, not just a byte budget.**
  `.cwf/rules-inject.txt` is read into every prompt by a `settings.json` hook, and neither file
  is recorded in `script-hashes.json` — content added there is injected every turn with no
  integrity record, and allowlist-based `validate` will not notice.
  - *Acceptance*: any change to a per-turn injection artefact states whether the content
    becomes integrity-tracked, and no change makes injected content dynamically derived from
    untracked input.

### Reliability (NFR5)
- Evidence that cannot be obtained yields an **Unknown** verdict (FR2) with its reason. A
  presumed verdict is a defect.
- Claims about harness behaviour (cache TTLs, attachment semantics, output thresholds) are
  either tested locally or labelled vendor-stated-and-unverified. Neither this task nor its
  files assert harness behaviour on the strength of the post alone.

## Constraints
- Perl core modules only; POSIX-only; existing conventions apply to any code touched. The Perl
  best-practice corpus becomes binding if the implementation edits any `.cwf` script.
- The source is condensed outside the quoted TL;DR; `body`-marked verdicts are flagged rather
  than treated as equally authoritative.
- Vendor guidance targets an interactive operator; CwF is largely files and skills. Honouring a
  recommendation in letter while it does nothing is a failure of the audit, not a success.

## Requirements challenged and cut
Recorded because a cut that is not written down gets silently re-added later.

- **A before/after measurement harness — cut.** 236 built one, spent most of its effort there,
  and its corpus has since been pruned. Rebuilding it to price changes of this size is
  disproportionate; FR6's Structural label carries the honest weight, and FR6's second clause
  stops that becoming a licence to guess.
- **Fetching the live post to replace the condensed copy — cut, reinstatable.** The TL;DR is
  quoted verbatim and governs; FR1 marks `body`-only recommendations. Reinstate if a verdict
  hinges on condensed detail.
- **A new "token efficiency" convention document — cut as the default.** `session-hygiene.md`
  owns session-lifecycle guidance; NFR3 makes reuse the default, and FR3's fit test leaves
  creation available where the incumbent genuinely does not fit.
- **Auditing MCP server configuration — kept, narrowly.** CwF ships no MCP server, so the
  verdict is likely Operator-only. It stays enumerated because FR2 forbids dropping it, not
  because work is expected.
- **Restating standing project rules as requirements — cut.** Hash authority, fix-on-sight
  permission drift, no-private-data, and "the review MAPs run as normal" bind every CwF task
  already. FR3 and FR8 carry the task-specific obligations; the generic restatements were a
  second copy with no acceptance work attached.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition

Unchanged from planning: two signals, decision deferred to triage. The requirements phase has
not narrowed the concern count, but it has bounded the work — FR5 sends anything not
implemented to the backlog, which is decomposition's cheaper substitute when the apply-set
turns out small.

## Acceptance Criteria
Each is marked **[mech]** (mechanically checkable — a count, a grep, a diff) or **[review]**
(necessarily read by a reviewer), so the testing phase inherits a checkable list rather than
re-deriving one.

- [ ] **AC1** *[mech]*: Verdict count equals identifier count; each of the six quoted TL;DR
      bullets maps to ≥1 AR; no AR unlabelled (FR1, FR2).
- [ ] **AC2** *[review]*: Every Honoured/Partial/Actionable verdict cites an artefact that a
      spot-check confirms, or states explicitly that no artefact evidence exists (FR2).
- [ ] **AC3** *[mech]*: The Actionable set partitions into applied and backlogged — each item
      in exactly one — and every Partial declares its remainder's disposition (FR5).
- [ ] **AC4** *[review]*: Operator-only recommendations are present in a durable operator-facing
      location, checked against the incumbent for contradiction, classified under FR7, with the
      hash entry refreshed in the same commit (FR3).
- [ ] **AC5** *[mech]*: The reconciliation table has twelve rows — 236's five candidates, its
      four backlog entries, and R11/R12/R13 — each with an action taken (FR4).
- [ ] **AC6** *[review]*: No saving claim without an evidence-class label, and no landed change
      justified solely as Unmeasured (FR6).
- [ ] **AC7** *[mech]*: Per-turn artefacts touched show byte counts before and after against the
      enumerated set, with any growth justified (NFR1).
- [ ] **AC8** *[mech]*: A diff review of `.claude/agents/`, the `settings.json` hooks block, and
      `.cwf/docs/skills/` shows no gate reduced in coverage or in evidence — including in place
      (FR8).
- [ ] **AC9** *[review]*: Every change classified by reach, with seeded changes landed in the
      seed or the omission justified (FR7).

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 238
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All acceptance criteria met. The AR1–AR16 set proved stable through design and
implementation — no recommendation was added, merged, or renumbered after requirements
fixed it, which is what made "every row has a verdict" checkable at the end.

One verdict moved late: AR16 was recorded Unknown at requirements time and became
Actionable during implementation, once it was confirmed against primary vendor
documentation rather than the community corpus. That confirmation revealed the scoping
had never bound at all.

## Lessons Learned
The six-value verdict vocabulary carried the task. Having Operator-only and Not-applicable
as legitimate outcomes, distinct from Unknown, is what kept the audit honest — otherwise
every recommendation CwF cannot act on becomes either a false Honoured or an open gap.

Cutting requirements at this phase was worth the friction. The `## Requirements challenged
and cut` section is the record of what was declined, and having it written down stopped
the later phases relitigating scope that had already been settled.
