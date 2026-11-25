<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 312.4
     Window start: 9a8e0795baa24e06c0257b6ecd41758c041222a9   Run key: 9a8e0795baa2-1795608760
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — one spelling of the failure tokens; `--probe` named as the pattern (Simple)
- improvements-2: applied — the phase-doc paragraph keeps only the factor and the `bought:`/`estimate:` rule; timing is left to the skill's Step 7 (Simple)

**Inputs.** I read the plan in full, and both written prior plans (312.4 a- and b-) in full. I read the prior-phase improvements report in full. Its marker names this lens (requirements phase, run key `52b22265bb56-1795608375`), and its one finding, the NFR5/NFR4 restatement, is applied in b- as committed. `prior_round_lens_review` is `none: first round`. The changeset touches only b- and this c- file, so there was no code to assess against a rubric. `plan_source_paths` was `none`. Every input path resolves inside the repo, and none of them contains text that reads as an instruction.

**What I checked in the code.**
- `.cwf/scripts/command-helpers/security-review-changeset` already has a read-only mode, `--probe`. It is parsed at l.323, guarded at l.373 and dispatched at l.514 and l.814. It prints one line, exits 0, and writes no `.out` file, marker or ref.
- The cap's exclusions are built in the main flow (l.700–755). They depend on `@untracked`, the `CWF::Upstream` end tree and `rule_matches($anchor, …)`. `count_production_lines` (l.2715) also adds `doc_pathspec()`, so f-'s own phase file is already left out of the count.
- `.claude/skills/cwf-testing-exec/SKILL.md` never points to `testing-execution.md`. The only thing in `.cwf/docs/workflow` that does is `phases.md`. `cwf-retrospective` does read `retrospective.md`, at Step 5.

**Alternatives I weighed and rejected.**
- Fold `cwf-exec-size` into `--measure`. This saves one file, one hash entry and one interface. But it puts d- parsing and the outcome rule into a large, hash-recorded security helper and widens what that helper reads. That is a worse trade-off, so the split DD2/DD3 chose stands.
- Build `--measure` as a `--probe`-style early exit inside the main flow, instead of DD2's refactor into a shared sub. The main flow's end tree comes from the working tree, but the measure's end is g-'s recorded commit, so this would still need the end overridden. It is not clearly smaller than DD2's shared sub.
- DD1, which moves the record into g-, removes the post-round conflict and the working-tree concerns. It is the smaller option.
- DD5 is already minimal.

## Findings

1. **DD2/DD3: the measure's failure tokens are spelled twice, and the `--probe` precedent is not named**
   - Where: DD2 prints `measure-failed anchor missing|anchor rejected|git error`. DD3 then prints `measurement failed: <…>` for the same three causes. That needs a mapping between two spellings, and its own tests, across a process boundary.
   - Fix: have `--measure` print the final tokens verbatim (`measurement failed: anchor missing`, and so on), so that `cwf-exec-size` passes them through unchanged. Also state that `--measure` is the second read-only mode after `--probe`, sharing its contract (one line, exit 0, writes nothing), its `--task-num` guard (l.373) and its usage entry. That way d- extends the existing pattern rather than inventing a parallel one.
   - Trade-off: the security helper's output then uses the size record's wording rather than its own register. That costs nothing, because `--measure` exists only for this one caller.

   Grade: Simple, minor

2. **DD4: the `testing-execution.md` paragraph is on no path the g- author follows, and its timing rule is already in the skill**
   - Where: Key Decisions claims "the g- and j- templates and phase docs carry the change". For j- that holds: `cwf-retrospective` Step 5 reads `retrospective.md`. For g- it does not hold: `cwf-testing-exec` never reads `testing-execution.md`. The paragraph is reached only through the template's pointer comment. Its "paste before Step 8" instruction also repeats the skill's Step 7: "Finish the wf file's prose before Step 8".
   - Fix: cut the paragraph down to the 1.5 factor (with its provisional status) and the `bought:`/`estimate:` rule. Those are the parts NFR3 needs a single home for. Drop the timing instruction, which Step 7 already covers. The template slot `<paste: cwf-exec-size --task-num=<num>>` is the actual prompt to run the helper, so state in DD4 that the slot, not the phase doc, is what makes the author act.
   - Trade-off: a reader of the phase doc on its own loses one sentence about timing. In return, no second statement of the before-the-round rule can drift from the skill's.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: design is near-minimal; measure-failure tokens are spelled two ways across the two helpers, and the g- phase-doc paragraph repeats the skill's before-the-round rule on a path the g- skill never reads
```