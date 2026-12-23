<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 335
     Window start: 03f77be5cb5ddb31162c3ac1d911ac89de6f045d   Run key: 03f77be5cb5d-1798012660
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; "whether `cwf-seal work` finds something to commit" joins FR1's list, and AC7 keeps the setting on while the advice is followed (Correct)
- robustness-2: applied — important; the exclusion exemption is limited to a v2.1 round, FR5 looks only at the paths the phase commits, and AC7 gets the planning-phase case (Correct)

I read the plan against `cwf-seal`, `CWF::Seal`, `security-review-changeset` and `cwf-checkpoint-commit`. I ran no git experiments, because reviewers may not create files. What I say about git hiding a staged submodule rests on the plan's own Measured Baseline.

Last round's three findings are all applied: FR5 is judged after staging, NFR2 asks for advice that works, and the v2.2 and v2.1 rounds are separated. NFR5, AC5, AC6 and AC9 are testable as written. Two gaps remain, both around FR5.

## Findings

1. **No requirement covers `cwf-seal work` saying "nothing to commit" when the submodule was staged**

   FR5 covers only "a moved submodule that git would not stage". On git 2.43.0 the baseline says `git add -u` does stage it. The next step in `cwf-seal work` is `git diff --cached --quiet` (`.cwf/scripts/command-helpers/cwf-seal:67`), and the baseline says an index diff misses the submodule under `all`. So when the bump is the only change, `cwf-seal work` prints "nothing to commit" and exits 0 with the bump staged.

   Once FR1 is in, the review round refuses that bump as uncommitted, and the user loops between the two commands. On a newer git the same thing happens after the user follows FR5's advice and stages the submodule by hand.

   FR1's list of answers does not include this one. AC7 tests only staging that skips the submodule. FR3 would list the call, but no acceptance criterion says what it must answer.

   Fix:
   - Add "whether `cwf-seal work` finds something to commit" to FR1's list. AC1, AC3 and AC5 then cover it on the git in use.
   - In AC7, keep the ignore setting active while the advice is followed, so that the second `cwf-seal work` is shown to commit the bump.

   Grade: Correct, important

2. **FR5's exclusion exemption contradicts today's v2.2 behaviour, and the phase's scope is not stated**

   FR5 says a submodule set aside by a review exclusion rule does not count. AC7 says such a submodule "does not stop a round", without naming a format.

   In a v2.2 round, the uncommitted check at `security-review-changeset:519-535` runs `changed_since` over the chain's pathspecs (`Seal.pm:45-55`). Those leave out round output, `BACKLOG.md` and some phase files, but not a project's declared exclusions. A moved, uncommitted submodule under a declared exclusion is therefore refused today with no ignore setting. FR1 and FR2 require that to stay, so AC7's last clause cannot pass for v2.2 without loosening the gate. The Trade-offs section says loosening a gate is not this task's to do.

   The same sentence, "Only a submodule still moved after staging counts", does not limit the check to what the phase stages. `cwf-seal work <n> b` stages only the a-e phase files. A submodule moved elsewhere is still moved afterwards. Read literally, FR5 would stop that commit, which succeeds today.

   Fix:
   - Limit the exclusion exemption in FR5 and AC7 to the v2.1 round.
   - Say that FR5 looks only at paths within the phase's work under review.
   - Add one AC7 case: a moved submodule does not stop `cwf-seal work` in a planning phase.

   Grade: Correct, important

```cwf-review
state: findings
findings: 2
summary: the seal helper can still say "nothing to commit" for a staged but hidden submodule and no criterion covers it; the exemption for excluded submodules contradicts the existing uncommitted-work refusal in sealed tasks, and the new stop is not limited to the paths a phase commits
```