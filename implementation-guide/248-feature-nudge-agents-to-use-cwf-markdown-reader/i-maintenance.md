# Nudge agents to use cwf-markdown-reader - Maintenance

**Task**: 248 (feature)

## Task Reference

- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.1

## Goal

Say what will rot, how it will announce itself, and what to do when it does.

## What This Feature Leaves Behind to Maintain

Three things, with very different maintenance profiles:

| artefact | maintenance load | who notices a break |
|---|---|---|
| the section-citation **form** (glossary term) | near zero — a definition | nobody; it is prose |
| the **partial-read rule** (convention § + Index Entry) | judgement, per changeset | the alignment reviewer |
| `CWF::Validate::SectionRefs` + the citation graph | mechanical, continuous | `cwf-manage validate`, immediately |

The third is the only one that generates recurring work, and it generates it *for people
editing other files*. That is the point — and it is also the thing to understand before
triaging a failure.

## Monitoring

No telemetry, no service. Every signal is a gate that fires by itself.

| signal | fires via | meaning |
|---|---|---|
| `SECTION_REFS` violation, "No heading … contains" | `cwf-manage validate` | a citation resolves to zero headings |
| `SECTION_REFS` violation, "matches N headings" | `cwf-manage validate` | a citation resolves to two or more; the fetch would return all of them |
| `SECTION_REFS` violation, `(scan)` record | `cwf-manage validate` | enumeration itself failed — fail-closed, never silently clean |
| skip announced **and** non-zero exit | `cwf-manage validate` | the reader was not hash-verified, so the scan did not run |
| files named by `unscanned_files` | `cwf-manage validate` | a file was in scope but could not be fully scanned (unclosed fence) |
| `SectionRefs::validate()` drifting toward ~2 s | wall clock | memoisation key regressed from realpath to the cited string |

**The two that must never be smoothed** are the skip and the `(scan)` record. Both exist
because an empty result is indistinguishable from a clean result, and both were fail-open
defects caught in review during `f-` and `g-`. If either fires, the answer is to find out why
the reader is unverifiable or why `git ls-files` failed — never to relax the gate so the
message stops.

## The Citation Graph — where a heading rename is expensive

A heading is not a private detail of its own file once it is cited. Current in-repo blast
radius, by cited target:

| cited target | citations |
|---|---|
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | 10 |
| `.cwf/docs/skills/security-review.md` | 5 |
| `.cwf/docs/skills/retrospective-extras.md` | 5 |
| `.cwf/docs/conventions/subagent-tool-selection.md` | 4 |
| `best-practice-review.md`, `shell-hygiene.md` | 2 each |
| `glossary.md`, `dead-code-audit.md` | 1 each |

`cwf-agent-shared-rules.md` is the one to be careful with. Renaming a heading there is a
multi-file edit, and the checker will tell you so — but only after the fact.

**Counting caveat**: the table counts distinct cited path strings at depth 1 of the citation
text. The module's own count over the same tree is higher (89 across 10 distinct resolved
targets, `g-testing-exec.md` § "Non-Functional Cases") because it resolves relative spellings
to the same target and its pathspecs recurse. Use the table for *ranking*, not as a total.

## Common Issues and Runbooks

### 1. "No heading of X contains …" after renaming a heading

**Cause**: you renamed a heading that something cites.
**Fix**: update the citing sites, or restore the leading phrase.
**Worth knowing**: matching is case-insensitive **substring**, so *adding* a parenthetical to
a heading is safe — `§ "Report contract"` still resolves `Report contract (all reviewer
agents)`. Changing the *leading* words is what breaks it. This is deliberate and 12 live
citations depend on it; do not "fix" it by tightening to exact matching.

### 2. "matches N headings" in a file you did not touch

**The non-obvious one.** Adding a *new* heading whose text contains an existing cited
substring breaks a citation living in some other file. Nothing about your edit looks wrong.
**Fix**: either cite more of the heading text at the citing site, or rename the new heading so
it does not contain the older one as a substring.
**Prevention**: before adding a heading that begins with the same words as an existing one in
the same file, check whether the existing one is cited.

### 3. A heading you want to cite contains a literal `"`

Not citable in the `§` form — the quotes delimit the heading and there is no escape. Use the
anchor form, or rename the heading. Recorded in `.cwf/docs/glossary.md` § "section citation";
this is a stated limitation of the grammar, not a defect to patch.

### 4. Anchor citation fails but the heading exists

Anchors are matched on the **full slug**, exactly. A partial slug fails where the equivalent
`§` citation would have succeeded. The violation message says so and points at the glossary.
Four of these were repaired in `cwf-retrospective/SKILL.md` during `f-`.

### 5. `validate` reports the skip

Do not reach for anything that makes it quiet. The reader is spawned only when it is recorded
in `script-hashes.json` **and** unflagged by `CWF::Validate::Security`; the skip means one of
those is false, which is a tampering-shaped signal. `t/cwf-manage-section-refs-guard.t` pins
the behaviour with a marker file, so if the guard itself has regressed that test is red too.

## Maintenance Schedule

There is nothing periodic to run. `cwf-manage validate` and `prove -r t/` already gate every
task, and this feature adds no artefact that decays on a clock — no cache, no generated index,
no pinned external version.

The one event-driven task: **when a heading in a cited file is renamed, treat the citing sites
as part of that changeset.** The checker enforces it, so the cost of forgetting is a red gate
rather than a silent stale reference — which is the whole reason the checker exists.

## Known Limitations Carried Forward

**Skill bodies are not scanned in an adopter repository.** Found in `h-rollout.md`, filed at
High. `.claude/skills/cwf-*` are directory symlinks downstream; git tracks a directory symlink
as one mode-`120000` blob, so the `.claude/skills/cwf-*/*.md` pathspec matches nothing there.
Rules and agents are per-file symlinks and are unaffected.

*Correction to `h-rollout.md`'s evidence*: that phase's reproduction used `:(top,glob)`
pathspecs, which are **not** the form the module uses. Re-run here with the module's
pathspecs verbatim (`SectionRefs.pm:176-178`, plain, no glob magic), the conclusion is
unchanged — the skill body is still absent from the selection — but the earlier evidence
block was matching with the wrong matcher and should not be relied on. The backlog item
carries the corrected reproduction.

That re-run also surfaced something a maintainer needs: **the pathspecs deliberately carry no
`:(glob)` magic, so `*` crosses `/` and `.cwf/*.md` is recursive.** `.cwf/docs/skills/deep.md`
matches. Anyone widening the list must not "tidy" it into `:(top,glob)` — that would silently
collapse the scan from the whole `.cwf` tree to its top level.

**No test proves an agent reads less.** The conversions change what an instruction *directs*;
no gate observes what a model *does*. Stated in `e-testing-plan.md` § "Limits of This Plan"
and unchanged.

**The rule's judgement half is not mechanically verifiable.** "Should this site have been
converted?" has legitimate exceptions, which is why it is a reviewer-surfaced Index Entry
rather than a validator rule. Its maintenance *is* the alignment review.

## Performance

Measured in `g-`: `SectionRefs::validate()` 0.24 s, all ten validators 0.62 s. Cost scales with
distinct resolved *targets* (10), not citations (89), because memoisation keys on realpath. No
optimisation is warranted and none is planned; the number to watch is a jump toward ~2 s,
which would mean the key regressed.

## Success Criteria

- [x] Every signal this feature can emit is enumerated with its meaning
- [x] The two signals that must never be smoothed are named as such
- [x] Blast radius of a heading rename is quantified, with the counting caveat stated
- [x] Runbooks cover the failure modes, including the cross-file one nobody expects
- [x] Schedule is stated honestly as event-driven, not padded into a cadence
- [x] Limitations carried forward, and `h-rollout.md`'s mismatched evidence corrected
- [x] Follow-up work is in `BACKLOG.md`, not only in this file

## Status

**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

No periodic maintenance to schedule. The recurring cost is real but event-driven and lands on
whoever renames a cited heading — visibly, at a gate, which is the intended trade.

Writing this phase caught an error in the previous one: `h-rollout.md`'s reproduction used a
pathspec form the module does not use. The conclusion survived re-verification, but only
because it was re-verified.

## Lessons Learned

**Re-run the repro with the real matcher, not an equivalent-looking one.** `:(top,glob)` and a
plain pathspec differ on whether `*` crosses `/`. Two things followed from checking: the
adopter finding kept its evidence, and the recursive-scan property — which explains the 89 vs
30 discrepancy and is easy to destroy while "cleaning up" the list — got written down before
someone tidied it away.

**A discrepancy between two counts is a lead, not a rounding error.** 30 against `g-`'s 89
looked like a different denominator and was: the module's pathspecs recurse and mine did not.
Reconciling it is what exposed the matcher mismatch.

**Name the failure mode nobody will predict.** Runbook 2 — a heading you add breaking a
citation in a file you never opened — is the one that will waste someone's afternoon. It is a
direct consequence of substring matching, which is a deliberate and load-bearing choice, so
the cost cannot be designed away and has to be documented instead.
