# Arm agent-scope with a seeded permitted set - Testing Execution
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.2
- **Review Anchor**: 004ee3d0cfe94e63bf7901812eaedd9900e133f5
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Gate Results

```
prove -r t/     Files=90, Tests=1504, all successful
cwf-manage validate   OK
```

Both re-run after the changeset-review fixes recorded at the end of this file.

**Five cases were added in this phase**, not in `f-`: TC-D3, TC-E2, TC-E4's
write assertion, TC-I4/TC-I1, and TC-S1. `f-` was test-first for the code it
wrote; these are plan rows the implementation had satisfied without asserting.

## Results by Test Case

### The shared predicate (Step 2)

| Case | Result | Where |
|---|---|---|
| TC-P1 accepts 0700 dir / 0600 file | **PASS** | `t/common.t` |
| TC-P2 rejects **any** group or other bit | **PASS** | `t/common.t` — all six bits asserted individually |
| TC-P3 type and symlink | **PASS** | `t/common.t` |
| TC-P4 capture hook unchanged by the hoist | **PASS** | `t/pretooluse-payload-capture.t`, unmodified |

**Deviation**: the predicate and its tests live in `CWF::Common` /
`t/common.t`, not `CWF::ToolCheck` / `t/tool-check.t` as `d-` had it.
`CWF::ToolCheck`'s header declares it holds policy with **NO I/O**, which an
`lstat` falsifies; `CWF::Common` already holds `path_contained` and
`scratch_dir`. Raised by the `f-` misalignment reviewer.

**TC-P2 has changed meaning, and this is the phase's most important note.**
`e-` framed it as "the case the design's earlier draft would have let through".
It is now the case that proves why the predicate must **not** be applied to
`$HOME`: `HOME_MODE 0750` is the shipped default in `/etc/login.defs`, and
`/home/matt` is `0750` — verified directly. The predicate is still exactly this
strict, and it is still correct **for the paths the helper creates**. See TC-E4.

### The exit contract (Steps 3, 4)

| Case | Result | Where |
|---|---|---|
| TC-E0 clean host arms; 0600; `enforce`; repo-side path untouched | **PASS** | `t/tool-check-seed.t` TC-A1 + TC-E0 |
| TC-N1 notice says what changed, both scopes | **PASS** (amended — see below) | TC-E0 |
| TC-N2 notice not repeated on an armed host | **PASS** | TC-N2/TC-N3 |
| TC-N3 no consent gate | **PASS** | TC-N2/TC-N3, `exit_status` not `>> 8` |
| TC-E3 armed host exits `3`, notice on **stdout** | **PASS** | TC-A2 |
| TC-E4 every refusal condition | **PASS, with one row INVERTED** | TC-X1 |
| TC-E1a written set lints empty → `1`, file gone | **PASS** | TC-E1 |
| TC-E1b read-back will not parse | **NOT DIRECTLY TESTABLE** — see below | — |
| TC-E1c throwing `load()` → `1`, file gone | **PASS** | TC-E1 |
| TC-E2 unknown subcommand → `2`, usage, no write | **PASS** | TC-E2 (added this phase) |
| TC-A2 deleted permit stays deleted, exit `3` | **PASS** | TC-A2 |
| TC-X1 create-once is a filesystem property | **PARTIAL** — see the review response | TC-X2, TC-X2b |
| TC-X2 `cmd_seed` unaffected | **PASS** | TC-S1–S9 all green, unmodified |

**TC-E4's `HOME at 0755` row is inverted, deliberately.** `e-` specified exit
`4`; the implementation asserts exit **`0`**, and so do `0750` and every other
non-writable mode. This is not a test bent to fit code — it is the `f-` security
reviewer's finding, verified: the original reading would have refused to arm the
majority of Linux hosts, including this repository's own, while `install.bash`
logged one WARNING and reported success. `b-` AC11 says "not
group/other-**writable**", which is what the gate now asserts. `0770` and `0707`
assert `4`. The strict predicate is unchanged for the CWF-owned components and
the layer file, which `TC-X1` still covers.

Two rows were also **added** to TC-E4: `HOME` truly unset (the old row set
`HOME=''`, so the `!defined` branch was never exercised — `f-` robustness
finding 4), and a symlinked `~/.cwf`, which used to exit `1` and abort an
upgrade before the permission clamp.

**TC-E1b is recorded as not directly testable, not as a pass.** It requires the
file to be corrupted *between* the exclusive publish and the read-back — a race
the suite cannot inject without a hook that does not exist. What can be checked
is checked: the call site uses `read_settings($path, soft => 1)` by inspection,
and TC-E1c exercises the identical failure branch **including the unlink**,
which is the consequence TC-E1b exists to protect. The soft-mode requirement is
therefore asserted structurally rather than behaviourally, and that is a weaker
guarantee than the plan asked for.

**A foreign-uid `HOME` remains unarrangeable** by an unprivileged suite, as `e-`
predicted. It is **absent from the table, i.e. a skip**, and is not tallied as a
pass.

### Drift (Step 5)

| Case | Result |
|---|---|
| TC-D0 matching set reports zero on all four counts | **PASS** |
| TC-D1 each axis counted separately | **PASS** |
| TC-D2 no identifier or rule-text leakage | **PASS** — asserts the operator id and both rule strings appear nowhere |
| TC-D3 unparseable armed file → `3`, not `1` | **PASS** (added this phase) |

TC-D0 is the case that catches comparing against `load()`'s **wrapped** pattern,
which `d-` flagged would report every id as differing. It reports zero.

### The hook (Step 6)

| Case | Result |
|---|---|
| TC-H1 non-ASCII round-trip | **PASS** — TC-U8, against a real U+2014 |
| TC-H2 disarm clause only where it should be | **PASS, amended** — TC-U9 |
| TC-H3 an unsafe trusted layer is not compiled | **NOT IMPLEMENTED — reversed** |
| TC-H4 no deny reason gains anything | **PASS** |

**TC-H2's content changed.** `e-` said the clause names `activation: "off"`.
It now leads with `observe` and lists the **project-local** scope first, because
`.cwf/docs/tool-check-rules.md` prescribes observe-before-off and names the
user-global layer as "a deliberate choice rather than the default remedy for a
refusal met in one repo". The first version offered only `off` and named the
host-wide scope first — walking the reader past both. `f-` misalignment
finding 4.

**TC-H3 is NOT IMPLEMENTED, and the feature it tested was removed.** This is the
one plan row this task does not deliver. The hardening it covers had its safety
direction backwards: for `agent-scope` the user-global layer is the *only*
layer, so dropping it empties the allowlist, which the lockout guard turns into
**abstain** — fail-open. A single mode drift would have removed the bound
entirely and silently. `AgentScope.pm:563-576` already refuses exactly this
shape for the checked-in clamp. `t/pretooluse-bash-tool-check.t` TC-U10 now
asserts the **reversal**, so a re-introduction argues with a test rather than
with a comment. Recorded in BACKLOG with what a correct version needs.

**TC-H4 verified by diff, not by assertion**: `AgentScope.pm` against the
`f-` anchor is `15 insertions(+), 0 deletions(-)`. Zero removed lines means the
four `*_REASON` constants are byte-identical. The only change is the new
`mdr-frontmatter` permit.

### The installer (Step 7)

| Case | Result |
|---|---|
| TC-I0 ordinary first install arms and completes | **PASS** — TC-I3's first half |
| TC-I3 install **completes** on seeder exit `3` | **PASS** |
| TC-I4 install completes loudly on exit `4`, singly prefixed | **PASS** (added this phase) |
| TC-I1 install **stops** on exit `1`, before the version write | **PASS** (added this phase) |

TC-I3 is the case `e-` called the single most important in the plan. It runs a
real install then a real re-install through `post_install` — not through the
helper alone, because it is the *shell* that gets this wrong under
`set -euo pipefail`.

TC-I4 revealed one thing worth stating: the assertion "not double-prefixed" as
first written matched an unrelated bare `log ""` line elsewhere in the install
output. The warning itself was always correct. The assertion is now scoped to
the warning line.

### Clean-host acceptance (AC1)

| Case | Result |
|---|---|
| TC-S1 a clean host ends up enforcing via the install path alone | **PASS** (added this phase) |

Runs a real install into a fresh `HOME`, then `pretooluse-bash-tool-check
--check` against the installed tree, and asserts `activation: enforce`,
`inert: no`, and a non-empty effective rule set — scoped to the `[agent-scope]`
block, since `bash-rules` legitimately reports zero rules on a fresh install.
**No hand-typed seed command anywhere in the path.** This is AC1 discharged.

### Live acceptance (AC9, FR8) — TC-L1 to TC-L5

**All five: NOT OBSERVED.** Recorded as such, not argued into passes.

Activation is read once at session start, so a plugin armed mid-session is
believed-on and absent. These need a fresh, owner-run session against an armed
host. This session did not arm the real host — deliberately: `~/.cwf/tool-check/`
still contains only the pre-existing `bash` layer, verified after every test run,
because arming is create-once and a test-driven write would consume it.

TC-L5 in particular is worth carrying forward: it exercises the disarm route,
which `e-` calls "the one thing standing between a bad permit and every reviewer
on the host refusing checks". `f-` finding 2 was a live instance of exactly that
route being silently voided, found by review rather than by test.

### Non-Functional

- **Performance (NFR1)** — **PASS by inspection**, as `e-` directs.
  `read_layer_file` ends the task with the *same* `-e`/`-f`/`-l` stats it began
  with (the ownership predicate was reversed out) plus `->utf8` on an existing
  decode, which changes no syscall count. Everything else is offline tooling or
  `--check`.
- **Security (NFR4)** — **PASS**: TC-E4 (nothing unsafe written, asserted by the
  absence of the file and not only by the status), TC-X1 (`link` EEXIST,
  symlinked target refused and the sentinel intact), TC-D2 (nothing
  operator-authored echoed), TC-H4 (no deny reason grew). Two gaps, both named
  above rather than folded in: **TC-H3** (the feature was reversed) and
  **TC-X1's in-helper EEXIST branch** (unreachable from the suite; the platform
  property it depends on is asserted directly by TC-X2b).
- **Usability (NFR2)** — **PASS**: TC-N1/N2/N3, TC-E3, TC-I4, TC-D3. The
  wording itself is an owner judgement, unchanged from `c-`'s Validation.
- **Reliability (NFR5)** — **PASS**: TC-E1a/c reach the unlink; TC-I3 is
  convergent on re-run; `t/agent-scope-lint.t`'s four lockout assertions green,
  unmodified.

## Test Coverage

- 90 test files, 1503 assertions, all green.
- Every status in the four-value exit contract has at least one passing case:
  `0` (TC-E0, TC-S1), `3` (TC-A2, TC-D3), `4` (TC-X1, eleven rows), `1`
  (TC-E1), plus the pre-existing `2` (TC-E2).
- Every verification failure path that *can* be reached asserts the file is
  gone. TC-E1b's path cannot be reached from the suite; stated above.

## Blockers Encountered

None. Two things could not be executed and are recorded as such rather than
worked around: TC-L1–L5 (need a fresh owner-run session) and TC-E1b (needs an
injectable race). A foreign-uid `HOME` is skipped, per `e-`'s own instruction
that a skip is never a pass.

## Changeset Review

**Reviewers launched**: (recorded below by `cwf-record-reviewers`)

Both reviewers returned `findings`. **changeset-context**: present.

### Security Review
**State**: findings
Report: `<scratch>/task-256/security-review-output-testing-exec.out`

### Best-Practice Review
**State**: findings
Report: `<scratch>/task-256/best-practice-review-output-testing-exec.out`

### Response — what changed

Nine findings between them, and they converge: **for a phase whose product is
the assertions, the relevant defect class is a gap between what the suite
asserts and what this file records it as asserting.** Four of the nine were
exactly that, and one of those was recorded here as a pass.

**Acted on:**

1. **TC-X2 was named for a mechanism it never reached, and NFR4 counted it.**
   A symlink at the target fails `owned_and_private` on the `-e || -l` branch, so
   control returns `EXIT_REFUSED` before `ensure_parent`, `atomic_write` or
   `link()`. The `link()` EEXIST branch — the one the whole `exclusive => 1`
   design exists for — had **no test**, and this file listed it as passing.
   Renamed to what it actually asserts, and **TC-X2b added**: a direct assertion
   that `link()` fails `EEXIST` onto an existing regular file *and* onto a
   planted symlink. That is the platform property `d-` required be "asserted
   rather than assumed", and it had not been. The in-helper race branch remains
   unreachable from the suite and is now recorded as such rather than implied.
2. **The DD6 round trip was asserted on each half separately, never end to
   end.** TC-U8 pins the hook's decode against a fixture the *test* wrote;
   `t/tool-check-seed.t`'s helpers were made self-consistent on both sides. A
   systematic double-encode would have passed every one of them. TC-S1 is the
   only path where the real seeder writes and the real hook reads, so it now
   decodes `--check`'s `[agent-scope]` block as UTF-8 and asserts a shipped
   U+2014 survives. **This is the assertion that would have failed before DD6
   and passes after** — the one that was missing.
3. **TC-U10 asserted output length where the same file asserts the decision.**
   `length $out` is true for an allow payload, an error payload or a diagnostic,
   so the subtest that exists to make a re-introduction "argue with a test"
   would have stayed green against a predicate that merely changed what was
   emitted. Both assertions now match `"permissionDecision":"deny"`, as every
   neighbouring deny assertion in that file does.
4. **`SUDO_USER` alone left an install unarmed while it still signed off
   "installed successfully".** The refusal is correct and stays — `sudo` with
   `env_reset` gives `HOME=/root`, which would arm the wrong home. What was
   wrong is that a mid-stream WARNING scrolls away and the *last* line the
   operator reads was unqualified success. `post_install` now sets a flag and
   the closing summary states `agent-scope: NOT armed on this host` with the
   diagnostic. TC-I4 asserts the closing summary, not only the warning.
5. **TC-X1's redirect-and-chdir block was not exception-safe.** Four `or die`
   calls sat *between* dup'ing STDOUT/STDERR to `/dev/null` and restoring them,
   with `cwd` inside a `CLEANUP` tempdir — so any die there, including one in a
   caller's setup closure, would have discarded the rest of the TAP stream with
   no diagnostic. Replaced by `run_isolated`, which forks and redirects the
   **child's** handles: the unwind problem is removed rather than guarded. It
   also folds in finding 3 below.
6. **Two new shell-string `system()` calls** (`t/tool-check-seed.t`), where the
   same changeset already contained the list-form idiom forty lines away. Both
   now use `run_isolated`'s list form under a scoped environment. The
   interpolands were `$TMPDIR`- and checkout-derived and single-quoted with no
   escaping, so one apostrophe in either would have handed the remainder to the
   shell.
7. **The Review Anchor on this file was hand-written as an abbreviated 7-hex
   sha**, so `TaskState::anchor_get` returned `undef` and the reviewers were told
   `no-recorded-anchor`. Fixed to the full 40 hex. The fail-safe direction held —
   the window fell back to the task baseline and over-supplied, so nothing was
   hidden — but the *disclosure* was wrong, and disclosure is the control. The
   underlying helper defect (the `anchor-malformed` token is unreachable, because
   `$ANCHOR_KEY_RE` already embeds `[0-9a-f]{40}`) is recorded in BACKLOG.
8. **The backlog residual changed scale in this task and the entry did not say
   so.** Before it, `agent-scope` was inert on essentially every host; after it,
   every installed host carries an always-read layer file checked once at write
   time. That is the difference between a rare exposure and a universal one, and
   it is why the entry is High. Added.
9. **Minor**: `t/common.t` now `use`s `File::Temp` at the top like every other
   file in `t/` rather than `require`-ing it per subtest; the stray blank line in
   `t/tool-check.t` is removed, which leaves that file **byte-identical to the
   task baseline** and out of the changeset entirely.

**Recorded, not fixed:**

- **`plan tests => N` on the three `t/install-bash-reinstall.t` subtests.** The
  reviewer names the carve-out itself — a count is skipped where it is not a
  meaningful assertion — and TC-I4/TC-I1 has two independent blocks with
  `die`-able setup, which is where that carve-out most clearly applies. The
  surrounding file declares no counts either.
- **The `permissions.deny` question** was raised and then withdrawn by the
  best-practice reviewer itself as closed by `c-` DD8. Noted here so the next
  reader does not reopen it a third time.

## Validation Criteria
- [x] `prove -r t/` green, including every TC not marked live or skipped
- [x] Every exit status in the contract has at least one passing case
- [x] Every *reachable* verification failure path asserts no file is left behind
- [x] TC-I3 passes: an already-armed host's upgrade completes
- [x] TC-D0 passes: a matching set reports zero drift
- [x] TC-S1 passes: a clean host reports non-inert and enforcing through `--check`
- [x] TC-N1–N3 pass — with TC-N1's content amended to lead with `observe` and
      list the project-local scope first
- [x] TC-L1–L5 recorded **NOT OBSERVED** with the reason, never argued into a pass
- [x] Skipped rows named as skips, not counted as passes
- [x] `cwf-manage validate` clean

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Recorded per case above.

**Superseded after the fact — AC3 and part of FR8 were observed during `j-`.** The
owner armed the real host at `activation: observe` by hand and restarted the
session, which is the one thing this phase could not do for itself. Two rows
change:

- **FR8's detection half: OBSERVED, and it works.** `is_subagent_call` fires on
  real bounded-reviewer traffic; the layer is found, decoded, compiled and
  consulted. This is what Task 253's TC-V1 never saw. TC-L1–L5 remain NOT
  OBSERVED as written, because they need `enforce` and this run was `observe`.
- **AC3: RUN, AND FAILED.** One reviewer run produced **13 would-be-denial
  records**, all `layer: "plugin"` — the allow-on-match default deny. At `enforce`
  that is 13 refused checks in one review. How many are *wrong* is unknown: some
  are deliberate exclusions (the reviewer cited `git diff`, excluded under
  AC5/FR4), and the observe record carries no command text by design.

**Addendum (Task 257): "how many are wrong is unknown" was answered, and the row
above is left standing wrong on purpose.** The clause about the observe record is
true — it carries no command text. The inference drawn from it, that the count could
therefore not be resolved, is not. The reviewer's own transcript holds the commands
under `input.command` — reachable **only through a projection of that one field, and
never by reading a transcript into an agent's context**, since read whole it carries
full tool *outputs* too, a strictly broader payload than the observe record
deliberately withholds. Task 257 classified all fourteen through the plugin's
`load()`/`verdict()`: **14 calls, 0 allowed, 14 denied — 12 refused at the
shell-composition pre-filter before any permit was consulted, and exactly one a
demonstrated allowlist-width miss.** The observe sink recorded 13 for those 14
calls; the missing record is unexplained and separately backlogged. Scripts and
full classification: Task 257's `evidence/`. Full account: `j-retrospective.md`
§ Addendum (Task 257).

The verdicts recorded above stand as written for this phase; `h-` § Outstanding
Gate and `j-` carry the live result and what follows from it.

## Lessons Learned
- **This phase was right to record `NOT OBSERVED` five times rather than argue.**
  That is the only reason there was something left to run, and running it changed
  the task's outcome. A phase that had talked itself into a pass would have
  shipped a set nobody had watched fail.
- **But recording it unmet and advancing anyway is how "verify last" becomes
  "verify never".** Five unmet rows did not block the move to `h-`, so `h-` was
  written against an assumption the eventual observation falsified. The
  recommendation in `j-` is that an unmet verification criterion should block phase
  advance.
- **The suite was green at every point at which the implementation was wrong.**
  1504 assertions, zero of the six substantive defects. All six came from
  reviewers.
