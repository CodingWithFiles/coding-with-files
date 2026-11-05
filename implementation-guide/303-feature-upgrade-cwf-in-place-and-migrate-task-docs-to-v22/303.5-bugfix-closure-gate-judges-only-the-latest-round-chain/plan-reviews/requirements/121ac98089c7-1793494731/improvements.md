<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 303.5
     Window start: 121ac98089c741992216ae2bf899f3e4b9bad582   Run key: 121ac98089c7-1793494731
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Inputs read.** I read in full the plan file, `a-task-plan.md` (written), and last round's improvements report (`plan-reviews/requirements/4fc87d1d4bb3-1793494570/improvements.md`). Its marker names the improvements lens. The changeset touches only the plan file, so there was no code for the changeset rubric. I did not read its diff body, because the plan as it stands is what I am reviewing. To check the plan's claims I read `previous_round`, `latest_end` and `_letter_tip` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:1940-2094`.

**Last round's findings.** The two acceptance-criteria duplicates (3 and 4) have been fixed. Finding 2 was partly applied: FR3 now says where an off-chain over-cap waiver sits, but NFR4 still keeps its "cannot place, refuses" bullet. Finding 1 was not applied: the linkage-versus-recency refusal is still there as FR4, with a new acceptance criterion. Findings 1 and 2 below take each of these up again against the current text.

**Premise.** Reusing `previous_round` and the existing tip walk is the smaller design, and FR2's fork refusal reuses `_letter_tip`'s existing `end-ambiguous`. Everything in this plan should be built.

**Findings**

1. **FR4 duplicates FR1's forward walk, and adds a refusal that has no repair path (R3, R1).** FR4's acceptance criterion is: clean round A with a skewed-later clock, then an over-cap waiver, then round B with open findings. That is exactly FR1's fourth acceptance criterion (round, over-cap waiver, round: "the forward walk reaches the last round, and the gate judges it"). Combined with FR5's unresolved-finding refusal, it already refuses. Beyond that, FR4 refuses only one extra case: the round the walk reaches is *clean* but its key orders before A. Blocking there protects nothing, because every record on the chain was reviewed. Records cannot be edited, so that phase stays unclosable until the clock passes A's skewed epoch. That is the class of defect this task exists to remove. **Fix:** drop FR4. Change FR5 to say every refusal applies to the last round the walk reaches, not to the selector's round, and keep FR4's acceptance criterion under FR1 as the skew test. **Trade-off:** skew along the chain is then tolerated rather than reported. NFR4 already accepts skew between chains, so this is consistent.

2. **FR3's per-kind placement list and NFR4's "cannot place" bullet can both be replaced by FR1's walk (R3, R1).** Being on the chain can be defined in one line: a record is on the latest chain if and only if FR1's walk reaches it, and every other record is ignored. Most of FR3 restates that or contradicts it:
   - "If that chain is the latest chain, it is on it" just repeats the definition.
   - "Holds a round ordered before the latest round, so off it" gives the wrong answer when the walk forward from the latest round reaches a round with an earlier key. FR4 exists only to paper over that.
   - The two bullets leave a waiver-only stray chain unplaced, so it falls through to NFR4's refusal even though FR1 says off-chain records have no say.

   Run-key order is needed in only two places: choosing the latest round (the selector already does this) and FR6's declined rounds. `previous_round` takes the last listed run (`$runs->[-1]`), so "ordered before the latest round" in FR6 just means "not the latest round". **Fix:** replace FR3's placement bullets with the walk-membership sentence. Keep FR3's "no second ordering" clause, its unreadable-epoch refusal and its three acceptance criteria. Delete NFR4's "Fails closed: … cannot place" bullet; the unreadable epoch is then the only record that cannot be placed, and FR3 already states that one. **Trade-off:** none that I can find. The per-kind list exists only to make the fail-closed bullet total, and walk membership is total by construction.

```cwf-review
state: findings
summary: the linkage-versus-recency refusal is already covered by walking forward from the latest round and adds an irreparable block on clean chains; the per-kind on-chain placement rules and the cannot-place refusal reduce to "on the chain iff the walk reaches it"
```