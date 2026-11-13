## Misalignment review: Task 306, part A (production code)

## Findings

1. `resolve_renamed_flag` sits under `format_error`'s doc comment (R2).
2. `plan_type_of_letter` is used only by a test, while `TaskState` keeps a reversed private copy (R3).
3. "review token" (API name and classify help) and "phase tokens" (`WorkflowFiles.pm` comment) are not glossary terms, and "phase token" means two things. Add "review token" to the glossary; fix the comment.
4. New or rewritten lines still say "step": control `$current_step`, `round_limit`/`_validate_phase_config_blocks` `$step`/`$step_block`, `max_review_rounds_invalid` `@steps`, `_probe_post_round`/ReportPreserve `$step`, the hook's `$step`, the changeset helper's `$round_step` and `$step`, and its header comment's hand-written stem list (R2).

```cwf-review
state: findings
findings: 4
summary: format_error's doc comment now heads the new rename helper; a test-only plan-type accessor is bypassed by a private copy; "review token" and "phase token" are coined outside the glossary; new lines still say step
```
