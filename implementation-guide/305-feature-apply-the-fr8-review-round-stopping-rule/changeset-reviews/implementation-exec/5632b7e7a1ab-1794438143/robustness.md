<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 305
     Window start: 5632b7e7a1abbc858b124cab46b83a4c62824716   Run key: 5632b7e7a1ab-1794438143
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- robustness-1: applied — a staged-only edit to a hashed file is now tested, as is a commit since the round.

## Robustness review: implementation-exec changeset (task 305, round after `85a6b65fc769-1794418339`)

What I checked:

- **Tagged death in `_at_limit` / `limit_decision`** (TaskState.pm, diff lines 163–193). An owner record that does not verify now dies with the prefix `owner-record: `, and `limit_decision` strips it and reports `unreadable`. Anything else is reported as `uncountable`. Both paths fail closed and go to the owner. The other two dies in `_at_limit` ("the rounds cannot be counted", "the round limit cannot be read") cannot start with that prefix, so neither can be misclassified. `at_limit` still dies on an unverifiable owner record, as it did before. Its only production caller is `cwf-record-finding-resolution:151–160`, which wraps it in `eval` and refuses `dropped` on any error. That stays fail-closed; the refusal text just gains the prefix.
- **`check_named_args` in `_limit_decision`** (diff 200–207). `required` tests `defined`. `count` is always defined when `$at` is 1, `owner` may be undef and is listed as optional, and every caller of `limit_decision` (TaskState:3125, 3465; Validate/Workflow:321; control:112; security-review-changeset:2119) passes a defined `file_path`. So the new check rejects no legitimate call. A croak from it is still caught by the `eval` at TaskState:3874 and becomes `owner unreadable`. That is fail-closed, and the detail now names the defect rather than a misleading record cause.
- **`$UNCOUNTABLE_REPAIR`** (diff 106–112, 134, 217, 232). It is one shared repair message, used in control, the commit gate and validate. Validate/Workflow loads CWF::TaskState at compile time (line 18), so the fully qualified read cannot be undef.
- **`@GIT_LOCATION_VARS` import** (diff 74, 98, 121–124). Exporter aliases the glob, so `@CWF::TaskState::GIT_LOCATION_VARS` in `t/closure-gate.t:1235,1327–1334` still resolves to Common's array.
- **`integrity_changed` live-index filter** (security-review-changeset:1788–1794, diff 245–251). A live-index path now counts only when it differs from both HEAD and `$tip`, the same rule as `probe_measure:1743–1746`. Git failures still exit 1 through `$live`, so the probe fails and the gate refuses. HEAD is already resolved one call earlier in `probe_measure`, so an unborn HEAD cannot newly break it. Cases checked:
  - Staged post-round edit with the worktree restored: counted.
  - `git rm --cached` after the round: counted.
  - Unstaged work from before the round: correctly no longer counted.
  - Not covered: an edit committed directly to HEAD after the round, with the worktree then restored to the round-end content. The earlier filter counted this. The design already records committing outside the checkpoint as an existing bypass, and `probe_measure` has the same rule, so this is a note, not a finding.

## Findings

1. **The narrowed live-index side of the integrity count has only a negative test.** The change at security-review-changeset:1791–1794 makes the integrity count less likely to fire. The only test added (`t/limit-decision-agreement.t:310–314`) checks that unstaged work from before the round does *not* count. Nothing tests that a post-round change to an integrity-relevant file that exists *only in the live index* (staged, worktree restored to the round-end content) still yields `owner integrity`. The existing AC6 subtests change the worktree, which the first `diff` already catches. The `probe_measure` index-side tests (`t/security-review-changeset.t:4186–4192`) cover the changeset count, not the integrity count, and run with `integrity unreadable`. So if this filter ever became too narrow (an empty `%staged`, a wrong pathspec), the integrity count would undercount and the agent could close the phase, and no test would fail. Suggested fix: in the excluded-script subtest, `git add` an edit to `tools/x.sh`, restore the worktree, and assert `owner integrity` from both the decision and the gate.

```cwf-review
state: findings
findings: 1
summary: the post-round integrity count now ignores live-index paths not staged against HEAD, but only the no-false-positive case is tested; a staged-only edit to a hashed file has no test proving it still sends the phase to the owner
```