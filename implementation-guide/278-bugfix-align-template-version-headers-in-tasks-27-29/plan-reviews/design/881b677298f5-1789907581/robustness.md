<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 278
     Plan revision: 881b677298f53a102bdfd15f72a3170bf7fa4211   Run key: 881b677298f5-1789907581
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

All eight findings applied. Finding 2 was acted on **before** this response was written,
because it was the only one with an expiry: the pre-edit baselines cannot be recaptured
once the eighteen edits land. `<scratch>/task-278/baseline/` now holds stdout, stderr and
exit status separately for both `workflow-manager status` forms per task, all three
`context-manager hierarchy` invocations, `task-context-inference` and `cwf-manage
validate`, with a manifest. Two facts surfaced that the merged first capture had hidden:
`task-context-inference` exits **1** at baseline, and `--workflow` produces byte-identical
output to the plain form for all three tasks. Both bear on AC5 and neither was visible
before.

Finding 8 is the one that would have done real damage. The predicate as written ("carries
a header at all") would have marked six of the seven S7 cases as firing when three do —
the fenced cases and the level-1-heading case all contain a `Template Version` line that
`detect_format` deliberately does not read. Since the whole argument for an explicit
column over a derived one is that a human fills it in from that sentence, a wrong sentence
would have been copied straight into the test. D5 now states it as "the cases where
`detect_format` **reads** a `2.1` header from inside the Task Reference section".

Findings 1, 3 and 4 are applied in D3/D4: the diff-form-versus-ordering trap is named and
left to `d-` to pin, the stderr stream is named explicitly with the vacuous-pass reasoning
attached, and the whole-tree scope of a single `hierarchy` invocation is recorded along
with its consequence (an unrelated future mismatch fails this check — desirable, but it
must read as new information rather than as this change breaking something). Finding 4
also killed the "fresh process per directory" item outright: the memo is keyed per path,
so the reason was false, and a false reason in a design is something a later reader
designs around.

Findings 5, 6 and 7 could not all be settled here. FR2's four-helper question is answered
in D4 (one mechanism, one reader, plus the `task-context-inference` baseline in its own
right). AC4 and FR5's stop-condition response are now Open Items for the owner: AC4
because the improvements lens independently showed the standalone demonstration is
redundant once D5 lands, which is a requirements amendment rather than a design call; FR5
because the response to a blocking stop condition after all eighteen edits have landed is
a degradation path the owner owns, and `d-` cannot invent it.

This report is the only one of five that survived capture this round.

Design reviewed against the robustness lens, with the requirements plan, the test file, `detect_format`, and the shipped helpers checked by running them.

## Findings

**1. D3's verification command cannot pass where the Data Flow puts it.** D3 specifies `git diff --numstat 3baff304..HEAD -- <three paths>` and `git diff 3baff304..HEAD -- <three paths>`, and Data Flow step 5 places both after the eighteen `Edit` calls (step 2) with no commit step anywhere in the flow. `A..HEAD` is commit-to-commit and ignores the working tree, so at that point it reports zero rows, not eighteen. This is the mirror of the finding the previous phase fixed: the bare form passed trivially after the commit, and the two-dot form fails vacuously before it. Either specify the worktree form `git diff --numstat 3baff304 -- <paths>` (no `..HEAD`) for the pre-commit run, or state explicitly that step 5 runs only after the `f-` checkpoint commit — and say which, because "18 rows" and "0 rows" are both reachable from a correct change depending on ordering.

**2. The baselines the design calls complete are not, and they are the one thing that cannot be regenerated.** Component Overview claims `<scratch>/task-278/*-before.out` holds "`cwf-manage validate` full output and both status forms for each of 27, 28, 29". On disk there are three files (`status-27/28/29-before.out`) plus `validate-before.out`. `status-27-before.out` holds a single run of `workflow-manager status 27` — no `--workflow` form, no recorded exit status, and stdout and stderr merged into one capture. AC5 requires "full stdout **and exit status** of `workflow-manager status <n>` **and** `workflow-manager status <n> --workflow`". Also missing: any pre-edit `context-manager hierarchy` capture, which the design's own `## Validation` checklist asserts is taken before the first `Edit`, and the `task-context-inference` whole-tree baseline FR2 rests on. Since the design states these cannot be recaptured after the fact, the gap has to be closed before any edit: either capture the missing forms now, or amend the Component Overview and AC5 to the narrower evidence that actually exists.

**3. D4's "no warning" assertion does not name a stream, and it is an assertion of absence.** Measured: `context-manager hierarchy 27` prints `Format: v2.0` on **stdout** (3 lines) and the mismatch block on **stderr** (18 lines). D4 says the helper "prints both", which reads as one stream. An executor that captures stdout only will find no warning there whether or not one fired — exactly the vacuous pass D4 itself flags as "the one assertion the memo can fake". State: capture stderr separately, require it empty.

**4. Relatedly, one invocation is not per-directory.** Measured: `hierarchy 27` emits mismatch warnings for **all three** directories (27, 28 and 29), not just 27. So D4's rationale for a fresh process per task number (the `%warned_mismatch` memo) is not the operative constraint, and — more importantly — "stderr empty from `hierarchy 27`" is a whole-tree assertion that will fail if any unrelated directory acquires a mismatch. That is arguably desirable, but it should be stated, because at exec time an unexplained fourth warning will look like this change breaking something.

**5. D4 narrows FR2's four helpers to one, without saying so.** FR2 names `task-context-inference`, `workflow-manager`, `context-manager hierarchy` and `best-practice-resolve`, and AC2 requires "a whole-tree enumeration **and** a per-task call". D4 specifies only `context-manager hierarchy <n>` per task. The whole-tree enumeration (`task-context-inference`, whose measured baseline of exactly three warnings is what makes the criterion non-hostage to out-of-scope directories) has no home in either the Key Decisions or the Data Flow. Add it, or record in D4 why one reader through `detect_format` is taken to cover all four.

**6. FR4/AC4 has no design decision and no Data Flow step.** AC4 requires two things: `detect_format` unmodified (`git diff` over `.cwf/lib/CWF/TaskPath.pm` empty) and the warning demonstrated still firing via a direct `CWF::TaskPath::detect_format($tmpdir)` call against a temp directory outside the repository. D6 states the prohibition on editing the detector but specifies no check that it held, and D5's S7 assertion is FR6's coverage, not AC4's live demonstration. The seven-step Data Flow maps FR3, FR6, AC5 and AC6 and skips AC4 entirely. An executor following the Data Flow performs neither half. Either add a step, or state in D5 that the `prove` run discharges AC4 and name why the empty-diff check is redundant (it is not — nothing else in the design asserts it).

**7. FR5's stop condition has no designed response.** FR5 carries a stop condition that "**blocks the change**" (empty or malformed output, a non-zero exit where the before-capture exited zero, a phase reported absent that exists on disk). The design's only stated recovery path is D1's `git checkout -- <the three paths>` for a partial `Edit` run. Nothing says what happens when the stop condition trips after all eighteen edits land — whether that is the same revert, whether the baselines are preserved for diagnosis, or whether it escalates to the owner. For a design-phase robustness lens this is the central degradation path, and it is undefined.

**8. D5's stated predicate for the new `expect_warn` column is wrong and would populate three cases incorrectly.** D5 says "the warning is expected exactly when the case carries a header at all — three of the seven fire, four do not." The count of three is right; the predicate is not. Reading `t/task-reference-template-version.t:33-55`, cases 3, 4 and 6 ('fenced example … outside the section', 'fenced example … inside the section', 'a level-1 heading ends the section before the field') all *carry* a `- **Template Version**: 2.1` line — it is simply not read, so `detect_format` returns the `2.0` fallback and no mismatch arises. Taken literally, D5's predicate gives six warning cases, not three. Restate it as: the warning fires exactly for the cases where `detect_format` **reads** a `2.1` header from inside the Task Reference section — cases 1, 2 and 5. This matters because D5's whole argument for an explicit fourth column over deriving from `defined $want` is that the executor fills it in by hand from this sentence.

## Sound for this lens

Verified and correct: the counts (18 anchored `2.0`, 6 anchored `2.1`, 25 containing the string — so 24 and 0 after the change) and the anchoring argument that excludes `27/j-retrospective.md:156`; the D2 correction that only the closed list protects task 30's flush-left in-fence occurrences; `plan tests => 2 * @CASES` for S7; the per-case distinct temp dir that keeps the `%warned_mismatch` memo from suppressing a collected warning; and the requirements' claim that neither the three directories nor `t/task-reference-template-version.t` is hash-registered, so AC6's byte-identical `validate` output is achievable. D1's partial-run trade-off is stated rather than glossed, which is the right treatment.

```cwf-review
state: findings
summary: verification commands compare committed revisions while the edits are still uncommitted, the pre-edit baselines are thinner than the design claims and cannot be recaptured, the absence-of-warning check does not name the stderr stream it must read, and no response is designed for the blocking stop condition
```