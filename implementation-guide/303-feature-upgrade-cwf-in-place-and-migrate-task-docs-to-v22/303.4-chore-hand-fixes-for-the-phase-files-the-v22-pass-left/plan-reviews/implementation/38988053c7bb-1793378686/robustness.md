<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303.4
     Window start: 38988053c7bb6897698db5473f829780d1ab005d   Run key: 38988053c7bb-1793378686
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1 applied: the header comment, POD, INSTALL.md and the options text say a closure reason is the owner's to give and commit, never the agent's (Steps 4.2, 4.5).
- robustness-2 applied: Step 4.4 builds one fixture per path: round-end-unusable (records converted) and evidence-free (blank record), each through --write and validate.
- robustness-3 applied: Step 1.4 no longer names 303.4.1.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/d-implementation-plan.md` (implementation plan, as amended by the owner's 2026-10-30 decisions).

**Last round's findings.** The redesign has made all four obsolete. There is no sub-cause vocabulary now, so robustness-1 and -3 no longer apply. Nothing goes to `--exclude`, and Step 7's "only v2.2" agrees with that, which settles -2. The re-reviews are gone, which settles -4.

**What I checked:** the plan, and `migrate-v2.1-to-v2.2` in full. In particular I read `plan_tree` lines 255–264, the closure item at 320–326, `record_state`, `write_record` and the write path. I also read the f- Step 1 tally (five `found` classes, 138 of them `round-end-unusable`), INSTALL.md's "Format v2.2" paragraph, and the test file's structure.

From the code:
- `by_reason` plus a non-blank reason does resolve an item.
- The reason regex trims the text, so a whitespace-only reason leaves the item open.
- A `--write` with no open items writes the record as resolved.
- The live validator does not call `closure_refusal`.

So the Step 4 mechanism is sound.

**1. The shipped change hands closure waivers to the agent in every other install.**
- The owner's decision says the waiver is human-owned and the agent never writes it. Steps 5.4's owner-run script enforces that here only.
- The shipped migration cannot tell who wrote a `reason:` line.
- Its header comment (lines 7–9) says the record has "a `reason:` line the agent fills". INSTALL.md step 2 says "The agent resolves each item … or gives a reason and fills its `reason:`".
- Step 4.5 only adds "a reason settles a closure item". Read with the existing text, that tells any install's agent it may waive a v2.1 closure-gate refusal itself.
- The Trade-offs claim that any install can settle its history "with its owner's reason" therefore does not hold.
- **Fix:** in Step 4.5, say in the header comment, the POD and INSTALL.md that a closure item's reason is the owner's to give and the agent must not fill it. Give the `options` text in Step 4.2 the same wording ("the owner gives a reason").

**2. The Step 4 fixture covers one closure class; the real set has five.**
- Step 4.4 tests "a fixture tree whose Finished phase the v2.1 gate refuses" and checks validate on it. That is the only evidence for the decision's claim that "a settled item fails nothing later".
- The five classes go down different migration paths:
  - `round-end-unusable` (138 items) has round records, which `migrate_round_record` converts and validate then checks as migrated records.
  - Others may have none, in which case `compose_blank_record` writes a blank record.
- A path the fixture does not cover will fail at Step 6.4, after the fast-forward. Under "The rule for failures" that stops the task and goes to the owner.
- **Fix:** have Step 4.4 build one fixture per measured `found` class, at least `round-end-unusable` and one with no round record. For each, assert `--write` succeeds and validate passes.

**3. (minor) Stale reference in Step 1.4.**
- It still says "the decisions and 303.4.1's scope are set from this result", but 303.4.1 has been deleted.
- **Fix:** drop the clause, or mark Steps 0–3 as done per f-.

Everything else holds up:
- `reason-fill.pl` is all-or-nothing and idempotent.
- `record-gate.pl` checks the whole staged set.
- The refresh commit and the reason commit are separate, each with an unchanged or empty check run.
- The hash check runs before every scratch run.
- Step 5.3 stops on any open item that is not a closure item.
- The Step 6 write is bracketed by `mech-gate.pl`.

```cwf-review
state: findings
summary: the shipped migration's docs still tell the agent to fill reason lines, so letting a reason settle a closure item lets any install's agent waive the v2.1 closure gate itself, against the owner-only rule; the migration test covers one of the five measured closure classes, so an untested class can fail validation only after the fast-forward
```