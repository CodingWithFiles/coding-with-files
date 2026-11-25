<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 312.4
     Window start: 9a8e0795baa24e06c0257b6ecd41758c041222a9   Run key: 9a8e0795baa2-1795608760
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — DD4 states the g- template slot is the prompt, since `cwf-testing-exec` reads no phase doc; the Existing-code entry now names `cwf-testing-exec` (Useful)
- misalignment-2: applied — DD3 names `CWF::TaskPath::resolve_num`, `CWF::MarkdownParser` (`fence_map`, `section_bounds`) and `CWF::IO::capture_cmd` (Simple)
- misalignment-3: applied — DD2 models `--measure` on `--probe` and records its two departures with reasons; git failure now exits 1 as `--probe` does (Simple)

## Misalignment review: 312.4 c-design-plan

I read the plan, the alignment set (18 entries, 1 defect: the `central-template-pool` applies-when text is truncated, so that entry was weighed on its summary), the design-plan changeset and the plan-time heuristics in `dead-code-audit.md`. I checked the named code: `security-review-changeset` (`--probe`, `probe_measure`, `resolve_anchor_recorded`, `count_production_lines`), `CWF::TaskState::_probe_post_round`, `CWF::MarkdownParser`, the g- and j- pool templates, the testing-exec and retrospective skills, and `script-hashes.json`.

These parts are aligned:
- One counting basis, reached through a read-only subprocess mode. That follows the `--probe` precedent, where TaskState spawns the helper.
- The template headings the plan targets exist.
- The hash-refresh constraint matches `hash-updates.md`. Both phase docs are recorded and the templates are not.

## Findings

1. **The g- guidance goes in a phase doc that no skill reads**
   DD4 and the "Existing code" list say the g- template and its phase docs carry the change, so no skill is edited. That holds for j-, because `cwf-retrospective` Step 5 reads `retrospective.md`. It does not hold for g-. No `SKILL.md` references `testing-execution.md`, and `cwf-testing-exec` has no step that reads it. Only the planning phases, rollout, maintenance and retrospective skills read their phase docs. Under DD4 as written, the only path to the "Size against plan" paragraph (run the helper, paste before Step 8, fill the reason on `over`) is the template's HTML comment. The plan should take one of these options:
   - add one read line to `cwf-testing-exec` Step 7, which already says to finish the prose before Step 8;
   - put the instruction in the g- template slot itself;
   - accept the comment as the only path and state that as the trade-off.

   Whichever it picks, it should correct the "Existing code" entry, which names only the f- and j- skills.
   Grade: Useful, important

2. **DD3 does not say which existing parsing, resolution and spawn code it reuses**
   `cwf-exec-size` reads d-'s `## Trade-offs` section, resolves a task and spawns a helper. Each of these already exists. Section and field reads are in `CWF::MarkdownParser` (`fence_map` plus `section_bounds`, then a fence-skipping loop; `find_field_line_lines` returns only the first match, so duplicate detection needs the loop). Task resolution is in `CWF::TaskPath` (`resolve_num`, as `security-review-changeset` uses it). The no-shell spawn is `CWF::IO::capture_cmd`, which is how `_probe_post_round` spawns `--probe`; `perl.md` requires I/O through `CWF::IO`. Without these names, a fence-unaware hand-rolled scan is a likely implementation, which is the plan-time heuristic "parallel implementation". DD3 should name these three as its building blocks.
   Grade: Simple, minor

3. **DD2 does not model `--measure` on the existing `--probe` mode, and differs from it without saying so**
   `security-review-changeset` already has a read-only, one-line-output mode, `--probe`, which needs `--task-num` and `--phase-stem` and is spawned by `CWF::TaskState`. DD2 does not mention it, and departs from it in two ways:
   - `--measure` fixes the stem rather than taking `--phase-stem`;
   - `--probe` exits 1 on a git failure (through `capture_git`), while `--measure` exits 0 with `measure-failed git error`.

   AC3 may justify the second, but the plan should cite `--probe` as the pattern for option validation, the early branch and the output grammar, and record each departure with its reason. Otherwise two sibling modes of one helper end up following different conventions.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: the g- size guidance goes in testing-execution.md, which the testing-exec skill never reads; the new helper names no reused parser, task resolver or spawn routine; the measure mode departs from the existing probe mode's conventions without saying so
```