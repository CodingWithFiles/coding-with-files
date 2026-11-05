# Capture reviewer reports, not acknowledgements - Implementation Execution
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially — **Pass 1: Steps 0/1a. Pass 2: Branch C Steps 0a–5**
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

**Pass 1** built the Branch-A probe apparatus and banked the red run. Its steps were
superseded when the probe fired and killed Branch A; they are left below as the audit
trail the re-execution guidance requires.

**Pass 2** executes Branch C's Steps 0a–5 against the rewritten plan. See
"## Pass 2 Results", which is the live record; everything above it is Pass 1.

## Step Results

### Step 0: Red run and baseline, against the unmodified hook

- **Planned**: a failing case asserting the report's bytes at the artefact path, failing on
  today's code for the **right reason** (the acknowledgement captured, not a harness error);
  the red output recorded verbatim; the AC4 pre-change baseline measured in the same
  pre-change state; the hook not touched.

- **Actual**: done, in that order, and the hook is untouched (`git diff` over
  `.cwf/scripts/hooks/subagentstop-changeset-review-capture` is empty).

  **The red case** is `TC-SELECT-1` in `t/subagentstop-changeset-review-capture.t`, built on
  the existing helpers (`scratch_tree`, `run_hook`, `payload`, `slurp`) with no new
  scaffolding. It names the report-bearing key through a file-local
  `$REPORT_KEY = 'PROBE_PENDING_report_key'` placeholder, exactly as § Ordering requires,
  and carries the comment that the red run **must be re-taken against the real key set**
  once Step 1 closes.

  It is named `TC-SELECT-1`, not `TC-1`: the file already has a `TC-1` (the Task 239
  async-capture case) and `e-testing-plan.md`'s numbering is a separate namespace. This is
  the Task 239 `TC-17` collision lesson applied rather than re-learned.

  **The red output, verbatim**:

  ```
  #   Failed test 'TC-SELECT-1: the acknowledgement was NOT captured'
  #   at t/subagentstop-changeset-review-capture.t line 1118.
  #          got: 'Report written to security-review-output-implementation-exec.out'
  #     expected: anything else

  #   Failed test 'TC-SELECT-1: the REPORT bytes are at the artefact path'
  #   at t/subagentstop-changeset-review-capture.t line 1119.
  #          got: 'Report written to security-review-output-implementation-exec.out'
  #     expected: 'Security review prose, the real report.
  #
  # ```cwf-review
  # state: no findings
  # ```
  # '
  # Looks like you failed 2 tests of 148.
  ```

  **Red for the right reason, and the test asserts that itself.** The case carries a third
  assertion — `ok(defined $got, 'something was captured (hook did not error out)')` — which
  **passes**. So the two failures are the acknowledgement being captured, not the hook
  erroring and writing nothing. Without that assertion a hook that died would produce the
  same two failures and read as the same defect.

  **AC4 baseline (pre-change, measured).** The parent sees exactly one of the hook's two
  block `reason` literals per stop, so the byte baseline is their encoded lengths. Measured
  with a throwaway script in the task scratch leaf against the hook's own literals
  (`subagentstop-changeset-review-capture:179-183` and `:198-204`), with the longest target
  path this repo can produce (114 chars — real scratch leaf, longest reviewer name
  `best-practice`, longest phase `implementation-exec`):

  | parent-visible text | chars | bytes |
  |---|---|---|
  | `$REEMIT_REASON` (verdict absent → Task 162 re-emit) | 277 | **279** |
  | `ack_reason($target)` (verdict present → Task 243 ack) | 380 | **380** |

  Both are ≤ 512 bytes with margin, and neither literal is on the Branch A diff, so AC4's
  byte half is discharged by an empty diff on the reason path rather than by re-measurement.

  The **turns** half is not measured here and deliberately so: the plan routes it to AC5's
  live round rather than a second live comparison. What is recorded as the pre-change
  reference point is this task's own three plan-review rounds — 15 reviewer launches, of
  which **7** ended with an acknowledgement captured (`b-requirements-plan.md`
  § "Measured instances"). Post-fix, a first stop that classifies non-`error` takes
  `ack_reason` instead of the re-emit block, so turns may *fall*.

- **Deviations**: none.

### Step 1a: The D0 probe — apparatus built (technique decided)

- **Planned**: the owner picks the technique from four options; the sink is reconciled
  against the two precedents explicitly; the raw dump is `0600` and deleted once the
  structural record is in `c-design-plan.md`; all six probe questions answered; the
  structural record written into `c-design-plan.md` via `/cwf-design-plan`.

- **Actual — the decision.** The owner chose **option 1, the SubagentStop sibling of
  `.cwf/scripts/hooks/pretooluse-payload-capture`**. Options 2–4 are therefore moot and are
  recorded as not taken; in particular option 4 (instrumenting the registered hook) is not
  taken, so the `validate`-green-before / byte-exact-restore / `validate`-green-after
  bracket, the "no real review round closed inside the window" rule, and
  `e-testing-plan.md` § Test Environment's corresponding clause are all **unreachable** in
  this execution. `cwf-manage validate` was green throughout and no shipped control was
  modified.

  This choice costs more than the option it replaced: it adds a hook file, a registration,
  a config knob, a manifest entry and three edits to a hash-tracked helper, where option 4
  would have added nothing permanent. That was bought deliberately, to keep `validate`
  green and leave a shipped integrity control alone.

- **Actual — what was built.**
  1. `.cwf/scripts/hooks/subagentstop-payload-capture` (new, `0500`) — opt-in,
     observe-only, fail-open, silent on every path, registered by the
     `cwf-hook-event: SubagentStop` directive. Structure cloned from the Task 241 sibling:
     knob-gated default-false, per-record character cap applied **before** encoding, an
     `owned_and_private` sink gate, `append_diagnostic` single-line atomic appends, a size
     ceiling and the stale-sentinel reset.
  2. `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — three edits: the
     compile-time literal `$STOP_CAPTURE_HOOK_PATH`, the new knob in
     `validate_tool_check_block_or_die`'s allowlist, and the gate entry in the
     `partition_manifest` map.
  3. `implementation-guide/cwf-project.json` — a `tool-check` block carrying the knob.
     (It armed the knob `true` in this first revision; round 2 committed it `false`. The
     bullets below describe that first revision — read them with round 2 beside them.)
  4. `.cwf/security/script-hashes.json` — a new entry for the hook, and the merge helper's
     digest refreshed.

- **Actual — the sink, reconciled rather than picked.** The sibling's sink wins: the
  `$TMPDIR`-derived tool-check state dir, which `tmp-paths.md` already records as a **named
  exception** to the nesting rule. The sibling's header rejects the per-task scratch leaf
  for a raw payload dump because it is "exactly where reviewer agents are pointed", and
  that reasoning is **stronger** here, not weaker: this dump *is* reviewer report text, so
  a reviewer grepping its own scratch leaf would read a sibling reviewer's report and the
  round would stop being five independent opinions. The prior round's finding — that the
  probe path had no stated derivation — is answered by the derivation being the sibling's,
  cited, not by substituting `scratch_dir`.

- **Actual — two departures from the sibling, both deliberate and both in the header.**
  - **No matcher.** A SubagentStop matcher matches `agent_type`, and probe question 5 asks
    whether the key set differs between the three stop shapes — a narrowed matcher would
    answer that question by assuming it. The sibling's matcher-less warning does not
    transfer: there, matcher-less meant dumping file contents and patch bodies; here it is
    subagent text already destined for this session.
  - **Its own knob** (`tool-check.subagentstop-payload-capture`), not a reuse of
    `tool-check.payload-capture`. Per `dead-code-audit.md` § Plan-time heuristics
    ("Parallel implementation"), a second payload recorder owes a statement of whether it
    replaces or duplicates the first: it **duplicates the structure for a different event**
    and does not replace it, because `read_hook_directives` takes a single
    `cwf-hook-event` per file, and because the hazards differ — credentials in Bash
    commands there, reviewer report text and session paths here. The knob sits beside its
    sibling under `tool-check` rather than in a new top-level block; the block name is a
    mild inherited misnomer, and a parallel block for one boolean is the larger cost.
  - Cap raised 8× to 65536 characters, stated in the header: reviewer reports run 7–12k
    characters and the question is whether a key holds the **whole** report, so the
    sibling's 8192 cap would have answered "no key holds it" by artefact.
  - An explicit `chmod 0600` on the sink, because Step 1 requires the raw dump at `0600`
    and the sibling relies on the 0700 dir alone.

- **Actual — integrity.** `hash-updates.md` § "Pre-refresh verification" was run before
  the refresh, not after: `git log` over
  `.cwf/scripts/command-helpers/cwf-claude-settings-merge` from the last hash-set commit
  (`6316b17d`, Task 277) to HEAD returns **no intervening commits**, so the only bytes
  being recorded are this phase's own 12-insertion / 4-deletion diff. Digests then computed
  with `sha256sum` and the entries hand-edited in the same commit (§ "How (mechanical, in
  order)"). `.cwf/scripts/cwf-manage validate` → **OK**. No bulk-recompute tooling was used
  or written.

- **Deviations**: the plan's Step 1 is one step; it is split here into 1a (build) and 1b
  (fire), because 1b cannot run in this session. See "Blockers Encountered".

### Step 1a, round 2 — fixes applied from the changeset review

All five lenses returned `findings`, with unusually high convergence. Eight changes were
made in response; the first is a defect against this task's own requirements and the second
would have silently defeated the probe.

1. **The `$TMPDIR` read is gone — it breached FR8** (security 1, misalignment 1,
   improvements 1, best-practice 3). The first revision cloned the sibling's `state_dir`,
   which derives its base from `$TMPDIR` with an is-absolute check and no canonicalisation.
   `b-requirements-plan.md` FR8 says the scratch base stays EUID-derived and "no `$TMPDIR`
   or other environment value may steer it", with acceptance "*no new environment read
   appears in the changeset*" — and one did. The header's defence was also wrong on the
   record: [tmp-paths](/home/matt/repo/coding-with-files/.cwf/docs/conventions/tmp-paths.md)
   grants the tool-check dir an exception to the **nesting** and **dashify** rules, not to
   the `$TMPDIR` prohibition, and names one hook where three now write there.

   The sink is now `CWF::Common::scratch_parent()` at the **parent** level, beside the run
   marker and never in a `task-<num>` leaf. That keeps the sibling's actual objection
   intact — the leaf is where reviewer agents are pointed — while satisfying FR8, and it
   deletes the third copy of `state_dir` rather than extending a drift test to cover it.
   One change closes four findings.

2. **The probe's primary deliverable is now emitted uncapped** (robustness 1). `JSON::PP`
   with `canonical` serialises keys **alphabetically**, and the first revision truncated the
   whole encoded blob as a unit — so an oversized value amputates the alphabetically-*last*
   keys, names and all. Every candidate key that could carry a handed-back report (`output`,
   `result`, `subagent_*`, `tool_*`) sorts *after* `last_assistant_message`, the one key
   certain to be large. A cut key would have been indistinguishable from a key this build
   does not supply — precisely the "answers *no key holds it* by artefact" failure the
   raised cap was supposed to prevent. Each record now carries a separate, never-truncated
   `keys` field: every top-level key with its type, and for a scalar its length.
   `TC-SPC-3` is the case, and it asserts truncation *and* full key enumeration together.

3. **The cap was sized off the wrong figure** (robustness 2). 65536 characters came from
   the review skill's "reports run 7–12k"; `b-requirements-plan.md` NFR1 says **40–60k** and
   warns that too small a bound "loses precisely the largest, most finding-dense reports".
   Raised to 262144, which clears two 60k reports in one payload — the outcome that would
   make the fix small and local, and therefore the one the probe most wants to see.

4. **A reviewer-roster matcher replaces matcher-less registration** (best-practice 1,
   security 2). The stated defence — that narrowing would beg probe question 5 — does not
   survive reading the question: all three stop shapes it names are *reviewer* stops.
   Narrowing to one reviewer would assume the answer; narrowing to the roster does not, and
   it removes every non-reviewer subagent from the blast radius.

5. **The knob is committed `false`** (security 2, best-practice 2, robustness 5,
   misalignment 6). Committing `true` would have shipped a live recorder of full reviewer
   report text to every branch inheriting the commit, controlled only by a prose bullet in a
   `Blocked` wf file. Arming is now an explicit owner step in the unblock sequence below.

6. **Fail-open is no longer fail-silent** (best-practice 5). The artefact is an evidence
   gate: FR1/AC1 turn on "this build supplies no such key", and an unrecorded failure
   renders that as a true measurement. A failure *after* the sink is known now writes a
   `capture-error` record **into the sink** — the same channel `capture-cap-reached` uses,
   so nothing reaches stdout or stderr and the silence invariant holds. `TC-SPC-5` pins it.

7. **The false `chmod` rationale is gone** (robustness 6, best-practice 6). Both lenses
   checked and both were right: `append_diagnostic` sysopens with an explicit `0600`, a
   umask can only clear bits, and `owned_and_private($sink, 0)` already refuses any group or
   other bit — so the `0644` the comment feared is unreachable. The `chmod` is removed and
   the reasoning is stated where the reader will need it. `TC-SPC-2` asserts `0600` anyway,
   which is the right place for the claim.

8. **Tests, where two homes already existed** (improvements 3, best-practice 4,
   robustness 3, misalignment 5). `t/tool-check-registration.t` gains the new hook in its
   `%scripts` map and a subtest whose load-bearing case is that the *sibling's* knob does
   **not** arm this one. `t/subagentstop-payload-capture.t` is new — 29 assertions covering
   default-off in both shapes, one-record-per-stop, `0600`, nothing inside the repo tree,
   the key-shape enumeration under truncation, type reporting without coercion, and the
   `capture-error` path.

   One test found a real bug while being written: `key_shapes` tested `ref` before
   `JSON::PP::is_bool`, and a `JSON::PP::Boolean` **is** a blessed ref, so booleans were
   reported as `json::pp::boolean` and the fact that the build supplies a boolean there was
   buried. Ordering corrected.

**Also applied**: `$REPORT_KEY` is `my`, not `our` (best-practice 7); `TC-SELECT-1`'s two
failing assertions are wrapped in `local $TODO` (robustness 4, best-practice 8) so the suite
stays a usable gate across the session boundary while the case keeps running and reports
loudly if it ever unexpectedly passes. The red evidence was already banked verbatim above,
so nothing is lost.

**Documentation** (misalignment 3 and 4, security 4): `.cwf/docs/tool-check-rules.md` — the
hash-registered operator home for `tool-check.*` knobs — gains a sibling section carrying
the hazard, the three deliberate differences from the PreToolUse recorder, the reason the
`keys` field exists, and the arm/capture/disarm procedure.
`.cwf/docs/workflow/stop-hooks-framework.md` no longer says CWF ships one SubagentStop hook.

**Integrity after round 2**: pre-refresh `git log` verification run per file (no intervening
commits since `6316b17d` for either), digests recomputed with `sha256sum` and hand-edited in
the same commit, `validate` → OK. `prove -r t/` → **Files=115, Tests=2315, PASS**.

**Not applied, with reasons.** Extracting the ~90-line capture body into a shared
`CWF::ToolCheck::capture_payload` (improvements 2, robustness's companion note) is declined
here: it is the *second* copy, so the project's Rule of Three does not compel it, and the
two hooks' bodies have now genuinely diverged (different sink derivation, an extra uncapped
field, an inner error-recording eval). Extracting a body that is no longer the same body
would be abstraction ahead of the duplication. Both lenses stated this counterweight
themselves. If a third recorder appears, that is the trigger.

### Steps 1b, 2, 3, 4, 5 — not executed

All five depend on probe output that does not exist yet:
- **1b** — firing the probe and answering the six questions.
- **2** — every Branch A test case is keyed on a candidate key name (the one exception,
  the "run unchanged" regression bullet, is verified below).
- **3** — the precedence constant *is* the key list.
- **4** — the doc edits state which field the hook reads.
- **5** — validates 2–4.

**The regression bullet, which the plan says is genuinely probe-free, was run**:
`prove -r t/` → Files=114, Tests=2285, with **only** `TC-SELECT-1`'s two intended red
assertions failing. The monotonic non-upgrade refusal, the `foreign-run` straggler refusal
and the `missing:` behaviour are all green, unchanged, and untouched by this phase.

## Pass 2 Results — Branch C, Steps 0a–5

### Steps 0a / 0b: the probe — FIRED, and disposed of in this pass

The probe was armed and fired between passes. Its record is `c-design-plan.md`
§ MEASURED and it is what killed Branch A: five SubagentStop records, fifteen top-level
keys, **exactly one** carrying free text, and in five of five it held the acknowledgement
(358, 17, 17, 17, 330 bytes). No key holds the report under any name.

**Observations 0–2, answered — and NOT from the armed probe.** They were taken from this
task's own five subagent transcripts at `<session>/subagents/agent-<id>.jsonl`: the tool is
`SubagentHandback`, called exactly once per reviewer, and its `tool_input` has one key,
`message`, carrying 6928 / 8536 / 8713 bytes of report. That route sidesteps the cap
problem Step 0b warns about entirely — nothing was truncated by our own instrument because
our own instrument was not in the path.

**`agent_id` on a `SubagentHandback` payload remains an INFERENCE.** Task 241 measured it
on `Bash` calls. Step 0a's remedy — re-arm `pretooluse-payload-capture` with a
`SubagentHandback` matcher, end the session, take a round — was **not executed**, and the
deviation is deliberate:

- The new hook's own first live round **is** the confirming measurement, and a strictly
  better one. If `agent_id` is present, reports are written; if it is absent, the hook
  abstains and writes `handback-no-agent-id` to `.cwf/changeset-review-capture.log` by
  name. Same information, one fewer instrument, one fewer session boundary, and no second
  plaintext dump of five full reviewer reports on the host.
- The runtime assertion NFR3 asks for is in the code either way
  (`pretooluse-changeset-review-capture`, the `handback-no-agent-id` guard), so the probe
  would have confirmed something already pinned.
- **The risk this accepts, stated**: if the inference is wrong, TC-L1 fails rather than
  Step 0b failing, i.e. one round later. The failure is loud and named, so the cost is a
  round, not a silent capture.

**Probe residue — disposed of in this pass, as Step 0b requires:**
- The dump at `<scratch-parent>/subagentstop-payload-capture.jsonl` (58,491 bytes, holding
  a live round's five full reviewer reports) was **deleted**.
- `tool-check.subagentstop-payload-capture` was **reverted to `false`** in
  `implementation-guide/cwf-project.json`. The knob is the control: false means the hook
  writes nothing.
- **`.claude/settings.json` could NOT be reverted** — the sandbox lists it under
  `write.denyWithinAllow`, so `git checkout` fails with `Device or resource busy`. The
  stale `subagentstop-payload-capture` SubagentStop registration and its allowlist entry
  therefore persist in the working file. **Behaviourally inert** (knob false), but it means
  flipping that knob later re-arms a recorder without a merge, so it is an **owner action**,
  listed in "Owner actions owed" below.

### Step 0c: observation 4 — NOT taken, and the reason is the same one that made it optional

Whether a PreToolUse hook can rewrite `tool_input` before the tool runs was not measured.
It decides only AC4's **byte** clause, and `e-testing-plan.md` TC-L3 already disposes of
that: with no rewrite, the turn clause is met and the byte clause is **not applicable**
rather than red, because nothing changed. `c-` Constraints names the reduction as an owner
decision, not a criterion this phase can satisfy. Taking the measurement would have cost a
throwaway hook on the permission channel and a session boundary to close a question that
changes nothing in this changeset. **Left open and recorded, not answered.**

### Step 1: the red run — recorded verbatim

`t/pretooluse-changeset-review-capture.t` written first, against a tree with no hook:

```
Failed test 'TC-HB-14: the failure is announced, not swallowed'
                  'sh: 1: /home/matt/repo/coding-with-files/t/../.cwf/scripts/hooks/pretooluse-changeset-review-capture: not found
'
    doesn't match '(?^:capture failed)'
# Looks like you failed 43 tests of 73.
t/pretooluse-changeset-review-capture.t ..
Dubious, test returned 43 (wstat 11008, 0x2b00)
Failed 43/73 subtests
```

**This is an absent-file red and is recorded as one**, per `e-testing-plan.md` § "AC2's red
is an absent-file red". It demonstrates that nothing handles a `SubagentHandback` payload
today; it demonstrates nothing about the defect itself. AC2 carries no re-expression
licence, so the substitution is recorded against AC2 rather than left implicit.

**AC4 baseline**: the measured **~47 KB/round** figure is cited, not re-taken. Nothing in
Branch C moves parent-visible bytes unless observation 4 returns positive, and it was not
taken.

### Step 2: `CWF::ReviewCapture` extracted

`capture_report`, `diag`, `warn_nonwrite`, `belongs_to_run` and `read_existing` moved to
`.cwf/lib/CWF/ReviewCapture.pm`. `ack_reason` stayed in the stop hook — one caller, `:438`,
in its own file. Exports: **`capture_report` and `warn_nonwrite`**; the other three are
private, verified by call-site audit.

**TC-R-7, the extraction's only real check, run as two separate runs:**
- **Before**: `Files=116, Tests=2390` — the only failures the new file's deliberate red.
- **After** (post Steps 2–5): `Files=116, Tests=2412, Result: PASS`, everything green.

**Three deviations from the plan in this step, all recorded rather than absorbed:**

1. **`warn_nonwrite`'s body is NOT unchanged.** It hardcoded
   `"[CWF] WARNING: subagentstop-changeset-review-capture: …"`. With two hooks sharing the
   path, that literal attributes one hook's warnings to the other. It is now
   `basename($0)`. The plan's "bodies unchanged" discipline is right in general and the
   extraction is precisely what invalidates this literal, so it is the one body change and
   it is named here.
2. **No `our $VERSION`.** § Files to Modify says the house style is `use Exporter 'import'`
   + `@EXPORT_OK` + `our $VERSION`, "16 of 16 modules". Measured: **16 of 16** carry
   `use Exporter 'import'`, but only **4 of 16** carry `our $VERSION`. The module follows
   the majority and omits it. A plan claim checked rather than transcribed.
3. **Not committed on its own.** Step 2 says "commit this step on its own — a refactor
   mixed into a feature commit cannot be reviewed as a refactor". The phase checkpoint is
   the commit unit here (`cwf-checkpoint-commit` writes the next phase's review anchor, and
   an extra commit inside the phase does not get one), so the extraction ships in the phase
   commit. **What substitutes for it**: the before/after suite runs above, which are the
   property the separate commit was a proxy for, and the fact that the moved bodies are
   byte-identical apart from deviation 1.

### Step 3: `pretooluse-changeset-review-capture`

Reads `tool_input.message`, asserts `agent_id`, calls the module. Five named cause tokens,
each its own branch: `handback-no-tool-input` (including the `ref $ti eq 'HASH'` guard, so
a non-hash names a cause instead of dying fail-silently inside the eval),
`handback-no-message`, `handback-message-not-text`, `handback-message-empty`,
`handback-no-agent-id`. Stdout empty unconditionally, asserted by TC-HB-10 as a loop over
every fixture. Diagnostics to `.cwf/changeset-review-capture.log`. Registered by header
directives, unconditionally, no knob.

`$family` is **not** destructured — this hook never blocks. `d-` Step 4's dead-code audit
says § Code Changes "does destructure `$family` in the new hook", which contradicts § Code
Changes itself ("`$family` is not destructured"). The contradiction resolves in favour of
the snippet: `:431`'s consumer is in the *stop* hook, which is retained and still takes it.
**The audit bullet is the stale one**, and it is a stale bullet of the same family as the
four corrected in the `d-` re-run.

### Step 4: the block/re-emit branch KEPT, the detector kept

- Branch and both arms retained. Header's `:44-45` "only if a registration has drifted"
  rationale **rewritten**: under the sibling's tool-name matcher the roster gate is
  load-bearing authorisation reached on the normal path, not a drift backstop.
- Header's loop-bound derivation **replaced** with TC-2H-4's: the two hooks are mutually
  exclusive with respect to writing, so at most one write per reviewer per round across
  both, chain terminates in ≤ 2, `stop_hook_active` never set. **No worse than today.** The
  header cites the test that pins it. It does **not** say "structurally absent", which is
  false under decision (a).
- **The consequence is written into the header too**, because it is the part that is easy
  to miss: on the primary path neither block arm fires, so the Task 162 correction request
  does not happen. TC-2H-2 asserts the loss.
- **Matcher-miss cause token added**: a stop-time write now *means* the hand-back capture
  did not write, announced as `handback-capture-missing` on stderr and in the log
  (TC-2H-5).
- **Test disposition confirmed by running them**: TC-H1, TC-H2, TC-H2b, TC-H3, TC-H7, TC-1,
  TC-2, TC-3, TC-M4 and TC-M5 are all **green, unamended**, exactly as `e-` § Regression
  predicted.
- **TC-30a WAS amended, and this is a deviation from TC-R-4's "run unchanged".** Its
  assertion was "a newline-laden `agent_id` adds at most ONE log line" — a *proxy* for "no
  extra line was forged". The matcher-miss detector makes that path legitimately add two
  lines (the `unledgered` attribution diagnostic and `handback-capture-missing`), so the
  proxy broke while the property it stood for held. It now asserts the property directly —
  no added line carries the injected content — with the count bound kept at the legitimate
  maximum. **Stronger than what it replaces**: the old bound never said the one line was
  clean. TC-30b keeps its bound of one (that path refuses before any write) and gains the
  same content assertion.
- **TC-SELECT-1 is withdrawn in substance**, kept as a record with the reason inline. It
  was Branch A's case and its `$REPORT_KEY` names a key the probe proved does not exist, so
  its two `$TODO` assertions could never pass. TC-HB-2 replaces it at the path that
  actually carries the report.
- **TC-2H-1…TC-2H-5 added** to `t/subagentstop-changeset-review-capture.t` and green. The
  testing phase's finding is now pinned by TC-2H-2 rather than left as prose.

### Step 5: documentation and integrity, same commit

Every home from `c-` D10's re-derived table, found by grepping the **hook name** rather
than the payload field:

- `.cwf/docs/skills/security-review.md` — capture section rewritten for hand-back; the
  re-emit section now states it is reachable only on the fallback path; the
  "one parser" passage names both hooks and the shared module.
- `.cwf/docs/skills/plan-review.md` — the writer, plus the preserved-report header.
- `.cwf/docs/skills/best-practice-review.md` — the writer.
- `.cwf/docs/workflow/stop-hooks-framework.md` — new § "Subagent-scoped capture hooks"
  giving the PreToolUse hook a home (FR10/AC9's gap), the "only capture path" claim
  corrected, the `last_assistant_message` claim corrected, the two-hook exclusion rule and
  the re-emit consequence stated.
- `.cwf/docs/tool-check-rules.md` — new § "The one PreToolUse hook that is NOT knob-gated",
  so the shared prefix is not read as a promise of a knob.
- `.cwf/docs/glossary.md` — `run marker`, `launch ledger` (including the reconciliation:
  reading a documented *tool input* is not transcript parsing, so that rejection stands
  rather than being reversed) and `acknowledgement`.
- `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`
  — both named the stop hook and the SubagentStop event as the writer; both absent from the
  original plan.
- `.cwf/lib/CWF/Common.pm` — comment reference.
- `.cwf/scripts/command-helpers/review-report-preserve` + `plan-review.md` — the
  **writer-neutral provenance phrase**, "captured by the CwF review-capture hook", rather
  than a rename. Verified as exactly two source occurrences, as the plan said.
- `docs/conventions/design-alignment.md` § "Rename audit checklist" — extended to cover
  moving a responsibility between artefacts, with this task's own wrong grep as the worked
  example.

**`.cwf/docs/skills/cwf-agent-shared-rules.md` — checked and left UNCHANGED**, per `d-`
Step 4. Its re-emit contract is conditional ("if you are asked to re-emit…"), so it stays
true; it is simply asked less often. The contract edit belongs with the retirement.

**Integrity, per-file, in the order `hash-updates.md` requires**: `git log a9b8e2f5..HEAD`
per path confirmed **no intervening commits** on the modified hook (so the recorded digest
corresponds to reviewed bytes and this pass's edits are the whole delta) → `sha256sum` →
entries hand-edited in the same commit → `cwf-manage validate` → **OK**. Permission drift
from the `chmod u+w` needed to edit `0400`/`0500` files was clamped with
`cwf-manage fix-security` (6 files, digests untouched — the two are separate operations and
were run separately).

Manifest: two new entries — `pretooluse-changeset-review-capture` with the `0500` ceiling,
`CWF::ReviewCapture` with **no `permissions` key** (Task 164) — and seven refreshed
digests.

### Step 6: validation

- `prove -r t/` → **Files=116, Tests=2412, Result: PASS** (AC11).
- `cwf-manage validate` → **OK**.
- **The live round (TC-L1/TC-L2) is NOT in this phase** — it needs the registration merged
  and a fresh session. It is `g-testing-exec`'s, and it is the only check that can close
  criterion 1.

### Pass 2, round 2 — fixes applied from the changeset review

All five lenses returned `findings`, **5 of 5 preserved, `run-attribution: ok`,
`changeset-context: present`**. Two defects in this pass's own production line, found
independently by two lenses each, plus three smaller ones. All fixed; the suite went
2412 → **2438 tests, PASS**, `validate` **OK**.

1. **The roster gate was NOT the first thing that ran** (security 1, robustness 1). The
   five `handback-*` field guards sat *ahead* of `capture_report`, where the roster check
   lives. Under a tool-name matcher that means **any subagent of any type** could append to
   `<root>/.cwf/changeset-review-capture.log` — which has **no size ceiling** — and put a
   line on stderr without ever being a reviewer. The invariant is asserted in three places
   in this same changeset (the hook header, `capture_report`'s header,
   `stop-hooks-framework.md`), and **all three were wrong**. The security lens verified it
   by running the shipped hook rather than inferring it.
   **Fixed by reorder**: `reviewer_and_family_from_agent_type` resolves first and returns
   silently on a miss; the named-cause guards are now reviewer-only.
   **TC-HB-9 could not have caught this** — its fixture passed a well-formed `message`, so
   every field guard *succeeded* and only the happy path ever reached the gate. **TC-HB-9b**
   is new and drives three non-reviewer payloads that each trip a guard.
   This also sharpens NFR3: a `handback-no-agent-id` line now only ever means a *reviewer*
   hand-back lacked it, which is the measurement that was wanted.

2. **`handback-capture-missing` fired on the legitimate upgrade path, and my bound was
   overstated** (robustness 2). The warning was gated on "this hook wrote", but
   `capture_report` also returns a defined target on a genuine `error`→verdict **upgrade** —
   on which the diagnostic sends the reader after a registration problem that does not
   exist. The same slip was in the header: **"at most ONE write per reviewer per round
   across both hooks" is false.** The gate admits one initial write *plus* one upgrade, and
   `TC-HB-12b` already demonstrated two writes in a round through one hook. TC-2H-4 could
   not catch it because its fixture writes a verdict-bearing report first, making every
   later writer a non-upgrade by construction.
   **Fixed**: `capture_report` now returns a third value, `'create'` or `'upgrade'`; the
   warning is gated on `'create'`. The derivation is corrected to **at most two writes, the
   hooks exclusive on the *initial* write only**, chain still terminating in ≤ 2.
   **TC-2H-6** is new: the cross-hook upgrade lands *and* is not reported as a matcher miss.
   *(A stale previous-round overwrite counts as `'create'`, deliberately — it also means the
   hand-back hook did not write.)*

3. **"Fail-open, not fail-silent" was false on three paths** (best-practice 1). Empty stdin,
   a JSON decode failure and a non-object payload all returned silently, and `$@` was never
   inspected. The decode case is the one that matters: a payload-shape change would have
   written nothing, said nothing, and then been **misdiagnosed by the stop hook as
   registration drift**. Three new cause tokens — `handback-empty-stdin`,
   `handback-payload-not-object`, `handback-internal-error` — and `$@` is now inspected,
   whitespace-collapsed so it cannot forge a log line, and never carries a payload field.
   **TC-HB-16** covers all three.

4. **`return undef` → bare `return;`** throughout `capture_report` (best-practice 3). In
   list context the former yields `(undef)`, which is **true**, so `if (my @r = capture_report(...))`
   would succeed on failure. No caller is harmed today; a new module is the cheapest moment
   not to leave the trap set.

5. **Smaller, all applied**: the dead `my ($target) =` binding is now a void-context call
   (best-practice 4a); `$@ // 'unknown'` — unreachable, `$@` is `''` and never `undef` — is
   now a `length` test (4b); the two newly-authored cross-doc references drop the **retired
   `§` notation** for anchored markdown links (misalignment 2); and
   `subagentstop-payload-capture` now creates **both** scratch levels base-first with an
   `-l` reject per level, per `tmp-paths.md`, instead of a bare `mkdir` of the parent —
   which on an absent `$SCRATCH_BASE` left it "armed, registered and permanently silent"
   (misalignment 1).

**Not applied, with reasons.**

- **The lost correction request** (robustness 3). The lens proposes gating the block on the
  *classification of what is on disk* rather than on which hook wrote. **The correction arm
  can be re-gated that way; the acknowledgement arm cannot** — on-disk-verdict would be true
  on every subsequent stop, so without a stop-time write to bound it the ack arm blocks
  forever once `stop_hook_active` is unset. There is also an **AC4 interaction**: the ack
  block is what replaces a 40–60k-character tool result with one line, so making it
  unreachable regresses the byte budget rather than only the correction loop. `d-` Step 4
  records this as **open for `f-`**, and `e-` says the requirement was to make the loss
  visible and asserted, not to choose the remedy. **Still open, now with the loop hazard and
  the AC4 coupling recorded against it** — an owner decision, not something to absorb under
  a review round.
- **Shared helpers for the two payload recorders** (improvements 1/2, misalignment 4). Real
  duplication — ~45 lines and a knob reader at two sites. It is entirely in the **Pass-1
  probe apparatus**, whose lifecycle is itself an open owner decision (improvements 4:
  "I am not proposing removal — this is a decision to take"). Extracting a helper shared by
  code that may be deleted is the wrong order. Folded into that decision rather than
  answered separately.
- **A shared test fixture library** (improvements 3). Same reasoning: two of the three
  copies are the probe's. The review-capture fixture is genuinely shared surface and
  `t/lib/CWFTest/Fixtures.pm` is its home; recorded as owed if the probe is kept.
- **The `tool-check.payload-capture` / `tool-check.subagentstop-payload-capture` knob-name
  asymmetry** (misalignment 3). The lens explicitly does not propose renaming — a config
  contract break — only a clarifying comment. Recorded; not worth a hash refresh on the
  merge helper this round.
- **Security 3 and 4** (an armed registration behind a false knob; the single-string shell
  idiom in tests): both explicitly disclosed-not-blocking by the reviewer. Item 3 is owner
  action 2 below. Item 4 is the house idiom across ~20 existing files and every interpolated
  value here is a tempdir; no regression introduced.

**One observation worth recording against this task's own subject.** This round preserved
**5 of 5** reports and all five classified `findings` — four reviewers returned
acknowledgements and the reports were still on disk, because the Task 243 sequence worked
(report at first stop → block → ack at second stop → refused as non-upgrade). **The defect
is intermittent, not deterministic**, and this round is evidence of the good case, not of
the fix — the new hook is not registered yet, so nothing in this round exercised it.

### Owner actions owed before the live round

1. **Run the merge** — `.claude/settings.json` is sandbox-denied to this session's Bash
   tool, and the registration is what makes any of this fire:

   ```
   ! .cwf/scripts/command-helpers/cwf-claude-settings-merge
   ```

   Dry-run verified: *would add 1 allowlist entry, 1 hook entry* — the `SubagentHandback`
   PreToolUse registration, rooted.

   **Until this is run, `handback-capture-missing` fires on every reviewer, every round**
   (security 2, robustness's note, best-practice 2, misalignment 5). That is the new
   detector reporting a true state — the hand-back hook really did not write, because it is
   not registered — but a constant signal is how a real drift later goes unnoticed. Expected
   noise, not something to investigate, until item 1 is done. It is also why the committed
   `.claude/settings.json` currently contradicts the SKILL and doc text this changeset
   ships: those say the hand-back hook is the path, and for this checkout that is not yet
   true.
2. **Remove the stale `subagentstop-payload-capture` registration** from
   `.claude/settings.json`. The merge is additive and will not prune it, and this session
   cannot write the file. Inert while the knob is false; the point is that it should not be
   one knob-flip from live.
3. **A fresh session**, because hook registrations load at session start.

**Left deliberately uncommitted, and why.** `CHANGELOG.md` carries a Pass-1 entry titled
"Suspended at its gating milestone", stating that no production line landed and that the
defect is unfixed. All of that is now false. The entry is `j-`'s to write, and committing a
known-wrong one is worse than leaving it dirty — **so `j-` rewrites it from scratch against
Branch C rather than amending it.** Recorded here because a dirty file is exactly the kind
of debt that evaporates. `g-testing-exec.md` is dirty for the same reason and is `g-`'s.

## Blockers Encountered

*(Pass 1. Retained as the audit trail; the probe has since fired and Pass 2 records its
disposal.)*

**The probe cannot fire in this session.** Two independent reasons, both structural:

1. **Hook registrations load at session start.** `.claude/settings.json` is read once, at
   session start (memory: agent definitions and hook registrations are session-cached,
   confirmed in Task 206; Task 239's `f-implementation-exec.md` records the same thing —
   "Hook registrations load at session start, so capture did not fire in the authoring
   session", discharged in the next session as its round 4). A hook registered now does not
   fire now. This was known and priced: the owner's decision note says the option
   "needs a fresh session".

2. **`.claude/settings.json` is not writable from this session's Bash tool.** The sandbox
   lists it under `write.denyWithinAllow`, so `cwf-claude-settings-merge` fails with
   `cannot rename .claude/.settings.json.XXXXXX -> .claude/settings.json: Device or
   resource busy`. This is the harness protecting a settings file, working as intended —
   not a CWF defect and not something to route around. **The owner runs the merge.**

**To unblock, in order:**

1. Set `tool-check.subagentstop-payload-capture` to `true` in
   `implementation-guide/cwf-project.json`. It is committed **`false`** deliberately — see
   the round-2 fixes above; arming is a live operator act, not a repository state.
2. Run the merge (it writes `.claude/settings.json`, which this session's Bash tool cannot):

   ```
   ! .cwf/scripts/command-helpers/cwf-claude-settings-merge
   ```

3. Start a **fresh session** and resume at Step 1b. Any review round in that session serves
   as the probe's stimulus; the matcher is the reviewer roster, so reviewer stops are
   exactly what is recorded.

**Three things the resuming session owes, all easy to lose:**
- **Disarm the knob** once the structural record is in `c-design-plan.md`, and **delete the
  sink** at `/tmp/claude-<euid>/cwf<dashified-root>/subagentstop-payload-capture.jsonl`,
  recording the deletion. The path is EUID-derived, so there is **one** location, not two —
  that is the point of the round-2 sink change, and it is why the `$TMPDIR` "check both
  places" caution that applies to the PreToolUse sibling does not apply here.
- **Re-take the red run** against the real key set, replacing the `$REPORT_KEY` placeholder
  and removing the `$TODO` wrapper. While the placeholder stands, `TC-SELECT-1` runs and
  reports TODO; the moment it **unexpectedly passes**, `prove` says so loudly.
- **Decide the apparatus's lifecycle.** The hook, its manifest entry, its config knob, its
  documentation section and the three merge-helper edits are **permanent shipped surface**,
  exactly as the Task 241 sibling's are. That is the intended outcome — the sibling's header
  says such a hook "exists for exactly this class of question" and the question recurs — but
  it was priced without being stated, and the improvements lens was right to ask. If the
  owner would rather it not persist, removal is a separate, recorded decision, not something
  to absorb here.

**Unpriced cost, restated at the moment it becomes due**: Step 1b writes its record into
`c-design-plan.md`, which means re-entering the design phase and its five-lens review
round. `d-implementation-plan.md` § Ordering flagged this as the largest hidden step
between here and any production line; it is still ahead, not behind.

*(Pass 1's five sections named reports under run key `c23e74ec6b48-1789936669`; those files
remain on disk and in git. The sections below are Pass 2's round, which is the live record.)*

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/implementation-exec/c23e74ec6b48-1790083359/security.md`
Summary: the new hand-back capture hook logs five named abstentions before its roster check, so any subagent can append to an uncapped repo-local log — the silence invariant the code and two shipped docs both assert is not actually enforced

### Best-Practice Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/implementation-exec/c23e74ec6b48-1790083359/best-practice.md`
Summary: the new hand-back capture hook declares "fail-open but not fail-silent" yet swallows empty stdin, JSON decode failures and non-object payloads with no diagnostic and no inspection of $@, so a payload-shape change would be indistinguishable from a quiet success and would be misreported as registration drift

### Improvements Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/implementation-exec/c23e74ec6b48-1790083359/improvements.md`
Summary: a second payload recorder repeats ~45 lines of the first one's knob-read, sink-gate, sentinel and ceiling logic instead of sharing them through the truncation module both already import, and two new test files copy an existing fixture rather than moving it into the shared test library

### Robustness Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/implementation-exec/c23e74ec6b48-1790083359/robustness.md`
Summary: the hand-back hook warns and logs on five field guards placed ahead of its roster gate, so a wrong agent_id inference floods the closure-gate log with one line per subagent hand-back project-wide; the matcher-miss warning also fires on the legitimate upgrade path, and the verdict-less-report correction request is gated on which hook wrote rather than on what is on disk, leaving no recovery on the primary path

### Misalignment Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/implementation-exec/c23e74ec6b48-1790083359/misalignment.md`
Summary: a new scratch-parent mkdir skips the documented base-before-parent guard and can leave an armed capture silently off, and two new cross-doc links use the retired section-sign notation

**Round note.** `run-attribution: ok`, `changeset-context: present`, **5 of 5 preserved**.
Four reviewers returned acknowledgements, one its full report — the documented degradation.
Every preserved artefact held the reviewer's **report**, not its acknowledgement, because
the Task 243 sequence worked here (report at the first stop → block → acknowledgement at
the second → refused as a non-upgrade). **That makes the defect intermittent rather than
deterministic**, which is worth recording precisely because three earlier rounds in this
task lost reports the other way. It is **not** evidence about the fix: the hand-back hook
was unregistered throughout this round, so nothing exercised it.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed — Branch C Steps 0a–5; Step 0c not
      taken and Step 0a's probe re-arm deliberately substituted, both recorded above
- [ ] All success criteria from a-task-plan.md met — **criterion 1 cannot close here**: it
      needs a live round with the hook registered, which is `g-testing-exec`'s
- [x] All requirements from b-requirements-plan.md addressed — FR/NFR coverage landed;
      AC5's live predicates are `g-`'s
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval — the two not-taken items are recorded
      as decisions with reasons, not silently dropped
- [x] If work deferred: Follow-up task created and linked — N/A; the retirement is recorded
      in `d-` Step 4 with its trigger

## Status
**Status**: Finished
**Next Action**: Owner runs `cwf-claude-settings-merge` and clears the stale probe registration; then `/cwf-testing-exec 279` in a **fresh session** for the live round
**Blockers**: None for this phase. TC-L1/TC-L2 are blocked on the owner actions above — a session boundary, not a defect.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Branch C is implemented.** `CWF::ReviewCapture` holds the monotonic write path; the new
`pretooluse-changeset-review-capture` captures the report from `tool_input.message` at
`SubagentHandback`; the SubagentStop hook is retained as the matcher-miss fallback with its
two false header claims corrected and a named detector added. Ten documentation homes
updated by grepping the writer's name rather than the payload field. `prove -r t/` **PASS**
at Files=116, **Tests=2438**; `cwf-manage validate` **OK**; digests refreshed twice, each
time after the per-file `git log` provenance check.

The review round found **two defects in this pass's own production line**, each raised
independently by two lenses: the roster gate was not actually first, so any subagent could
append to an uncapped log — an invariant this same changeset asserted in three places — and
the matcher-miss warning fired on the legitimate upgrade path, on the back of a bound I had
overstated as "one write" when the gate admits two. Both are fixed and both now have the
cases that would have caught them (`TC-HB-9b`, `TC-2H-6`); the old cases could not, and the
reason each was blind is recorded rather than the case merely replaced.

**Superseded at retrospective**: `g-` Pass 3 ran the live round and closed criterion 1.
The owner actions above were done (`d2839269`). The probe and its knob were then removed
entirely rather than disarmed.

**What this phase cannot claim.** Success criterion 1 — that a preserved artefact holds a
report rather than an acknowledgement, in a live round — is untested, because the hook is
not registered. Every predicate this phase can check is satisfiable by the bug and has been,
three times in this task. `g-` owns the one test that is not.

## Lessons Learned
**A probe that caps its own output can return a false negative.** `JSON::PP->new->canonical`
orders keys alphabetically and every candidate key sorts after `last_assistant_message`,
the one key certain to be large — so a whole-blob cap amputates exactly the key *names*
the probe exists to enumerate, and the result is indistinguishable from absence. Emit key
shapes separately and uncapped; assert truncation and completeness in the same test case,
because either assertion alone passes on the broken build.

**Fail-open is not fail-silent.** An unrecorded hook failure renders as a true measurement
of absence. The `capture-error` record exists so silence on stdout/stderr never means
silence in the sink.

**`JSON::PP::is_bool` before `ref`** — a JSON boolean is a blessed ref, so the obvious
ordering reports `json::pp::boolean` where `bool` was meant.

**Cloning a sibling clones its assumptions.** The first revision inherited the sibling's
`$TMPDIR`-reading `state_dir`, breaching this task's own FR8. The fix removed a third copy
of a security-critical derivation, which beats extending a drift test to cover it.

**Naming a session boundary is not mitigating one.** Both `a-` Risk 4 and `d-` § Ordering
recorded it; it still ended the phase.

---
*Pass 2:*

**An invariant asserted in three places was enforced in none.** The roster gate's "nothing
is read, logged or written before this" appears in the hook header, the module header and a
shipped doc — and the code ran five diagnostics ahead of it. Writing an invariant down
three times makes it feel enforced. The security lens caught it by **running the hook**,
not by reading it; the test that should have caught it passed a well-formed fixture, so
every guard succeeded and only the happy path ever reached the gate. **A guard-ordering
test needs a fixture that trips a guard** — otherwise it tests the order it never reaches.

**A test fixture can make an over-strong claim unfalsifiable.** I wrote "at most one write
per reviewer per round across both hooks" into two headers and asserted it in TC-2H-4 —
whose fixture wrote a verdict-bearing report first, making every later writer a non-upgrade
*by construction*. The case could not have failed. The true bound is two, and another test
in the same changeset (TC-HB-12b) already demonstrated it. **When a case cannot fail, it is
measuring its fixture.**

**"Strictly more robust" was wrong twice in this task, in the same direction.** Capturing
earlier is not strictly better: the PreToolUse hook sees *every* hand-back, so the
monotonic gate became load-bearing on a path it was not written for, and the tool-name
matcher put every subagent in the blast radius of a gate I had mis-ordered. Moving a
mechanism earlier moves its failure modes too.

**A stale digest is a green test failing loudly, which is the system working.** Two test
files went red after the review fixes; the cause was `script-hashes.json` naming the
pre-fix bytes. The instinct to read that as a test regression is exactly the instinct
`hash-updates.md` exists to block.
