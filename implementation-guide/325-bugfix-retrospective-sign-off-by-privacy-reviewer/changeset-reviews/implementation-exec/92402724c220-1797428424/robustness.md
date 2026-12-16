<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 325
     Window start: 92402724c22046f426a43902faa0f109a9a622c9   Run key: 92402724c220-1797428424
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; at j, a changed path outside the bookkeeping gets the route "revert it, or the owner waives" (Useful)
- robustness-2: applied — minor; the seal problem names what it cannot sign off, and a mode offends only when it changed (Useful)
- robustness-3: applied — minor; as best-practice-1 (Correct)
## Robustness review: Task 325 f- changeset (round 2)

I read the changeset and last round's robustness report. All four of last round's findings are addressed in the diff:
- The squash now runs the finding and limit block when the tip is a j seal.
- The checkpoint stages `j-retrospective.md` only.
- Step 9a states that the code check happens at the seal.
- `_j_masked_same` now compares the index blob as well as the working tree.

I read the surrounding code: `Seal.pm` (`records`, `tip`, `changed_since`, `closure`, `_blob`, `_git`), `cwf-seal`, `review-report-preserve`'s seal step, `TaskState::_round_count`, `_at_limit` and `_limit_decision`, `CWF::IO::is_str`, and how `cwf-record-finding-resolution` stages.

These parts are sound:
- **The newest-round guard in `closure`.** `_round_count` builds its runs from `records`, the same newest-first seal list `closure` gets from `tip`, so `limit_decision` and the guard read the same newest review seal. `$seal` is always in `@$recs`, so `$newest` is always defined. A preserved round whose seal was refused never enters `records`, so it cannot steer the decision.
- **`_j_masked_same`.** An index entry that cannot be read (missing, or a conflict stage) gives undef, which counts as changed. That fails closed.
- **`bookkeeping_offenders` `--raw` parse.** Output that cannot be read dies inside `records`' eval and fails that seal only. A deleted file (`000000`) passes, and a deleted `a-` is still caught by the baseline check.
- **`_json_same`.** It tells strings from numbers, compares booleans by class, and treats a decode failure as "differs".
- **Path sets.** `chain_specs('all')` gives the same set as the old union of exec and bookkeeping. The squash's switch to `'exec'` reads the same records as the removed `squash` family.
- **`cwf-seal`.** It rejects a letter with no chain (line 38) before `work_specs` runs.

## Findings

1. **At j, closure tells the agent to do something that cannot clear the refusal when code is left uncommitted**
`cwf-seal` now stages `work_specs`, which at j is bookkeeping only. The producer's dirty check (`@CHAIN`) also covers bookkeeping only. So a code edit left uncommitted at j is never staged and never blocks the round. Closure then catches it:
- The `j_tip` branch (specs `:(top)`) falls through to the generic route at `closure`'s last line, "commit it (cwf-seal work) and run a review round". But `cwf-seal work N j` does not stage code, so it prints "nothing to commit" and the refusal repeats.
- With no j seal, the route at line 412 says "run the privacy round". That round does not include the code either, and it uses up a round towards the limit.

Before this diff, `cwf-seal work` at j used the exec specs, so this route did clear the refusal. The diff caused the loop. The only ways out are to revert the edit or have the owner waive, and the message names only the second.
Fix: when `$is_j` and a changed path is outside `chain_specs(…, 'bookkeeping')`, give the route "code cannot be signed off at j-: revert it, or the owner runs: <waive>".
Grade: Useful, minor

2. **A bookkeeping file with the wrong type or mode is reported as a "non-bookkeeping path"**
The new `--raw` loop in `bookkeeping_offenders` adds its hits to the same `@off` list. `records` reports that list as "a j seal covers non-bookkeeping paths: CHANGELOG.md". For a symlink or executable this is misleading: `CHANGELOG.md` is bookkeeping, and the real cause, its type or mode, is not named.

The check also tests only the new mode, never whether it changed. In a project whose `CHANGELOG.md` (or a phase file) is already committed as `100755`, every j seal that edits it fails. The only route left is the owner's waiver, and the cause text gives no hint why.
Fix: return or report the mode offenders under their own cause, e.g. "not a plain file: …". Flag executables only when the mode changed in the range, or keep the strict rule on purpose and name it in the cause.
Grade: Useful, minor

3. **`work_specs` returns an empty pathspec list for a letter with no chain, and git reads that as "every path"**
`work_specs` ends with `chain_of($letter) // return ()`. An empty list passed to `git add -u --` (in `cwf-seal`) stages every tracked change in the repository. Passed to `changed_since` in the producer, it compares the whole tree. Neither current caller can reach this branch: `cwf-seal` checks the chain at line 38, and the producer only calls it inside `defined $chain`. So the guard never fires today, but if a future caller reaches it, the default fails open in a shared helper.
Fix: `// die "phase $letter has no review chain\n"`, so the impossible case refuses instead of widening.
Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: at j, closure tells the agent to run cwf-seal work for uncommitted code, which it no longer stages, so the refusal repeats; a bookkeeping file's mode or type offence is misreported as a non-bookkeeping path
```