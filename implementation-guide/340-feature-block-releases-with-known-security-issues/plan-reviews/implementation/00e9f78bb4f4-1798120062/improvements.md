<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 340
     Window start: 00e9f78bb4f46a303dcf39960be5ba82a74b44e9   Run key: 00e9f78bb4f4-1798120062
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — two findings add a name or an option to steps that stay, and one removes a step; reversal: robustness-6 of round 1
- improvements-1: applied — minor; --format=%H, and the commit is kept beside each blob (Correct)
- improvements-2: applied — minor; no requirement sets a speed, so the step goes and the estimate of about 2 s a release stands in the plan (Simple)

## Improvements review: Task 340 implementation plan (second round)

**Read in full:** the plan, a-, b-, c-, the changeset, my lens's previous report (its marker names improvements) and the shared rules.
**Read in part:** `Seal.pm`, `TaskState.pm`, `workflow-manager.d/control`, `checkpoints-branch-manager`, `cwf-privgrep` and `cwf-claude-settings-merge`.
**Not opened:** the six source-history artefacts, because the current files answered my questions. The path cap left 16 cited paths out; none of my findings needed them.

**Last round's three findings are in the plan as it stands.** It now uses one `git log` for the backlog versions, names `start_of` as the routine that passes `past`, and keeps one version pattern.

**Overall:** the plan is close to the smaller of the options. It adds one script and one hook part, and no library. Two small points remain, both in Step 5.

**Considered and rejected:**
- **Skipping the finding check in `workflow-manager control` when the phase is closed**, instead of passing `past`. It is less plumbing. But Task 327 made `control` run that check on closed phases because of a security finding (recorded in that task's f-). `past` keeps that protection, so the plan's choice is better.
- **Judging every round finding by finding**, which would remove the per-lens branch. The old readings still need that branch under `past`, so nothing would be deleted.
- **Moving `cwf-privgrep`'s `raw_entries` into a shared module.** It drops the commit id, which this check needs, so sharing would mean changing a privacy tool for one more caller.

## Findings

1. **The backlog-history command does not give the commit in a form the script can read**

   Where: Step 5, "Reading backlog versions".

   What is wrong: the listed command has no `--format`. c- D6 needs a commit for each version, both to name one that held the highest impact and to name one that cannot be read. I ran the command as written over `v2.0.328..HEAD`. It prints the author, date and whole commit message in the same stream as the raw records, so the parser would have to pick its records out of free text. `raw_entries`, the model the plan names, does not cover this: its caller passes `--format=%x01`, and it discards the commit.

   What to do: add `--format=%H` to the command, and say that the script keeps the commit id beside each blob id. Take only the record parsing from `raw_entries`.

   Grade: Correct, minor

2. **The timing step builds a scratch repository for a number nothing uses**

   Where: Step 5, "Record the time on a scratch repository made from this history…, with an impact in every version".

   What is wrong: b- sets no speed requirement, and the plan names no time that would change the design. The result would be written down and not acted on. The cost is already easy to bound. `backlog-manager validate`, run here on the real backlog and changelog, took 0.2 s in total. My previous round counted 10 changed backlog versions since the last release tag. That puts parsing at about 2 s for each release, and only when versions record an impact.

   What to do: drop the step and put that estimate in the plan, or state the time above which the reading would be redesigned. What is lost by dropping it: a measured figure for a project with far more backlog changes between releases. The planned scratch repository, made from this history, would not show that either.

   Grade: Efficient, minor

```cwf-review
state: findings
findings: 2
summary: the git command that lists old backlog versions prints whole commit messages instead of a plain commit id the check needs to name; a timing step builds a scratch repository though no speed limit exists and the cost is already about two seconds per release
```