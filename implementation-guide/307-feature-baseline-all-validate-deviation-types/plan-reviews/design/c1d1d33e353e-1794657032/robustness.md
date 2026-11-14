<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 307
     Window start: c1d1d33e353e7538d63e008eb065db46df0764ae   Run key: c1d1d33e353e-1794657032
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — D6: a `config-renamed` item is rendered part by part (key through `clamp_name`, then the literal `;both`), as an approved item is.
- robustness-2: applied — D6: `$is_covered` takes the kind and the row's raw parts and builds the key (via `PhaseBaseline::record_for`) inside its own eval.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/307-feature-baseline-all-validate-deviation-types/c-design-plan.md` (design), round 3.

**Prior inputs.** Both prior-lens reports are robustness reports. Last round's two findings are applied in the current text. D4 now gives `_resolve` the reason `outside` when any candidate was rejected by containment, and `absent` only when no candidate exists. D4 also exposes `pool_read` and `undetected_format_tasks`, which D5 and D8 consume, and D8 refuses the update and names the affected tasks. I checked these against `Workflow.pm` lines 114–126, and they fit the code. The requirements-round findings are still carried in D5 (retired kinds) and D9 (the review floor matches files by name). The changeset holds only this plan file, so there was no code to assess.

**New since last round.** Three things changed: the renamed-key variant moved from its kind into its item (`<key>;both`), D6's trap moved from each output line to the coverage lookup, and D9 now takes the store names from their definitions. The D9 change holds: `PhaseBaseline::store_file()` returns the bare name `phase-baseline.json` and `$PhaseSetHistory::APPROVALS_FILE` is the bare name, so the last-component test is well-formed. The other two changes each bring a gap.

## Findings

1. **A `config-renamed` item with `;both` can never be shown (D3, D6).** D3 makes the item `<key>;both`, but D6 still renders "a config key through `clamp_name`". `clamp_name` (`.cwf/lib/CWF/TaskLayout.pm:91`) accepts only `[A-Za-z0-9._-]+`, so every `;both` item is refused. It is then counted as withheld in the `--verbose-baseline` listing and in the update's `adding:` lines. The owner cannot see which key a committed entry covers, and it reads like suspect store content. Fix: in D6, render a `config-renamed` item the way an approved item is rendered, part by part (the key through `clamp_name`, then the literal `;both`). Add a listing case with a `;both` entry to the tests.

2. **Only the lookup is trapped, not building the key it looks up (D6).** `$is_covered` does its lookup inside an eval. But each line must first turn its raw row into a record key: the sorted, comma-joined approved names plus `;from=`, `<key>;both`, `<file> (<target>)`, or the config file made repo-relative. D6 does not say where that happens. If it happens at the call site, it runs outside the trap. A fault there dies in `cmd_validate` before the violations are assembled, which loses the SECURITY report. This is the failure round 1 raised, now back in a narrower form. Fix: state that `$is_covered` takes the row's raw parts and builds the key inside its own eval. Test it with a fault injected while the key is built.

```cwf-review
state: findings
findings: 2
summary: a renamed-config-key item carrying the ";both" suffix always fails the strict name clamp, so the baseline listing and update output withhold it; only the coverage lookup is trapped, so a fault while building a line's lookup key can still abort validate before the security report
```