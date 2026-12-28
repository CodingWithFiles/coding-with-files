<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 347
     Window start: 3ec5c74fba8b5fe5a812fa33bef206225d24b8fb   Run key: 3ec5c74fba8b-1798452836
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the marker is `Privacy finding` and 16 hex digits, or either new choice, so ordinary questions and waivers pass (Useful)
- improvements-2: applied — important, raised from minor as it bears on what is committed as the owner's; only an identical line is skipped, in both files. This makes the case where another reason stands in for the owner's impossible (Correct)

Improvements review of the implementation plan for Task 347, second round on this file.

**Prior context.** I read these in full:
- `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md`
- the changeset
- my lens's design report and its previous report on this plan (both markers name this lens)

The caller supplied 8 of the 33 cited sources as histories. I opened none of them and read current source instead.

**Checked against:**
- in full: `cwf-privacy-accept`, `OwnerTap.pm`, `posttooluse-owner-tap`
- in part: `CWF::Privacy` (verification, ledger, recording, vouching), `CWF::Seal` (`verify_squash`, `bookkeeping_offenders`, `_closure`, `_before_v22`), `cwf-privgrep` (matching and scans), and `security-review.md` § "Putting an owner choice"
- by search only: `TrustFiles.pm`, `cwf-claude-settings-merge`, `tool-check-rules.md`

This is from reading code. I ran no scan, commit or hook.

**Last round's findings.** All four are in the plan:
- No record line is moved or removed.
- The fixed part is compared with the note before the question is shown.
- The environment-mark refusal is gone.
- `INSTALL.md` is listed, and the last search looks for the command's name.

**Overall.** The plan should be built, and splitting additions from removals is sound. Two of this round's fixes have a side effect. Both are minor, and neither remedy adds code.

## Findings

1. **The words that mark a privacy question also catch ordinary questions about a reviewer's finding**

   Where: Step 5, first item: a question is of the second kind "if any of its strings holds `Privacy finding`".

   What is wrong: CwF puts every finding of the privacy reviewers to the owner. `security-review.md` calls a question about a `raised` finding "an ordinary question", and the plan keeps that answer out of scope. An agent is likely to begin such a question with "Privacy finding privacy-2: ...". The new check would refuse it, as it has no noted id, no `Reason:` line and other choices. The refusal then names the terminal form, which cannot answer it either. The first round's version needed `Privacy finding <16 hex>:` at the start of a line, so it did not have this problem.

   What to do: make the marker `Privacy finding ` followed by 16 hex digits, anywhere in a string, and keep the test for the choices `Always fine` and `Just this once`. A real question with a slip in its marker line still has those choices, so it is still caught before the owner sees it. Add an ordinary question about a reviewer's finding to the tests, as one that passes.

   Trade-off: a question with both a broken marker and wrong choice labels would reach the owner as an ordinary one. Its answer then records nothing. That takes two slips at once, where the present rule fails on normal wording.

   Grade: Useful, minor

2. **Skipping an entry by id and scope can discard the reason the owner confirmed**

   Where: Step 2, `record_acceptance`: it adds "each entry whose id and scope that file does not hold". The design says "An entry given again keeps its first reason".

   What is wrong: the record may already hold a line for that id and scope that the owner never confirmed, for example one a session wrote after the ask. The owner then answers with the reason shown in the question.
   - The record's line is kept with its own reason, and only the ledger gets the owner's.
   - `acceptance_vouch` compares id and glob only, so the commit check passes the line. The commit carries a reason the owner never saw.
   - This breaks FR2, where the reason to be recorded is shown. It also breaks the design's constraint that the owner sees the reason "as it will be recorded".

   What to do: skip a line only when a byte-identical one is already there, in the record and in the ledger, and append otherwise. This is what I proposed last round. It is the same amount of code, and it still only adds lines, so the review check in Step 6 is not affected. A retry after a part-way failure still adds nothing twice.

   Trade-off: one id and scope can stand twice with different reasons. Matching is not affected, as the scanner takes any line that matches. The unconfirmed reason also stays in the file, but the confirmed one is beside it. If the author prefers one line for each scope, the other way is to refuse when the reasons differ, which costs the owner another step.

   Grade: Correct, minor

**Weighed and not raised:**
- **The digest line in the question.** For a finding with up to three places it repeats what the fixed part already shows. For more places it is the only thing that ties the answer to the ones not shown. Printing it always is simpler than a condition.
- **The version step to 2.1.0 before 3.0.0.** No release will carry 2.1.0. It costs one line, and it lets each commit pass this repository's own commit check.
- **Refusing a narrower answer under a wider entry.** An ask does not raise a covered finding, so this fires only when a question is repeated after an answer. Without it the owner would be told "only this file" while the scanner accepts the text everywhere.
- **Using the new test in `_before_v22`.** The design names three callers and this is a fourth. Without it, the squash of a task from before v2.2 would fail on the line that waived its message. It is one more call to the same function.
- **Asking the ledger in the closure gate.** It costs one call to the existing rule, and it closes the gap of an entry committed with the hooks off.
- **Fewer questions in one call if four do not fit in 4 seconds.** That would fall short of AC2, which asks for four in one dialog. The plan's timings make it unlikely. If it happens, raising the hook's limit is the other option, and the choice is the owner's.

```cwf-review
state: findings
findings: 2
summary: the marker for the new privacy question is so broad that an ordinary question about a reviewer's privacy finding would be refused; skipping an acceptance whose id and scope are already recorded can keep a reason the owner never saw in place of the one they confirmed, where skipping only identical lines would not
```