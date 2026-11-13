# Task Type Inference

This rubric guides the `cwf-new-task` and `cwf-new-subtask` skills when `<type>`
is omitted from the argument list. The skills read this file at invocation
time and use it to (1) infer which phases the described work needs, then
(2) pick the supported task type whose default phase set is the closest fit.

The rubric is also the human-readable documentation for what each task type
means. No code parses this file; the LLM reads and reasons over it directly.

## Phase Semantics

| Letter | Phase | Purpose |
|---|---|---|
| a | task-plan | Frame the work: goal, success criteria, milestones, risks. |
| b | requirements | Elicit and record functional/non-functional requirements when scope is fuzzy or has multiple defensible interpretations. |
| c | design | Record architecture choices, interface contracts, and the trade-offs that motivated them. |
| d | implementation-plan | Decide which files change, in what order, and how the change is verified. |
| e | testing-plan | Decide what "tested" means for this change: levels, coverage, test cases. |
| f | implementation-exec | Write the code. |
| g | testing-exec | Run the tests. Record outcomes. |
| h | rollout | Coordinate the cutover: migration, announcement, deploy, deprecation. |
| i | maintenance | Establish ongoing care: cron entries, dashboards, runbooks, monitoring. |
| j | retrospective | Capture what was learned; surface drift between plan and reality. |

## Always-Required Phases

Every task type includes `a, b, d, e, f, g, j`. Rationale:

- `a` frames the work — without it the rest is undirected.
- `b` carries the standing requirements. Every task is judged against
  `R1`–`R4` whether or not it elicits requirements of its own, and they reach
  the task through its b-file — so `b` is not a discriminator and cannot be
  skipped. A task with nothing of its own to elicit still has a b-phase; it is
  short.
- `d, e, f, g` are the minimum execute-and-verify loop.
- `j` is the project's quality-feedback channel; skipping it breaks the
  "eat-your-own-dog-food" loop CWF depends on.

The remaining three steps (`c`, `h`, `i`) are what distinguish one task type
from another.

## Discriminating Questions

For a given task description, answer three yes/no questions. The combined
answers form a 3-bit signature `(c, h, i)`. Where that signature does not
separate two types on its own, the tiebreaker below decides.

### Is the correct end state known at the outset?

This does not add a step; it separates `bugfix` from `discovery`, which carry
the same `(c, h, i)` signature.

- **Known** ⇒ `bugfix`. There is a defined target — a bug report, a stated
  wrong behaviour, a precise mechanical migration, a known deprecation — and a
  reasonable engineer reading the description would arrive at the same
  acceptance criteria without further conversation.
- **Not known** ⇒ `discovery`. The user describes an outcome ("make the
  dashboard faster") rather than a change, several plausible readings of "what
  should it do?" survive, or the acceptance criteria are elastic at task start.

### c — Does this task need design?

Include `c` when:
- Multiple plausible *how* approaches exist (algorithm choice, library
  choice, schema layout, where to put a boundary).
- The change touches an interface boundary or architectural seam.
- Non-trivial trade-offs need to be recorded for future readers.

Skip `c` when:
- The implementation is a single obvious approach (rename, lint fix,
  parameter tweak, doc edit).
- The change is purely mechanical (e.g. a syntactic migration with one
  reasonable transformation per call site).

### h — Does this task need rollout?

Include `h` when:
- The change is externally observable: end-user-visible behaviour, deploy
  surface, public API contract, schema available to other services.
- Migration, announcement, or coordinated cutover is required.
- Other people or systems must adapt before, during, or after merge.

Skip `h` when:
- The change is internal-only (refactor with identical external behaviour,
  internal helper rename, dev-tooling tweak).
- The deploy mechanism handles the change without operator action.

### i — Does this task need maintenance?

Include `i` when:
- The change introduces something requiring ongoing care: a cron job, a
  dashboard, a deprecation window, a runbook entry, a monitoring alert.
- The change has a follow-up obligation with a stated future date.

Skip `i` when:
- The change is self-contained and complete at merge.
- No future-dated obligation is created by the work.

## Default Phase Sets

The five supported task types are exhaustive over the practically relevant
`(c, h, i)` combinations. The mapping is fixed and version-controlled here.

`bugfix` and `discovery` share a signature; the tiebreaker above separates them.

| Type | (c,h,i) | Phase letters |
|---|---|---|
| chore | (0,0,0) | a,b,d,e,f,g,j |
| hotfix | (0,1,0) | a,b,d,e,f,g,h,j |
| bugfix | (1,0,0) | a,b,c,d,e,f,g,j |
| discovery | (1,0,0) | a,b,c,d,e,f,g,j |
| feature | (1,1,1) | a,b,c,d,e,f,g,h,i,j |

## Resolution Algorithm

1. Read this rubric.
2. Apply the discriminating questions to the task description to produce a
   phase set `S ⊆ {a..j}`, always including the seven always-required steps.
3. For each candidate type `T` in the default table above, compute the
   symmetric-difference distance `d(T) = |S Δ C_T|` where `C_T` is the phase
   set listed for `T`.
4. If exactly one type has `d(T) == 0`, select it silently as the resolved
   `<type>` and return to the calling skill's flow.
   `bugfix` and `discovery` have identical phase sets, so both reach `d == 0`
   together: break that tie with the *is the correct end state known at the
   outset?* question, and select silently on its answer rather than prompting.
5. Otherwise, unless step 6 applies, show the user the ambiguity prompt (next section). Do not
   pick a type silently when `min d(T) > 0`.
6. If `min d(T) >= 3` across all types, treat the inference as degenerate:
   show the inferred set, all distances, and the 3-arg-form fallback hint.
   Refuse to auto-prompt — a distance of 3+ usually means the description
   or the rubric is wrong, not that any canonical type is "close enough".

## Ambiguity Prompt Format

When no exact match exists, show the user something like:

```
No exact task-type match for description: "Ship the new export format to customers"
Inferred steps: a, b, c, d, e, f, g, h, j  (design + standard execution + rollout, no maintenance)

Closest matches:
  1. feature    (distance 1)  — differs in: i   (would add maintenance)
  2. hotfix     (distance 1)  — differs in: c   (would drop design)
  3. bugfix     (distance 1)  — differs in: h   (would drop rollout)

Pick a type (1/2/3), or rerun with explicit type (e.g. /cwf-new-task <num> feature "...").
```

Response handling:
- Numeric pick in `1..N` → use that candidate as the resolved `<type>` and
  return to the calling skill's flow.
- Any other input (empty, `q`, out-of-range) → cancel. Print the 3-arg
  form fallback and exit. No directory created, no branch checked out.

## Adding A New Task Type

Adding a new task type (e.g. a future `spike`) requires three coordinated
edits. All three are needed before the type is selectable:

1. Create `.cwf/templates/<new-type>/` containing symlinks to the
   appropriate templates in `.cwf/templates/pool/`. **Each entry must be
   named `<a-j>-<lowercase-hyphen-slug>.md.template`** — that shape is what
   the phase set is derived from, so an entry outside it (an underscore, an
   uppercase letter, a letter past `j`) is copied into new tasks and then
   counted by nothing. `cwf-manage validate` reports such an entry; the
   copier does not.
2. Add `<new-type>` to `cwf-project.json:supported-task-types`. The
   `template-copier-v2.1::validate_task_type` gate enforces this list.
3. Add a row to the default-phase-set table above:
   `<new-type> | (c,h,i tuple) | <phase letters>`.
4. Add `<new-type>` to `@SUPPORTED_TYPES` in
   `.cwf/lib/CWF/WorkflowFiles.pm`. There is no second phase list to write:
   since Task 261 the phase set is *derived* from the symlinks created in
   step 1. This list only says which type names are real — a well-formed
   type absent from it resolves to the feature set.

The drift-detection test `t/task-type-inference-rubric.t` enforces
consistency between the rubric's table and the actual template directories —
a missing or mismatched row fails the test. It no longer has a hash to check
the symlinks against, because there is no longer a second copy to disagree.
