# Admit reviewer git history and composed reads - Testing Execution
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.1
- **Review Anchor**: e24318f8
- **Reviewers launched**: security,best-practice

## Goal
Execute the test cases in e-testing-plan.md and record what actually happened.

## Test Environment
- `prove -r t/` run bare (`PERL5OPT` is already in the settings environment); core Perl
  only; POSIX only; no network.
- Every case builds its own temporary git repository. **No test touches the live
  repository**, which matters here more than usual: the FR5 cases deliberately configure
  programs to execute, and `git config --global` would write a hostile filter binding into
  the developer's real home config and persist past an aborted run. The hostile bindings
  are armed through the **child environment** instead.
- Scratch comes from `CWF::Common::scratch_dir` per repo, so the fixtures' scratch trees
  and the live one cannot overlap (asserted by the pre-existing TC-13b).

## Results

**`prove -r t/` — 103 files, 1916 tests, all pass.**
**`cwf-manage validate` — OK.**

Five tests were added during this phase rather than in `f-`, closing gaps between the plan
and what the implementation phase had actually written. Each is named below.

### The self-correcting denial (FR1, D2)

| Case | Result | Where |
|---|---|---|
| TC-1 — the denial reaches the reviewer carrying the canonical shape | **PASS** | `t/agent-scope-lint.t`, `D2/FR1: the no-match denial is self-correcting…` |
| TC-2 — no writable layer, no disarming value, no `tool_input` interpolation | **PASS** | same subtest |
| TC-3 — the absolute and bare-name forms remain denied | **PASS** | same subtest |
| TC-4 — the pre-filter and oversize reasons are untouched | **PASS** | `D2: the pre-filter and oversize reasons are untouched…` |

TC-1 is asserted **through `verdict()`**, not against the constant. That distinction is the
whole case: the superseded design put this text in each rule's `guidance`, and a test over
rule bodies would have passed while the reviewer received nothing, because `agent-scope` is
allow-on-match and a refused call matches no rule. Both the bare-name and absolute-path
calls are exercised, since those are the two shapes the Task 257 evidence actually contains.

TC-2 additionally asserts `reason eq DENY_REASON` — stronger than "does not contain the
marker", and it is what would catch an interpolation added later anywhere in the string.

### Corpus and permitted set agree (FR2, D1, D7)

| Case | Result | Where |
|---|---|---|
| TC-5 — an instructed form with no permit fails the check | **PASS** (added this phase) | `D7 TC-5/TC-8: the check CAN fail…` |
| TC-5a — the occurrence discriminator, both ways | **PASS** | `D7: the two exclusions are discriminated…` |
| TC-5b — `tool-check-rules.md` is in the manifest and the corpus | **PASS** | manifest entry + `validate` clean |
| TC-6 — a permit with no instructed form is reported | **PASS** (added this phase) | `D7 TC-5/TC-8` |
| TC-7 — seed and effective disagreeing fails | **PASS, with a scope correction** | `D7: a STALE seeded permit is caught…` |
| TC-8 — a new instruction document is covered without editing the checker | **PASS** (added this phase) | `D7 TC-5/TC-8` |
| TC-9 — excluded occurrences counted | **PARTIAL — deviation, recorded** | see below |
| TC-22 — no instruction prescribes `-c diff.external=` | **PASS** (added this phase) | `D7 TC-5/TC-8` |
| TC-29 — the new input is declared in all five agents + both templates | **PASS** (added this phase) | `D7 TC-29: …DECLARED in every reviewer…` |

**TC-5/TC-6/TC-8 needed a test that did not exist.** The live corpus is clean in both
directions, which is the desired state and also means neither failure path was ever
executed. A green two-directional check whose red path is unreachable is not evidence. The
added subtest exercises both conditions on synthetic input: a document instructing
`cwf-markdown-reader sections --json BACKLOG.md` is found as a candidate, classified as a
complete literal occurrence, and denied by the shipped set — which is exactly what
populates direction A's failure list. `--json` is the right probe because an option carries
no shell metacharacter, so it reaches the matcher untouched and **the permit is the only
thing that stops it**. The same document written the permitted way is admitted, so the
check discriminates rather than failing unconditionally.

It is deliberately **not** a fixture file registered in `script-hashes.json`. A corpus check
whose own test writes to the integrity manifest is a worse thing than an unexercised branch.

**TC-7 passed but its scope was wrong, and the changeset round caught it.** As first written
it was a set difference over all three layers. That fails on the *security-preserving*
edits — a deleted permit, one disabled via `{"id": …, "enabled": false}`, a tightened
pattern — and its own diagnostic told the operator to restore what they had deliberately
removed. `c-design-plan.md` D3's surviving rationale names that exact shape as unusable.
It also applied a full-copy requirement to the checked-in layer, which is documented as
only able to **narrow**, and to project-local, which normally carries only what it adds — so
a consumer repo using the layers as documented would have failed `prove -r t/`. Rewritten to
the user-global layer alone (the only one the seeder writes, so the only one that can be
*stale*), with the conditions split: a shared id whose pattern differs **fails**; an id the
layer does not carry is **reported**. On this host it exercises one layer and passes.

**TC-9 is a recorded deviation, not a pass.** The plan asked the check to *fail* when a
document excludes every occurrence of a form it also instructs. That cannot be implemented
without re-introducing the file-level instruct-versus-mention judgement D7 explicitly
refused, and it contradicts the residual accepted in the same decision — that an
incompletely written instruction reads as a mention. Under the literal rule every document
carrying `` `wc -l` `` inside a prohibition would fail the build. The exclusion is therefore
**counted and reported**, which is what makes it auditable; the failing conditions are the
two directions. Current count: **8 instructed invocations checked; 1 incomplete and 0
non-literal candidates excluded, across 123 recorded files read.**

**The coverage limit is stated in the check's own output**, because it is not small: no
`.claude/skills/**/SKILL.md` is hash-recorded, so the largest agent-facing instruction
surface CwF ships is outside the derived corpus. This was demonstrated, not theorised — the
misalignment reviewer found two exec skills still instructing the banned forms. Recorded in
`BACKLOG.md`.

### Source-path history (FR4, FR5, D5, D5a, D5b, D6, D6a)

| Case | Result | Where |
|---|---|---|
| TC-10a — the path set is derived, and the derivation is the only producer | **PASS** | TC-40 |
| TC-10b — the extractor lift is behaviour-preserving | **PASS** | `t/plan-mechanical-check.t` TC-40 |
| TC-11 — every rejected path refused by class token, nothing echoed | **PASS** (direct-predicate case added this phase) | TC-41, TC-49 |
| TC-12 — a newline cannot forge a disposition line | **PASS** | TC-42 |
| TC-13 — every degenerate state is distinguishable | **PASS** | TC-43, TC-44, TC-45, TC-51 |
| TC-14 — a capture failure degrades, never exits | **PASS** | TC-48 |
| TC-18/20 — exec-capable and environment-injected vectors | **PASS** | TC-47 (new mode), TC-12b/TC-14/TC-15 (existing) |
| TC-19 — silent-rewrite cannot make a change read as unchanged | **PASS** | TC-11/TC-11a (existing), and by construction for the new mode |
| TC-21 — no capture invocation refreshes the index; artefacts are diff output | **PASS** (index case added this phase) | TC-50, TC-46 |
| TC-23/TC-24 — a failed route names its reason; absence of history ≠ absence of change | **PASS** | TC-38, TC-44 |
| TC-27 — the per-artefact bound is the existing configured knob | **PASS** (added this phase) | TC-51 |

**TC-11 needed the direct-predicate case the plan asked for.** D5b's extractor rejects most
of these vectors at extraction, so a test feeding paths only through a plan file would pass
with the helper's own validation entirely absent — the defence in depth untested and its
later removal invisible. TC-49 covers ten vectors including **two the planning never
enumerated**, `:/` and `:(icase)`. Those two are the point: an accept-only predicate refuses
them for the same reason it refuses the named ones, and will still refuse whatever git adds
next. A reject-list would not.

**TC-21's index half is asserted on the observable.** git rewrites `.git/index` when it
refreshes it, so TC-50 dirties the worktree relative to the index — giving a refresh
something to write — and asserts the file's size and mtime are unchanged across a full
resolve. That is the property which disposes of `core.fsmonitor`, and stating it as a
property rather than a subcommand list is what keeps it true as invocations are added.

**TC-27 asserts the knob in both directions.** Lowering `workflow.plan-review.change-max-bytes`
to 400 bounds the source artefact and the `# BOUNDED:` trailer names *that* key; removing it
removes the bound. This is what stops the aggregate cap becoming a second per-artefact
vocabulary that makes the operator's knob lie. The aggregate bound does supply a **second
ceiling** — a per-path share — but it is a ceiling on the same mechanism, and the trailer
says which of the two cut.

**TC-19's committed-history half is discharged by construction, and the reason is recorded
rather than assumed**: the source mode compares blob to blob with no working-tree side, so
`filter.<f>.clean` has nothing to run on. The pre-existing TC-11a proves that vector fires
against a worktree comparison without the defences, so this is a real distinction rather
than an untested claim.

**Recorded, not tested (D6a):** `include.path` / `includeIf` in the reviewed repository's
own `.git/config` is an accepted residual, bounded on the repository being the reviewer's
own checkout. The suite asserts the residual is **documented in the helper header** — it is,
beside the environment-scrub and fsmonitor invariants — not that it is closed.

### The fourteen-call replay (FR7, D8)

| Case | Result |
|---|---|
| TC-15 — each call classified by the plugin's own decision path, with the deciding gate | **PASS** |
| TC-16 — counts reconcile in band | **PASS** |
| TC-17 — the ten with tool substitutes stay denied | **PASS** |

**Result against the delivered system: 0 allowed, 14 denied, 12 refused at the composition
pre-filter.** Identical to Task 257's measurement, now *asserted* rather than recorded — so
a later change to the permitted set, the gate order or the pre-filter is scored against the
run that motivated the work.

Two counts are cross-checked rather than one: the parsed command count **and** the corpus
file's own `# calls: 14` declaration. An edit to either side is loud. The deciding gate is
read off the plugin's own reason, never inferred from the command text — a classifier that
matched at the pattern level and skipped the pre-filter is what produced the retracted
"4 of 14", and it fails open.

### Integrity and regression

| Case | Result |
|---|---|
| TC-25 — a composition refusal and an allowlist miss are distinguishable | **PASS** |
| TC-26 — no added pattern introduces an unbounded quantifier or a bare `.` | **PASS** — no pattern was added at all |
| TC-28 — every changed recorded file re-recorded; permissions at the recorded ceiling | **PASS** |

## Blockers Encountered

None.

## Outstanding Gate — the fresh-session confirmation

**This is a gate on the merge, not on this phase, and it cannot be discharged from this
session.** Agent definitions, skills and the hook's loaded plugin are read at session start.
Two things therefore remain unconfirmed against a live reviewer:

1. **TC-1's delivery.** The amended `DENY_REASON` is asserted through `verdict()`, which is
   the plugin's own decision path — but the hook loaded its copy of the plugin when this
   session began. Confirming that a bounded reviewer *receives* the new text needs a live
   denied call in a new session.
2. **TC-29's effect.** The five agent definitions now declare the input, and the assertion
   is that the declaration is present. Whether a reviewer actually reads a supplied
   `plan_source_history` artefact is a behaviour of the cached definition.

Stated as a gate rather than a pass. The automatable half of each is green; the half that
needs a fresh session is named, not quietly folded into the other.

## Changeset Reviews

Both reviewers returned `findings`. `changeset-context: present`.

**Every finding was acted on.** Two are worth naming, both because they are about the
instruments this phase built rather than about the code under them.

1. **The stale-seed check's comment contradicted its own code.** The rationale I wrote lists
   three security-preserving operator edits — deleting a permit, disabling it, and
   **tightening its pattern** — and the implementation two paragraphs later hard-failed on
   any differing regex, with a diagnostic prescribing the single remedy the rationale says
   such a check must never offer. The tightening clause is the correct half, so the code
   moved to meet it: a differing pattern is now discriminated **behaviourally**, by running
   the shipped `examples` through the layer's own pattern via `verdict()`. Still admits every
   example → a stale copy or a **widening**, both of which fail. Admits fewer → demonstrably
   narrowed, so reported. The diagnostic no longer names a remedy at all; it says the shipped
   source has moved on and names the ids to compare.
2. **TC-50 could not fail for the condition it targeted.** It asserted `.git/index` size and
   mtime, and an index refresh rewrites the same entry set within a whole-second mtime
   resolution — so a genuine refresh inside the subtest satisfied both. That is the exact
   defect the `D7 TC-5/TC-8` subtest exists to prevent one file over, so the standard is this
   phase's own, unevenly applied. Now asserted on the **inode** (git renames `index.lock`
   over the index, so a refresh always moves it) with a **positive control** that runs an
   index-refreshing command and asserts the probe moves.

Also fixed: `write_artefact` cut the `DATA, NOT INSTRUCTION` marker along with the body when
the ceiling was short — reachable only since the per-path share was added, and invisible to
TC-46, which asserts the marker on an unbounded artefact; every ordinal artefact is now
cleared once before the loop, closing the stale-file gap for refused paths and for ordinals
above the round's count; the header promised a `%GIT_HARDENING` constant that was never
written, in the section whose own thesis is that a per-invocation list is how an invocation
gets missed; a committed `.gitattributes` marking a cited file `-diff` is recorded as a
second residual on the same bound as `include.path`; direction A's diagnostic now says
**fix the instruction, not the permit**, because two things turn it green and only one
preserves what the permitted set is for; three Perl-preamble defects (a mid-stream `plan`,
a runtime `lib->import` inside a subtest, a second preamble 630 lines in); TC-48's
permission restore is now guaranteed against a die; and TC-29 became an **identity** check
over the five agent bodies rather than a presence check, since `plan-review.md` records the
duplication as deliberate, which makes the untested drift the finding.

**One recorded in the code rather than closed**: the aggregate bound is spent in bytes and
enforced in characters, so the number the trailer calls "bytes" over-keeps slightly on this
repo's em-dash-heavy prose. Bounded, in the safe direction, and the control is
context-flooding rather than integrity — stated at the site.

### Security Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/testing-exec/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
