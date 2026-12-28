<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 348
     Window start: 80ecfd93e9b690f42cf50c945292a8e61edf95df   Run key: 80ecfd93e9b6-1798465458
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the value is `ledger-` and the reader's reason, as `marker-` and its reason already are. One branch fewer and no near-synonym (Simple); the wrong rationale goes with it

Improvements review of `./implementation-guide/348-bugfix-keep-launch-ledger-readable-on-reviewer-resume/c-design-plan.md`.

**Read in full**: the plan, `a-task-plan.md`, `b-requirements-plan.md`, the changeset file, and the previous phase's report for this lens (its marker names improvements). There is no prior round on this plan.
**Not read**: the four source-history artefacts (4 of 4 supplied). I read the current code instead, and nothing below turns on history.
**Code read, not run**:
- `read_ledger` and `read_ledger_entry` (`.cwf/lib/CWF/Common.pm`)
- `begin_review_run`, `_compact_ledger` and `_compact_lines` (`.cwf/lib/CWF/ArtefactHelpers.pm`)
- `ledger_state` and `run_attribution` (`.cwf/lib/CWF/SecurityReview.pm`)
- `belongs_to_run` (`.cwf/lib/CWF/ReviewCapture.pm`)
- the discovery output in `.cwf/scripts/command-helpers/security-review-classify`
- the run-attribution section of `security-review.md`, and the glossary's launch-ledger entry

**What is already the smaller option**
- **D1**: one rejection in `read_ledger` becomes a skip. The rejected alternatives (same-run-only repeats, a check in the start hook) are each worse, for the reasons given.
- **D2**: this was my finding last phase, and the owner has since decided to keep the rule. I do not re-raise it. The plan now states the `late-unplaceable` consequence, which was the other remedy I offered. Within that decision, one rule in the shared function is smaller than a ledger-only option. Capture-record lines carry no `agent_id`, so they are unaffected.
- **D4**: pointing the two exec skills, `plan-review.md` and the classifier header at one table removes duplicated text. The two `Common.pm` comments it counts are the right two: the one above `read_ledger`, and "WHY NOT THE LEDGER" in the capture-record section.

## Findings

1. **D3 adds a composite value where the existing `ledger-` prefix plus the reader's reason would do**

   Where: D3's decision and rationale, D4's table row, and the `run-attribution:` list under Data Models.

   What is wrong:
   - The rationale says `ledger-unusable (<reason>)` follows the `unavailable (<reason>)` form "the same line already uses". The classifier never prints that form on this line. Whenever attribution fails there is no run epoch, so it exits 1 with an error before the `run-attribution:` line. Its header says so: "There is no `unavailable` token". The form exists only in the internal return value and the error text. A comment further down the classifier still describes it as printed, which may be the source of the claim.
   - `ledger-unusable` and `ledger-unavailable` are near-synonyms for different states with different remedies. The change exists to stop readers applying the wrong remedy.

   What to do:
   - Have `ledger_state` return `ledger-` followed by the reader's reason: `ledger-malformed`, `ledger-oversize` or `ledger-unreadable`. `ledger-absent` is already that prefix plus the reason `absent`, so one expression covers every reader failure, with no special case for `absent`. A path-lookup reason takes the same form.
   - The precedent is confirmed in the code: `run_attribution` returns `"marker-$merr"`, and the reference table already writes those as `marker-<absent|legacy|…>`.
   - Keep one table row, `ledger-<malformed|oversize|unreadable>`, with D4's single remedy. AC6 and AC7 are met unchanged.

   Trade-off: readers see three literal tokens instead of one with a variable part, and searching for one fixed word no longer finds them all. Against that, each token says what is wrong, the wording clash goes, and the function has one branch fewer. If the author keeps `ledger-unusable (<reason>)`, the rationale still needs correcting.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new "ledger-unusable (reason)" value is justified by a form the attribution line never prints and reads almost the same as "ledger-unavailable"; joining "ledger-" to the reader's reason, as the marker reasons already do, is simpler
```