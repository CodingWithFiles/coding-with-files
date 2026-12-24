<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 340
     Window start: e5b34b2024568290dbeaf57517215e39c89106b0   Run key: e5b34b202456-1798119335
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; a re-run needs neither option and keeps the recorded outcome (Correct)
- misalignment-2: applied — minor; both documents are added (Correct)

I reviewed the current design file and the edits to `b-requirements-plan.md`. I checked them against the alignment set, the glossary, `versioning-standard.md`, `design-alignment.md`, and the code the design names: `CWF::TaskState`, `CWF::Seal`, `CWF::Backlog`, `backlog-manager`, `CWF::IO`, `CWF::Common`, `CWF::Validate::Config` and `cwf-manage`.

**Degradation:** the alignment set header shows `defects: 1` (`central-template-pool`, truncated `applies-when`). This design touches no template, so it has no effect here. `dropped` is 0.

**Previous round:** all four findings are applied in the text.
- D3 names both places that turn a route into text, and the route order.
- Retiring reuses the existing note.
- `parse_semver` is fixed and used, not worked round.
- The `TrustFiles` section of `security-review.md` is in the docs list.

**Requirements edits:** FR7 and AC4 agree with D6 on the highest impact seen, and on a release that descends from none of the remote's releases. I found nothing to change.

**What fits what already exists** (nothing to change):
- **D3:** `_declined_round_route` already handles owner, flag and fix in that order, so `rate` slots in.
- **D4, "what was closed stays closed":** `limit_decision` already takes `closed_under_old_rule`. It is the same idea with the same default: strict unless the caller says otherwise. Using that name for the new option avoids a second term.
- **D4:** `retired_blocks` is the one reader of retired blocks and can carry D2's line.
- **D6:** `version_cmp` and the corrected `parse_semver` cover the ordering. `cwf-manage` already calls `ls-remote --tags -- <source>` in the option-safe form D5 asks for.

## Findings

1. **Finishing a half-done retire would be refused by the new rule, and the validator's own repair command would stop working**
   Where: D2, first paragraph and last bullet.
   - `retire` writes the changelog first, then the backlog. If it stops between the two, `validate` reports GLOBAL-004 and tells the user to run `backlog-manager retire --uid=… --task=…` (`Backlog.pm`, lines 950-952). For a security issue, D2 refuses that command because it has neither `--fixed` nor `--not-fixed`.
   - On that re-run, `cmd_retire` finds the block already there and skips the changelog write. If the user passes the other outcome this time, the first one stays in the changelog and nothing says so. The release check then prints or asks according to the first.
   - D2 covers only how the half-done block is recognised, not what the re-run needs or does.
   - Fix: say in D2 that when the block already exists, its recorded outcome stands and neither option is needed. A different outcome given on the re-run is refused, naming the recorded one. The printed repair command then stays correct as it is.

   Grade: Correct, minor

2. **Two documents that state what this design changes are missing from the docs list**
   Where: Component Overview, "Docs", and "Existing code" (`CWF::Validate::Config`).
   - **`.cwf/docs/workflow/versioning-standard.md`**, lines 68-69, quotes the `last_released` pattern as `/^v\d+\.\d+\.\d+$/`. Fixing that test makes the quoted pattern wrong. The message text in `Config.pm` (line 197) repeats it too. The requirements also define a release by this document, so it is where a reader would expect to learn that publishing one is now checked.
   - **`.cwf/docs/skills/retrospective-extras.md`**, § "8.2 Retire Completed BACKLOG Items" (line 184), gives the agent the exact `retire` command, without the new option. This is the step where most entries are retired. An agent following it would be refused for each security issue. The refusal costs a wasted step, not a missed issue.
   - Fix: add both to the docs list.
     - In the versioning standard, correct the pattern and add one line pointing to the release check's documentation.
     - In 8.2, say that a security issue also takes `--fixed` or `--not-fixed`, pointing to the backlog manager's reference for the rule.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: finishing a half-done retire of a security issue would be refused by the new fixed/not-fixed rule, although the validator prints that very command as the repair; and the versioning standard and the retrospective's retire instructions, which state the rules being changed, are missing from the documents to update
```