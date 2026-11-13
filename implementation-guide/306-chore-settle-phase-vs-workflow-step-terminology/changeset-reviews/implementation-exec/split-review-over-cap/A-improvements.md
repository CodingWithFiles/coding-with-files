## Improvements review: Task 306, part A (production code)

## Findings

1. **`security-review-classify` rebuilds the review-token mapping that `review_token_of`/`stem_of_review_token` already provide.** It calls `known_phase_stems()`, builds `%token_of` and greps it. `review_token_of($value)` (new name) and `defined stem_of_review_token($value)` (old name) give the same answers; the error list can come from `round_table()`. That drops the map, the grep and the "cannot list the phases" exit, so an unreadable template pool no longer blocks a helper that never needed it (R3).
2. **`plan_type_of_letter` is exported but used only by a test; `TaskState` re-derives `%PLAN_SHAPED`.** Use the accessor at `TaskState.pm` ~2524 and ~2546 and delete the local copy, or drop the export (R3).

Outside this lens: `resolve_renamed_flag` was inserted between `format_error`'s header comment and `sub format_error` in `CWF/Common.pm`; move it above the comment (R2).

```cwf-review
state: findings
findings: 2
summary: security-review-classify rebuilds the stem-to-review-token map instead of calling the new review_token_of helpers; TaskState re-derives the plan-letter table instead of using the new plan_type_of_letter, which only a test calls
```
