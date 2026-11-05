# Reviewer writes its own report - Testing Execution
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.2

## Goal
Record the verdicts for the D0 probe round against `e-testing-plan.md`, and confirm the probe
was torn down. Per that plan, the primary evidence is **live observation in a fresh session**;
`prove -r t/` and `cwf-manage validate` are regression gates, not evidence.

> **Citation note (added in Pass 2).** Every `e-testing-plan.md:<line>` reference in the Pass 1
> sections below points at the **round-one** plan, which was rewritten in commit `2b31ea3`. Read
> them as `e-testing-plan.md@e1fbffb:<line>`; against the current file the line numbers land on
> unrelated text. The TC ids collide too — Pass 1's TC-1…TC-8 are the probe's cases and share no
> meaning with the round-two plan's TC-1…TC-18 (round two's TC-3 is the destructive residual;
> Pass 1's TC-3 is "block honoured for a backgrounded subagent"). **Do not reconcile the two by
> id.** Pass 2 results are in their own section at the end and cite the current file.

## Test Environment
- Fresh session, as `e-testing-plan.md@e1fbffb:151` requires. One false start: the first restart preceded
  the registration, so the probe was inert; a second restart made it live. See
  `f-implementation-exec.md` B-3.
- Trivial hand-written changeset, deliberately **not** produced by `security-review-changeset` —
  running that helper writes the `changeset-review-run` marker, which is the exact state the
  pre-flight had just cleared.
- Pre-flight: marker absent at the scratch parent (after one was found and renamed aside).

## Functional Test Results

| TC | What it establishes | Result |
|---|---|---|
| TC-1 | Probe fires only for its target | **PASS** (qualified) |
| TC-2 | Positive control on the synchronous path | **NOT RUN** — see D-1 |
| TC-3 | P1: block honoured for a backgrounded subagent | **PASS** |
| TC-4 | P2: `stop_hook_active` on the re-emit (observation) | **RECORDED** |
| TC-5 | P3: re-emit replaces the parent's tool result | **PASS** |
| TC-6 | Block-once guard holds | **PASS** |
| TC-7 | Fail-open under malformed input | **PASS** (offline) |
| TC-8 | Live capture hook does not overwrite a real report | **PASS** |

**TC-1 — PASS, qualified.** A non-target subagent ran to completion; zero probe records, no
sentinel, no log file. The qualification matters: our matcher named only the target agent type,
so the harness plausibly filtered that stop before it reached the hook. The live run therefore
evidences "the probe does not fire elsewhere" but does **not** independently exercise the
in-body `agent_type` guard. Offline smoke case S2 covers that half, driving the hook directly
with a non-target payload. Recorded as qualified rather than clean, because a test that passes
for a reason other than the one intended is worth naming.

**TC-2 — NOT RUN, and recorded as not determined rather than inferred.** This build backgrounds
every `Agent` call; no synchronous launch was available. `e-testing-plan.md@e1fbffb:70` made TC-2 the
interpreter for a negative P1 ("did the probe fire at all, or did the harness ignore it?"). The
probe log answers that question directly and more strongly — an `action=block` record proves the
probe fired regardless of what followed. In the event P1 passed outright so the discriminator
was never needed, but the plan's dependency was on a control this build cannot provide.

**TC-3 / TC-4 / TC-5 — the deciding observations.** One reviewer invocation produced two stops:

```
key=e2613d83 stop=first      stop_hook_active=false msg_two_line=0 msg_sentinel=0 action=block
key=e2613d83 stop=subsequent stop_hook_active=true  msg_two_line=1 msg_sentinel=1 action=allow
```

TC-3: a second message exists, so the block was honoured on the backgrounded path. TC-4:
`stop_hook_active` is absent-or-false on the first stop and **true** on the re-emit — which is
what would let the real hook skip capture on a second stop. TC-5: the parent's tool result was
the three re-emitted lines carrying the sentinel token, with no report bytes; since the token
appears only in the re-emit, its presence in the parent's result proves replacement rather than
append.

**TC-6 — PASS.** Exactly one `blocked-*` sentinel, exactly one `action=block`, second stop
allowed. No subagent was trapped.

**TC-7 — PASS, offline.** Malformed stdin, empty stdin and a non-target payload each allowed the
stop and exited 0; the malformed case warned on STDERR with stdout left clean. The live run
produced no malformed input, so this evidence is from the offline smoke — stated, not implied.

**TC-8 — PASS, and the guard earned its place.** Pre-flight found a **live** marker
(`task=242 phase=testing-exec`) from the previous task. Since
`.cwf/scripts/hooks/subagentstop-changeset-review-capture:31` matches the probe's target agent
type and captures above all block gates with last-stop-wins semantics, arming with that marker
present would have overwritten Task 242's real report with the probe's two-line re-emit. Renamed
aside; both probe stops then logged `capture skipped: no usable run marker … for improvements`
and no report file was written.

## Non-Functional Test Results

- **Security — PASS.** No report byte and no payload value reached the record file: only
  booleans and field presence, with the correlation key a truncated SHA-256 rather than the
  identifier. `reason` was a fixed literal, JSON-encoded by `JSON::PP`, never concatenated from
  stdin. Sink was `CWF::Common::append_diagnostic`
  (`O_WRONLY|O_APPEND|O_CREAT|O_NOFOLLOW`, 0600); observed mode on the created file was 0600.
- **Reliability — PASS.** Every failure path allowed the stop and exited 0. A record-write
  failure warns rather than failing silently, since silence there forges a negative result.
- **Integrity — PASS with one detour.** `cwf-manage validate` OK and `prove -r t/` green
  (85 files, 1339 tests) with **no hash edit** — the point of siting the probe outside
  `.cwf/scripts/hooks/`. The detour is recorded below.
- **Usability — PASS.** Verdicts are a one-line-per-question table in the Task 241 shape.

### Integrity detour — a red gate that was not the probe's

`t/cwf-manage-fix-security.t` TC-8 failed during teardown verification.
`.claude/agents/cwf-plan-reviewer-improvements.md` sat at `0400` against a recorded `0444`:
`fix-security` clamps `actual & recorded`, so a file that had drifted to `0600` was clamped
*below* its recorded mode. `validate` stayed OK under ceiling semantics (Task 170) while TC-8
asserts that value as a floor — the two gates disagree, and the sanctioned repair is what
reddened the suite. Restored to exactly `0444`; suite green. Recorded to `BACKLOG.md:2326`
rather than filed as a new entry, since two entries already covered the defect.

**Honest accounting of that repair**: it was closed by restoring *data*, not by a failing test.
A reported bug earns a reproducing test before the fix, and this is not the cosmetic exception —
the clamp re-arms the moment any `0444`-recorded file is edited. No test was written here
because the fix's shape is undecided (the two candidate remedies pull in opposite directions,
and one of them would delete the only detector that has ever fired). The obligation is recorded
in the BACKLOG entry instead, as a precondition on whichever option wins, rather than left
implicit in a green suite.

## Teardown Verification — all items pass

- [x] Arming sentinel removed **first**; probe confirmed inert by direct invocation.
- [x] `.claude/settings.json` restored; no probe entry survives. Verified **by content**:
      SHA-256 of the working file equals SHA-256 of `git show HEAD:.claude/settings.json`
      (`84a1300b…ba028`), `git diff HEAD` empty.
- [x] Probe script, sentinels, record file and smoke fixtures deleted from scratch.
- [x] `git status --untracked-files=all` clean; nothing new under `.cwf/`.
- [x] Explicit scratch listing — the primary confirmation, since `cwf-manage validate` is
      allowlist-based over `script-hashes.json` and structurally cannot see a stray script.
- [x] Orphan disposed: `changeset-review-run.stale-task242`, which the pre-flight created by
      renaming, was removed. `e-testing-plan.md`'s checklist had no item for it — the pre-flight
      mutates shared state outside the probe's own artefact list, and the plan did not account
      for that. Worth adding in round two.

**One deviation.** The plan's `git checkout -- .claude/settings.json` does not work on that
file: it is a bind mount, so the unlink fails `EBUSY`, and a shell redirect fails read-only
under the sandbox. The Edit tool reversed the registration instead. A knock-on: restoring
identical bytes changes mtime, so `git status` reported the file modified until an index
refresh — three of the five changeset reviewers flagged it, correctly, and it was resolved by
hash rather than by assertion.

## Coverage Against Plan Targets

- **Every probe question reaches a recorded verdict** — met. P1 pass, P2 recorded, P3 pass, and
  TC-2 explicitly *not determined* rather than inferred.
- **Both controls run before the questions** — **partially met**. The negative control ran and
  passed (qualified); the positive control could not run on this build. Stated rather than
  quietly reclassified.
- **Teardown 100%** — met, plus one item the plan did not list.

### The more serious coverage gap — the selected design's destructive path is untested

An earlier draft of this section called the missing positive control "the round's one real
coverage gap". That was wrong, and the larger gap is the one that survives into round two.

Alternative A — the design this round **selects** — depends on the live hook capturing the full
report on stop 1 and skipping capture on the re-emit. But
`.cwf/scripts/hooks/subagentstop-changeset-review-capture:174-177` captures above every gate,
and `:150-153` documents the write as overwriting the previous stop's report. So a **malformed**
re-emit — the reviewer misbehaving, which is exactly when the report matters — destroys the good
report captured on stop 1. TC-8 deliberately ran with no run marker precisely so nothing would
be written, so **this interaction has no evidence behind it whatsoever**.

It is not hypothetical. The pre-flight in this very round found a live Task 242 marker that
would have triggered exactly this overwrite. Recorded here, not only as an implementation-exec
residual, because a testing phase that reports one gap when it has two is understating what it
verified. Round two must exercise it, and should price write-once semantics (`O_EXCL`, or a
per-stop-ordinal path) so a later stop can never destroy an earlier complete report.

## Validation Criteria (from `e-testing-plan.md@e1fbffb` — the round-one plan)
- [ ] TC-1 and TC-2 both pass before any P-question verdict — **not met**: TC-2 unavailable on
      this build; verdicts recorded anyway, with the log-based discriminator substituted and the
      substitution stated
- [x] TC-3 (P1) and TC-5 (P3) each reach a recorded verdict; TC-4 recorded as observation
- [x] TC-6, TC-7, TC-8 pass
- [x] `prove -r t/` green and `cwf-manage validate` OK, with no hash edit
- [x] All teardown verification items pass
- [x] Findings state which design the result selects, and credit Alternative A accurately — the
      saving is the parent's context occupancy, not total spend

## Pass 2 Results — Alternative A

Pass 1 above is the D0 probe and stands unedited apart from the citation note at the top. This
section verifies the built feature against the **round-two** `e-testing-plan.md`, whose TC ids
are the ones used below.

### Functional results

| TC | What it establishes | Result | Where |
|---|---|---|---|
| TC-1 | Target absent → write, 0600, verbatim | **PASS** | hook TC-1 |
| TC-2 | On-disk `error` + new valid → write (the upgrade) | **PASS** | hook TC-2 |
| TC-3 | On-disk valid + short/verdict-less → **REFUSE** | **PASS** | hook TC-M1, **and live** |
| TC-4 | On-disk valid + new valid → REFUSE | **PASS** | hook TC-M2 |
| TC-5 | Capture failure ⇒ no block | **PASS** | hook TC-H2b |
| TC-6 | Block once (`stop_hook_active`) | **PASS** | hook TC-H2 / TC-H3 |
| TC-7 | Conditional reason, no forgeable token | **PASS** | hook TC-1 / TC-3 |
| TC-8 | Task-162 correction end to end | **PASS** | hook TC-2 |
| TC-9 | Forged acknowledgement as FIRST message → `error` | **PASS** | hook TC-M3 |
| TC-10 | Non-roster `agent_type` → no path formed | **PASS** | hook TC-7 |
| TC-11 | Plan-family grammar and path | **PASS** | hook TC-P1 |
| TC-12 | Per-family marker isolation | **PASS** | hook TC-P2 |
| TC-13 | Symlinked report path → `error`, never followed | **PASS** | classify TC-D4, hook TC-M4 |
| TC-14 | Last block wins in file mode; stdin strict | **PASS** | classify TC-D4b, **and live** |
| TC-15 | Absent report → `capture-absent` | **PASS** | classify `missing:` cases |
| TC-16 | No definition promises the old contract | **PASS** | `t/reviewer-report-contract.t` |
| TC-17 | Fail-open matrix | **PASS** | hook TC-H4/H5/H7, TC-6a–d, TC-P3 |
| TC-18 | PostToolUse retirement leaves nothing | **PASS** | verified by inspection, below |

`prove -r t/` — **85 files, 1319 tests, PASS**. `cwf-manage validate` — **OK**.
Per-file assertion counts: `t/subagentstop-changeset-review-capture.t` 84,
`t/security-review-classify.t` 70, `t/reviewer-report-contract.t` 78.

**TC-18 — verified by inspection, not by a test, and deliberately.** The hook file, its
`script-hashes.json` entry, its `settings.json` registration and `t/posttooluse-changeset-review-capture.t`
are all absent (checked directly). No permanent test was added: an assertion that a deleted file
stays deleted can only fail if someone re-creates it, which a review would catch anyway. The one
part that *could* silently regress — a registration regenerated from a stale directive — is
covered instead by checking that the hook's `cwf-hook-matcher` directive and the `settings.json`
matcher name the **same ten** reviewers. Both count 10.

**TC-3 and TC-14 were also observed live**, not only in the harness. See "The feature ran live"
below.

### The feature ran live, by accident, during the f-phase review MAP

Hook *registrations* are session-cached, but the hook *script* is read from disk at each
execution — and the pre-existing registration already matched the five changeset reviewers. So
the f-phase's own review MAP ran against the new code in the authoring session.

- All five reviewers returned a **one-line acknowledgement** instead of their report.
- All five reports landed on disk (7111–11634 bytes).
- `.cwf/changeset-review-capture.log` recorded three refusals of the form
  `capture refused: <path> already holds 'findings', incoming 'error' is not an upgrade`.
- The disk reconcile returned `findings` for all five, with no `missing:` line.

That is TC-3 firing on a real MAP: under last-stop-wins the acknowledgement would have replaced
an 8811-byte report with one line, and the parent would then have classified `error` against a
reviewer that had returned findings. TC-14 is implicated too — each report ends with its verdict
block and classified correctly from disk in file mode.

**What this does not cover**: the plan family. Its five agent types reach the hook only through
the widened `settings.json` matcher, which *is* session-cached. No plan reviewer has been
captured live. That is the outstanding half of S7.

### Non-functional — the performance result is negative, and CONFOUNDED

> **Correction (added after this phase's reviews).** The measurement below is reported as the
> feature's result. It is not: it measures **the feature without the mitigation the design
> specified for exactly this case**, and the two reviewers were right to say so. Read the
> subsection "Why this number is confounded" before quoting the figure.

`e-testing-plan.md` requires the saving be measured **net**, and warns that the 40–60k figure is
gross. Measured on the live f-phase MAP:

- **Gross**: 42,593 characters of report replaced by five acknowledgement lines (~475
  characters). Saving ≈ 42,100 characters ≈ 10.5k tokens at the moment of arrival.
- **Net, this run: approximately zero.** All five reviewers returned `findings`, so the parent
  read all five reports from disk to act on them. The report text entered the parent's context
  anyway — through a Read instead of through a tool result.

This is the same cost model that produced deviation D-4 for the plan family, applied to the exec
phase and reaching a less comfortable answer. It does **not** mean the feature is worthless, and
the distinction is worth stating precisely rather than glossing:

1. **The saving is real when a reviewer returns `no findings`** — that report is never read, and
   its full size is saved. On a clean changeset the saving is close to gross.
2. **The parent gains control it did not have.** The flood was unconditional; the Read is a
   decision, one report at a time, and can stop early.
3. **The capture and reconcile half is unconditional and is the larger prize** — reports survive,
   `capture-absent` is distinguishable from clean, and a destroyed report is now impossible.

**Where the re-emit turn is actually paid**: inside the *subagent*, whose context already holds
the report. The parent pays nothing for it. The plan's "net of the re-emit turns" phrasing
assumed that cost lands in the parent's budget; it does not. It is real spend, but it is
subagent-side, and it does not offset the parent-context figure above.

#### Why this number is confounded

**The parent read all five reports in full, and the guidance told it to.** Both exec SKILLs said
*"Read the `.out` only when you need that reviewer's reasoning — which for a `findings` or `error`
token you generally do"*, and all five reviewers returned `findings`. So "net ≈ zero" measures the
capture path with the parent doing the one thing that nullifies it, and reporting that as the
feature's result overstates the negative.

`b-requirements-plan.md` NFR1 ("bounded read-back") and `c-design-plan.md` D8 are the design's
answer to exactly this case, and this run did not apply it.

Two consequences, both of which belong in the coverage gaps rather than the results:

- **The read guidance was wrong, and has since been fixed** (Pass 3, recorded in
  `f-implementation-exec.md`). The rule is now: dig into a report's detail **only when there is a
  contradiction** — two reviewers disagreeing, a finding that contradicts the code or the record,
  or a finding you are about to reject. A re-measurement under the corrected guidance is what
  would settle the performance question; this number predates it.
- **n=1, on the acknowledged worst case.** A single findings-heavy MAP is the least favourable
  sample available, and a measurement taken on one unrepresentative run is not a benchmark.

**Correction — D8 is not an outstanding plan gap, and this file previously said it was.** An
earlier version of this section called D8's missing test case "a genuine plan gap", implying work
was owed. Checking it showed otherwise: **D8 asks for a layout the shipped contract forbids.**
`c-design-plan.md:206` puts the verdict *first*; `.cwf/docs/skills/cwf-agent-shared-rules.md:95`
makes the verdict block the report's *last* element, and that position is load-bearing for both
Task 162's classifier and this task's file-mode last-block-wins rule. Of D8's three parts:
verdict-first is already delivered by a better mechanism (the classifier reads it from disk, so
the parent opens nothing); headings-before-detail is unenforceable authoring style and does not
survive real reports, which interleave headings with argument; and there is nothing mechanically
testable, because the parent's read behaviour is agent behaviour observable only live. No test and
no design change are owed — the debt was one line of guidance, now paid. Full reasoning in
`f-implementation-exec.md` § "Pass 3".

**One thing the reviewers and I disagree on, stated rather than smoothed.** The best-practice
reviewer holds that the measurement "collapses the turns-resident term" of the tokens × turns ×
contexts model — that a report arriving as a tool result and a report Read later are not
equivalent on that axis. On the residency axis specifically I think they are equivalent *once
read*: both then sit in context and are re-sent every turn. The real difference is **optionality**
— the tool result arrives unconditionally, the Read is a decision that can be declined or stopped
early. That is a difference in expected cost across runs, not in residency within a run, and it is
why point 1 above (clean reviewers) is where the saving actually lives. The reviewer's underlying
point stands regardless: the figure is not commensurable with the 40–60k baseline it is set
against.

**Recommendation**: do not quote this figure as the feature's performance. Re-measure across
several MAPs under the Pass 3 guidance — findings section only, detail only on a contradiction —
and include at least one run where reviewers return `no findings`. Until then the honest summary
is: the **capture and reconcile** half is proven and unconditional; the **context saving** is
unproven either way.

### Coverage gaps and deviations

- **The code review has now been deferred in BOTH exec phases.** f- breached the cap at 1331
  production lines, g- at 1521. So the rewritten SubagentStop hook, `security-review-classify`,
  `CWF::Common`'s second agent-type grammar and `plan-mechanical-check`'s run boundary have been
  seen by **no security reviewer at any phase** — and those are precisely the constructs the
  threat model exists for: path composition from a run marker under `/tmp`, symlink handling on a
  write target, verbatim capture of model-authored text to disk, and a path interpolated into a
  hook's block reason. The f-phase record stated this as one phase; it is two. The tests are the
  only thing standing behind that code, which is a different assurance from a review. **Owner
  decision outstanding** (see `f-implementation-exec.md` § "Changeset Review — Code (Deferred)"):
  re-run scoped, or accept. Accepting means a task whose entire subject is review integrity ships
  its review-integrity code unreviewed.
- **The context saving is unmeasured under the corrected read guidance** — not the same thing as
  "D8 is untested", which is how this entry first read. D8 is closed as un-owed (see the
  correction in the performance subsection). What is genuinely outstanding is a re-measurement:
  the only number we have was taken under guidance that told the parent to read every `findings`
  report whole, and that guidance changed in Pass 3. It needs several MAPs, including one where
  reviewers come back clean.
- **The h/i/j template stubs appear in this changeset**, which needs one line of explanation
  because `f-implementation-exec.md` says they were deliberately not staged. Both are true:
  `security-review-changeset` runs `git add -N` on untracked files so new sources are reviewable,
  which pulls them into the *changeset*; they remain uncommitted. One consequence worth carrying
  forward: `h-rollout.md` carries the boilerplate checklist item "Security scan completed with no
  critical issues". Given the deferral above, that item **must not be ticked by template momentum**
  when the h- phase runs — annotate it with the deferral or resolve the deferral first.
- **Plan family unproven live** (above).
- **The spike's harness findings are still not pinned by tests.** `stop_hook_active` semantics and
  re-emit replacement are premises of the design, verified by observation in Pass 1 and again
  incidentally above, but nothing fails if a harness upgrade changes them. Booked, still unowned.
- **`t/reviewer-report-contract.t` TC-C4 is scoped** to `.cwf/`, `.claude/` and the repo root,
  excluding `implementation-guide/**`. Stated in the test and in `f-implementation-exec.md` D-5.
  **This phase's security review found that this exclusion composes with last-block-wins into a
  verdict-forgery chain** — see § "Pass 2 Security Review" below. Booked High.

### Validation Criteria (from the round-two `e-testing-plan.md`)
- [x] TC-1 – TC-5 (the capture truth table) all pass, TC-3 explicitly — and TC-3 also live
- [x] TC-6 – TC-9 pass; TC-9 records `error`, never `no findings`
- [x] TC-10 – TC-12 pass for **both** families (harness-level; plan family not live)
- [x] TC-13 – TC-15 pass
- [x] TC-16 passes, and no reviewer straddles two contracts at the commit that lands S6
- [x] TC-17: every enumerated failure allows and exits 0
- [x] TC-18: the retired hook leaves nothing behind
- [x] `prove -r t/` green, `cwf-manage validate` OK, hashes refreshed in the same commit
- [ ] Live run: reviewer results arrive as acknowledgements, and the saving is reported **net**
      of the re-emit turns — **PARTIAL**. Acknowledgements confirmed live for the changeset
      family; the saving is measured but **confounded** (D8's read protocol unused, n=1, worst
      case), and the plan family has not run live at all.

## Pass 2 Security Review

**State**: findings

Report: `<scratch>/task-243/security-review-output-testing-exec.out`

Four findings; the first is the most valuable single finding of the round.

**The verdict-forgery chain** — last-block-wins in file mode plus TC-C4's `implementation-guide/**`
exclusion compose: a task doc carrying a literal-token fenced block re-enters the review input on
the next phase of the same task (every phase's changeset is anchored at the task baseline), a
reviewer quotes it, and if the quote lands after its own block the classifier returns the quoted
token. Task 243 recorded both halves separately and never joined them. The reviewer also refuted
this task's stated counter-argument: "it does not raise the ceiling, a subverted reviewer could
always forge a clean block" is true of a *subverted* reviewer and false of a *content-manipulated*
one — under the strict rule an honest reviewer reproducing injected content emitted two blocks and
failed closed; under last-wins it silently yields the attacker's token. Booked High, with the
reviewer's own remedy: neutralise the info string of fenced `cwf-review` blocks as
`security-review-changeset` writes the `.out`, which is a derived artefact where byte-identity is
owed to nobody — the objection D4 raised against info-string rewriting does not apply there.

**Not fixed in this phase, deliberately.** The remedy is a code change to a hash-tracked helper,
and testing-exec is not the fix step. It is recorded rather than carried as prose.

The other three: the two-phase deferral (folded into the coverage gaps above), this file's stale
Status block (fixed below), and the h/i/j changeset appearance with its `h-rollout.md` security
checkbox caveat (recorded above). The reviewer verified this changeset is itself clean — no fenced
`cwf-review` blocks, no bare verdict lines, no out-of-repo paths, every scratch path rendered as
`<scratch>/…`.

## Pass 2 Best-Practice Review

**State**: findings

Report: `<scratch>/task-243/best-practice-review-output-testing-exec.out`

Six divergences plus one already-booked. Two acted on here: the performance result is now recorded
as **confounded** rather than as the feature's result, and D8's untested read protocol is added to
the coverage gaps — that reviewer's point that the negative number is partly an artefact of not
applying the design's own mitigation is correct and materially changes what the number means. The
stale Status block is fixed.

One point I have recorded a disagreement on rather than accepting silently: the claim that the
measurement "collapses the turns-resident term". See the performance subsection — on the residency
axis a Read result and a tool result look equivalent once read; the real asymmetry is optionality.
The reviewer's conclusion (the figure is not commensurable with the 40–60k baseline) holds either
way.

Also confirmed something worth keeping: Alternative A adds **no** tool grant to any reviewer, so
the roster stays on the read-only reviewer posture — a better outcome than the
helper-plus-`Bash` route the backlog originally asked for.

Four items are booked-but-not-discharged and the reviewer is right that those are different
things: spike findings unpromoted into tests, the `fix-security` reproduction, the plan family's
unproven configuration path, and per-agent `model:`.

## Review: testing-exec

### Security Review

**State**: findings

Report: `<scratch>/task-243/security-review-output-testing-exec.out`

Docs-only diff; teardown **independently verified** against the live worktree — no registration
survives, manifest untouched, scratch clean, orphan gone. Three items, all acted on: the BACKLOG
remedy no longer recommends relaxing TC-8 (it is the sole detector of this drift class, so any
change to it is now conditional on a replacement landing in the same change); the
spurious-disposition hazard is carried forward as a *mechanical* guard rather than authoring
discipline; and the pattern note is recorded — `scratch_dir` is a symlink guard, not a hijack
guard, so no harness hook `command` may resolve under the scratch root.

The reviewer also confirmed this file is clean of the hazard it names: it reproduces probe log
lines only, never a `disposition:` line, and no fenced `cwf-review` block with a literal state
token appears anywhere in the changeset.

### Best-Practice Review

**State**: findings

Report: `<scratch>/task-243/best-practice-review-output-testing-exec.out`

Five findings. Three fixed here: the destructive-path coverage gap is now recorded as the more
serious of the two (it had been understated as "the round's one real gap"); the integrity
detour's data-not-test repair is stated plainly with the test obligation booked; and the spike's
promote-findings-into-tests obligation is carried forward with a named owner. The three
previously carried-forward items (`permissions.deny` floor, per-agent `model:`, settings layer)
gain external backing that moves them from reviewer preference to documented baseline. The
`perl.md` strict/warnings gap is now booked rather than left as an aside.

## Status
**Status**: Finished
*(Pass 2. Alternative A is **built and tested** — TC-1 to TC-18 pass, and the changeset family
was additionally observed live. The round-one text that stood here said "the feature is not
built" and cited `d-implementation-plan.md`'s "Not in this round" list, which that file's
round-two rewrite removed.*
*Worth naming rather than quietly fixing: this is the **second** occurrence of the same defect.
The f-phase robustness reviewer caught it in `f-implementation-exec.md` last phase and named the
general form — "prose is a poor guard for a field the machine reads" — and the repair was applied
to `f-` and not to `g-`, so both of this phase's reviewers caught it again here. A per-file fix
did not generalise. A stale-`Status` detector already exists as a Stop hook; that it does not
catch this is worth its own look.)*

**Next Action**: /cwf-rollout 243. Two things are genuinely outstanding and neither is a test
failure:

1. **Owner decision — the deferred code review.** Deferred in *both* exec phases, so the hook,
   classifier, library and run-boundary code has been reviewed by nobody. Re-run scoped with the
   cap raised, or accept and record.
2. **S7's remaining half** — the plan family has never run live, because its matcher lives in
   session-cached `settings.json`. Needs a fresh session.

**When h- runs**: do not tick `h-rollout.md`'s "Security scan completed with no critical issues"
by template momentum — see the coverage gaps above.

**Blockers**: None.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- A control the plan made load-bearing (TC-2) turned out to be unavailable on this build. The
  substitute — reading the probe's own log for an `action=block` record — was strictly stronger,
  because it separates "the probe fired" from "the harness honoured it" without needing a second
  execution path. Prefer instrument self-evidence over a control that depends on a harness
  affordance.
- The pre-flight that felt like ceremony prevented real data loss on its first live run.
