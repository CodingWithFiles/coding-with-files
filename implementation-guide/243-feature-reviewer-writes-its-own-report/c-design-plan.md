# Reviewer writes its own report - Design
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.1

## Goal
Define the mechanism by which a reviewer's full report reaches disk while only two lines
reach parent context, and the reconciliation that makes an absent or disagreeing report
fail closed — reusing the report path, the classifier, and the sweep that already exist.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

---

## D0 — The premise that failed, and the probe that decides the design

The backlog entry's reasoning was: grant all ten reviewers a narrow
`Bash(review-report-write:*)`, and rely on Task 241's `AgentScope` allowlist to make that
a *reduction* in surface rather than an increase. The design review sent me to check that
claim in code. **Three findings in `CWF::ToolCheck` invalidate it as stated**, all verified
in-tree:

1. **The allowlist would deny exactly the reports this feature exists to move.**
   `CWF::ToolCheck.pm:53` sets `MAX_CMD_BYTES => 64 * 1024` and `:152` returns no-match
   above it. That comment calls no-match "fail open" — true for deny-on-match, **false for
   AgentScope**, which is allow-on-match, so no-match is a *deny*. A 40–60k-character
   report plus escaping sits at or over the cap, so the biggest, most finding-dense
   reports are precisely the ones that would be refused. Second, independent ceiling:
   Linux caps a *single* argv token at `MAX_ARG_STRLEN` (128 KiB) regardless of `ARG_MAX`.
2. **Rules cannot be scoped to a particular reviewer.**
   `pretooluse-bash-tool-check:407` builds the rule context as `{ cwd => $cwd }` — no
   `agent_type`. A regex rule sees the command string only, so `--reviewer=security` is
   unbound to who invoked it: any subagent could write any roster member's report.
3. **The allowlist cannot be armed from checked-in configuration.**
   `AgentScope.pm:106-118` takes rules only from non-checked-in layers; the checked-in
   layer is an intersection set that may *narrow* but never contribute. `resolve_activation`
   caps a checked-in layer at `observe`. On a default install the `settings.json` Bash
   grant would therefore be **live while its narrowing rule is inert** — the exact
   regression the backlog entry set out to avoid, and in the ordinary case, not a degraded
   one.

Taken together: the Bash-helper route grants Bash to five reviewers that have none today,
with the narrowing layer unarmed, unable to discriminate by reviewer, and refusing the
largest reports. That is not a defensible starting point, and no amount of interface
polish repairs it.

### The alternative the review surfaced: capture-then-block re-emit

The stop hook already owns the inverse primitive. Task 162's `{"decision":"block",
"reason":…}` re-emit path lives in `subagentstop-changeset-review-capture:179-193`, and
capture is deliberately ordered **above** every block gate so a blocked stop is still
captured. That composes into the whole feature with no new write channel:

1. Reviewer's final message is its full report (unchanged). The hook captures it —
   automatic, already working on the async path per Task 239's probe.
2. The hook **blocks** with a fixed literal reason: "your report is captured at
   `<path>`; reply with exactly `disposition: <token>` / `report: <path>`". The hook
   constructs the path from the run marker, so the reviewer still never names a write
   target.
3. On the re-emit stop (`stop_hook_active` true), capture is skipped when the message
   matches the two-line shape; the stop is allowed.
4. The parent's tool result is the two lines.

**What it deletes**: the new helper and its `script-hashes.json` entry; the Bash grant on
the five reviewers that have none; AgentScope activation and all three D0 findings; the
`cwf-claude-settings-merge` `EBUSY` friction; the entire body-transport problem — **no
report byte enters a shell command string, so requirements AC1.2 stands as written and O3
dissolves**.

**What it preserves**: the *automatic* guarantee. `a-task-plan.md` names "voluntary
capture is weaker than automatic capture" as the top High risk of the helper route, and
NFR5 requires any dropped automatic guarantee to be replaced by a fail-closed check. Here
nothing is dropped. Its degradation is gentler too: a reviewer that ignores the re-emit
returns its full report — today's behaviour, a context cost — whereas an uncalled helper
yields no report and a blocked phase.

**Its costs, stated**: one extra sampled turn per reviewer *inside the subagent* (not in
parent context); the harness's consecutive-block cap; a small new parse site for the
two-line shape; and one unknown that decides everything.

### D0 probe (must run before the implementation plan)

**Does `decision: block` work for a *backgrounded* subagent, and for reviewers other than
the security one?** Task 239's probe established that SubagentStop *fires* for a
backgrounded subagent; it did not establish that a block is honoured there. This is the
same shape of question Task 241 discharged for `agent_id`/`agent_type`, and the same
answer applies: one fresh-session probe, recording presence and behaviour only.

- **Probe passes** → **Alternative A** (capture-then-block) is the design. D1–D3 below
  are struck; D4–D8 apply with the hook, not a helper, as the writer.
- **Probe fails** → **Alternative B** (the named helper) is the design, and D1–D3 apply
  *with the D0 findings resolved first* — chunked `--append` calls under the cap, a
  trusted-layer arming story for AgentScope, and an honest statement that rules cannot
  discriminate by reviewer.

**This is an owner decision, not merely a technical one** (O2): Alternative A deletes
`review-report-write`, which the request named as a deliverable. It is surfaced, not
taken.

---

## Decisions that hold under either alternative

### D3 — The writer owns the path; the reviewer supplies no path component
Path via the existing `CWF::Common::review_report_path($scratch, $reviewer, $phase)`.
Task and phase come from the **run marker**; under Alternative A the reviewer supplies
nothing at all, and under Alternative B only `--reviewer=`, validated against the roster
as a **closed enumeration** — rejected, not sanitised. Keep it a hash lookup, not a
pattern: `CWF::Common.pm:298-301` records the bug caused by patterning that check (a
doubled-infix match whose capture fed a filesystem path). Reuse `scratch_dir` /
`scratch_parent` and `atomic_write_text(..., mode => 0600)`; no new location, no second
discovery grammar. `close` and `rename` failures must propagate as non-zero exit — the
write is not durable until `close` succeeds, and D5's fallback plus the reconciler's
`capture-absent` outcome both depend on emission failure being observable.

### D4 — One authoritative verdict block, written by the writer
The writer appends exactly one `cwf-review` block as the file's last block, and prints
(Alternative B) or instructs (Alternative A) the two-line return carrying the same token.
The report layout is verdict → finding headings → detail (D8).

**Handling a report that quotes a `cwf-review` fence.** `security-review-classify:155-190`
errors on more than one valid block. The hazard is narrower than first stated — the
classifier's header records that a quoted *placeholder* (`state: <no findings|…>`) never
validates, so only a quote carrying a **literal** token trips it. Two candidate fixes:
- **Parser-side, preferred**: *last valid block wins*, confined to discovery/file mode,
  with stdin mode left strict. One rule in the single parse authority; no reviewer bytes
  are mutated.
- **Writer-side**: rewrite the quoted fence's info string to `cwf-review-quoted`
  (verified to work — `security-review-classify:172` anchors the info string with `\s*$`,
  so a suffixed string cannot match). This mutates the body and breaks byte-identity with
  what the reviewer emitted.
Take the parser-side fix. It surrenders ambiguity-is-error only in file mode, where the
writer controls block placement, and keeps it in stdin mode where it guards a hand-written
message. If the body ends inside an unterminated fence, the appended block must still be
outside it — the writer closes any unterminated fence or uses a longer fence run.

### D5 — Both capture hooks must be reconciled, and provenance must be stamped by the writer
There are **two** capture hooks, not one. `posttooluse-changeset-review-capture:94-127`
writes the same path on the synchronous path and then redacts. Under any variant of this
task it would overwrite the real report with the two-line message — the same collision
one hop earlier. Its write is `open(my $fh, '>', $target)`: non-atomic and
symlink-following, degrading the `0600` atomic guarantee.

- Under **Alternative A**, the PostToolUse interceptor is **retired**. Its capture job is
  subsumed by the stop hook and its redaction job by the two-line return; it exists only
  to solve the problem this task removes. Retiring it discharges part of FR6's
  documentation sweep (`.claude/skills/cwf-implementation-exec/SKILL.md:112,133,135`
  describe a sync/async redaction split that stops existing).
- Under **Alternative B**, both hooks need the provenance guard.
- **Provenance must be stamped by the party being attested, never carried in payload.**
  The stop hook writes `last_assistant_message` verbatim, so a reviewer — or content
  injected via the diff it just read — could emit a forged writer line and have the hook
  write it. The hook stamps its own line and neutralises any leading writer line in the
  payload, the same move D4 makes for fences.
- The Task 162 **block** job is preserved in every variant. Under Alternative A it is
  extended, not removed.
- Naming: the glossary already fixes *provenance* as the alignment-entry trust label
  (`.cwf/docs/glossary.md:160-167`). Use **writer marker** for this, and add it to the
  glossary — `docs/conventions/design-alignment.md` §5 makes that part of the change.

### D6 — Plan family: what it actually costs
The changeset family has a marker, a sweep, and a classifier. The plan family has none,
and `plan-review.md:167` **proceeds to checkpoint commit when every subagent fails**.
Shipping all ten (per the request, O1) requires:
- a run marker for the plan family. The glossary defines *run marker* as the singular
  `<scratch-parent>/changeset-review-run` (`.cwf/docs/glossary.md:196-206`), and
  `subagentstop-changeset-review-capture:105` gates its phase on
  `(?:implementation|testing)-exec`. **A second writer of the same file is a collision**,
  not a widening: the helper takes task+phase *solely* from the marker, so a plan marker
  could retarget an exec reviewer's write. Use a **separate marker file per family**, and
  update the glossary entry.
- a stale-report sweep in `plan-review.md` step 0, mirroring
  `.cwf/scripts/command-helpers/security-review-changeset:306-318`;
- the phase enum widened in `read_run_marker` and `review_report_path`;
- a fail-closed rewrite of `plan-review.md`'s Failure Handling covering **both** lines —
  `:167` (all fail) and `:166` (some fail, currently "synthesise the remaining results
  normally", which smooths one missing report);
- the REDUCE reading reports from disk. **The saving here is confined to clean
  reviewers** — the REDUCE must read every non-clean report in the same turn. The plan
  family's justification is uniformity, one contract wording, and a durable audit trail,
  not the 40–60k figure, which is a changeset-family measurement.

**Not gated on O1**: the `plan-review.md` fail-open rewrite is a defect independent of
transport, marker, or reconciler. It ships in this task even if O1 resolves to
"changeset family only".

### D7 — One flat roster, two agent-type grammars, phase discriminates
The five plan reviewers carry the **same five bare names** as the changeset five, so
`@CHANGESET_REVIEWERS` needs no new members and no family field. The real delta is a
second anchored pattern in `reviewer_from_agent_type` for the `cwf-plan-reviewer-<name>`
shape (changeset agents are `cwf-<name>-reviewer-changeset` — the two grammars are not a
widened suffix), plus the phase enum widening. Phase already discriminates the two
families in the filename, so there is no collision and no second list. Do not add a family
field that nothing reads.

### D8 — Bounded read-back is a contract line, not helper code
The report opens with the verdict, then finding headings, then detail. This cannot be a
writer obligation as first drafted: to emit headings the writer would have to parse the
body's markdown, a far larger mutation than D4 permits. Make it a line in
`.cwf/docs/skills/cwf-agent-shared-rules.md` — the file NFR2 already nominates as the
single contract source — so it costs no code.
**It needs a reader**: the parent-side protocol is specified as part of D6's reconciler —
read the prefix, then full detail only for the finding being acted on. A layout with no
consumer is the dead-code pattern.

### D9 — Read-side and residual-authority hardening
- **Reconciler reads `O_NOFOLLOW`.** `security-review-changeset:321` deliberately refuses
  to unlink through a planted symlink and leaves it in place, and
  `security-review-classify` opens without `O_NOFOLLOW`. This task makes "the reviewer
  didn't write" a first-class expected case, so a surviving symlink is what the reconciler
  would read. A report path that is a symlink is `error` — never read, never
  `no findings`. The sweep records a surviving symlink rather than silently skipping it.
- **The harness grant is session-global** (Alternative B only). `Bash(review-report-write:*)`
  is grantable to the session, not to an agent; AgentScope abstains for the main agent by
  design. So anything that is not one of the ten could invoke the writer and plant a
  `no findings` report after the sweep. Recorded as a residual, not solved.
- **`permissions.deny` is the one layer that still applies when the hook does not run.**
  Session-global deny rules for the destructive classes convert the degraded case from
  "unrestricted Bash" to "unrestricted minus the destructive classes", at no cost. Adopt
  under Alternative B.
- **The degraded-case diagnostic needs a detector that can exist.** AgentScope cannot emit
  it: a missing `agent_type` is indistinguishable from a main-agent call
  (`AgentScope.pm:174-181`), so a diagnostic there fires on every main-agent Bash call.
  The detector is the writer recording caller identity, or a fresh-session self-check.
  Name it or drop the claim — an unimplementable requirement is how "fail-open enforcement
  that leaves no trace" ships.
- **Five reviewers' existing Bash is a recorded posture, not an oversight.**
  `cwf-security-reviewer-changeset` and the four Bash-carrying plan reviewers hold it
  deliberately (`.cwf/docs/skills/security-review.md:12-14`, and tiers 3–5 of
  `.cwf/docs/conventions/subagent-tool-selection.md`). An allow-on-match rule set
  containing only the writer would **revoke** it. Under Alternative B the rule set must
  preserve those forms, and both docs join the edit list. Under Alternative A nothing
  changes here.

### D10 — Interface (Alternative B only)
```
review-report-write --reviewer=<roster-token> --state=<token> -- <body>
```
- `--` before the positional body is required: review prose legitimately begins with `-`
  or `--`, which `Getopt::Long` would otherwise consume. Configure
  `no_ignore_case no_auto_abbrev`, or `--rev=` would satisfy a rule pinned on
  `--reviewer=` and weaken D3's closed enumeration. The `--` must appear in the pinned
  rule form, or a correct invocation is denied.
- `--state` values contain a space (`no findings`); pin whether the wire form is quoted or
  hyphenated so the rule and the writer agree.
- **Quoting grammar must be modelled explicitly.** Review prose always contains
  apostrophes, so the command carries `'\''` sequences; a rule accepting `.*` between
  quotes cannot distinguish an escape from a break-out and degrades to a prefix match.
  The body region matches only `(?:[^']|'\\'')*`, anchored, no newlines. Single-quoting is
  mandatory — a double-quoted token still undergoes `$(…)`, backtick and `$VAR` expansion
  before the writer runs.
- **Encoding**: pick one stance end-to-end. Byte-passthrough, a text-mode regex (D4) and a
  text writer are three stances in one path, which is where silent multi-byte corruption
  enters. Bytes end-to-end (`:raw`, regex on octets, no decode of `@ARGV`) is the simpler
  choice; the two-line stdout is ASCII, but a rejection message echoing input is not.
- **Size budget**: the 64 KB rule cap and the 128 KiB single-argv limit are hard. Chunked
  `--append` within the same pinned form, or truncation that preserves D8's prefix and
  records itself in the report. A silently unpassable size destroys the review work at the
  moment it is most valuable.
- Full post-change tool set per reviewer is stated explicitly, covering `Edit` and
  `MultiEdit` (neither granted), so "no reviewer straddles two contracts" is checkable.

### D11 — The writer call is the reviewer's last action
Under either alternative, the emission is the reviewer's **final** tool call and the two
lines are its final message, with no further tool use. Under Alternative B the body enters
the reviewer's *own* context twice — as tool-call parameters and as the tool result — and
every subsequent turn in that context re-sends both. This belongs in
`cwf-agent-shared-rules.md` as part of the contract; Data Flow implies it but the contract
must require it.

---

## System Design

### Component Overview
- **Writer** — Alternative A: the existing stop hook (extended). Alternative B:
  `review-report-write`, new under `.cwf/scripts/command-helpers/`.
- **`subagentstop-changeset-review-capture`** — Task 162 block job preserved everywhere;
  under A it also carries the re-emit instruction and the capture-skip.
- **`posttooluse-changeset-review-capture`** — retired under A; provenance-guarded under B.
- **`CWF::Common` roster** — one flat roster, second agent-type grammar (D7).
- **`security-review-classify`** — reconciler for both families; gains last-block-wins in
  file mode (D4) and `O_NOFOLLOW` reads (D9).
- **`cwf-agent-shared-rules.md`** — single statement of the contract; ten definitions
  reference it.
- **`plan-review.md`** — marker, sweep, fail-closed Failure Handling (D6).

### Data Flow (Alternative A)
1. Caller sweeps stale reports for this phase and writes the family's run marker.
2. Caller launches reviewers in one parallel MAP.
3. Reviewer's final message is its full report.
4. Stop hook captures it to the constructed path (`0600`, atomic, writer marker stamped),
   then blocks with the fixed literal re-emit instruction naming that path.
5. Reviewer re-emits the two lines. Hook sees the two-line shape, skips capture, allows.
6. Parent's tool result is two lines.
7. Caller reconciles: constructs each expected path itself, cross-checks the returned
   `report:` against it (mismatch → `error`, never a redirect), classifies the stored file,
   compares to the returned `disposition:` (disagreement → `error`). Absent →
   `capture-absent`. Symlink → `error`. None may read as `no findings`.

## Constraints
- Perl, core modules only, `use utf8;`; recorded in `script-hashes.json`, recorded
  permissions an upper bound.
- Alternative B additionally needs a `.claude/settings.json` grant via
  `cwf-claude-settings-merge`, which currently fails under the Bash-tool sandbox (`EBUSY`
  on rename onto a bind mount, open backlog bugfix). Do not fix it here; do not disable
  the sandbox as the remedy.
- Agent definitions and hook registrations are session-cached: behavioural verification —
  including the D0 probe — requires a fresh session.
- Blast radius: ten agent definitions, both capture hooks, two exec SKILLs,
  `plan-review.md`, `cwf-agent-shared-rules.md`, the glossary, `CWF::Common`, and (under
  B) `.claude/settings.json`, `security-review.md` and `subagent-tool-selection.md`. No
  reviewer may straddle two contracts at any runnable commit.
- **Pattern note (FR4(e))**: under Alternative B the writer would be the first CWF
  component to take a large model-supplied blob as argv. Safe only while the body is never
  re-evaluated and the rule pins the quoting grammar; audit any future reuse where either
  invariant lapses.
- Intra-repo citations in the implementation plan follow
  `docs/conventions/cross-doc-references.md` (repo-relative `path:line`, not bare
  basenames).

## Open Questions for the Owner
- **O1 — does the plan family ship in this task?** D6 prices it. Default if unanswered:
  ship all ten, per the request. The `plan-review.md` fail-open fix ships regardless.
- **O2 — Alternative A or B?** A is materially simpler and repairs three verified defects
  in the premise, but **deletes the user-named `review-report-write` helper**. Not taken
  unilaterally. The D0 probe may settle it by making A impossible.
- **O3 — AC1.2 amendment.** Needed only under Alternative B; dissolves under A.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

One signal; the parts are not independently shippable. No decomposition. The D0 probe is a
first milestone within this task, not a separate one — it is an hour's work and it decides
the design.

## Validation
- [ ] D0 probe run in a fresh session; result recorded
- [ ] Owner decisions O1–O3 answered
- [ ] Integration points verified: `review_report_path`, the classifier's discovery
      grammar, the run-boundary sweep, both capture hooks, the stop hook's two jobs

## Status
**Status**: Finished
**Next Action**: Owner review of O1–O3 and the D0 probe, then /cwf-implementation-plan 243
**Blockers**: D0 probe outcome and O2 select between two materially different designs

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Alternative A (capture-then-block re-emit) was implemented as designed, with one design
decision withdrawn and one constraint added during execution.

**Withdrawn — D8 (bounded read-back).** Un-implementable as specified: this file's
verdict-first layout (`c-design-plan.md:206`) contradicts the shared contract's
verdict-last requirement (`cwf-agent-shared-rules.md:95`), which is load-bearing for Task
162's classifier and its last-block-wins rule. Discoverable at design time by reading the
contract; it was not read.

**Added — monotonic capture.** Not in this design. It absorbed four separately-designed
mechanisms (collision avoidance, re-emit guard, half of loop safety, the tampering signal)
and is now coupled to `stop_hook_active` for termination.

## Lessons Learned
*To be captured during implementation*
