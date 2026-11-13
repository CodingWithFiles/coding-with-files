# Review of the fix commit 14e517dd (owner-requested, outside the round)

Diff: `git diff 14e517dd~ 14e517dd` less the preserved reports (41 files, 1506 lines).
The capture hooks did not write these reports; each is the reviewer's returned
findings and verdict, transcribed.

## security

1. `phase_setting` suffix-matches the config key (`/\.\Q$phase\E\z/`) and prints it
   unsanitised: a malformed off-path key such as `foo.retrospective` makes bump/tag
   die, and a key with control bytes reaches stderr raw. Fail-closed; fix with an
   exact comparison per `phase_config_keys`.
2. The old `review-report-preserve --phase` passes its raw value through, and the
   `marker-unusable` refusal echoes it (`--phase says '<value>'`) unsanitised. Accept the
   old value only when `stem_of_review_token` knows it; refuse otherwise without echo.

```cwf-review
state: findings
findings: 2
security: 1,2
summary: classify now limits the phase value to a fixed hard-coded list before it reaches a path; two low issues remain: phase_setting suffix-matches and prints raw config keys, and the old --phase alias echoes the value it refuses
```

## robustness

1. control's empty-union refusal can never fire: V20's phase set is a literal table, so
   the union is never empty; an unreadable v2.1 template set still reports "invalid
   --current-phase". Use `known_phase_stems`' `(undef, $why)`; add a test.
2. `phase_setting`'s end-of-key match dies on an off-path block and echoes the key raw
   (as security-1).

Suggestions: assert the die text in `t/round-limit.t`; TC-7's `qr/run|marker|epoch/i` is loose.

```cwf-review
state: findings
findings: 2
summary: control's empty-template-set refusal never fires because v2.0 names keep the union non-empty; phase_setting's end-of-key match can die on an off-path block and echoes its key raw
```

## improvements

1. `review-report-preserve`'s `$rflag` repeats the plan-family ternary `$rphase` tests;
   derive one from the other.
2. classify's error path sorts twice and rebuilds the reviewed-stem list that
   `_round_limit_stems` already walks; drop the first sort.

```cwf-review
state: findings
findings: 2
summary: fix commit mostly reuses existing helpers; a duplicated plan-family ternary in review-report-preserve's re-run hint and a redundant sort in classify's error list could go
```

## misalignment

1. classify enumerates review tokens from `round_table` itself, a third enumeration
   beside `CWF::TaskLayout` and `_round_limit_stems`; add one `CWF::TaskLayout` accessor
   used by both.
2. Glossary `review token` says "changeset-review paths"; tokens name
   `plan-reviews/<token>/` and `changeset-reviews/<token>/`. The `phase stem` old-names
   sentence reads as if only `review-report-preserve`'s `--phase` takes a token.
3. "step" for phase remains beside the renamed line: control's two no-successor lines,
   a `security-review-changeset` comment in an edited hunk, and the TC-15 test name.

```cwf-review
state: findings
findings: 3
summary: classify rebuilds the review-token list from round_table instead of a TaskLayout accessor; glossary review-token entry names the wrong review directories; control still says "step" for phase beside the renamed Next phase line
```

## best-practice

1. classify lost the comment saying its phase value reaches a filesystem path; add one
   line at the allowlist site.
2. A rewrapped `WorkflowFiles.pm` comment line runs to ~100 columns and says the same
   thing twice.

```cwf-review
state: findings
findings: 2
summary: classify lost the comment saying its phase value reaches a filesystem path; one reflowed WorkflowFiles comment is ~100 cols and redundant
```
