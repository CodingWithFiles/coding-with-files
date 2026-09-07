<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 273
     Review anchor: 7db6371cb2271ac105c013ce25ff7d4a6860298d
     Changeset: the DOCS subset only — the code review was deferred over the
     production-line cap (see f-implementation-exec.md, "Changeset Review —
     Code (Deferred)").
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

## What I reviewed

The artefact is doc-scoped and narrow: 2 of 25 in-scope files (`e-testing-plan.md`, `f-implementation-exec.md`), with 20 files withheld by the review anchor and code review deferred over-cap (1350 production lines > 1000). Everything below is scoped to those two documents; the library, hook and shipped-doc changes they *describe* are not in this artefact, and I used them only as context for judging the records.

**Degradation to state**: the alignment set reports `defects: 1` — `central-template-pool (applies-when-truncated)`, i.e. that entry's applicability condition was cut at the 200-character cap, so I judged it from the visible prefix plus the pool templates themselves rather than from the emitted condition. `dropped: 0`. Separately, 8 entries were withheld by the `Applies-to` pre-filter (`hash-updates`, `tmp-paths`, `perl`, `git-path-output`, `wf-phase`, `task-nesting`, `decimal-hierarchical-numbering`, `structural-map-context-inheritance`) — correctly, since the code they govern is in the withheld primary changeset, but it means a clean verdict here says nothing about the Perl, hash-manifest or scratch-path conventions.

Entries I checked and found aligned:

- **`.cwf/docs/abstractions/central-template-pool.md`** — both files preserve every `##` section of their pool templates (`.cwf/templates/pool/e-testing-plan.md.template`, `.cwf/templates/pool/f-implementation-exec.md.template`), including the duplicated `## Actual Results` in `f` and the `**See ... #status-values**` footer. Additions (`## Decomposition Check` in `e`, `## Changeset Review — implementation-exec` in `f`) match the established shape — 30+ prior `e-testing-plan.md` files carry the former, and tasks 271/272 use exactly that `## Changeset Review — <wf_step>` heading. `**Review Anchor**` in Task Reference matches the recorded-field practice the changeset header confirms (`anchor … step 1 recorded-field`).
- **`.cwf/docs/glossary.md`** — terminology is used as the glossary defines it (`run marker`, `launch ledger`, `writer marker`, `hook`, `scratch parent`). The new identity token is defined inline in the `run marker` entry rather than minting a competing term, and the existing `run key` entry already cross-links to `run marker`, so the plan-phase concern about two names for "which run is this" is answered at the terminology level.
- **`.cwf/docs/conventions/worktree-process.md`** — Step 9's baseline was taken with `git archive` into a temp tree *instead of* a worktree. That is the convention's own posture (no raw `git worktree`), so it is a positive check, not a finding.
- **`docs/conventions/design-alignment.md`** — the new hook is named `subagentstart-changeset-review-ledger`, matching its sibling `subagentstop-changeset-review-capture` and the `<event>-<subject>` pattern of all seven existing hooks; §3's grep-the-repo and `cwf-manage validate` steps are both recorded as run; §5's glossary obligation is discharged (new `launch ledger` entry, `writer marker` retraction). Reuse is recorded rather than reinvented throughout — `append_diagnostic` used literally, `atomic_write_text` for the marker, `begin_review_run` factored into `CWF::ArtefactHelpers` (removing ~75 duplicated lines), one ledger parser under two accessors, and the existing `discover()` test helper extended rather than duplicated.
- **`.cwf/docs/conventions/standing-requirements.md`** — not met; `e`/`f` do not author requirements.
- **`.cwf/docs/conventions/subagent-tool-selection.md`** — not met by these two files; the agent/tool-grant edits live in the withheld portion.
- **`.cwf/docs/conventions/shell-hygiene.md`** — technically triggered (`f` quotes `grep -rn …`, `prove -r t/`, `--dry-run` invocations), but these are records of what was run, not idioms being prescribed. `prove -r t/` is correctly recorded bare with `PERL5OPT` noted as already in the env. No finding.

## Findings

**1. New cross-document references use the retired `§ "Heading"` form and under-specified line locators** — `docs/conventions/cross-doc-references.md`.

Task 253 superseded the `§` section-citation form: "Prefer a markdown link — `[Heading](path/to/file.md#heading)` — everywhere … **Author new references in the link form**." Both files are new, so every reference in them is a new reference. `f-implementation-exec.md` authors three in the retired form:

- `see § "The two open merge gates" below` (intra-file — the convention's preferred form for an in-file anchor is a markdown link)
- ``(`e-testing-plan.md` § "What cannot be automated")`` (intra-task)
- ``**§ 3 audit over three axes** (`docs/conventions/design-alignment.md`)``

Same convention, "Citation precision": line citations must be `` `path:line` ``. Step 1 cites `` `:14` ``, `` `:53–54` ``, `` `:129` ``, `` `:132–142` `` with no path at all, and elsewhere `` `cwf-claude-settings-merge:129` `` without its directory — a reader has to reconstruct `.cwf/scripts/command-helpers/` from context.

Calibration: `§` is pervasive in recent wf files (23 occurrences across task 272, 34 across 271), so this is house drift the convention already names, not something this task invented — and the convention explicitly forbids opportunistic conversion of *existing* citations. It binds only because these are newly authored.

**2. "Hooks, agent definitions and skill files load at session start" has no canonical home** — `.cwf/docs/conventions/session-hygiene.md` (applies-when met: this change alters what a session loads, by adding a `SubagentStart` hook whose registration and correctness can only take effect at the next session start).

That fact is load-bearing three times over in this change: it is why Gate 1 and Gate 2 are merge gates rather than phase passes, and it is why `e-testing-plan.md` TC-20 calls `unledgered` "the guaranteed first-round case". It is currently recorded only in this task's own wf files. It is not in `.cwf/docs/conventions/session-hygiene.md`, whose scope is precisely "what a session loads", and it is not in `.cwf/docs/workflow/stop-hooks-framework.md` either — which Step 8 *did* edit (for the loud-fallback rule), so the natural moment to record it was taken and passed. Step 8's doc list covers the glossary, the stop-hook framework, two skill docs and two SKILL files; a durable operational rule that future hook and agent changes must obey is the one thing left in a task record, which is not a surface anything reads at runtime. Whichever of the two files the maintainer prefers, one of them should carry it.

**3. Forward obligation: the over-cap path owes a `## Changeset Review — Code (Deferred)` section.**

The changeset header records `deferred-code 1350 production lines > 1000`. `.claude/skills/cwf-implementation-exec/SKILL.md:76` requires that, in **all three** over-cap sub-cases, `f-implementation-exec.md` also carries a dedicated `## Changeset Review — Code (Deferred)` section with `**State**: deferred` and the helper's `cap exceeded: <P> production lines > <cap>` stderr line. The file currently has only the `## Changeset Review — implementation-exec` placeholder, which is expected at this instant since the MAP writes below it. Raised because task 269's `f` carries that section and 271/272's do not, so it is demonstrably a step that gets dropped — and this artefact exists *because* the cap fired.

None of the three blocks anything. Findings are advisory; the maintainer decides.

```cwf-review
state: findings
summary: new references use the retired section-sign citation form and bare line locators, and the "hooks load only at session start" rule both merge gates rest on is recorded only in this task's own wf files
```