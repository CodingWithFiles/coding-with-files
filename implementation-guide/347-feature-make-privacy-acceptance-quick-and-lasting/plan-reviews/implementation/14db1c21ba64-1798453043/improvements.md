<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 347
     Window start: 14db1c21ba64aaddd172e53a7fc07fc59dd428c1   Run key: 14db1c21ba64-1798453043
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the sentence goes, and the comment in `CWF::Privacy` says which checks allow an edited reason (Useful)
- improvements-2: applied — minor; a seal goes by the form of the line and closure asks the ledger once. The protection security-1 of round 2 asked for stays, by the first of the two ways it offered, so this does not reverse it; the split memory and the choice at each caller go (Simple)

Improvements review of the implementation plan for Task 347, third round on this file.

**Prior context.** I read these in full:
- `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md`
- the changeset
- my lens's design report and its previous report on this plan (both markers name this lens)

The caller supplied 8 of the 33 cited sources as histories. I opened none of them and read current source instead.

**Checked against:**
- in full: `cwf-privacy-accept`
- in part: `CWF::Privacy` (the privacy step, ledger, recording, vouching), `CWF::Seal` (`records`, `verify_squash`, `bookkeeping_offenders`, `phase_close_state`, `_closure`, `_before_v22`), and `cwf-privgrep` (matching, scans, `baseline`)
- by search only: `cwf-history-scrub`, `TrustFiles.pm`, the docs and the tests

This is from reading code. I ran no scan, commit or hook, and did not repeat the timings.

**Last round's findings.** Both are applied:
- The marker for a privacy question now needs an id or one of the new choices.
- Only a byte-identical line is skipped, in both files.

**Overall.** The plan should be built, and the new order of steps is sound. Making the review checks compare the whole line has two side effects. Both are minor, and neither remedy adds a component.

## Findings

1. **The accept command still invites the owner to edit a reason, which the new review check then refuses**

   Where: Step 3 (`--baseline`) and Step 5 (the ledger must hold "each whole line"). Neither step mentions the existing invitation.

   What is wrong: after the baseline form, `cwf-privacy-accept` prints "you may edit their reasons in .privgrep-allow before committing" (lines 197 to 198). Every baseline entry gets the reason `baseline`, so an owner has cause to do it. The commit check allows the edit, as it compares id and scope only. Under this plan, the closure gate and the squash check then call the same edit unreviewed work. The owner is held for following CwF's own advice. The search in Step 6 looks for other words, so it would not find this sentence.

   What to do:
   - Remove the sentence in Step 3.
   - In `CWF::Privacy`, the comment above `acceptance_additions` says that the owner may edit a reason before committing. Add there that the review checks do not pass such an edit.

   Trade-off: an owner who wants a better reason for a baseline entry can still edit it, and then needs a review round or a waiver for that line. The other way is to compare id and scope in the review checks too. That would let a reason nobody confirmed pass unread, which last round's fix was made to stop.

   Grade: Useful, minor

2. **Asking the ledger inside the judgement of a seal makes a committed seal depend on the machine, and needs a second remembered answer**

   Where: Step 5, last item: `bookkeeping_offenders` asks the ledger, "`records` hands `past` on, and what it remembers of a seal is kept apart for the two cases".

   What is wrong: `records` judges seals that are already committed, and its answer is used well beyond the closure gate. `phase_close_state`, `_recorded_start`, `workflow-manager control` and `security-review-changeset` all call it or `tip`, and none of them passes `past`. With the ledger asked there, the same retrospective seal passes or fails by whether this machine's ledger is trusted, or whether the owner has since revoked an entry. For example, `phase_close_state` reads the seals without `past` even though it then judges the closure with it. A failing seal drops out of its list of seals that reopen a phase. Avoiding this means passing `past` through `tip`, `records` and each such caller, plus the split memory.

   What to do:
   - Let `bookkeeping_offenders` go by the form of the added lines alone, as the previous version of the plan did.
   - Ask the ledger once in `_closure`, for the retrospective and the squash, when `past` is not set. Cover the record's added lines from the last seal before the retrospective's own up to the commit or work being closed.
   - `deferred_refusal` is already called in this way there (`if ($is_j && !$o{past} && ...)`), so the pattern exists.

   Trade-off:
   - Kept: an entry that the ledger lacks still stops the retrospective's closure and the squash.
   - Gained: a committed seal reads the same everywhere, `records` and `tip` keep their present form, and there is one remembered answer.
   - Cost: the refusal comes at the closure and not on the seal, and `_closure` gets one more check. The message can then name the entry, where now it would say only that the seal covers a file it cannot sign off.
   - If the author keeps the plan's way, each caller of `records` and `tip` needs a stated choice of `past`, and the plan names none of them.

   Grade: Simple, minor

**Weighed and not raised:**
- **One comparison rule for the commit check and the review checks.** A single whole-line rule would save a function. But `cwf-history-scrub` uses the id-and-scope rule on lines recorded earlier, so entries whose reason was edited before this change would stop being vouched for.
- **Recording just this once under a wider entry.** The line changes nothing while the wider entry stands. Recording it with an explanation takes about as much code as refusing it, and it spares the owner a second answer after `--revoke`.
- **Putting the accept command, the asks and the removals in one commit.** It is a large step, but the note has no reader without the command, and the command has no source without the asks.
- **Timing `places` in the first step and again through the hook.** The first can stop the task before the rest is built, and the second measures what the owner meets. Both are cheap.
- **A wording slip in the design.** Its "Existing code" list still says that `CWF::Privacy` "replaces a record line already held". The rest of the design and this plan say that lines are only added. The phrase should go when the file is next edited.

```cwf-review
state: findings
findings: 2
summary: the accept command still tells the owner they may edit the reasons of baseline entries, which the new whole-line review check would then hold as unreviewed work; and asking the owner's ledger while judging already committed seals makes the result depend on the machine and needs two remembered answers, where one check at closure would do
```