# Review of the fix commit 23d7ec34 (owner-requested, outside the round)

Diff: `git diff 23d7ec34~ 23d7ec34 -- . ':!implementation-guide'` (16 files, 400 lines).
The capture hooks did not write these reports; each is the reviewer's returned
findings and verdict, transcribed.

## security

No findings. Both renamed flags are allowlisted before echo or path use;
`phase_setting` dies on exact keys only and echoes no file-sourced key; the nine
manifest hashes match. Advisory: `review_token_of_flag` gives any name other than
`--phase-stem` token semantics (both callers pass a `resolve_renamed_flag` name).

```cwf-review
state: no findings
summary: renamed-flag values are now allowlisted before echo or path use, the config error matches exact keys only, the manifest hashes match the files, and an unreadable phase set is refused
```

## robustness

1. `review-report-preserve`'s allowlist of the old `--phase` has no test: only
   `--phase-stem=../x` is refused-and-not-echoed; reverting the hunk leaves the suite
   green. Add `--phase=../x` (and `--phase=design-plan`) with rc 1 and no echo.

Advisory: control now refuses every task when any v2.1 set is unreadable, even a
name that would match (fail-closed, per `known_phase_stems`' contract).

```cwf-review
state: findings
findings: 1
summary: refactors are equivalent and errors handled; review-report-preserve's new old---phase allowlist has no test, so reverting it (re-opening the unescaped echo) leaves the suite green
```

## improvements

No findings. Two sites map `review_tokens` through `stem_of_review_token`; below the
Rule of Three.

```cwf-review
state: no findings
summary: fix commit merges duplicated review-token lookups into two TaskLayout helpers and reuses known_phase_stems; nothing avoidable added
```

## misalignment

1. `review_token_of_flag` copies half of `phase_group_from_flags`' shape, so classify
   and preserve word their refusals differently, and preserve calls a review token
   "a reviewed phase"; say "review token" for `--phase` and "phase stem" for
   `--phase-stem`.
2. A glossary review-token line runs to ~150 columns.

```cwf-review
state: findings
findings: 2
summary: classify and preserve still refuse a bad phase or token flag in different words, and preserve calls a review token "a reviewed phase"; one glossary line is left unwrapped
```

## best-practice

1. As robustness-1: the old `--phase` refusal in `review-report-preserve` has no test.
2. `review_tokens` returns a bare `sort`, undefined in scalar context; every caller
   uses list context and `phase_groups` is written the same way.

```cwf-review
state: findings
findings: 2
summary: refusing an invalid old --phase in review-report-preserve without echoing it has no test; new review_tokens returns a bare sort, undefined in scalar context
```
