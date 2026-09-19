<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 276
     Plan revision: 48f485e62dc91313262c6c2afca952f8f9663a2e   Run key: 48f485e62dc9-1789737582
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

This lens captured intact; the body below is the real report. Round 3. All five findings applied.

- (1) D9 has no named producer, and Constraints contradicts it: **applied** — D9 now extends
  `status-aggregator-v2.1` and the Step 6a walk, both listed in Component Overview with the count
  corrected. The lens's observation that this reproduced, in mirror image, the defect the plan had
  corrected one revision earlier for `# credited` ("a reader with no named writer") is exact.
- (2) D9 has no output grammar and no test seam while D6 names three: **applied** — by reusing the
  aggregator's existing output rather than inventing a format, which discharges the grammar half;
  the seam follows the existing walk's.
- (3) D9's behaviour on unusable records is unstated and biases the audit answer downward:
  **applied** — explicit `unverified` bucket with reasons, never dropped. Reached independently by
  the security lens. The framing that the audit path must fail **loud** where the cap path fails
  **wide** is now stated in D9 in those terms.
- (4) The `.gitattributes` fallback names no decline token and no surviving wider path: **applied** —
  `clean-filter-configured` added to D6's list, and the halt stated explicitly. The second half was
  the sharper one: D3 retires the two-half assembly, so there is no wider mechanism left to fall
  back *to*, and "fails wide" was asserted without saying what wider thing runs.
- (5) D9's cost not accounted against NFR1: **applied** — one line stating the scan is per-task at
  checkpoint and retrospective, not per measurement.

The four round-2 discharges the lens verified (test seams, reject-not-scrub, `.gitattributes` as an
open question, D9 answering the auditability gap) are noted with no further change, as is its
no-action list.

---


I read the shared rules, the plan in full, the prior-round best-practice report (marker confirms `Reviewer: best-practice`, task 276, design), and the best-practice sources listed at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-276/best-practice-context-plan.out`. All five listed source paths were readable. I enumerated each directory with Glob and read the design-phase-relevant files: `claude-code/best-practice-analysis/security-design.md` and `hooks-design.md`, `claude-code/explainers/skill-smells.md`, `golang/security-design.md` and `testing-design.md`, `perl-best-practices/error-handling.md` and `testing-debugging.md`. The postgres source set (indexing, replication, concurrency, jsonb, CTE, connection auth) has no bearing on this design — no database is involved — and I did not read it beyond the file listing.

I did not read the worktree change record at `/tmp/claude-1000/.../plan-worktree-design.out`; it was not listed in my inputs contract as a path I must open for this lens, and the plan file itself is the subject. All assessments below are against the current file.

## Round-2 discharges — verified

All four changes the caller named are present and, on the best-practice axis, sound:

1. **Test seams (D6, lines 364–375).** The end-tree seam asserts excluded blobs equal their *start-tree* blobs, and the mark-advance predicate asserts **false** on a non-terminal lens and on `$members == 0`. These are negative-path assertions over constructed inputs, which is exactly `perl-best-practices/best-practice-analysis/testing-debugging.md` guidelines 232 ("write test cases that fail") and 233 ("test both the likely and the unlikely"). Naming this task's own `b-`/`c-`/`d-` rounds as ready fixtures also satisfies 234's "reproduce before you fix" shape. Consistent.
2. **`# credited` fields rejected, not scrubbed (lines 646–652).** `golang-best-practice/best-practice-analysis/security-design.md` § "Error Handling Strategy for Input Validation" states plainly: *don't attempt to "fix" invalid input*. Rejecting with a distinct `record-field-invalid` token while keeping rendering-time scrubbing as belt-and-braces is the whitelist-plus-defence-in-depth pattern that document prescribes. Consistent.
3. **`.gitattributes` recorded as an open question with a fail-wide fallback (lines 180–195).** Better than the previous settled-outcome framing — but incompletely specified; see finding 3.
4. **D9 (lines 494–513).** Directly answers the round-2 auditability gap, and its central sentence is the position of `claude-code-best-practice/best-practice-analysis/security-design.md` § "What an Organisation Can Actually Enforce" — *distinguish enforced controls from conventions, because presenting a convention as a control is how a policy silently fails* — plus that document's "treat auditability as part of the design rather than an afterthought". The volume-decay argument is well-founded. But D9 itself is specified at a materially lower standard than every other decision in the file, which is findings 1 and 2.

Also consistent and worth recording as no-action: routing the retracted "each strictly wider than the last" property to `security-review.md`'s recognised caveat/gotcha heading rather than amending it in place (lines 553–558) matches the Buried Gotchas smell at 81% prevalence in `claude-code-best-practice/explainers/skill-smells.md`; and D6's decision to take the exit-status contract over `capture_git_soft`'s returned code rather than `$?` after `system` is the right correction — `perl-best-practices/.../error-handling.md` guideline 174 notes `$!` is not meaningful after `system` and `$?` needs decoding, neither of which applies to an adapter that already returns `($out, $code)`.

## Findings

**1. D9's producer is unassigned, and the Constraints section now contradicts it.**
D9 says the roll-up is emitted at "the checkpoint output and the retrospective", but § "Component Overview" (lines 517–546) lists `cwf-checkpoint-commit` as gaining only the automatic `reviewed` end, and names no artefact at all for the retrospective emission. § "Constraints" (lines 695–699) still asserts "Three existing helpers and two hash-recorded documents change". D9 either adds a fourth changed recorded item or it has no producer. This is the same defect the plan itself corrected one revision earlier for the `# credited` record — its own words, line 541: *"An earlier draft listed only the input-side `# credited` record, leaving an implementer to build the read side with no producer."* D9 reproduces that shape in the other direction: a reader with no named writer. Against `claude-code/.../security-design.md`'s enforced-versus-convention test, an audit output nobody is assigned to emit is precisely a convention. **Action**: name both emission sites in § "Component Overview" and correct the Constraints count and the `hash-updates.md` obligation to match.

**2. D9 specifies no output grammar and no test seam, while D6 names three.**
Every other record this design introduces has a stated line grammar and a closed field set (§ "Interface Design", lines 590–661). D9 has neither — no format, no legend entry, no statement of whether it is in-band in the changeset context block or free prose. `claude-code/explainers/skill-smells.md` records "Missing Template" (no template where the output must take a specific format) as a 25%-prevalence smell whose fix is a template, and its evolution finding is that smells introduced at authoring time are seldom removed later — the leverage is on this draft. Worse, D9 carries no assertion surface. D6's own argument for its seam (lines 358–363) applies unchanged here: a roll-up that always reports zero waived lines is indistinguishable from a healthy one, and the failure is silent in the direction that flatters the task. `perl-best-practices/.../testing-debugging.md` 232/233 want the negative cases asserted. **Action**: give the roll-up a line grammar on the same footing as `# credited`, and state it as a pure function of (record set, task number) → counts by kind, drivable from `t/`, with at least one asserted negative case.

**3. D9's behaviour on records it cannot use is unstated, and it biases the audit answer downward.**
The roll-up must read records that D6 already tells us may be absent, unreadable, digest-unverified, field-invalid, or pre-design (no `end` term at all — line 631). D6 resolves all of those for the *cap* path by widening. There is no analogous rule for the *audit* path, and the two directions are not the same: a reader that silently omits a record it could not verify under-reports the waived fraction, which is the one number D7, D8 and D9 all rest their case on. `claude-code/.../security-design.md` treats auditability as a design obligation rather than a by-product, and `golang/.../security-design.md` § "Logging and Monitoring Strategy" requires enough context to investigate. **Action**: state the audit-path failure rule explicitly — unusable records are reported as unaccounted (with count and reason), never dropped — so the roll-up fails loud where the cap path fails wide.

**4. The `.gitattributes` fallback names no decline reason and no surviving wider path.**
Lines 194–195 make the fallback "refuse to build a tree when a clean filter is configured, which fails wide". Two gaps. First, D6's decline-reason list (lines 330–333) has no token for it; `probe-failed` names a probe, and nothing else fits, so this degraded state is not "named and distinguishable" in the way the rest of the design is — `perl-best-practices/.../error-handling.md` 177–178 make a component's error set a documented, stable API rather than incidental behaviour, and an unnamed degraded state fails that. Second, and more substantially: D3 **retires** the tracked/untracked two-half assembly (lines 214–221), so once the end tree cannot be built there is no wider mechanism left to fall back to — the helper cannot produce a changeset at all. "Fails wide" is asserted without saying what wider thing runs. **Action**: add a decline token for the clean-filter refusal, and state what the helper does when no end tree is constructible — halt with a named reason is defensible, but it must be written down rather than implied by the word "wide".

**5. D9's cost is not accounted against NFR1.**
D4 is careful that step 0 is "one record read, never a walk" (lines 242–245), and the NFR1 validation row (lines 1018–1020) enumerates every read the design adds — but not D9's. The roll-up is explicitly cumulative over the task (lines 510–513), so it scans every record in every wf file. That is very likely fine, because it runs at checkpoint and retrospective rather than per measurement, but the plan's own standard is to state the bound rather than leave it inferable. **Action**: one line in D9 or the NFR1 row stating the scan's scope and why it does not engage NFR1's prohibition.

None of these findings disputes D9's premise, which is well grounded. They are all the same class: D9 was added as the answer to an auditability finding and is currently the least-specified decision in a file whose distinguishing quality is that it specifies its own failure modes down to exit codes.

```cwf-review
state: findings
summary: the newly added audit roll-up has no named producer, no output grammar, no test seam and no stated behaviour for records it cannot verify, so the only control backing self-certified review can under-report silently; separately the clean-filter refusal names no degraded-state token and no surviving wider path now that the two-half changeset assembly is retired
```