<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 303.4
     Window start: 452e1e5548181a4405c743080ab7efa4f6d35f24   Run key: 452e1e554818-1793038737
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — a routed item with no sub-cause is a listed skip (exit 0); an unrouted one refuses; 5.1 fixtures changed to match, with a routed-skip-plus-fill passing fixture
- best-practice-2: applied — failing `record-gate.pl` fixtures added for a reason in no vocabulary row and for an overwritten non-empty `reason:`

I reviewed the implementation plan `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/d-implementation-plan.md` (round 3) against the best-practice sources. Two findings, both about the test fixtures for the scratch scripts.

**Sources.** All five listed directories could be read. The Perl sources apply because the plan's own work is scratch Perl, so I re-read `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (rules 232 and 233). The golang and postgres directories and the claude-code directories were listed but did not apply: the plan has no Go, no SQL and no agent or skill content.

**Last round's finding is resolved.** Owner-typed reasons have been dropped (the plan now says "No reason is typed by hand"), so their refusal rules and the missing fixtures for those rules no longer exist. Step 5.1 now has the all-or-nothing fixture: a mixed run must leave every record byte-identical.

**Changeset window.** The only path in scope is this d- file; the other 30 files in the window are `plan-reviews/**` and were excluded. There is no code in the window, so the code rubric has nothing to apply to.

**Finding 1: one `reason-fill.pl` failing fixture contradicts how Step 5.5 uses the script.**
Source: `testing-debugging.md` 232 says a failing test must state what the correct failure is.
- Step 5.1 lists "a closure item with no sub-cause" as a fixture where the script must exit non-zero. Combined with the all-or-nothing rule, that run writes no record.
- But the script's own rule says such an item "gets nothing and is listed", which reads as a skip, not a refusal.
- Step 5.5 runs `reason-fill.pl` over records that are expected to hold exactly these items: the unconfirmed ones the owner routed in Step 5.4.
- As written, the reason commit either can never succeed, or the fixture asserts the wrong behaviour.

Fix: decide what happens to an item with no sub-cause.
- If it is a skip: move the fixture to the passing list. It should exit 0, fill the other items, leave that item's `reason:` empty and list the item.
- If it is a refusal: Step 5.5 needs its input narrowed to the confirmed items.

**Finding 2: the `record-gate.pl` fixtures miss the boundary case this gate most needs to refuse.**
Source: `testing-debugging.md` 232 and 233.
- Now that no reason is typed by hand, this gate is the only check on what text reaches a `reason:` line.
- The fixture "a sentence not matching the item's sub-cause" can be met with another row's vocabulary sentence. No fixture adds a `reason:` line whose text is in no row of the vocabulary at all.
- No fixture removes a non-empty `reason:` line, i.e. overwrites an existing reason.

Fix: add both as failing fixtures in Step 5.1.

```cwf-review
state: findings
summary: the reason-filling script's test treats a closure item with no confirmed sub-cause as a whole-run refusal, yet the reason commit runs it over records expected to hold such items; and the reason-commit gate has no test for free text outside the fixed sentences or for overwriting an existing reason
```