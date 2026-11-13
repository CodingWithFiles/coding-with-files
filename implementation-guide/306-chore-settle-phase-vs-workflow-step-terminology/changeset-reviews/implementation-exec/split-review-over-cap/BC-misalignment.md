## Misalignment review: Task 306, part B+C

The alignment set is degraded: `defects: 1` (the `central-template-pool` applies-when was truncated; treated as applying).

## Findings

1. The TC-DOCS `unlike` can never fail (`\\b`).
2. `review-report-preserve --phase` takes a phase stem or plan type, the same domain as classify's renamed flag, but is not renamed. Its re-run advice says `--phase-glob` where the skills say `--phase-stem`. This is the owner's scope call.
3. `alignment-review.md` shows only `--phase-stem=<stem>` and `alignment-set-<phase>.out`. The file is named by the group, and `--phase-glob` is not described.
4. Rewritten text still says "step": `phases.md` "Per-step guidance" and `## Steps`; the `task-type-inference.md` Step column; `security-review.md` `<step>`; the `t/round-limit.t` comment.
5. Formatting leftovers: `t/taskcontextinference.t` `=>` spacing; `TC-WFSTEP-ACCEPT` and the column alignment in `t/security-review-changeset.t`.
6. `make_task` duplicates `create_task_chain`. Minor.

```cwf-review
state: findings
findings: 6
summary: a rewritten TC-DOCS regex (literal \\b) can never fail, disabling the stale --phase guard; review-report-preserve keeps --phase for a stem value although the same-domain classify flag was renamed (owner scope call); alignment-review.md and some rewritten prose still describe phases with the old wording and flag forms
```
