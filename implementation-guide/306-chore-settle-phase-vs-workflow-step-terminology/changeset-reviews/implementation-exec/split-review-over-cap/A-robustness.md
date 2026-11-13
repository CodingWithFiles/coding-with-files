## Robustness review: Task 306, part A (production code)

## Findings

1. `workflow-manager control`'s allowlist comes from `phase_names_union`, which silently skips undetermined type sets. An unreadable pool then reads as "invalid --current-phase", which wrongly blames the user. v1.0 names are not in the union either. Refuse with "cannot list the phases" when a set is undetermined; update the "ONE caller" comment.
2. A malformed `phase_config`/`wf_step_config` block (e.g. `"retrospective": false`) now makes `phase_setting` return the default, and for `bump_version` that default is 1. Before, the lookup died. `bump_to` should skip or refuse when the path being read has a shape problem.

Advisory: `*-plan` is refused because of the no-group stems; `phase_group_from_flags` can exit; classify compares `--phase-stem X --phase Y` as raw strings; `round_stem_of` can return `(undef)`; the `format_error` comment; the classify header still shows `--phase <PHASE>`.

```cwf-review
state: findings
findings: 2
summary: workflow-manager control now blames an unreadable template pool on the user's phase name; a malformed retrospective phase config now silently enables version bumping instead of failing
```
