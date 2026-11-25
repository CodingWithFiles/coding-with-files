<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 312.4
     Window start: 92b82f044c8f0032c4e462c9a810d923e38d2dad   Run key: 92b82f044c8f-1795609523
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — Step 2 makes `rule_matches` a two-tree diff and moves `classify` into `assemble_rules`, with `$end` named for each caller; a fallback keeps the working-tree form if the normal run changes (Correct)
- misalignment-2: applied — Step 6 adds the per-file pre-refresh verification from `hash-updates.md` (Correct)

## Misalignment review: 312.4 d-implementation-plan (first round)

I read the plan, the alignment set, the changeset, the mechanical findings and my c- round-3 report. The set has 18 entries and 1 defect: the `central-template-pool` applies-when is truncated, so I weighed that entry on its summary. It is not material here, because no template is renamed and no type set changes.

Both c- points are carried into d-:
- Step 4 passes `unset => \@CWF::Common::GIT_LOCATION_VARS`.
- Step 3's end lookup goes through the helper's `capture_git`, which adds `@NO_HOOKS` itself (`security-review-changeset:1161`), with a `:(top,literal)` pathspec.

The mechanical path advisories are all expected:
- `cwf-exec-size` and `t/exec-size.t` are new files.
- `refs/cwf/` is a ref namespace, not a file.

The g-/j- templates are not hashed, so Step 6's list of three edited hashed files plus the new helper is complete. Building a local fixture in the test file matches what the other suites do (`t/v22-rounds.t:36`, `t/closure-gate.t:1122`).

## Findings

1. **The block `assemble_rules` would extract does not have the inputs its proposed signature claims**
   Step 2 moves the rule assembly into `assemble_rules($anchor, $end_tree, \@untracked)` and says the main flow calls it unchanged. Step 3 then reuses it as `assemble_rules($start, $end, [])` with no private index. The existing block does not work that way:
   - `rule_matches` (`:2126`) runs `git diff --name-only <anchor> -- :(top,glob)<rule>`. That compares the anchor with the **working tree**, not with an end tree, so an `$end_tree` parameter has no consumer in the moved code.
   - `upstream_rules($upstream)` depends on `CWF::Upstream::classify(... end => write_tree())` (`:688`). That runs before the block and reads the private index after the `add -u`, which the measure path never builds.
   - The helper's own comment (`:555`) says plain `git diff` refreshes the index's stat data. If `rule_matches` ran without `GIT_INDEX_FILE` set, it would touch the live index, which contradicts Step 1's own case that the live index is left unchanged.

   Fix: state in Step 2 that `rule_matches` gains an end argument and becomes a two-tree diff (`<anchor> <end>`). The normal run passes E; the measure passes the end commit. State also that the `classify` call moves into the sub, or feeds it, with `end => <end>^{tree}`. Otherwise "reuse the same rules" is not achievable as written, and the refactor will quietly diverge from the plan.
   Grade: Correct, important

2. **Step 6 skips the pre-refresh verification in `hash-updates.md`**
   `.cwf/docs/conventions/hash-updates.md` § "Pre-refresh verification" requires a check before refreshing an entry. For each hashed file, run `git log --oneline <last-hash-set-commit>..HEAD -- <path>` and confirm that the commits since the hash was last set are the intended ones. Step 6 goes straight from `sha256sum` to editing the manifest for `security-review-changeset`, `testing-execution.md` and `retrospective.md`. Fix: add that per-file check to Step 6, ahead of the edit.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the rule-assembly refactor assumes an end-tree input the existing rule matching never takes (it diffs the anchor against the working tree and reads the private index), so the measure cannot reuse it read-only as written; the hash refresh skips the convention's per-file history check
```