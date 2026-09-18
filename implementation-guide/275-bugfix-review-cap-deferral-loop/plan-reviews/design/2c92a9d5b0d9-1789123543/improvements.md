<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 275
     Plan revision: 2c92a9d5b0d9e01dc9b7c21d272cda3e19fd77ff   Run key: 2c92a9d5b0d9-1789123543
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

- The discharge record has no mechanism while three passages say the opposite: **applied**
  as D11a, and your alternative is the one adopted — reuse `--clear` and rewrite the
  qualifier rather than add a fourth flag. Cheaper, and it keeps the grammar D12 exists to
  consolidate from growing another branch. The `--clear` rename cost is recorded.
- D13/D14 restate FR13/FR14 for ~90 lines against four decisions: **partly applied.** The
  Component Overview triple-listing is cut to one line (your finding 3). D13/D14 keep more
  narrative than you asked for, because D0 established that this design is read after its
  own implementation landed — an implementer here is not reading `b-` first, and the
  retired-property arguments in particular are what stop them being rediscovered as
  obstacles. Recorded as a rejection with its reason rather than silently declined.
- § Interface Design duplicates the helper's POD and has drifted: **applied** — reduced to
  the delta plus a POD citation. Self-refuting to keep a divergent copy beside an argument
  for POD-driven help, as you said.
- Your statement of what you did and did not read, including declining to substitute for
  an unlisted `a-task-plan.md`: noted and appreciated as method.

# Author Response

Read in full: the plan file; `b-requirements-plan.md`; my prior-round improvements report on this design file (marker confirms lens `improvements`, task 275, run key matches); my requirements-round improvements report; `plan_change_worktree` and `plan_change_committed` whole. `prior_plan_files`: `a-task-plan.md` was listed as written but is not in this round's input list — I did not read it and am not substituting for it. `plan_source_paths`: 1 cited, 1 supplied (`design.md` history) — not read; it bears on the phase contract, not on whether this design builds more than it needs. Codebase checked directly: `.cwf/lib/CWF/TaskState.pm` (`_disposition_locate` 1659, `_disposition_digest` 1693, `_disposition_verify_digest` 1721, `_disposition_render` 1737, `$DISPOSITION_HEAD_RE` 1386, `code_review_disposition_clear` 1597), `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`, `CWF::MarkdownParser` `section_bounds` call sites.

Premise: sound, and I am not re-raising D14's scope. FR14's convergence was an owner decision taken twice against two reviewers (mine included); D14 implements it faithfully and records the costs. My findings are about material this round adds that duplicates what already exists, and one build the plan now implies but never costs.

## Findings

**1. The review route's discharge record has no mechanism anywhere in the design — and three passages still say the opposite.** D11's amendment and Data Flow step 6 now require the review route to write a record ("rewritten as a discharge record, not removed", AC19a). Nothing specifies it: § Interface Design offers only `(--waive | --defer)`; the record shape enumerates `(Halted|Waived|Deferred)`; D12's locator returns `halted | waived | deferred | '<duplicated>' | undef`; and `$DISPOSITION_HEAD_RE` (`TaskState.pm:1386`) matches exactly those three qualifiers. Meanwhile D2 still says "review removes it", D3's table row still says "`(Halted)` removed", and D4b still says the `(Deferred)` section "is removed". So the design asserts both behaviours and builds neither.

**Do**: name the mechanism in D11 and thread it through D12 and § Interface Design. **Named cheaper alternative, confirmed in the shipped code**: the helper already carries a `--clear` route and `code_review_disposition_clear` (`TaskState.pm:1597`), which deletes the section today. Make that route *rewrite the qualifier* through the existing `_disposition_render` path instead of deleting — no new flag, no new CLI surface, no second write path; the cost is one word added to `$DISPOSITION_HEAD_RE`, one value in D12's locator return set, and an explicit statement that `_has_deferred_code_review`'s widened `\b(Deferred|Halted)\b` must not match it. Trade-off against a fresh `--reviewed` flag: the `--clear` name then describes the bar being cleared rather than the section being deleted, which is a rename the POD must carry; against that, a fourth flag adds another mutually-exclusive branch, another exit-code row and another kind to the grammar D12 exists to consolidate. Either way the fourth qualifier is a real cost that belongs in D12's single-locator decision, where it is currently invisible.

**2. D13 and D14 restate FR13/FR14 rather than deciding on top of them (~90 lines, of which about 25 are decisions).** Sentences are verbatim across the two files — "a requirement that reads as a one-line change gets planned as one", the `:9-12` self-containment quote, the TC-3 oracle paragraph, the consumers list, the single-home roster/POD/comment list, the fail-closed `# x` argument. D14 makes exactly three decisions FR14 left open: derive the level from the matched start line and **refuse** on a non-heading match; **D12's absent-digest change lands first**; and **the line-model divergence stays pinned**. D13 makes one: register `retrospective-extras.md`. **Do**: cut each to its decisions plus a one-line pointer at FR13/FR14. Trade-off: a reader of `c-` alone loses the rationale — acceptable, since it is in the sibling file the design already subordinates itself to, and the standing cost is two copies of a contract that must stay in step. FR12's own existence is the argument: this plan has already been bitten twice by a duplicated record read stale.

**3. § Component Overview lists D14's converging sites a third time** (`MarkdownParser`, `cwf-markdown-reader`, the `WorkflowFiles`/`TaskPath`/`ContextInheritance`/`migrate` group, `t/markdownparser.t`, the reference doc). **Do**: replace with one line — "the seven sites named in D14, plus their single-home records and TC-3". The overview's job is to say a component is touched, not to re-enumerate the decision.

**4. § Interface Design duplicates the helper's POD and has already drifted from it.** The shipped `cwf-record-code-review-disposition` takes `'halt', 'waive', 'defer', 'clear'` with "exactly one of" required; the design says `(--waive | --defer) required, mutually exclusive`, and omits `--halt` and `--clear` entirely. The plan's own § Interface Design argues for POD-driven help precisely so interface and documentation cannot drift — and then keeps a third copy that drifted. **Do**: reduce the block to what is a *decision* (the D4a cross-check, the five exit-code meanings and why `1`/`2`/`3` are split, the record shape) and cite the POD for the flag list. Trade-off: the design stops being self-contained for a reader with no checkout; against that, this is the second correction already patched into this section this round, and a divergent interface copy is how an implementer builds the wrong CLI.

Findings 2–4 remove roughly 100 lines and two divergence risks without touching a decision. Finding 1 is the only one that changes what gets built, and it makes the build smaller than the alternative the plan is drifting toward.

```cwf-review
state: findings
summary: the review route's discharge record is now required by D11/AC19a but has no flag, no qualifier, no locator value and no grammar entry, while D2/D3/D4b still say the section is removed — and the shipped --clear route can carry it without a new flag; separately D13/D14 restate FR13/FR14 near-verbatim for ~90 lines against four decisions, the site list appears a third time in Component Overview, and § Interface Design has already drifted from the helper's own POD.
```