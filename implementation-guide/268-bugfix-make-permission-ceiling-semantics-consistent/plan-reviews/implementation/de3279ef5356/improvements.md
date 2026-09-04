<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 268
     Plan revision: de3279ef5356480a95d9edb9503355164262d6b2   Run key: de3279ef5356
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 the TaskState site is priced as a one-line swap but is a signature change plus three stale POD passages and an unasked-for narrowing: applied. Verified the tuple threading directly (three destructuring sites). **Converted rather than skipped** — leaving it keeps two implementations of one rule, and this site is the evidence that `'preserve'` is not speculative. The narrowing half of the finding is resolved at source: `~022` is dropped, so the conversion is now behaviour-preserving apart from the `07000` strip. The three documentation passages and the class-6 diagnostic disposition are named, and `t/fence-convergence.t`'s existing `0600`/`0640` fixtures are reused rather than new ones written.
- 2 the FR4 drift test is coupled to D1 for no reason: applied — the expectation is computed as `0600 & $recorded` from the manifest, matching the surrounding assertions, and the "must continue to pass after D1" caveat is deleted because there is nothing left to keep in step.
- 3 six full suite runs across a legitimately-red window: applied — per-site `.t` runs during the conversion, one full `prove -r t/` gating the completed D4+D5+`artefacthelpers.t` unit, with the reason stated so the red window is not misread.
- 4 D7's detector should extend an existing file: applied — named as `t/cwf-manage-update.t`, the caller's home. (Misalignment proposed `t/cwf-manage-fix-security.t` instead; either is defensible, and the caller's home wins because the invariant is about who calls it.)
- 5 the owner-only invariant is guarded only by a run that depends on the tester's umask: applied — one assertion over the manifest (`oct($v) & 077 == 0`), with your own caveat carried verbatim: it does not replace AC1's two-checkout run, it removes the need to repeat that run to catch the next mode change.
## What I read

- Plan under review: `/home/matt/repo/coding-with-files/implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/d-implementation-plan.md` — in full.
- Prior plans: `c-design-plan.md` — in full. `b-requirements-plan.md` — structurally, via `.cwf/scripts/command-helpers/cwf-markdown-reader` (`sections`, then `section "Acceptance Criteria"` and `section "A correction to the source backlog entry"`); I did not read `a-task-plan.md`, since `b-` and `c-` carry its goal and open-decision outcomes forward and the implementation plan cites them through those.
- `prior_lens_review`: `plan-reviews/design/6a3f8392be14/improvements.md` — read whole; its marker names **improvements**, my lens.
- Codebase confirmation: `.cwf/security/script-hashes.json` (35 × `0444`, exact), `.cwf/lib/CWF/ArtefactHelpers.pm:43-87`, `.cwf/lib/CWF/TaskState.pm:350-413, 1433-1531`, `.cwf/lib/CWF/Validate/Security.pm:103-135`, `.cwf/scripts/cwf-manage:560, 667-695, 805-945`, `t/cwf-manage-fix-security.t:22-65, 173-360`, `t/artefacthelpers.t:53-81`, `t/fence-convergence.t:388-400, 456`, plus a whole-tree grep for `atomic_write_*` call sites and for `0644`-default references.

## Predecessor state

All four of my design-phase findings were applied, and the two I flagged as needing an explicit trade-off (D6 ruled out; the `'preserve'` default rejected) are recorded with their reasons rather than silently taken. Nothing dropped. The findings below are about this file only.

## Premise

The plan is a faithful, mostly minimal execution of D1–D9, and its two biggest economies are real: D1 is a pure data change (confirmed — no hard-coded `0444` outside the manifest), and D3 reuses `cmd_validate`'s existing reported-not-blocking idiom at `cwf-manage:671-695` rather than inventing a shape. My findings are places where the plan buys work it has not priced, or couples an edit to another edit it needn't.

## Findings

**1. D5's sixth call site (`CWF::TaskState`) is listed as a one-line swap; it is a signature change across four sites plus three stale POD passages, and its current code already satisfies D4.**
Where: § Files to Modify, `.cwf/lib/CWF/TaskState.pm` — "replace the hand-rolled stat-and-pass with `mode => 'preserve'`; the comment block … is rewritten".
What the edit actually reaches: `_read_normalised_for_write` returns `($lines, $mode, $normalised)` (`:1513`) and `$mode` exists *only* to feed `_write_normalised` (`:1526-1531`). Under `'preserve'` it is dead, so either the tuple and both destructuring sites (`:439`, `:1552`) and `_write_normalised`'s signature change, or the hand-roll stays and you have two implementations of the same rule — the cost without the benefit. Beyond that, the plan names one comment block but there are three documentation sites: the POD at `:355-362` ("the target's own mode read by `stat` and passed through… `mode => 0644` default"), diagnostics **class 6** at `:400-404` ("Cannot `stat` the target"), which disappears if the `stat` goes, and `:411-413` ("`atomic_write_text` throws plain `die`"), which D4 falsifies. There is also a behaviour delta nobody asked for: the hand-roll passes `st_mode & 07777` exactly, `'preserve'` applies `& ~022`, so a `0664` workflow file (umask `0002`) would be silently rewritten `0644`. No acceptance criterion covers it and the suite cannot see it — `t/fence-convergence.t:396` exercises only `0600`/`0640`, where the mask is a no-op.
Do: pick one and write it down. **Either** convert fully — tuple, signature, the three POD passages, an explicit disposition for class 6 — and reuse `t/fence-convergence.t:388-400`'s existing `0600`/`0640` fixtures as the D5 assertion for this site rather than writing a new one; **or** leave TaskState alone: it already passes an explicit numeric `mode`, so it is D4-compliant with zero churn, and record the hand-roll as the one sanctioned duplicate. Trade-off: skipping it keeps a second narrow-on-write implementation to drift (and loses the `~07000`/`~022` hardening), but it is the *stricter* of the two on symlinks, is already tested, and is the only D5 site whose behaviour is not currently wrong. Converting it is defensible; converting it as a one-liner is not.

**2. The FR4 drift test is coupled to D1 for no reason — express its expectation as `drifted & recorded`, the idiom the file already uses.**
Where: § Supporting Changes (`the FR4 drift test (0444-recorded, 0600-drifted → clamp to 0400)`) and Step 2, which says the test "must pass on the current code … and continue to pass after D1 changes the fixture's recorded value."
`t/cwf-manage-fix-security.t` copies the real tree and reads the real manifest, and it already states clamp expectations as `0644 & _read_recorded_perms($tmp, 'cwf-version-tag')` (`:191`, `:234`, `:254`). Written that way, the drift test is invariant under D1 and needs no second edit; written with the literal `0400` the plan's parenthetical suggests, D1 breaks it and Step 3's D1 bullet acquires a test edit it does not list.
Do: state the assertion as `is(file_perms($f) & ~$recorded & 07777, 0)` plus `is(file_perms($f), 0600 & $recorded)` with `$recorded` read from the manifest, and delete the "continue to pass after D1 changes the fixture's recorded value" caveat — there is nothing to keep in step. Trade-off: a computed expectation is one step less legible than a literal; against that, it is exactly the pattern the surrounding three assertions use, so it costs no new idiom.

**3. Step 3's "running the suite between each" of the six D5 sites produces six red runs whose only signal is "not converted yet".**
Where: Step 3, bullet 2.
Once D4 lands, every mode-less caller croaks at runtime, so `prove -r t/` is legitimately red until the last of the six *and* the `t/artefacthelpers.t` inversion are in — which the design's own constraint ("D4's required-`mode` change and the `t/artefacthelpers.t` update land together, or the suite aborts") already says. Six full-suite runs across that window cost exec time and invite misreading a known red as a regression.
Do: run only the `.t` that covers the site just converted (`backlog-manager.t` for `CWF::Backlog`, the apply-artefacts and settings-merge suites for those, `fence-convergence.t`/`task-state.t` for TaskState), and one full `prove -r t/` at the end of the D4+D5+`artefacthelpers.t` unit. Trade-off: a cross-suite breakage from an early site surfaces later than it would with six full runs; that is acceptable because the full run still gates the unit, and the window is one commit.

**4. D7's detector should extend an existing `cwf-manage` test file, not be a new one — name which.**
Where: § Files to Modify, "New or extended test for D7's call-site detector".
`apply_exact_perms_or_die` has one call site (`cwf-manage:560`, in `cmd_update`) and wraps `_apply_recorded_perms(..., 'exact')` (`:939-945`); `t/cwf-manage-fix-security.t` already owns `_apply_recorded_perms` behaviour and `t/cwf-manage-update.t` owns `cmd_update`. A new `.t` for a single source-grep assertion is a file, a header and a `use lib` preamble for one `is()`.
Do: put it in `t/cwf-manage-update.t` (the caller's home) and say so in the plan, so exec does not mint a file. Trade-off: none of substance — a grep assertion is equally discoverable in either place, and the "new or extended" phrasing is the only thing making this a decision exec has to take mid-flight.

**5. The two-checkout ritual is a one-off; the invariant it demonstrates is one assertion over the manifest, and nothing in the plan holds it.**
Where: § Validation Criteria, "The two umask arms need two checkouts", and Step 5's last bullet.
AC1 is owner-stated and I am not proposing it be dropped — the two arms must run. But the property D1 and D3 both rest on is *every recorded `permissions` value carries owner bits only*, and that is `oct($entry->{permissions}) & 077 == 0` over `script-hashes.json`: umask-independent, true in both arms, and it fires the moment a future recorded value carries a group or other bit. The plan's only guard for that regression is D3's quietness test, which is conditional on the umask the arm happens to run under, so a future `0440` entry would go unnoticed by whichever arm someone skipped.
Do: add that one assertion to `t/validate-security.t` (or beside the existing manifest walk at `t/cwf-manage-fix-security.t:329-359`). Trade-off, stated rather than assumed: it does **not** replace AC1's two-checkout run and must not be presented as doing so — it replaces the need to *repeat* that run to catch the next mode change, which is the recurring cost. One assertion against a procedure nobody will re-run.

## Not raised as findings

D1's 35-value change, D3's accumulator and single aggregated `log_msg`, D9's refusal of a `CWF::Permissions` module, and D8's five documentation sites are each the smaller option and correctly scoped. The Step 2 requirement to observe the bite fixture fail *before* proceeding is worth the extra step and I am not trimming it. The `sha256`-in-the-same-commit and restore-to-recorded-perms bullets in Step 5 are convention, not build.

```cwf-review
state: findings
summary: the plan prices converting the workflow-file writer to the new preserve affordance as a one-line swap when it is a signature change across four sites plus three now-false documentation passages and an untested narrowing of group-writable files, hard-codes a clamp test expectation that the manifest change in the same plan then invalidates, and leaves the owner-only-recorded-mode invariant guarded only by a run that depends on which umask the tester used
```