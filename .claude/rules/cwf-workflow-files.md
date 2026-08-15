---
description: Workflow step files must be edited via CWF skills, not directly
paths:
  # Anchored on the task directory (<num>-<type>-<slug>) rather than on
  # implementation-guide/, because the task tree is relocatable via
  # directory-structure.base-path. Matching bare {a-j}-*.md anywhere would also
  # claim ordinary downstream docs that happen to start with one of those letters.
  - "**/[0-9]*-*/{a,b,c,d,e,f,g,h,i,j}-*.md"
---

Do not edit a CWF workflow step file directly. Use the corresponding skill:

- `a-` → `/cwf-task-plan`
- `b-` → `/cwf-requirements-plan`
- `c-` → `/cwf-design-plan`
- `d-` → `/cwf-implementation-plan`
- `e-` → `/cwf-testing-plan`
- `f-` → `/cwf-implementation-exec`
- `g-` → `/cwf-testing-exec`
- `h-` → `/cwf-rollout`
- `i-` → `/cwf-maintenance`
- `j-` → `/cwf-retrospective`

Invoke the skill with the task number: e.g. `/cwf-task-plan 98`
