<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 305
     Window start: d5d8c9e5b219a8f6af00f69951d80d3c27fc2d1f   Run key: d5d8c9e5b219-1794439756
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- misalignment-1: applied — plan-review.md and both exec skills split exit 4: uncountable rounds go to the owner, round-limit-invalid is the agent's fix.
- misalignment-2: applied — the false shared-first-line comment is gone and the POD files the invalid setting as limit-config.

Misalignment review of the task 305 implementation-exec changeset (round 5, window `d5d8c9e5b219..worktree`). I judged it against `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-305/alignment-set-implementation-exec.out`.

**Gaps in the alignment set.** The header shows `defects: 1`: the `applies-when` for `central-template-pool` is cut short. The part that survives does not apply, because the diff touches no template, symlink set or phase-set reader. `wf-phase` was filtered out, and this diff does not edit it.

**Prior round (`5632b7e7a1ab-1794438143`, misalignment-1).** It is fixed in the code. At the limit, an invalid `max_review_rounds` is now its own condition, `limit-config`. That condition maps to an agent repair ("fix the max_review_rounds setting"). Only `uncountable` keeps the owner route, and the glossary sentence now draws the same line. Two places still disagree with that fix (findings 1 and 2).

**What I checked.**
- `hash-updates.md`: every hashed file this diff edits has a refreshed sha256 in `script-hashes.json`: glossary, TaskState, Validate::Workflow, review-report-preserve and security-review-changeset. Compliant.
- `git-path-output.md`: the new `diff --name-only -z` in `_committed_since` is split on NUL. The `-z` calls inside the `$staged_vs_tip` closure are too. Compliant.
- `perl.md`: git runs only through `pinned_git` / `capture_git`. No shell is spawned and no module is added. Compliant.
- Reuse and idioms:
  - `_committed_since` copies `delete local @ENV{@GIT_LOCATION_VARS}` plus `CWF::Common::pinned_git` from TaskState.pm:3577–3589.
  - The new `capture_git` call in review-report-preserve uses the `unset => \@CWF::Common::GIT_LOCATION_VARS` form already found at Validate/Security.pm:470.
  - `limit_repair_text` is a function you call to get the text, the same way `limit_owner_text` works. That resolves the last round's best-practice point that the text was a package variable another module read by its full name.
  - The tag table `%AT_LIMIT_TAG` replaces the single `$OWNER_RECORD_FAILURE` prefix, and both prefixes are now read in one place.
  - The `$staged_vs_tip` closure removes the second copy of the staged-index rule that last round's notes pointed out.
  - Tests calling the private `_committed_since` follow established practice: 42 `CWF::TaskState::_…` calls across 8 test files.
- Not applicable: tmp-paths, worktree-process, shell-hygiene, subagent-tool-selection, session-hygiene, standing-requirements, commit-messages, design-alignment (nothing renamed), numbering, context inheritance, task nesting.

## Findings

1. **The skill docs still send an invalid round limit before a round to the owner, but the new glossary sentence says the agent fixes it there**
   - The rewritten glossary paragraph (`.cwf/docs/glossary.md`, `round limit`) says that for `limit-config` "the agent fixes it, as it does when the same setting stops a round from opening (`round-limit-invalid`)". The code agrees:
     - control answers "fix the round limit: …" (TaskState.pm:3654);
     - the refusal text says "No review round opens until it is fixed" (TaskState.pm:4395).
   - The procedures an agent actually follows on the producer's exit 4 say the opposite. Exit 4 covers `round-limit-invalid` (`security-review-changeset:474`). These say "stop … put the owner's choice":
     - `.claude/skills/cwf-implementation-exec/SKILL.md:213`: "exit 4 (limit unreadable, or rounds uncountable) … put the owner's choice";
     - `.cwf/docs/skills/plan-review.md:29`: "exit 4 the limit unreadable or uncountable: stop and put the owner's choice";
     - `.claude/skills/cwf-testing-exec/SKILL.md:82` describes exit 4 as only "the rounds could not be counted" and routes it to waive or re-review. Line 185 then says exit 4 "includes `round-limit-invalid`", which puts that case under the owner route.
   - These lines are not in this round's diff. But this round chose the agent route for an invalid setting and wrote that choice into the glossary as the pre-round rule, so they now contradict the canonical term. Split exit 4 in the three docs: an uncountable count goes to the owner; an invalid `max_review_rounds` is the agent's fix.

2. **A new comment claims both repair texts share the pre-round first line, and the decision's POD still files an unreadable limit under `uncountable`**
   - The comment at `.cwf/lib/CWF/TaskState.pm:3635–3636` says the repair is "The same first line as before a round opens (`fix the round limit:`)". Neither entry in `%LIMIT_REPAIR` starts that way. `limit-config` starts "fix the max_review_rounds setting", and `uncountable` starts "put this to the owner:". One invalid setting is therefore named two ways, depending on which side of the limit the agent is on.
   - The `limit_decision` POD (TaskState.pm:3887–3889) still says condition `uncountable` applies when "the rounds or the limit cannot be read". After this diff the limit case is `limit-config`. The glossary (`.cwf/docs/glossary.md`) is now correct, so the POD is the stale copy.
   - Fix: use one first line for both sides, or drop the claim from the comment. Add `limit-config` to the POD.

Notes, not findings:
- The review-report-preserve comment on `limit_fields` attributes `head` to "(Task 305, c- D5)". `head` comes from f- round 4, and the matching TaskState comment was changed to plain "(Task 305)".
- Glossary condition 10 covers both "no HEAD recorded" and "a commit since HEAD". The code reports the first as `head` and the second as `integrity`. That is consistent with what each owner text says, but the number does not map to a single condition key.

```cwf-review
state: findings
findings: 2
summary: the agent now fixes an invalid max_review_rounds setting at the limit and, per the new glossary text, before a round opens, but three skill procedures still send that pre-round stop to the owner; a comment claims a shared repair first line that does not exist, and the decision's doc still files a bad limit as uncountable
```