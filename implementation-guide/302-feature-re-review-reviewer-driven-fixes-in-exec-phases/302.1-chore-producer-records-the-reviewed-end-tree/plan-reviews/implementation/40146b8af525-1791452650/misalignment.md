<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.1
     Plan revision: 40146b8af5257239a6c32effcaaafc4da209100e   Run key: 40146b8af525-1791452650
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Owner chose re-review (round 3) for this round's fixes.

- 1 Three unlisted `run_marker_text` fixture callers: applied — listed, plus the rule that every grep hit moves in the same commit.

I found one problem: the plan changes `run_marker_text` to take named arguments but lists only one of its four test-file callers. The rest of the plan lines up with existing code.

I checked the plan against the alignment set (18 entries; one defect, `central-template-pool` has a truncated applies-when, which does not affect this plan). I also checked the dead-code plan-time heuristics and the code the plan changes. Last round's misalignment report was mine (the marker names this lens), and all four of its findings have been applied:
- The ref builder now uses `CWF::TaskPath::$TASK_NUM_RE`.
- `--no-color` has been added to both diffs.
- `clean-filter-configured` is now in the exit-1 list.
- The plan now names `git_check`, `capture_git_soft` and `$scrub`.

**What already lines up with existing code**
- The `:(top,literal)` prefix matches what `derived_stub_rules` already does (`security-review-changeset:1204`).
- Keeping `rule_matches` on `:(top,glob)` is consistent with that file's own split between literal and glob pathspecs.
- `git_check` (1532) returns git's exit code, so it suits "1 = not configured". `capture_git_soft` (887) gives the "warn, don't exit" behaviour keepalive needs.
- `cwf_ref` returns a value plus a reason, the same shape as `run_key` and `run_marker_text`. It uses `$RUN_KEY_RE` and `$TASK_NUM_RE`, and both are importable: `TaskPath` already imports `Common`.
- The numstat moves to `-z` (`docs/conventions/git-path-output.md`). Today `count_production_lines` (1743) reads output without `-z`, so this fixes an existing gap.
- Each file's hash is refreshed in the same commit that changes it (`.cwf/docs/conventions/hash-updates.md`).
- No existing `check-attr`, `update-ref`, `write-tree` or `refs/cwf` helper exists under `.cwf/`, so nothing is being reinvented.

**Finding**

1. **The plan misses three callers of `run_marker_text`.** Files to Modify, `Common.pm` bullet, says the function will take named arguments. Supporting Changes moves the callers in `t/run-marker-contract.t` only. Three other test files call it with positional arguments and are not listed:
   - `/home/matt/repo/coding-with-files/t/report-preserve.t:62`
   - `/home/matt/repo/coding-with-files/t/review-report-preserve.t:75`
   - `/home/matt/repo/coding-with-files/t/subagentstart-changeset-review-ledger.t:84`

   The first two are fixture writers whose comments say the production writer spells the marker so a fixture cannot drift from it. Under named arguments their calls would be read wrongly or refused, and the marker fixtures in those files would break. Step 1 says "green on its own", but it does not name them. Fix: add the three files to Supporting Changes and to Step 1. Also state the rule: every caller found by `grep -rn run_marker_text .cwf t` moves in the same commit.

```cwf-review
state: findings
summary: switching run_marker_text to named arguments leaves three test fixture writers on the old positional call, unlisted in the plan, so the step cannot stay green as written
```