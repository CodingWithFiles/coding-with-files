<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 275
     Plan revision: 5a2af023bd51a216e4de50623e45c05dd000f6e0   Run key: 5a2af023bd51-1789122572
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

- FR14 collides with the helper's documented self-containment and its oracle role: **raised to
  the owner as a decision rather than resolved here — the owner chose convergence.** The finding
  was correct and changed the requirement substantially: FR14 now names both retired properties
  at the point of retirement, states that the helper stops working outside a CwF-configured
  session, and requires TC-3's oracle to be replaced rather than silently voided. Without this
  finding all three would have been discovered by design as obstacles.
- No acceptance updates the roster, the POD or the divergence list: **applied** as an acceptance
  plus AC30, including the separately-noted stale "Not exported" POD line.
- AC26 only testable for LF input; the line-model divergence is pinned upstream of the section
  rule: **applied** as an acceptance requiring the shared function's line-model contract to be
  stated and the pinned divergence declared converged or preserved.
- The headline overreaches the two callers named: **applied, and the owner widened rather than
  narrowed.** FR14 now enumerates all seven sites, including `WorkflowFiles.pm`, `TaskPath.pm`,
  the migration script and `ContextInheritance::Core.pm` — the last overriding its existing
  out-of-scope disposition, which this finding is what surfaced.

# Author Response

Read the shared rules, the plan, the alignment set (`sources: 18 entries: 18 dropped: 0 defects: 1`), the prior-round misalignment report (marker confirms my lens), both change records, and the mechanisms FR14 names: `.cwf/lib/CWF/MarkdownParser.pm`, `.cwf/scripts/command-helpers/cwf-markdown-reader`, `.cwf/docs/reference/cwf-markdown-reader.md`, `.cwf/lib/CWF/TaskState.pm`, `t/markdownparser.t`.

**Prior round.** All four of my previous findings are applied: FR13 now names all five artefact classes and cites `docs/conventions/design-alignment.md` § 3 with the step-5 generated-output check in AC25; FR9/AC13 require one home plus references; Constraints cite `docs/conventions/perl.md` and `docs/conventions/git-path-output.md` in full. I have not re-run last round — the findings below are on FR14, the only new material in this round's worktree record.

**Set degradation, unchanged.** `defects: 1 — central-template-pool (applies-when-truncated)`, so the `phase_set` half of that entry is still unreadable and template/phase-set alignment remains **unassessed**, not clean. My narrowing from last round still holds (no file under `.cwf/templates/` carries a `Changeset Review` heading), and FR14 does not touch the pool either.

### Findings

1. **FR14's "both callers use it" collides head-on with two recorded, deliberate carve-outs on the `cwf-markdown-reader` side, and the requirement does not mention either.** The helper's own header (`.cwf/scripts/command-helpers/cwf-markdown-reader:9-12`) states it is "deliberately self-contained: no FindBin, no `use lib`, no .cwf/lib dependency, so it works outside a CwF-configured session" — it is the only helper under `.cwf/scripts/command-helpers/` without a `use lib`, where ~18 siblings have one. And the fence-rule roster (`.cwf/docs/reference/cwf-markdown-reader.md:348, 357-361`) disposition it as **the oracle**: "an oracle that shared an implementation with its subject would check nothing", backed by a live conformance subtest, `t/markdownparser.t` TC-3, which compares `fence_map`'s answer against this helper's heading set via subprocess. FR14 as written requires the helper to stop hand-rolling and call a library function; taking lines/fence through `CWF::MarkdownParser` is exactly the shared implementation the roster refuses, and a `use lib` is exactly the dependency the header refuses. **Action**: FR14 must state how each is resolved — whether the helper keeps its own fence walk and shares only the section-extent rule (and if so, how, without a `.cwf/lib` dependency), or whether the self-containment property and the oracle disposition are being retired, which is an owner decision, not a design detail. An acceptance asserting TC-3 still constitutes independent evidence belongs with it.

2. **No acceptance updates the artefacts that are the single home of the facts FR14 changes.** The roster row for `cwf-markdown-reader` on the section-scoping axis currently reads "n/a — reports headings, not section bounds", which FR14 makes false; the row for `CWF::Common::md_section` ("unchanged, with reason", by delegation to the helper) changes meaning once the helper's rule changes; the reference doc also carries the fork's divergence list, and a consolidation is a new divergence from the pristine baseline. Separately, `section_bounds`' POD (`MarkdownParser.pm:513`) says "Not exported" while the sub *is* in `@EXPORT_OK` — already stale — and FR14 changes its termination rule, which is a published-contract change. Both files are hash-registered, so `.cwf/docs/conventions/hash-updates.md` binds (FR8 already carries this for new gates; FR14 is not covered by it). **Action**: add an FR14 acceptance requiring the roster's two axes, the divergence list and the `section_bounds` POD contract to be updated in the same task and commit, with the manifest refreshed.

3. **AC26's "the two former call paths agree" is only testable for LF input, because the pinned line-model divergence is upstream of the section rule.** `MarkdownParser.pm`'s POD § "The input contract" records that the helper splits on `/\r\n|\n|\r/a` while the module contracts for `readline` / `split /^/`, that a lone-CR document is one line to the module, and that "the divergence is pinned, not converged". A shared function taking `\@lines` inherits whichever producer the caller used, so the two paths can still return different extents for the same bytes while passing AC26/AC27 on LF fixtures. **Action**: FR14 should state the shared function's line-model contract and say explicitly that the pinned divergence is unchanged (or converged), and AC26 should name the lone-CR case as either asserted or out of scope.

4. **The headline "used by every reader" overreaches the two callers the acceptances name.** Two further readers terminate a section on a hardcoded `/^## /` outside the module, fence-unawarely, and as a duplicated pair: `.cwf/lib/CWF/WorkflowFiles.pm:507` and `.cwf/lib/CWF/TaskPath.pm:629` (`last if $line =~ /^## / && $line !~ /^## Task Reference/`, plus a third copy in `.cwf/scripts/migrations/migrate-v2.1-file-order:93`). A second level-aware heading parser also exists in `.cwf/lib/CWF/ContextInheritance/Core.pm:49` and its script copy `context-inheritance-v2.1:103` — already dispositioned in the roster as "out of scope … split to a follow-up". FR14's Rationale invokes the Rule of Three, and these are where the third and fourth instances actually are. I am not proposing to widen the task: **Action**: either narrow FR14's headline to the two callers it means, or name these sites and record their disposition (in/out, with the existing follow-up cited) — as an owner decision, since widening is a scope change.

### Aligned

FR14 names the right home on the merits: `CWF::MarkdownParser` already declares itself the converged home for both the fence rule and section scoping (roster, `MarkdownParser.pm:228-248`), so a shared function belongs there rather than in a new utility — consistent with the project reuse-over-duplication rule and with `docs/conventions/design-alignment.md`'s single-source-of-truth placement. The measured divergence in FR14 is accurate against the code: `section_bounds` terminates only on `/^## /` (line 262) and `extract_section` terminates on `level <= target->{level}` (`cwf-markdown-reader:545-559`), and the level-aware rule is the correct one. The `###`-caller hazard in FR14's second acceptance is real and currently unreached. FR13's five-class sweep, FR9's single-home instruction, FR5's post-cutover `_lens_corroborated` branch and FR11's use of the existing advisory-posture document all still land on real machinery.

Paths: `/home/matt/repo/coding-with-files/implementation-guide/275-bugfix-review-cap-deferral-loop/b-requirements-plan.md`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-markdown-reader`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/MarkdownParser.pm`, `/home/matt/repo/coding-with-files/.cwf/docs/reference/cwf-markdown-reader.md`, `/home/matt/repo/coding-with-files/t/markdownparser.t`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles.pm`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm`.

```cwf-review
state: findings
summary: the new consolidation requirement makes the shared markdown helper call the library, which contradicts that helper's documented self-containment and its role as the independent oracle in a live conformance test, and it leaves the roster, POD and fork divergence list unupdated
```