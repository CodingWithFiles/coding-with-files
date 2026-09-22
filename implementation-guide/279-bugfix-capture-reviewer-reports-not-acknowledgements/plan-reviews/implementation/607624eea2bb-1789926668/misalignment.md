<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 279
     Plan revision: 607624eea2bbad15896ca831713a183dbcaf15c0   Run key: 607624eea2bb-1789926668
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

**Capture defect — this file is a 17-byte acknowledgement, not the report.** Recorded `error`.
Not hand-copied.

- The probe reinvents `pretooluse-payload-capture` (Task 241): **applied, and it is the
  round's most consequential finding** — verified the hook in-tree (knob-gated default-false,
  registered via `cwf-hook-event` directives, `cap_text` capping, `owned_and_private` sink
  gate, `append_diagnostic`, size ceiling, stale-sentinel reset). A SubagentStop sibling of it
  is now **option 1 and the preferred technique**, with no instrumentation window at all; the
  other three are demoted and option 4 requires a recorded reason. If it is not taken, the
  plan must record why the pattern does not transfer.
- The probe sink contradicts that precedent's reasoning: **applied** — Step 1 now requires the
  two precedents reconciled explicitly, quoting the header's rejection of the per-task scratch
  dir as "exactly where reviewer agents are pointed" and noting the tool-check state dir is a
  **named exception** in `tmp-paths.md`. Not silently picked either way.
- Retired `§ "Heading"` form regressed into this plan, and Step 4 mis-scoped the rule:
  **applied** — converted, and Step 4 now states the link form as the authoring rule
  *everywhere*, with the `.cwf/docs/**` scan as why it is additionally enforced there. That
  mis-scoping is what licensed the regression.
- `fix-security` conflated with the hash refresh, pre-refresh `git log` check missing:
  **applied** — split into pre-refresh verification, the mechanical refresh, and a separate
  clamp; the verification is flagged as load-bearing because Step 1 option 4 could otherwise
  record instrumented bytes as reviewed. Reached independently by the security lens.
- Branch C understates the add-an-artefact audit surface: **applied** — the
  `design-alignment.md` checklist is named at the branch point.