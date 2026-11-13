# Review of the g- delta (owner-requested, outside the round)

Diff: `git diff e981ce84 -- . ':!implementation-guide'` (6 files, +26/−12), taken while
`CWF::PlanningGuard` derived `%KNOWN_PHASES` from `CWF::TaskLayout::known_phase_stems`.
The capture hooks did not write these reports; each is the reviewer's returned
findings and verdict, transcribed.

## security

1. The deny token is no longer a fixed list: any `.cwf/templates/<type>/[a-j]-<stem>.md.template`
   entry counts as a known stem, those directories are not in `script-hashes.json`, and a
   planted template plus a task file could put a chosen `[a-z]+(-[a-z]+)*` word into the
   reason the agent sees. Needs a write under `.cwf/`. The "Closed set" comment is stale.
2. `decide()` can now write template-read warnings (with install paths) to stderr outside
   the hook's warning suppression.

Neither turns a deny into an allow: the allow decision uses `%EXEC_PHASES`.

```cwf-review
state: findings
findings: 2
security: 1,2
summary: write-guard deny reason now names phase stems read from unhashed template dirs rather than a fixed list, and its new template reads can print install paths to stderr outside the hook's warning suppression; neither can turn a deny into an allow
```

## best-practice

1. The module header still calls `decide` pure; its deny path now reads the installed
   template set. Advisory.

Note: the "ten derived stems" assertion counted rather than compared.

```cwf-review
state: findings
findings: 1
summary: the planning guard's module header still calls its decision function pure, but its deny path now reads the installed template set on every call
```

## Resolution (owner decision)

The derivation was reverted: `%KNOWN_PHASES` is again the hard-coded list, now `our`,
commented as a deliberate copy, and pinned to `known_phase_stems` by an `is_deeply` in
`t/planning-guard.t` TC-5. This removes both security findings and makes the
best-practice one moot. The final change (7 lines in the module) was not re-reviewed.
