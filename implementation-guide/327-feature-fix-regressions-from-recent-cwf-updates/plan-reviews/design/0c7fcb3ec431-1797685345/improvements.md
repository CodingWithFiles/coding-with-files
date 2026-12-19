<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 327
     Window start: 0c7fcb3ec4313437ad75491169896b8cd4534b61   Run key: 0c7fcb3ec431-1797685345
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; as robustness-1 (Correct)
- improvements-2: applied — minor; D2's end is the newest f- seal's `CwF-End` on the walk; D2 no longer uses D7 (Simple)

## Improvements review: Task 327 c-design-plan.md, design, round 2

**What I read**
- In full: the plan; `a-task-plan.md` and `b-requirements-plan.md` (both written); my round-1 design report (its marker names the improvements lens); my requirements-phase report (also the improvements lens, for a different artefact); and the changeset.
- The changeset covers only `c-design-plan.md`, so it had no code to apply a rubric to.
- **Round-1 findings:**
  - Finding 2 (no-commit case) is applied: D4 now runs the gate.
  - Finding 3 (D2's seal walk) is applied: D2 names `task_context`/`records` and exit 1.
  - Finding 1 is applied as D5's two-arm `phase_closed`. The waiver arm I proposed turns out to be wrong; see finding 1 below.
- **Plan-source histories:** I did not read them. I checked the current code directly:
  - `control` 115–203
  - `Seal.pm`: `waive_line`, `tip`, `closure`/`_closure` 680–801, `seal_waiver` 865–880
  - `TaskState.pm`: `limit_decision`/`_limit_decision` 3479–3577 (`records_only` exists, so D1 is as small as stated)
  - `ActiveHours.pm` `parse_boundaries` 275–304
  - `checkpoint-commit.md` § "The closure gate"
  - `measure_and_exit`
  - `cwf-exec-size`'s `f- not closed` check
  - the three copies of the closing subject: `cwf-checkpoint-commit:142`, `ActiveHours.pm:286`, `task-workflow.d/delete:325`
- Source #4 arrived as "not supplied: refused: path shape". Nothing in this lens depended on it.

**Accepted as the smaller option**
- **D1:** one condition plus the existing `records_only`.
- **D3:** `--allow-empty`, with `_write_seal` rightly rejected.
- **D4:** reuses `closure()` rather than adding a no-own-seal branch, so `control` and the gate cannot disagree.
- **D6:** one paragraph in a file that is already loaded every session.
- **D7:** the subject format already has three copies, and D5 makes a fourth, so one shared builder and matcher is justified.

## Findings

1. **D5's waiver arm marks a phase closed before its closing commit exists, so D3 refuses the close on the waiver route.**
   - **Where:** D5, "true when the phase's own waiver seal is the chain tip"; D3, "It first refuses a phase D5 already finds closed".
   - **Why it breaks:** the waiver does not close the phase.
     - `cwf-seal waive` writes only the waiver seal (`seal_waiver`, `Seal.pm:867–880`).
     - The phase then closes through `cwf-checkpoint-commit`. `checkpoint-commit.md` says a phase "closes through one waiver", and the commit writes Finished.
     - So right after the owner waives, the waiver is the tip and `phase_closed` is true. D3 then refuses the closing commit with "already closed".
   - **The consequence:**
     - That is g-'s only exit under D1's new owner condition, and the route for any unchanged phase.
     - If Finished is already on disk, `control` also goes to D4: the gate admits a waiver tip with nothing since, so `control` answers `continue` with no closing commit. `cwf-active-hours` then has no boundary for the phase.
   - **Simpler fix:** drop the waiver arm and keep only "a commit after the phase's newest own seal (review or waiver) has the closing subject".
     - Both routes end in a closing commit by `cwf-checkpoint-commit`, so the one arm covers agent close and waiver alike. That is what round 1 actually needed.
     - This removes a condition rather than adding one.
     - It loses nothing, because a waived-but-unclosed phase is exactly the state that should still read as open.
   - My round-1 finding proposed the waiver arm; this corrects it.

   Grade: Correct, important

2. **D2's end does not need the closing commit, so its use of D7's matcher can go.**
   - **Where:** D2, "End: f-'s closing commit (D7's matcher), else the newest f- seal's `CwF-End`".
   - **Why it adds nothing:**
     - The gate admits a closing commit only when no work under review differs from the tip seal.
     - Between the newest f- seal's `CwF-End` and f-'s closing commit there is only bookkeeping and round output, both of which `count_production_lines` excludes.
     - `cwf-exec-size` already establishes that f- is Finished in the committed state (`f- not closed` check) before it measures.
   - **Simpler alternative:** end = the newest f- seal's `CwF-End`, one source.
     - It drops a first-parent subject walk and one caller of D7.
     - It also drops a branch from D2's roughly 15-line NFR3 estimate.
   - **Trade-off:** the printed `<start7>..<end7>` range ends at the seal's end rather than at the closing commit. The figure is the same.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the proposed closed-phase check treats an owner waiver at the tip as closed, so the closing commit that must follow a waiver would be refused as a second close and control could continue with no phase boundary; the exec-size end can be the newest exec seal's end alone, dropping a subject-matching walk that adds no production lines
```