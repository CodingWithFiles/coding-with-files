# Admit reviewer git history and composed reads - Implementation Plan
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.1
- **Review Anchor**: 85bdd658d73b397f5a99a6e9bcee44d01369a327
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Admit reviewer git history and composed reads following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Measured before planning

Two checks changed what this plan contains:

- **FR8 is mostly already discharged.** Task 257 corrected the record by **annotation**
  rather than replacement — `CHANGELOG.md` records that it "records Task 256's wrong
  conclusion as wrong rather than silently replacing it", Task 256's `h-rollout.md` now
  says the set is too narrow "by a **measured**" margin, and `j-retrospective.md` keeps
  its original unquantified claim with an explicit supersession line beneath it. So the
  work here is **verification**, not editing, and the owner decision recorded in
  `b-requirements-plan.md` § "Owner decisions" largely dissolves: the two finished wf
  files need no edit under the annotation approach already taken.
- **The bare-name corpus sites are three, and their shapes differ.**
  `cwf-agent-shared-rules.md:76` and `subagent-tool-selection.md:147` are anti-pattern
  table cells naming *subcommands* (`section` / `sections` / `frontmatter`), not command
  lines; `subagent-tool-selection.md:114` is the one prose site giving a bare-name
  invocation shape. Only the last is a candidate invocation a reviewer might copy.
- **Re-measured against the *derived* corpus, and the first measurement was wrong.**
  Corpus membership comes from `script-hashes.json`, and against that set:
  `.cwf/docs/tool-check-rules.md` is **not recorded** — so the fenced `"regex": "wc -l …"`
  sample that was D7's entire justification for routing through `fence_map` is not in the
  corpus at all; while `.cwf/docs/glossary.md` (recorded) carries unfenced occurrences at
  `:503` and `:525`, and `.cwf/docs/reference/cwf-markdown-reader.md` carries several.
  Those are **term-of-art mentions**, not invocations. Two consequences: fence-skipping
  buys nothing on the case it was chosen for, and the real discriminator the check needs
  is *invocation versus mention* — which is precisely the membership property D7 required
  the design to name and did not. See § "Owner decisions carried into this phase".

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/plan-round-resolve` — source-path history mode (D5): new
  CLI input for caller-named paths, in-helper path validation via
  `CWF::Common::path_contained` plus the leading-`-`, pathspec-magic and `--`-separator
  refusals (D5a), committed-history capture reusing `capture_git` with the existing
  hardening, per-artefact and aggregate byte bounds, and the eight one-to-one dispositions
  from the design's interface table.
- `.cwf/docs/skills/plan-review.md` — step 0 gains the derived source paths and their
  dispositions, **and states the provenance rule** (derived from the plan's citations,
  never from reviewer output, never repaired by the agent) alongside the 0d exception; the
  prompt templates carry the new input the way they already carry the plan-change records;
  the reviewer-facing text says a history need the derivation missed is **reported as a
  finding**, not requested mid-round.
- `.cwf/lib/CWF/MarkdownParser.pm` — receives `extract_path_tokens` (D5b), so the path-token
  classification has one definition rather than two that must agree.
- `.cwf/scripts/command-helpers/plan-mechanical-check` — uses the lifted extractor; a pure
  move, and its existing findings must be unchanged.
- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` — `DENY_REASON` gains the canonical
  invocation shape (D2). The rule table, `ARG`/`ARGS`, `shell_composition()` and the gate
  order are **not** touched.
- `.cwf/docs/conventions/subagent-tool-selection.md` — canonical repo-relative invocation
  at the `**Obtaining sizes**` site; reference `shell-hygiene.md` § "Launch subagents from
  the project root" for the cwd guarantee instead of restating it.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — its lines 25–33 give copyable usage
  shapes with **no program path**, which is the shape D1 exists to remove. (Its line 76 is
  an anti-pattern subcommand cell and is deliberately left alone.)
- **The five `.claude/agents/cwf-plan-reviewer-*.md` definitions** — a caller-supplied path
  input is only readable because the agent's `## Inputs (from caller)` declares it; Task
  269 put `plan_change_committed` in all five for exactly this reason. Without this the
  history artefact is prepared, bounded, hardened — and correctly ignored.
- `.cwf/docs/skills/best-practice-review.md` — owns its own prompt template, which
  `plan-review.md` delegates to; the new input must appear there too.
- `.cwf/docs/tool-check-rules.md` — **register it in `script-hashes.json`** (owner's call,
  inlined here rather than deferred: it is one manifest entry, not a task). It is the
  shipped documentation for the permitted set and is currently unrecorded, so nothing
  signals when it goes stale. Record it at the permission other `.cwf/docs/` entries carry
  (`0400`; recorded modes are a ceiling, owner bits only). Separately check whether the
  amended `DENY_REASON` makes any of its text stale — it documents that widening
  `agent-scope` is a hand-edit with "no guided repair", which the amendment does not change
  (the reason still names no repair, only an invocation) — and record the answer either
  way.
  - **Consequence, and it reverses an earlier conclusion**: registering the file puts it in
    the derived corpus, which brings its fenced JSON `"regex": "wc -l …"` rule fragment
    into D7's scope. That sample is excluded by D7's **literalness** clause, not by
    fence-skipping — fences now carry the canonical instructed forms and must not be
    skipped.
- `.cwf/docs/glossary.md` — § "plan change input" is the terminology home for
  helper-derived reviewer inputs; a third input class with new artefacts and a new
  disposition vocabulary belongs there. It is hash-recorded and is an alignment source, so
  a stale entry degrades every later review.

### Supporting Changes
- `t/agent-scope-lint.t` — the corpus↔permit check in both directions (D7), the
  per-occurrence complete-and-literal discriminator, and the counted-exclusion rule; plus
  the fourteen-call replay (D8). No carve-out and no fence-skipping — both were needs of
  decisions since withdrawn.
- `t/plan-round-resolve.t` — the new mode: validation refusals, each disposition, the
  bounds, and the FR5 vector-class cases.
- `.cwf/security/script-hashes.json` — re-record **every changed file that is recorded in
  it**, which includes `AgentScope.pm` and the five agent definitions. The
  hash-record-versus-gitignored-layer collision is gone with D2: nothing this task writes
  is unrecordable.
- `.claude/settings.json` — **no longer touched.** The deny-write rule went with D2, and
  with it the problem that its only writer (`cwf-claude-settings-merge`) has
  `merge_allow`/`merge_hooks` and no deny path at all, so the protection would have
  reached no consumer project.
- `CHANGELOG.md`, `BACKLOG.md` — release entry; retire the backlog entry this task closes.

<!-- No named symbol is deleted. The design's earlier `CWF::GitCapture` was never
     created, so there is nothing to sweep for. -->

## Implementation Steps

### Step 1: Corpus canonicalisation and the cwd reference (D1, FR6)
- [ ] Replace the bare-name invocation at `subagent-tool-selection.md:114` with the
      canonical repo-relative form, written as a copyable string.
- [ ] Check the two anti-pattern cells: they name subcommands, not command lines. Leave
      them, and record *why* they were left, so the next reader does not read the
      inconsistency as an oversight.
- [ ] Replace any restatement of the cwd guarantee with a reference to
      `shell-hygiene.md` § "Launch subagents from the project root".
- [ ] Confirm no shipped instruction tells a bounded reviewer to run a composed command.

### Step 2: The corpus↔permit check (D7, FR2)
- [ ] Register `.cwf/docs/tool-check-rules.md` in `script-hashes.json` first, so the corpus
      is complete before the check is written against it.
- [ ] Write the failing test first: an instructed canonical form with no permit fails; a
      permit with no instructed form is reported. **No carve-out** — D2's withdrawal
      removed the only permit that needed one.
- [ ] Implement the scan in `t/agent-scope-lint.t` over **every** file recorded in
      `script-hashes.json`, discriminating **per occurrence**: an occurrence counts when it
      is complete (program, subcommand where applicable, at least one argument position)
      and literal enough to run. A `<file>` placeholder is an argument position; a regex
      fragment or JSON-escaped string is not.
- [ ] **Do not skip fenced regions**, and do not use `fence_map` here — D1 puts the
      canonical copyable invocations inside fences, so skipping them would exclude the very
      thing being checked. The literalness clause is what excludes the fenced rule fragment
      in `tool-check-rules.md`.
- [ ] Test both discriminations explicitly: `glossary.md`'s unfenced
      `` `cwf-markdown-reader section` `` is a **mention** and is not checked; the fenced
      `"regex": "wc -l …"` sample is **not literal** and is not checked; a fenced canonical
      invocation **is** checked.
- [ ] Report the excluded-occurrence count; fail when a document excludes every occurrence
      of a form it also instructs.
- [ ] Resolve the subject through the hook's own layer list; fail on seed/effective
      disagreement.
- [ ] Record the accepted false negative at the point of derivation: an incompletely
      written instruction reads as a mention and escapes the check.

### Step 3: The self-correcting denial (D2, FR1) — replaces the withdrawn permit
**Owner decision taken**: the absolute helper path is never admitted. The generated
project-local rule, its writer, the deny-write rule and the untracked assertion are all
withdrawn. What remains is one constant.

- [ ] Test first, and test the **emission path**, not just the string: a subagent Bash
      call that matches no rule receives a deny reason containing the canonical invocation
      shape. This is the assertion that would have caught the original error — per-rule
      `guidance` is never emitted on a no-match deny, so a test that only inspects rule
      bodies passes while the reviewer sees nothing.
- [ ] Test the boundary: the reason names **no** writable layer file and **no** value that
      disarms the plugin (DD7). A regression here is a directed disarm recipe handed to the
      party under restriction.
- [ ] Test that the reason is still a fixed token — no part of `tool_input` is interpolated.
- [ ] Amend `DENY_REASON` in `AgentScope.pm`. Keep it generic: it is emitted for **every**
      no-match denial, not only this one.
- [ ] Confirm the pre-filter and oversize reasons are untouched — they are separate
      constants for a reason, and neither should learn an invocation shape that cannot help
      a composed or over-long command.

### Step 4: WITHDRAWN (D3, FR9)
No staleness detector is built. This task changes no rule in any layer, so nothing it
ships travels the create-once channel a detector would watch; `DENY_REASON` is a plugin
constant delivered with the code. `tool-check-seed` and `pretooluse-bash-tool-check` are
untouched, and `tool-check-rules.md` needs no edit for this step.

- [ ] Record the create-once delivery gap in `BACKLOG.md` — real, unchanged, and binding
      on any future task that edits a seed rule. Recorded so the withdrawal is not a loss.

### Step 5: Source-path history (D5, D5a, D6, D6a, FR4, FR5)

**The validator is accept-only, not a reject list.** The predicate is an `\A…\z`-anchored,
`/a`-restricted match for a plain repo-relative path, applied **before** `path_contained`.
Git pathspec magic is open-ended (`:(icase)`, `:(literal)`, `:(top)`, `:/`, the `^` short
form, …), so an enumerated refusal is stale by construction. The forms below are **test
vectors proving the predicate rejects them**, never the rejection mechanism.

- [ ] Test first, validation before capture — each refused with a **class token** reason,
      each distinguishable from an empty history: leading `-`; pathspec magic
      (`:(exclude)`, `:!`, `:(glob)`, `:(attr:…)`, and at least one form not in this list);
      containment escape; symlink escape; absolute path; directory; duplicate path; more
      than N paths; a path deleted between HEAD and now (**must not** read as `no change`);
      and a path containing a newline, CR or NUL.
- [ ] **Charset bound, and it is a control-channel defence, not hygiene.** The helper's
      stdout is a `- key: value` block the SKILL substitutes verbatim, so a path containing
      a newline forges a second disposition line and can override an input the caller
      declared. The bound is applied before any value can reach an output line, and the
      forged-line case is a test vector.
- [ ] **Every reason is a fixed literal or class token.** `plan-round-resolve`'s header
      already requires this — these strings reach five reviewers' prompts through the one
      channel built to be trusted, and these paths are shaped by content under review.
      Assert that no rejected input ever appears in its own rejection message.
- [ ] Test each disposition in the design's table, including the shallow-clone probe and
      the rename case, plus two rows the design lacks: **aggregate bound exhausted** and
      **path cap exceeded**. Neither may render as `no change`.
- [ ] Test the FR5 vector classes: exec-capable, silent-rewrite, environment-injected.
- [ ] Implement the mode: the accept-predicate then `path_contained` against the resolved
      root, `--` separator, caller-fixed revision range, committed-history capture only
      (**no invocation refreshes the index**; every artefact is diff output), artefacts
      under `CWF::Common::scratch_dir`.
- [ ] **Failure degrades, never exits.** The earlier `croak` instruction is **withdrawn**:
      it came from a module boundary D6 deleted, and it contradicts this helper's argued
      contract that a scratch, git, output or predecessor failure is exit 0 with a declared
      state — the sibling helper's exit-1 is called out in the header as the thing not to
      copy. A `croak` in step 0 would strip **all five** reviewers of every input, not just
      the history. Use `not supplied — capture failed: <class token>`, and test that a
      forced capture failure still yields a complete, exit-0 resolve for every other input.
- [ ] **Reuse the existing per-artefact bound** (`workflow.plan-review.change-max-bytes`,
      applied by `write_artefact`, which already emits the `# BOUNDED:` trailer and the
      `bounded at <n> bytes` marker). Only the aggregate cap and the path cap N are new
      fixed values — a second hard-coded per-artefact bound beside a configured one would
      give an operator a knob that no longer lowers what it says it lowers.
- [ ] Record D6a's accepted `include.path`/`includeIf` residual **in the helper header**,
      beside the existing environment-scrub and fsmonitor invariants — that is where the
      next reader looks, and the design requires it recorded at the point of derivation.
- [ ] Thread the input and dispositions through `plan-review.md` step 0, the prompt
      templates, the five agent definitions and `best-practice-review.md`.
- [ ] **Derive the path set (D5b).** Lift `extract_path_tokens` from
      `plan-mechanical-check` into `CWF::MarkdownParser`, which already owns markdown
      scanning; both helpers then classify path tokens by one definition. Keep the tokens
      that resolve **and are tracked at HEAD** — the inverse of the gate's current filter,
      which keeps the ones that do not resolve. Document order, capped at N.
- [ ] Test the derivation independently of the capture: a plan citing a tracked path, an
      untracked path, a non-existent path, a URL, a glob, an absolute path, a pathspec, a
      `<placeholder>`, and more than N tracked paths. Assert the extractor lift is
      behaviour-preserving for `plan-mechanical-check` — its existing findings must not
      change.
- [ ] Record the **explicit exception** to step 0d's "never taken from a path read out of a
      plan file", with its reason: that rule protects paths an agent would read as
      instructed, whereas this path is validated by the helper, never executed as command
      text, and only selects which repo bytes a reviewer is shown.

### Step 6: The fourteen-call replay (D8, FR7)
- [ ] Replay the recorded commands through the plugin's own `load()`/`verdict()`; record
      the deciding gate per call; reconcile counts in band; assert the ten with tool
      substitutes stay denied.

### Step 7: Record verification (D9, FR8)
- [ ] Verify the one artefact not yet checked: the `BACKLOG.md` entry. The other three are
      measured in § "Measured before planning" — cite that rather than re-running it.
- [ ] Only if one is genuinely uncorrected: route a wf-file change through its owning skill.
      **The owner decision is made moot by the check passing, not taken by it** — if a
      correction turns out to be needed, surface it rather than deciding scope here.

### Step 8: Integrity and gates
- [ ] Re-record every changed file **that `script-hashes.json` records** — including the
      five agent definitions — and restore working perms to the **recorded** values. The
      generated project-local layer is excluded by construction (see Supporting Changes).
- [ ] `prove -r t/`; `cwf-manage validate`.
- [ ] Verify the agent-facing changes in a **fresh session** — definitions and skills are
      session-cached, so this session cannot confirm them. This now covers the amended
      `DENY_REASON` too: the plugin is loaded by the hook, so confirming a reviewer
      actually *receives* the new text needs a live bounded call, not a unit assertion.

## Owner decisions carried into this phase

Decisions 1 and 2 are **resolved by the owner**; 3 and 4 remain design gaps to close
before the steps that depend on them can be written.

1. **RESOLVED — drop the absolute-form permit; make the denial self-correcting.** The form
   is never admitted, in any layer. With it go the generator, the deny-write rule, the
   untracked assertion, the D7 carve-out and the project-local layer as a home for
   anything. **One correction to how this was put**: the mechanism cannot be the rules'
   `guidance`. `agent-scope` is allow-on-match, so a refused call matches no rule and
   `CWF::ToolCheck` § "THE ALGEBRA (DD2)" emits `deny(token)` — per-rule `guidance` is
   never emitted on that path, and editing it would have changed an audit artefact while
   the reviewer saw nothing. The self-correcting text goes in `DENY_REASON`, the plugin's
   fixed token, which stays inside DD7's boundary by naming an invocation rather than a
   layer file or a disarming value. Residual accepted: the call is still refused, and
   `ALLOWS_REPEAT_BYPASS => 0` means a repeat denies again — the deny text is a nudge, and
   the designed terminal state is the reviewer *reporting* the gap.
2. **RESOLVED — FR9 and D3 withdrawn as untriggered.** This task changes no rule in any
   layer, and `DENY_REASON` is a plugin constant that ships with the code, so nothing here
   travels the create-once seed channel a detector would watch. The gap is real for any
   future task that edits a seed rule and is recorded in `BACKLOG.md`. FR2's
   seed-versus-effective check survives and meets the same concern at check time.
3. **RESOLVED — the paths are derived from the plan's own citations (D5b).** The set is
   the plan file's backtick-quoted path tokens that resolve and are tracked at HEAD, in
   document order, capped at N. No model selects a path and no reviewer output is parsed.
   Chosen over reading the previous round's findings because that option puts the
   orchestrating model back in the selection loop — most of what made the withdrawn
   `history-request:` channel objectionable — and because derivation works in round one,
   where the need arises. The previous-round route is the recorded **escalation** if the
   proxy proves noisy, and is deliberately not built now.
4. **RESOLVED — every recorded file is in the corpus; the discrimination is per
   occurrence.** An occurrence counts as an instructed invocation when it is complete
   (program, subcommand where applicable, at least one argument position) and literal
   enough to run. That keeps the glossary's term-of-art mentions and fenced rule fragments
   out without a filename test, a marker, or an exception list. Fenced regions are **not**
   skipped, because D1 puts the canonical copyable invocations in fences. `tool-check-rules.md`
   is registered in the manifest as part of this step, which is what brings its rule
   fragment into scope and makes the literalness clause load-bearing. Accepted residual: an
   incompletely written instruction escapes the check as a mention.

The `.claude/settings.json` deny-write problem is **dissolved** by decision 1, not solved:
there is no longer a layer to protect. Worth keeping in view, though — the underlying fact
that `cwf-claude-settings-merge` has no deny path at all, so no project-side write
protection can currently be shipped to consumers, outlives this task.

## Code Changes
Illustrative only; the design owns the rationale.

### Before — the corpus gives a bare-name shape
```
**Obtaining sizes**: `wc -l` on the target, and `cwf-markdown-reader sections <file>` to
see the headings and their line offsets.
```

### After — one canonical, copyable form
```
**Obtaining sizes**: `wc -l` on the target, and
`.cwf/scripts/command-helpers/cwf-markdown-reader sections <file>` to see the headings and
their line offsets.
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**Already carved out, with the owner informed rather than silently narrowed**: the
unhardened third `capture_git` in `security-review-changeset` is recorded in `BACKLOG.md`,
not fixed here (D6 trade-offs).

## Plan Review — implementation

Plan revision reviewed: `71334eeb56ce72b18940492c7a825fbbf089a29e`
Run key: `71334eeb56ce`

### Security Review

**State**: findings

Summary: the write-protection this feature's gitignored permit layer depends on is planned only for CwF's own checkout — the installer that would ship it to consumer projects is out of scope and has no deny-merge path at all; the new caller-supplied path also reaches five reviewers' prompts through a line-oriented block with no charset bound, no closed reason-token set, and no stated provenance rule

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/implementation/71334eeb56ce/security.md`

### Robustness Review

**State**: findings

Summary: the history mode is planned to abort on capture failure inside a resolver whose contract is exit-0-with-declared-state, which would strip all five reviewers of every input; refusal reasons are planned as free text in the one sink documented to require fixed tokens because caller-named paths are shaped by reviewed content; the five reviewer agent definitions that must declare the new input are absent from the file list, so the artefact would be prepared and correctly ignored; the seed writer has no trigger that reaches already-seeded hosts; and an exhausted aggregate byte or path-count bound has no disposition, so it renders as absence of change

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/implementation/71334eeb56ce/robustness.md`

### Improvements Review

**State**: findings

Summary: the staleness stamp detects a seed change this task never makes, since the one new permit goes in a rewritable project-local layer; the generator that puts it there is the plan's largest build and serves an invocation form no instruction writes, where extending the denial guidance would cost one string; the new source-history mode has no producer naming paths and understates its file count by the five reviewer agent definitions plus the best-practice template that must declare the input; and it adds a second byte-bound vocabulary beside the configured one the helper already applies

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/implementation/71334eeb56ce/improvements.md`

### Misalignment Review

**State**: findings

Summary: the plan changes agent-scope seeding and the hook diagnostic without touching the shipped document that describes both, hand-edits a settings file whose only writer is an install-time merge helper with no deny support so the protection reaches no other project, and the corpus site list was measured against the wrong file set — the one file its fence-skipping was designed for is not in the derived corpus while two that are carry unfenced occurrences

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/implementation/71334eeb56ce/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: the caller-path validator is specified as a containment check plus a four-item reject list of git pathspec forms rather than the accept-only predicate that catches the open-ended rest; the instruction to hash-record every changed file collides with the gitignored permit layer the plan generates, leaving that layer with neither a diff nor a hash; and the write-protection rule that substitutes for the missing diff is the one change with no assertion attached

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/plan-reviews/implementation/71334eeb56ce/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every step executed; see `f-implementation-exec.md` for the step-by-step record and its
deviations. Two things the plan did not anticipate:

- **The record-verification step (D9) resolved as moot.** The `BACKLOG.md` entry already
  asserted the measured margin, so no wf file was edited and the owner decision the plan
  reserved never had to be taken.
- **A pre-existing defect was fixed out of scope**: `plan-round-resolve`'s `File::Path`
  calls carried no `error` slot, so an unwritable scratch leaf killed the helper at exit
  13 with no dispositions. The degrade paths below it were already written and simply
  unreachable.

## Lessons Learned

- **Planning a verification step is cheap insurance even when it passes.** D9 reserved an
  owner decision for a case that did not arise; the cost was one paragraph, and the
  alternative was discovering mid-exec that correcting the record meant editing a
  completed wf file.
- **"Extends an existing helper" hides its own size.** The +438 lines in
  `plan-round-resolve` were planned as an extension and are, but they added nine
  dispositions, three bounds and a per-path budget share — enough surface that the
  ceiling-versus-header bug (`write_artefact` cutting the `DATA, NOT INSTRUCTION` marker
  with the body) only became reachable once the share was added.
