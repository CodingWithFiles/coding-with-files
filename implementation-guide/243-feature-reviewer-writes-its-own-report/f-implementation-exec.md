# Reviewer writes its own report - Implementation Execution
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.2

## Goal
Answer the D0 probe — is a SubagentStop `decision: block` honoured for a **backgrounded**
subagent, and does the re-emitted message **replace the report in the parent's tool result**? —
then tear the probe down. Per owner decision O2 the round stops at the answer.

## The answer

**The probe passes on every question. Alternative A (capture-then-block re-emit) is selected;
Alternative B, the `review-report-write` helper, is not needed.**

| # | Question | Verdict | Evidence |
|---|---|---|---|
| P1 | Is a `decision: block` honoured for a **backgrounded** subagent? | **PASS** | Two stops recorded for one invocation; the reviewer produced a second message after the block |
| P2 | Does the re-emit stop carry `stop_hook_active`? | **PASS (observation)** | First stop `stop_hook_active=false`, re-emit stop `stop_hook_active=true` |
| P3 | Does the re-emit **replace** the parent's tool result? | **PASS** | The parent received only the three re-emitted lines carrying the sentinel token — no report text |

Probe record, both stops of a single invocation:

```
key=e2613d83 id_src=agent_id stop=first      stop_hook_active=false msg_two_line=0 msg_sentinel=0 action=block
key=e2613d83 id_src=agent_id stop=subsequent stop_hook_active=true  msg_two_line=1 msg_sentinel=1 action=allow
```

The parent-visible result for that Agent call was exactly three lines — reproduced here in
**placeholder form**, following the same rule `c-design-plan.md` D4 applies to the classifier's
own header, so that a reviewer quoting this file cannot emit a string that reads as a live
verdict:

```
disposition: <no findings>
report: <none>
probe: <PROBE-243-REEMIT-K7Q2>
```

The angle brackets are this document's; the real lines carried the bare tokens. Rendering them
literally would matter: on the async path the skill reads `**State**` from a `disposition:` line
in the returned text, so a quoted `disposition: no findings` is indistinguishable from a real
one by inspection — and it fails in the direction that silently passes a gate. The D5 invariant
catches an *absent* disposition, not a spurious one.

The sentinel token is what makes P3 decidable: it appears only in the re-emit, so its presence
in the parent's result — with no report bytes alongside it — proves the second message replaced
the first rather than being appended to it.

**Credit Alternative A accurately.** The subagent had already decoded the full report before the
block; the saving is the *parent's* context occupancy across the remaining turns, not total
token spend. A second planning round that treats this as a total-spend win will over-credit it.

**Scope of the claim.** This is true of *this* harness build. `stop_hook_active` on the async
path and the replacement semantics of a re-emit are undocumented surfaces, so this must be
re-confirmed after a harness upgrade — the same caveat Task 241 carries for `agent_id`/`agent_type`.

## Actual Results

### Step 1: Build the instrument — done
`<scratch>/task-243/block-probe`, 0500, preamble `use strict; use warnings; use utf8;`, core
modules only (`Fcntl`, `Digest::SHA`, `JSON::PP`) plus
`CWF::Common qw(scratch_dir append_diagnostic)`. Strictures are recorded explicitly because the
instrument is deleted: this record is now the only artefact, so it has to carry what the file
would otherwise prove. `docs/conventions/perl.md` covers shebang, `use utf8;` and core-only but
is silent on strict/warnings, so "Perl conventions apply" does not pick them up by reference.

- Self-guard on `agent_type` sits **above** every write, so a non-target stop leaves no trace
  regardless of matcher semantics.
- Block-once is an `O_CREAT|O_EXCL|O_NOFOLLOW` sentinel keyed on a truncated SHA-256 of
  `agent_id`; it does **not** consult `stop_hook_active`, which was itself under measurement.
- Records carry booleans and field presence only — no payload value, no report byte. The
  correlation key is a digest, not the identifier. `reason` is a fixed literal, JSON-encoded by
  `JSON::PP`.
- Sink is `CWF::Common::append_diagnostic` (`O_WRONLY|O_APPEND|O_CREAT|O_NOFOLLOW`, 0600); a
  failed append warns to STDERR, because a silent failure forges a negative result.

Offline smoke (guards and fail-open only, *not* probe evidence): disarmed→inert; non-target→no
record; first stop→block; second stop→allow; malformed stdin→warn and allow, exit 0; empty
stdin→allow, exit 0. All as specified.

**Registration**: denied by the permission classifier on first attempt (B-1), approved by the
owner and applied via in-place edit. Never staged or committed.

### Step 2: Restart — done, after one false start (B-3)

### Step 3: Run the probe — done

**Pre-flight fired on its first outing.** A live `changeset-review-run` marker was present —
`task=242 phase=testing-exec`, left by the previous task.
`.cwf/scripts/hooks/subagentstop-changeset-review-capture:31`
matches the probe's target agent type and captures above all block gates with last-stop-wins
semantics, so arming with that marker in place would have **overwritten Task 242's real report**
with the probe's two-line re-emit. Renamed aside to `changeset-review-run.stale-task242`.
Recording this because a guard that never fires reads as ceremony until it does.

| TC | Result |
|---|---|
| TC-1 negative control | **PASS** — non-target subagent completed normally, zero probe records, no sentinel, no log |
| TC-2 positive control | **PASS with a deviation** — see below |
| TC-3 (P1) | **PASS** |
| TC-4 (P2) | **Recorded** — `false` on the first stop, `true` on the re-emit |
| TC-5 (P3) | **PASS** |
| TC-6 block-once | **PASS** — exactly one sentinel, exactly one `action=block`, second stop allowed |
| TC-7 fail-open | **PASS** (offline; the live run produced no malformed input) |
| TC-8 no report overwritten | **PASS** — two `capture skipped: no usable run marker … for improvements` lines, no report file written |

### Steps 4–5: Teardown and record — done
Disarmed first and verified inert; de-registered; all probe artefacts deleted; `git status`
clean; scratch listing shows only the pre-existing plan `.out` files. `prove -r t/` green
(85 files, 1339 tests) and `cwf-manage validate` OK, with **no hash edit**.

## Deviations from plan

**D-1 — TC-2's synchronous positive control could not be run.** This build backgrounds every
`Agent` call; a synchronous launch was not available. The plan made TC-2 the interpreter for a
negative P1 ("did the probe fire at all, or did the harness ignore it?"). The probe log answers
that question **directly and more strongly**: an `action=block` record proves the probe fired,
independently of whether a second message followed. In the event P1 passed outright, so the
distinction was not needed — but the plan's stated dependency was on a control that this build
cannot provide, and a future round should not assume it can.

**D-2 — TC-1's live run is weaker than the plan implies.** Our matcher named only the target
agent type, so a non-target stop is plausibly filtered by the harness before reaching the hook.
The live run therefore confirms "the probe does not fire elsewhere" but does not independently
exercise the in-body `agent_type` guard; offline smoke S2 covers that half.

**D-3a — `git status` reported `.claude/settings.json` modified after restoration; it was not.**
Three of the five changeset reviewers independently flagged it, correctly, as a discrepancy
against a checklist item recorded as passed. Resolved by content, not assertion: SHA-256 of the
working file equals SHA-256 of `git show HEAD:.claude/settings.json`
(`84a1300b343f5af9990dabdfc7cb42b95dc10d1a37cbf7858ef044222c2ba028`), and `git diff HEAD` for it
is empty. The cause is git's stat cache — restoring identical bytes through the Edit tool
changes mtime, so `git status` reports the path modified until an index refresh compares
content. Benign, but recorded rather than waved away: an unexplained delta in the file carrying
every hook registration is not something to dismiss on a claim, and the reviewers were right to
refuse the prose.

**D-3 — teardown could not use `git checkout --`.** As the plan anticipated at Step 1,
`.claude/settings.json` is a bind mount: `git checkout --` failed `EBUSY` on unlink, and a
shell redirect failed read-only under the sandbox. The Edit tool — which had applied the
registration — reversed it. Restoration confirmed byte-exact against `HEAD`. The plan's
prescribed teardown command does not work on this file; the second round should say so.

## Blockers Encountered — all resolved

- **B-1 registration denied by the permission classifier.** A SubagentStop entry whose `command`
  is an executable under world-writable `/tmp` is the shape of a real attack, and the classifier
  cannot distinguish this instrument from one. Owner approved explicitly. The plan's siting
  rationale (no manifest entry, no coverage-test breach, no hash churn) is sound but never
  weighed the world-writable dimension — worth folding into the second round.
- **B-2 fresh session required.** Planned, not a defect.
- **B-3 restart preceded the registration**, so the probe was registered into an already-running
  session and was inert. Cost one extra restart. `d-implementation-plan.md:144` says "restart"
  without saying "restart *after* registering".

## Incidental finding — unrelated to the probe

`prove -r t/` was red on `t/cwf-manage-fix-security.t` TC-8 before teardown verification could
complete. `.claude/agents/cwf-plan-reviewer-improvements.md` sat at `0400` against a recorded
`0444`: `fix-security` clamps `actual & recorded`, so a file that had drifted to `0600` was
clamped *below* its recorded value. `validate` stayed OK (ceiling semantics, Task 170) but TC-8
asserts the recorded value as a **floor**. Restored to exactly `0444`; suite green. The two
gates disagree about what a recorded permission means, and the sanctioned repair can redden the
suite — filed to BACKLOG as a bugfix rather than left in this task's prose.

## Residual the probe did not exercise — carry into the second round

**Alternative A's last-stop-wins path is destructive when the re-emit is malformed.** A depends
on the live hook capturing the full report on stop 1 and *skipping* capture on the re-emit,
discriminated by the two-line shape (`c-design-plan.md` D0 step 3). But
`.cwf/scripts/hooks/subagentstop-changeset-review-capture:174-177` captures above every gate,
and its own comment
at `:150-153` states the write "overwrites the previous stop's report". So if the re-emit is
malformed — the reviewer misbehaving, which is exactly when the report matters most — the skip
does not fire and stop 2 destroys the good report from stop 1. TC-8 deliberately ran with **no**
run marker so nothing would be written, so this interaction has **no evidence** behind it and
must not be read as covered. Worth pricing write-once semantics (`O_EXCL`, or a per-stop-ordinal
path) so a later stop can never destroy an earlier complete report.

## Also carried forward (raised by the changeset reviewers, not by the probe)

- **`permissions.deny` baseline lapsed with Alternative B.** `c-design-plan.md` D9 scoped the
  session-global deny rules for destructive classes to "adopt under Alternative B". B lost, so
  they vanished — and they are absent from `d-implementation-plan.md`'s otherwise careful "Not
  in this round" list. The hardening is design-independent and was argued as costless; it should
  not have been contingent. Restore it as an unconditional item.
- **Per-agent `model:` was never weighed**, in a task whose subject is reviewer cost across ten
  repeatedly-delegated agents. This round addresses parent-context occupancy only; the model key
  addresses total spend, which the write-up explicitly concedes A does not improve. Belongs in
  the second round's framing.
- **The spurious-disposition hazard needs a mechanical guard, not authoring discipline.** Fixing
  the quoted verdict lines in this file closes one instance. But every file under
  `implementation-guide/**` lands in the changeset that future reviewers read, and round two is
  exactly the work that makes the two-line shape a contract quoted across ten agent definitions,
  `cwf-agent-shared-rules.md` and two exec SKILLs. Discharge it mechanically — require
  placeholder rendering in the contract wording, or check that no tracked doc carries a bare
  `disposition:` line with a literal token. Per-file discipline scales with the number of files,
  which is the wrong direction.
- **Promote the spike's harness findings into tests or a re-verification trigger.** Alternative
  A's correctness now rests on three undocumented behaviours whose only record is prose in a
  task file that gets archived. The write-up says they "must be re-confirmed after a harness
  upgrade", but nothing owns that: no test, no trigger, no owner. A spike may skip automation
  only if its findings are promoted before real code depends on them — and round two is that
  code.
- **No harness hook `command` may resolve under the scratch root.** The plan justified the siting
  on `CWF::Common::scratch_dir`'s "two-level symlink guard", but that guard
  (`.cwf/lib/CWF/Common.pm:133-150`) creates levels `0700` and rejects a *symlinked* level only —
  it neither tightens a pre-existing directory's mode nor checks ownership. It is a symlink
  guard, not a hijack guard, and does not carry the weight placed on it for an executable the
  harness will invoke. Safe this round (levels were in fact `0700` and user-owned, registration
  lasted one session) but the recipe must not be reused on a shared scratch root or multi-user
  host.
- **Book the `docs/conventions/perl.md` gap.** It covers shebang, `use utf8;` and core-only but
  is silent on `use strict; use warnings;`, so "Perl conventions apply" does not pick them up by
  reference. Both are mandatory and mechanically enforceable.
- **Siting a temporary hook in the committed team `settings.json`** was never argued against the
  non-committed layer. There is a real counter-consideration here — that layer is harness-owned
  and rewrites CwF state — but the plan does not mention the option at all, so the divergence is
  unargued rather than decided. The plan's own "do not stage or commit while registered" rule is
  the tell: a procedural guard where a structural one may have been available.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] Deviations documented with rationale (D-1 – D-3)
- [x] No planned work deferred without approval — the "Not in this round" list in
      d-implementation-plan.md is owner-approved staging (O2), not deferral, and the task does
      **not** finish here

## Pass 2 Results — Alternative A built

Pass 1 was the D0 probe (owner decision O2). It answered the mechanism question and was torn
down; everything above is its record and stands unedited. Pass 2 builds the feature.

### What landed

**S1–S2 — monotonic capture and a family-scoped block**
(`.cwf/scripts/hooks/subagentstop-changeset-review-capture`). `capture_report` now returns
`($target, $family)` or nothing, and writes only when the result is not worse than what is on
disk: absent → write; on-disk `error` and incoming non-`error` → write; otherwise refuse and log.
A new `read_existing` returns three states, not two — present, definitely-absent (`ENOENT`), and
**could-not-tell**. Only the second licenses a write. That distinction is the whole defence: a
symlinked target (`ELOOP` under `O_NOFOLLOW`) and an unreadable one would otherwise collapse into
"absent" and license the overwrite the rule exists to prevent.

The block fires once, behind a successful capture, with one of two reasons chosen by classifying
what was just captured — the Task-162 correction when there is no verdict, an acknowledgement
naming the report's path when there is. `$BLOCKING_AGENT_TYPE` is deleted. The `$REEMIT_REASON`
invariant comment was rewritten rather than left: it asserted a non-interpolating literal, and the
acknowledgement interpolates. The narrower invariant is stated where the interpolation happens,
and the composed path is rejected if it contains a newline.

**S3 — `posttooluse-changeset-review-capture` retired**: file, test, manifest entry,
registration, and the `Bash(...)` permission line. Pass 1 established this build backgrounds every
Agent call, so it captured nothing; its redaction job is what this task replaces.

**S4 — `security-review-classify`**: `O_NOFOLLOW` reads, and a symlinked report now classifies
`error`. It previously matched the `-f && ! -l` filter and was **skipped**, which then produced a
`missing:` line — reporting a planted symlink as "this reviewer never wrote a report", when the
truth is that something *is* at the report path. Last-valid-block-wins in file mode only; stdin
mode stays strict.

**S5 — plan family.** A second anchored grammar in `CWF::Common`
(`reviewer_from_plan_agent_type`, plus `reviewer_and_family_from_agent_type`), not a widened one:
the two families spell the same five names in opposite orders, so one pattern loose enough for
both would also accept `cwf-plan-reviewer-changeset`, and the captured name feeds a path. A
separate `plan-review-run` marker with its own phase enum.
`.cwf/scripts/command-helpers/plan-mechanical-check` now owns the
plan-family run boundary — sweep plus marker — because it is the one helper that runs exactly once
per plan MAP, the same role `.cwf/scripts/command-helpers/security-review-changeset` plays for
the changeset family. `.cwf/docs/skills/plan-review.md` gains a mandatory disk reconcile and a
fail-closed rewrite of Failure Handling.

**S6 — contract.** The verdict-block mechanics moved from ten near-identical copies into
`.cwf/docs/skills/cwf-agent-shared-rules.md` § "Report contract"; each of the ten definitions
keeps only its own
`state:`-token guidance and a pointer. The five plan reviewers gain a verdict block (they had
none), which is what makes them reconcilable from disk. Four `description:` lines dropped the
"Ends with a machine-parseable cwf-review verdict block" advertisement.

### Deviation D-4 — the plan family is captured but NOT blocked

`d-implementation-plan.md` treats the block as applying wherever capture applies. Building it
showed that is wrong for the plan family, and the plan had not resolved it.

The acknowledgement pays for its extra sampled turn only when the parent does not need the
report's **body**. The exec REDUCE needs a disposition and nothing else, so replacing a
40–60k-character report with one line is nearly all of the saving. The plan REDUCE synthesises the
findings themselves, so it must Read every report either way — an acknowledgement there costs a
turn per reviewer and saves nothing, because the prose enters the parent's context through the
Read instead of through the tool result. Net negative, times five reviewers, times three plan
phases per task.

So `$BLOCK_FAMILY = 'changeset'`. This is narrower than the `$BLOCKING_AGENT_TYPE` it replaces and,
unlike that one, carries a reason that can be checked — the old constant asserted a security-only
carve-out with no stated rationale.

**O1 is not weakened by this.** "All ten" meant all ten under the capture/reconcile contract, and
all ten have it: reports on disk, swept at the run boundary, reconciled by the classifier, with
`capture-absent` distinguishable from clean. For the plan family that is the *larger* prize — it
closes `.cwf/docs/skills/plan-review.md`'s "if all subagents fail: log a warning and proceed to
checkpoint commit
without review", which recorded an unreviewed plan as a reviewed one. Widening the block later is
one constant.

### Deviation D-5 — TC-C4's scope is the live doc tree, not every tracked file

`e-testing-plan.md` TC-16 says "no tracked doc carries a bare literal-token verdict line". Written
literally that fails on ~30 completed task records under `implementation-guide/`, which quote real
`cwf-review` blocks from past rounds. Those are an audit trail; editing them to satisfy a
present-day rule would falsify the record, and they are not an input to anything — the classifier
reads only `<reviewer>-review-output-*.out` under the scratch dir. The check is scoped to
`.cwf/`, `.claude/` and the repo root, with the exclusion stated in the test rather than left as
a silent narrowing.

One implementation note worth keeping: the first version of that filter used a git pathspec list,
and git's `*.md` matches at **any** depth — so it read as scoped while selecting the whole tree.
It passed for the wrong reason until the exclusion was moved into Perl.

### Corrections the reviewers earned (applied in this phase)

**C-1 — D4's rationale for last-block-wins is void under the design that won, and S4 inherited
it.** `c-design-plan.md` D4 justified relaxing the classifier's ambiguity rule in file mode as
*"it surrenders ambiguity-is-error only in file mode, where the writer controls block
placement"*. That was true of Alternative B, whose helper appended the authoritative block.
Alternative A's writer is the SubagentStop hook writing `last_assistant_message` **verbatim** —
it appends nothing and controls no placement. Placement is the reviewer's, backed by advisory
prose in `.cwf/docs/skills/cwf-agent-shared-rules.md`.

The behaviour is kept: a captured report is a whole document that may legitimately quote a
`cwf-review` block, and under the strict rule that quote turned a real verdict into `error`. But
the invariant is now **advisory-backed, not writer-enforced**, and the trade is real in one
direction — a reviewer whose *last* block is a quoted example yields that quote as its verdict,
where the strict rule would have failed closed. It does not raise the ceiling (a subverted
reviewer could always emit one forged clean block), which is why it is accepted rather than
reverted. Stated here because D4's was the only rationale on record and it is now wrong.

**C-2 — the Task-162 correction branch structurally forfeits the acknowledgement.** The block
fires at most once per reviewer, so a reviewer whose first report lacks a verdict spends that
single block on the correction; its corrected report then reaches the parent in full, with no
acknowledgement possible. `d-implementation-plan.md` presents the two reasons symmetrically and
its Risks cover only the voluntary "reviewer ignores the re-emit" case. This one is structural
and deterministic, and it bites precisely when the reviewer is already misbehaving. It fails
safe — status quo, not a blocked phase — and is left as designed; a second block would trade a
bounded loop guard for a context saving, which is the wrong way round. Recorded because it was
unstated, not because it is wrong.

**C-3 — the diagnostics log had no reader.** `d-` and `e-` both rest the no-silent-reversion
claim on `append_diagnostic`, but nothing read `.cwf/changeset-review-capture.log` — the same
"a layout with no consumer" pattern `c-design-plan.md` D8 names against itself. Both exec SKILLs
and `.cwf/docs/skills/plan-review.md` now instruct reading its last lines whenever a reviewer is
`capture-absent`,
or `error` for no reason its report shows. This matters more under monotonic capture than before:
a refused write is now a *silent* non-event whose only trace is that log.

**C-4 — a second reviewer roster.** `t/reviewer-report-contract.t` hardcoded the five names
against `b-requirements-plan.md` AC4.3 ("one owner in `CWF::Common`, no second list"). It now
calls `CWF::Common::changeset_reviewers()`, so a reviewer added to the roster without a
definition fails that file rather than going unchecked.

**C-5 — the new contract term had no glossary entry.** *acknowledgement* is now defined in
`.cwf/docs/glossary.md`, alongside the *writer marker* entry this task already added. It is the
one term the drift argument in NFR2 was written about — quoted from ten agent definitions and two
SKILLs.

**C-6 — the "no hook `command` under the scratch root" note now has a durable home**, in
`.cwf/docs/conventions/tmp-paths.md` § Threat model rather than in this file only. The substance
is that `scratch_dir` is a symlink guard, not a hijack guard.

Also corrected: this record omitted the `.cwf/docs/glossary.md` edits from "What landed" although
`d-` listed them; and three stale BACKLOG entries naming the retired PostToolUse hook are now
annotated with their Task 243 disposition rather than left describing a file that no longer
exists. One of those annotations **inverts** a planned assertion: the entry asking for a test
that a failed write still fires the security block is now wrong, because the block is gated on
the write having happened.

**Not applied, deliberately.** The duplication the improvements reviewer found between Pass 1's
sections and `g-testing-exec.md` is real, but both are round-one records; de-duplicating them now
would edit an audit trail to tidy it. The h/i/j template stubs are **not staged** in this
commit — they belong to their own phases.

### Verification

`prove -r t/` — **85 files, 1319 tests, PASS**.

The count moved from Pass 1's 85 files / 1339 tests, and the movement is bookkeeping rather than
lost coverage: `t/posttooluse-changeset-review-capture.t` was removed with the hook it tested
(−1 file, −56 tests) and `t/reviewer-report-contract.t` added (+1 file), with the remainder made
up by the new hook, classifier and plan-family cases. Net −20 tests for a retired 56-test file
means roughly 36 tests were added. `cwf-manage validate` — **OK**, with all 16 hash
refreshes in this commit and working modes restored to their recorded `0500`/`0444` values.

New and changed coverage: the monotonic truth table (TC-M1 is the round-one destructive residual,
which had no evidence behind it at all; TC-M2 abandons last-stop-wins outright; TC-M3 is the
forged-acknowledgement-as-first-message case; TC-M4 pins the symlinked target); the capture-gated
block (TC-H2b); the plan family (TC-P1–P3, including marker isolation and the per-family phase
enum); symlink→`error` and file-mode last-block-wins in the classifier; and a new
`t/reviewer-report-contract.t` checking all ten definitions mechanically.

**These are unit-level results and prove the mechanism, not the feature.** Hooks and agent
definitions load at session start, so nothing above was exercised by a live MAP. S7 needs a fresh
session, and the saving must be reported **net** of the re-emit turns.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `<scratch>/task-243/security-review-output-implementation-exec.out`

Docs-only diff; teardown independently verified against the live worktree. Three findings, all
acted on or booked: the quoted verdict lines are now placeholder-rendered (fixed above); the
BACKLOG repair option that would break the never-raise invariant is withdrawn and annotated with
its cost; and the pattern note — that an out-of-tree instrument in the live hook path is by
construction unreviewable from the changeset — is carried into the second round, where
Alternative A must land as in-tree, hash-recorded code.

### Best-Practice Review

**State**: findings

Report: `<scratch>/task-243/best-practice-review-output-implementation-exec.out`

Five findings. Two fixed here (strictures now recorded; settings.json delta resolved by hash).
Three carried forward: the lapsed `permissions.deny` baseline, per-agent `model:` as an
unweighed cost lever, and the unargued choice of the committed settings layer.

### Improvements Review

**State**: findings

Report: `<scratch>/task-243/improvements-review-output-implementation-exec.out`

Correctly found that the new BACKLOG entry was a third record of a defect already at
`BACKLOG.md:1486` and `:2326`. Entry deleted; the one genuinely novel fact — that the clamp
*manufactures* the under-permissive state — appended to `:2326` instead, per the repo's
consolidate-don't-accrete precedent in that same entry.

### Robustness Review

**State**: findings

Report: `<scratch>/task-243/robustness-review-output-implementation-exec.out`

Five findings, all acted on: the status chain no longer reads terminal (below); the settings.json
discrepancy is resolved by content hash; the BACKLOG option-1 hazard is withdrawn; Alternative
A's unexercised last-stop-wins destructive path is now recorded as an explicit residual; and the
orphaned `changeset-review-run.stale-task242` has been removed from shared scratch.

### Misalignment Review

**State**: findings

Report: `<scratch>/task-243/misalignment-review-output-implementation-exec.out`

Reuse posture confirmed sound — Alternative A composes the existing SubagentStop primitive rather
than adding the helper the backlog asked for. Two style divergences: bare-basename citations in
this file, now repo-relative; and a thin BACKLOG `Identified in:` value, moot since that entry
was deleted.

## Pass 3 — the read protocol, and why D8 is not a debt

A one-line follow-up requested by the owner after the g-phase reviews, plus the finding that came
out of checking it.

### D8 was never implementable, and `g-testing-exec.md` overstates it as a gap

`g-testing-exec.md` records D8's bounded read-back as "a genuine plan gap". That was my
over-claim, and checking it produced a better answer: **D8 asks for a layout the shipped contract
forbids.** `c-design-plan.md:206` says *"The report opens with the verdict, then finding headings,
then detail."* `.cwf/docs/skills/cwf-agent-shared-rules.md:95` says the verdict block is *"the
last element of the report"* — and that position is load-bearing twice over: Task 162's classifier
expects it there, and this task's own file-mode last-block-wins rule depends on it.

Taking D8's three parts in turn:

- **Verdict first** — already delivered, by a better mechanism than the one D8 imagined. The
  classifier reads the verdict from disk, so the parent gets it without opening the report at all.
  D8 wanted it obtained by reading a prefix.
- **Headings before detail** — compatible, but unenforceable authoring style, and it does not
  survive contact with real reports: all five f-phase reports interleave headings with argument
  (`## Findings`, then numbered headings with the case inline), so there is no prefix that
  contains the headings and not the detail.
- **A test** — there is nothing mechanically assertable. The parent's read behaviour is agent
  behaviour, observable only live; a doc-presence assertion would be theatre and TC-16-shaped.

So no test is owed and no design change is owed. What was actually wrong was one line of guidance.

### The line that caused the confounded measurement

Both exec SKILLs said: *"Read the `.out` only when you need that reviewer's reasoning — which for
a `findings` or `error` token you generally do."* That is what sent this phase to read all five
reports in full. It was not a failure to follow the guidance; it **was** the guidance, and it
instructed the exact behaviour that turns the capture path into a no-op.

Replaced in `.claude/skills/cwf-implementation-exec/SKILL.md`,
`.claude/skills/cwf-testing-exec/SKILL.md` and `.cwf/docs/skills/plan-review.md` with a rule the
owner stated more sharply than my first draft did:

> **Dig into a report's detail only when there is a contradiction.**

with three qualifying cases — two reviewers disagreeing, a finding that contradicts the code or
the record, or a finding you are about to **reject** (rejecting an argument you have not read is
how a correct finding gets dismissed). Otherwise the verdict comes from the classifier, the
findings section is read, and that is all.

The guidance also now names the **markdown-reader** skill for the read — `sections` to list
headings, `section "<Findings>"` to take one — hedged "when available", since it is a user-level
skill rather than something CwF ships. There is a specific reason to prefer it here beyond
economy: a review report can legitimately contain a fenced `cwf-review` block, and line-based
tools mistake a `#` inside a fence for a heading. Verified present at
`~/.claude/skills/markdown-reader` with those subcommands before citing it.

**Not changed**: `g-testing-exec.md`'s "genuine plan gap" wording. It is superseded by this
section rather than edited, so the sequence of what was believed when stays legible.

### Pass 3 verification

`cwf-manage validate` — **OK** (none of the three edited files is hash-tracked, so no refresh was
needed). `prove -r t/` — **85 files, 1319 tests, PASS**.

**No review MAP was run for Pass 3**, and that is a deliberate call rather than a skipped step.
The change is three prose lines in guidance files, the f-phase MAP already ran against this
changeset's code, and the code review is *already* deferred over-cap — re-running five reviewers
would re-review the same doc-scoped changeset at the cost of five agents. The Pass 2 review
sections below stand as this phase's review record.

## Pass 4 — manual review of the deferred code

The code portion was over-cap in both exec phases, so no reviewer agent ever saw the hook, the
classifier, `CWF::Common` or `plan-mechanical-check`. The owner asked for that review to be done
by hand instead. This section is it.

**Method, stated because it bears on how much the result is worth.** This is a self-review — I
wrote the code — so claims were checked by execution rather than by re-reading. Two throwaway
probes were written to test primitives and behaviour I would otherwise have asserted from memory,
and one of my own hypothesised bugs was **refuted** by the first of them. It is still a
self-review, and it is not a substitute for an independent reviewer on the same diff.

### F1 — SUPERSEDED by F8: the "forgery" was our own test suite

F1 as written below is a correct statement about monotonic capture and a **badly mis-framed**
piece of threat analysis. It took the Task 241 incident at face value as an unattributed attacker.
It was not one. See **F8**, which establishes attribution by hash and replaces the framing. The
text is kept because the sequence — reasoning from a premise, then testing the premise — is the
part worth learning from.

The original text follows.

### F1 (superseded) — Task 243 makes a well-formed pre-emptive forgery *more* effective (High)

The strongest finding, and it inverts a claim implied by the design.

BACKLOG "Reviewer .out files are unprotected against post-stop overwrite" records a real,
twice-observed incident from Task 241, including a forgery planted at a report path **before any
reviewer had finished**. Against monotonic capture:

- The **observed** payload carried ` no cwf-review block here`, so it classifies `error`. A
  genuine report arriving later is an upgrade and overwrites it. Correct outcome — but by luck of
  the payload's shape, not by design.
- A payload carrying a valid ```` ```cwf-review ```` block with `state: no findings` classifies as
  a **valid verdict**. The genuine report is then "not an upgrade" and is **refused**. The parent
  reads the planted verdict.

Under the previous last-stop-wins rule the genuine reviewer's later write displaced the plant. So
the pre-emptive attack — the one that entry calls "the important one" — is now protected by the
very rule that exists to protect genuine reports.

Two further clarifications recorded on that entry: monotonic capture constrains only the *hook's*
writes and does nothing about post-stop external writes; and the `O_EXCL` write-once direction
listed there is **incompatible with Task 162's forced correction**, so directions 1 and 2 of that
entry are one piece of work rather than alternatives. Amended in place rather than filed anew.

**Not fixed here.** The fix is a design choice between recorded directions, not a patch.

### F2 — loop termination depends on the monotonic rule, and nothing tested it (fixed)

The block fires only behind a capture that wrote, so once capture starts refusing, blocking stops.
That is a **second, independent** loop guarantee alongside `stop_hook_active` — and it was neither
tested nor documented.

Measured with `stop_hook_active` omitted from every stop: the chain terminates after at most two
blocks, and the genuine report survives. Verified for both a correcting reviewer and one that
never emits a verdict.

The coupling is the dangerous part. Restoring last-stop-wins while keeping "block on capture
success" makes the chain **unbounded** — acknowledgement captured → classifies `error` → correction
block → report captured → classifies a verdict → acknowledgement block → repeat. Nothing in the
suite would have caught that.

Fixed: `t/subagentstop-changeset-review-capture.t` **TC-M5** pins the bound with the field absent,
and the hook's header now states the coupling and tells a future editor to re-derive the bound if
the monotonic rule is relaxed.

### F3 — refuted: the zero-byte report jam

I suspected a real defect: that `do { local $/; <$fh> }` returns `undef` for a zero-byte file, so
an empty report would be "could not tell", get refused forever, and break Task 162's correction
for an empty first message. **Wrong.** Slurp mode returns `''` (defined, length 0), so an empty
report classifies `error` and remains upgradeable. Recorded because a plausible-sounding bug that
survives only until it is executed is worth one line, and the comment in `read_existing` now says
so rather than leaving the next reader to re-derive it.

### F4 — check-then-write is not atomic (Low, recorded)

`read_existing` then `atomic_write_text` has a TOCTOU window: another writer between the two wins,
and the monotonic guarantee is best-effort rather than enforced. It is not a regression — the
previous code had no check at all — and the concurrent-same-reviewer case is already booked. Worth
knowing that "monotonic" describes a decision rule, not a locked transaction.

### F5 — the classifier prints unvalidated reviewer names (Low, pre-existing)

`security-review-classify` discovery captures the reviewer name with `(.+)` and never checks it
against the roster, so a planted `evil-review-output-<phase>.out` prints `evil: no findings`. The
name never forms a path — it is only printed and set-compared — so this is noise, not forgery, and
it is unchanged by this task. Recorded rather than fixed because tightening it to the roster would
suppress the very anomaly a reader should see.

### F6 — style, fixed

`read_existing` used `unless (...) { … } else { … }`, which negates twice. Rewritten as a positive
`if` with the failure branches after it.

### F7 — three classifier subprocesses per stop, was one (Info)

The monotonic gate classifies both the stored report and the incoming message, and the block
decision classifies once more. Each is a fork/exec of `security-review-classify`. Ten reviewers,
two stops each, is roughly 30 spawns per MAP against 5 before. Not a correctness concern and not
worth optimising ahead of a measurement, but it is a real cost the design did not price.

### F8 — the Task 241 "forgery" was this repo's test suite, and the same bug was still live (High, fixed)

Prompted by the owner asking the obvious question F1 had not: *how likely is any of this on a
single-user dev box, and aren't there far better attack vectors?* Both parts were right, and
checking rather than defending produced the actual finding.

**Attribution, by hash.** The Task 241 payload is `t/subagentstop-changeset-review-capture.t`
TC-H7's fixture. Reconstructed and hashed: 91 bytes, sha256
`a1b2371f…dce934` — byte-identical to the file that entry records, shell-metacharacter half and
` no cwf-review block here` tail included. A literal in a tracked test file, not something a
forger arranges.

**Mechanism.** `run_hook` took an optional `$cwd`; with none passed it inherited the harness's
cwd — inside this repo — so `find_git_root()` resolved the **real** scratch dir. With a live
`changeset-review-run` marker present (any in-flight MAP), `prove` captured test fixtures over
real reports. It also explains the detail that entry called decisive: the file appeared "before
any reviewer had finished" because it was never a reviewer's file.

**Still live, and worse than in 2024.** Task 243's f-phase incidentally fixed TC-H7 (it needed a
scratch tree to block), but TC-H1, TC-H3 and TC-H6 still ran with no cwd — and **TC-H1's fixture
is a valid `no findings` verdict**. Under monotonic capture a valid plant is not noise: the
genuine report is "not an upgrade" and is refused. So F1's scenario had a real, routine trigger —
`prove -r t/` — and no attacker required.

**Measured in this repo.** With a live marker, one `prove` run of that file made **three** capture
attempts against the real report paths (log lines naming the live task dir: 55 → 58). After the
fix: 55 → 55. All seven real reports for this task are intact at their original sizes; the 110
`capture refused` lines in the diagnostics log show monotonic capture had been absorbing this
contamination throughout the session.

**Fixed structurally**: `run_hook` now defaults `$cwd` to an isolated marker-less throwaway repo,
so no test can reach the real scratch dir by forgetting an argument. Per the project's own
bake-it-into-the-script rule, this is not a per-case correction.

**What this does to F1.** F1's mechanism claim stands; its threat framing does not. The residual
attacker needs code execution as the developer's own account — and anyone holding that has the
source tree, `.git` and its hooks, `~/.ssh` and every token on the box, against which forging a
verdict read only by the developer at that machine is a poor use of access. The realistic failure
this class actually produced was self-inflicted, three times, and is now closed.

**Lesson worth keeping**: an unattributed artefact was recorded as a security incident and carried
as High priority across two tasks, when one hash comparison identified it. Attribute before
hardening.

### Verification

`prove -r t/` — **85 files, 1326 tests, PASS** (TC-M5 adds 7). `cwf-manage validate` — **OK**, hook
hash refreshed in this commit, mode restored to the recorded `0500`.

F8's isolation fix is verified by the before/after contrast above rather than by a new test case:
the property is "no test writes outside its own scratch", which a test in the same file cannot
credibly assert about itself.

**What this review does not cover.** The ten agent definitions and the two SKILL files were read
as part of writing them and are not independently re-reviewed here; they carry no logic. The
deferral itself stands recorded below — a manual self-review closes the *coverage* gap, not the
*independence* gap.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`security-review-changeset --wf-step=implementation-exec` exited 2:

```
cap exceeded: 1331 production lines > 1000
```

Per `.cwf/docs/skills/security-review.md` § "Deferred code review (over-cap)" the five reviewers
ran on the doc-scoped changeset (2329 doc lines) and the code portion is deferred. **The code
portion is this task's substance** — the rewritten hook, `security-review-classify`,
`CWF::Common`, `plan-mechanical-check`'s run boundary, the ten agent definitions and the tests.
None of it was reviewed.

Recorded as an outstanding gap, not a pass, and appended to the existing High-priority BACKLOG
entry "Contract/skill prose is deferred by the review cap every round and has never been
reviewed" as its fourth breach. Two things that entry did not previously capture, both visible
here: the deferral is **terminal rather than postponed** — the contract says "deferred to a
smaller changeset", but no smaller changeset was ever going to follow inside this task — and
`security-review-changeset` has **no path-scoping flag**, so the remedy that entry prescribes
("run a scoped changeset of `.cwf/docs/` + `.claude/skills/` only") is not currently expressible
as a command. The only available lever is `--max-lines`, which reviews everything together and is
what the cap exists to prevent.

Three of the five reviewers worked around the split by reading the tree directly to test doc
claims — which is why their findings below do touch the code, and is also evidence that the
code/docs split does not match how a review actually proceeds.

**Owner decision outstanding**: re-run the MAP with the cap raised so the code is reviewed, or
accept the deferral. Not taken unilaterally — raising a cap to clear a warning is the reflex
`.cwf/docs/conventions/hash-updates.md` § "What NOT to build" tells us to override.

## Pass 2 Changeset Reviews

All five reviewers ran on the doc-scoped changeset and were reconciled from disk with
`security-review-classify --dir … --phase implementation-exec --expect security,best-practice,improvements,robustness,misalignment`.
No reviewer was `missing:`. The sections below are Pass 2; the round-one sections above are left
as their own record.

### Security Review (Pass 2)

**State**: findings

Report: `<scratch>/task-243/security-review-output-implementation-exec.out`

Three findings, all acted on. C-1 above records the D4 rationale correction. The two hardening
items that existed only as prose in an archived task doc now have a High-priority BACKLOG entry
(deny baseline + the five reviewer `Bash` grants) and a durable home in
`.cwf/docs/conventions/tmp-paths.md` (C-6). The
third — that TC-16's `implementation-guide/**` exclusion leaves the `cwf-review` fence unchecked
in the tree that lands in every future changeset — is accepted as an audit note: the reviewer
verified zero fences in the 2330 lines under review, and rewriting completed task records to
satisfy a present-day rule would falsify them. Worth revisiting if a task doc ever records a real
verdict block verbatim.

The reviewer also discharged a candidate finding in our favour: monotonic capture makes the
run-boundary sweep newly load-bearing, and it confirmed the delivered code states that explicitly
where the task docs only implied it.

### Best-Practice Review (Pass 2)

**State**: findings

Report: `<scratch>/task-243/best-practice-review-output-implementation-exec.out`

Seven divergences. Two now have BACKLOG entries (the deny baseline; per-agent `model:`, which was
due at S6 — the one commit that edited all ten definitions — and was missed a second time). Two
are accepted-and-recorded: the h/i/j placeholder rot, addressed by **not staging** those files;
and the settings-layer choice, which the probe round already retired along with the probe.

Two remain genuinely open and are **not** discharged by this phase: the spike's harness findings
(`stop_hook_active` semantics, re-emit replacement) were never promoted into tests before the
code depending on them landed, and the `fix-security` clamp defect was closed by restoring data
with no reproducing test. Both are recorded obligations with no owner, which is the pattern this
file's own carried-forward list names.

The reviewer independently reached D-4's cost model — that the plan REDUCE reads every report
either way, so an acknowledgement there is net negative — which is some corroboration for a
deviation taken on judgement.

### Improvements Review (Pass 2)

**State**: findings

Report: `<scratch>/task-243/improvements-review-output-implementation-exec.out`

Confirmed the reuse posture on disk: no new helper, the ten-copies-to-one contract dedup landed,
`t/` extended rather than shadowed. One code finding fixed (C-4, the second roster). The doc
duplication findings are real but concern round-one records, and are not being tidied — see "Not
applied, deliberately" above. The h/i/j staging point is acted on.

### Robustness Review (Pass 2)

**State**: findings

Report: `<scratch>/task-243/robustness-review-output-implementation-exec.out`

The sharpest finding of the round, and it was about this file: the Status block still asserted
the feature was not built while the section above it recorded S1–S6 landed. Fixed. Its
observation that "prose is a poor guard for a field the machine reads" is the general form and is
worth keeping.

Also fixed: C-2 (the forfeited acknowledgement), C-3 (the unread diagnostics log), and the
unexplained test-count movement. Its point that the run-boundary sweep is now the *sole* staleness
defence — because TC-4 deliberately abandoned last-stop-wins, so a re-launched reviewer can no
longer overwrite a stale-but-valid report — is correct and is why C-3 mattered enough to fix
rather than book. The `g-testing-exec.md` citation drift is real and is the first thing the
testing-exec phase must repair.

### Misalignment Review (Pass 2)

**State**: findings

Report: `<scratch>/task-243/misalignment-review-output-implementation-exec.out`

Four findings. The stale BACKLOG references to the retired hook are annotated (one of them
inverted, per "Also corrected" above); the missing *acknowledgement* glossary entry is added
(C-5); the three references to a removed `d-` section are gone with the Status rewrite. Bare
basenames in this file's Pass 2 prose: the reviewer is right that the convention has no
phase-scoped exemption, and the citations that name a file the reader must open are now
repo-relative.

## Status
**Status**: Finished
*(Pass 2. Alternative A is **built** — S1–S6 landed. The round-one text that stood here said the
opposite and was carried past the round-two rewrite; the robustness and misalignment reviewers
both caught it, and both were right that prose is a poor guard for a field the machine reads.
`d-implementation-plan.md`'s "Not in this round" list, cited by the old text, no longer exists —
that file was rewritten for round two and its Scope Completion now reads "All ten reviewers, per
O1 re-answered. Nothing staged.")*

**Next Action**: /cwf-testing-exec 243. Note that `g-testing-exec.md` is still entirely a
round-one document: its results table, validation criteria and Next Action all describe the
probe, and it carries **no** results for any Pass 2 code. It needs a Pass 2 section of its own,
and its dangling citations into the rewritten `e-testing-plan.md` need refreshing.

**Blockers**: None. Two things are **done but unproven**, and neither is a blocker:

- **S7, plan family** — the widened SubagentStop matcher lives in `.claude/settings.json`, which
  is session-cached, so no plan reviewer has been captured live. Needs a fresh session.
- **The deferred code review** — `security-review-changeset` exited 2 at 1331 production lines
  against a 1000 cap, so the five reviewers ran on the doc-scoped changeset and the hook,
  classifier, library and run-boundary changes went unreviewed. See
  `## Changeset Review — Code (Deferred)` below; this is recorded as an outstanding gap, not a
  pass.

**S7 is proven for the changeset family, and by accident.** Hook *registrations* are
session-cached but the hook *script* is read from disk at each execution, and the pre-existing
registration already matched the five changeset reviewers — so this phase's own review MAP ran
against the new code. All five reviewers returned one-line acknowledgements instead of full
reports, all five reports landed on disk, and `.cwf/changeset-review-capture.log` records the
other half:

```
capture refused: …/security-review-output-implementation-exec.out
  already holds 'findings', incoming 'error' is not an upgrade for security
```

That is TC-M1 — the round-one destructive residual — firing on a real MAP. Under last-stop-wins
the acknowledgement would have replaced an 8811-byte report with one line, and the parent would
then have classified `error` against a reviewer that had returned findings. The **net** saving is
not measured here and must not be claimed from this: it is one observation, and the re-emit turns
were not counted.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- A guard justified on a hypothetical (the stale run marker) fired on its first live run. The
  cost of writing it was minutes; the cost of omitting it was a silently corrupted report from
  the previous task.
- Building the loop guard on the `O_CREAT|O_EXCL` sentinel rather than `stop_hook_active` was
  the right call for a reason the result did not reveal: `stop_hook_active` turned out to work,
  so a guard built on it would have *appeared* correct while still being circular.
