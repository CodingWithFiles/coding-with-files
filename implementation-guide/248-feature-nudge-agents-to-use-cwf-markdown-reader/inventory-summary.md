# Task 248 — read-a-markdown instruction inventory (Explore agent, phase b)

## Status
**Status**: Finished
**Next Action**: Superseded by the FR1 mechanical enumerator once it exists
**Blockers**: None

Supporting evidence for `b-requirements-plan.md`, not a workflow phase file. Recorded
here rather than in scratch so the figures the requirements are sized against outlive
the session that produced them.

Scope searched: `.claude/skills/*/SKILL.md`, `.claude/agents/*.md`, `.cwf/docs/**/*.md`,
`.cwf/templates/pool/*.md.template`, `.claude/rules/*.md`.

## Counts

| area              | sites | section-named | whole-file |
|-------------------|-------|---------------|------------|
| skills            |  72   | 24            | 48         |
| agent definitions |  27   | 14            | 13         |
| `.cwf/docs`       |  30   |  7            | 23         |
| templates/pool    |  18   | 11            |  7         |
| `.claude/rules`   |   0   |  0            |  0         |
| **total**         | **147** | **56 (38%)** | **91 (62%)** |

Two boilerplate patterns dominate the section-named population: the agents'
`§ "Report contract"` (10 sites) and the templates' `workflow-steps.md#status-values`
(10 sites). Excluding those, only 36 of 127 hand-written sites name a section.

## Most-read targets

| target                                       | sites | lines |
|----------------------------------------------|-------|-------|
| `.cwf/docs/skills/cwf-agent-shared-rules.md`  | 20    | 171   |
| `.cwf/docs/skills/checkpoint-commit.md`       | 18    |  61   |
| `.cwf/docs/skills/security-review.md`         | 11    | 400   |
| `.cwf/docs/workflow/workflow-steps.md`        | 11    |  66   |
| `.cwf/docs/skills/workflow-preamble.md`       | 10    |  53   |
| `.cwf/docs/workflow/workflow-steps/<phase>.md`| 10    | 35–70 |
| `.cwf/docs/skills/retrospective-extras.md`    |  5    | 160   |
| `.cwf/docs/workflow/decomposition-guide.md`   |  5    |  76   |
| `e-testing-plan.md` (task instance)           |  5    |  74   |
| `.cwf/docs/skills/alignment-review.md`        |  4    | 304   |
| `d-implementation-plan.md` (task instance)    |  4    | 104   |
| `.cwf/docs/skills/plan-review.md`             |  3    | 185   |
| `.cwf/docs/skills/best-practice-review.md`    |  3    | 192   |

Top-10 targets total ≈1,469 lines.

## The asymmetry that decides the rule

The two largest frequently-read targets — `security-review.md` (400 lines) and
`alignment-review.md` (304) — are read whole-file at 5 of their 15 combined sites.
The smallest targets — `checkpoint-commit.md` (61) and `workflow-preamble.md` (53) —
are the ones most often *already* given a step/section qualifier.

So the saving is not distributed evenly across the 147 sites: it concentrates in a
small number of large targets, and the sites that already name a section are mostly
small files where a partial read saves almost nothing.

## Site classes observed

1. **Directive + section named, large target** — e.g. cwf-implementation-exec:55
   "Read `security-review.md` § \"Exec-phase prompt template\" + § \"Changeset coverage\"".
   Agent still whole-file Reads 400 lines to obtain two sections. Highest-value class.
2. **Directive, whole target, small file** — e.g. "Read workflow-preamble.md and follow
   Steps 1-4" (53 lines). Converting saves little; multiple reader calls may cost more.
3. **Directive, whole target, genuinely needs the whole file** — e.g.
   f-implementation-exec template "Read d-implementation-plan.md and e-testing-plan.md
   thoroughly". Must stay whole.
4. **Bare cross-reference** — "See `X.md`" / "Full rubric: `X.md`". Not a directive to
   read now; the agent may never open it. Largest population; lowest value.
