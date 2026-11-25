<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 312
     Window start: 04d23f2eb07356af315b455a9fe005d591afefc8   Run key: 04d23f2eb073-1795510171
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — the Testability re-mapping is now its own decision (DD5, list retired by the owner) with a rationale, Task 304's evidence and a trade-off. Testability is how Correct is shown, which is the new design.md wording.

## Best-practice review: 312 c-design-plan.md (first round)

Predecessor: the requirements-phase best-practice report's marker names this lens. Both of its findings are carried through correctly. The design names `.cwf/docs/workflow/phases/design.md` by full path. It keeps `$SR_BLOCK` unchanged, and gives the reason (DD5, "Unchanged, and why").

Sources: I listed every directory in the bp context. I assessed against `/home/matt/analysis/requirements-best-practice/best-practice-analysis/` (quality-criteria.md, precision.md, requirements-versus-design.md) and `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/` (prompt-engineering-design.md, claude-md-design.md). The golang and postgres sources don't apply because the plan writes no code. The perl sources don't apply either, because the only Perl touch is a comment in `template-copier-v2.1`.

Changeset: apart from the plan itself, it holds only phase files and review records, so there was no code to apply a changeset rubric to.

Source history: none of the four cited paths needed it. I checked the plan's claims against the files directly:
- The current spliced block is 21 lines, at `.cwf/docs/conventions/standing-requirements.md:55-75`. DD3's new block is 18 lines, which meets NFR2.
- A tracked-file grep for standing-requirement and `R1`–`R4` mentions outside task directories finds nothing DD5 misses. The files it omits (`Common.pm`, the b- template, `central-template-pool.md`, the improvements agents, two tests) only name the term or the heading. None of them ranks or cites `Rn`.

## Findings

1. **DD5 changes what Testability is for without saying why, and without a trade-off.** The DD5 row for `phases/design.md` maps Testability to `Correct` ("demonstrated, not asserted"). The current file says the opposite, on purpose: Testability covers a concern `R1`–`R4` do not, because `R1` "says nothing about evidence" (`/home/matt/repo/coding-with-files/.cwf/docs/workflow/phases/design.md:27-30`). The new `Correct` line in DD3 ("Does it work and give the right result?") still says nothing about evidence. So this is a reversal of a stated argument, but it sits in a table cell, not a DD with a rationale.
   - It conflicts with `.cwf/docs/workflow/phases/design.md:8`, which asks for each architecture choice "with rationale and trade-offs".
   - It conflicts with the plan's own Key Decisions preamble, which says every decision states its trade-off (FR1.3).
   - It also leaves FR4's AC open to two readings (quality-criteria.md § "Check Each Requirement Against Five Criteria", Unambiguous). The AC lets a priority either serve an objective or cover what none does, and the plan picks one without grounds.
   - Fix: either keep Testability under "covers what none does", or state in DD5 (or a short DD of its own) why `Correct` now includes evidence, and what that trades.

```cwf-review
state: findings
findings: 1
summary: the design quietly re-maps Testability to serve Correct, reversing the design-phase doc's stated argument that correctness says nothing about evidence, with no rationale or trade-off given
```