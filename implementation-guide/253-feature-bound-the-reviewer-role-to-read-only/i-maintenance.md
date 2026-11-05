# bound the reviewer role to read-only - Maintenance
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.2
- **Review Anchor**: *none recorded — see `h-rollout.md` § "The anchor this file should have carried"*

## Goal
Record what this control needs from whoever maintains it: the one file that decides whether it
exists at all, how to tell each failure apart, and the repairs that must be refused.

## Monitoring Requirements

**No telemetry, no service, no runtime.** As at Tasks 251 and 252, the template's uptime, CPU
and error-rate rows have no referent. What follows is what a maintainer inspects, and when.

### The one thing to understand about this feature

**Its entire behaviour hangs on one untracked, unrecorded file that no gate can see.**

`~/.cwf/tool-check/agent-scope/settings.json` decides whether the bound exists, what it
permits, and whether it is enforcing or observing. It is created only by an explicit
`seed-agent-scope`, lives outside the repository, is not in `script-hashes.json`, and
`cwf-manage validate` — which is allowlist-based and checks only recorded paths, never
scanning for unexpected files — cannot report on it in either direction.

Three consequences a maintainer has to hold at once:

1. **A green suite says nothing about whether the control is on.** 1,461 tests pass on a host
   where the file does not exist.
2. **A widening of the rule set produces no diff, no hash violation and no validate signal.**
   Someone adding a permissive rule to that file leaves no artefact anyone reviews.
3. **`--check` is the only detector, and it is opt-in.** Nothing runs it on a schedule.

So the posture is the mirror of Task 252's: **that feature failed wide and silently; this one
can fail wide, narrow, or absent, and all three are silent.** Run `--check` on purpose.

### The check

```
.cwf/scripts/hooks/pretooluse-bash-tool-check --check
```

One command, no arguments, safe to run any time. It reports what is loaded, from which layer,
and what was rejected on the way in.

### What degrades, and how it looks when it does

| Failure | How it presents | How to tell it apart from the healthy case |
|---|---|---|
| Not armed at all | `inert: yes` | This is **correct** on a host that never seeded, and is the shipped state of this release. It is a fault only where someone believes the host is armed. There is no other way to tell those apart |
| Seeded then silently disabled | `STALE DISABLE` | An `activation: off` still in place long after whatever prompted it. Every report produced since was unbounded |
| Silently promoted to enforce | `UPGRADE NOTE` | A project that hand-authored rules since Task 241 with no `activation` key. `ACTIVATION_DEFAULT` moved from `off` to `enforce`, so writing rules is now opting in where it explicitly was not |
| Rules rejected by lint | `dropped: <id> (… failed pattern lint: <rule>)` | Expected for a malformed rule. **A set can lint down to empty, which denies everything** — the plugin treats an emptied set as a deny, not as an absent bound |
| An untrusted layer supplied rules | `TRUSTED LAYER DROPPED` | `trusted_layers()` is a fixed two-key slice. Anything else contributing rules is discarded and named |
| The layer is unparseable | `BROKEN CONFIG` | Fail-closed. Not a silent fallback to unbounded |
| Set too narrow | A reviewer reports `state: error`, naming a check it could not perform | **The important one — see below** |
| Set wider than its prose claims | **Nothing.** No signal exists | See § "The failure with no signal at all" |

### Alerting rules

**None, and that is the accepted state.** Nothing here raises an alarm on its own. The two
nearest things are a reviewer's `state: error` — which arrives in a report a human reads — and
the session-wide deny on `matcher-raised` / `budget-exhausted`, which is loud by design and
owner-accepted as such.

### The failure that is loud but reads as something else

**A reviewer reporting `state: error` because no permitted command could perform its check.**

This is the false-positive channel and it is the one that will actually be met. Its symptom is
a reviewer saying "check not performed", which reads as **reviewer misbehaviour** — a badly
behaved agent making excuses — rather than as a narrow allowlist doing exactly what it was
told. Nobody investigates a flaky reviewer by auditing a control they did not know was on.

This release found a live instance during its own testing: `section Goal README.md` runs by
hand and is refused when bounded, because both `section` rules require a **quoted** title. Any
single-word heading is precisely where the quotes get dropped. It fails toward the bound,
which is the safe direction, but it fires **forever** — a permanent silent denial, which `e-`
argues is worse than a false positive that announces itself once.

The mitigation shipped is an instruction, not a mechanism: `cwf-agent-shared-rules.md` says to
quote the title even when it is one word, and `t/reviewer-report-contract.t` asserts that
clause so it cannot be quietly deleted. **Explicitly provisional** — reassess if it produces
refusals in practice.

**Diagnostic rule**: when a bounded reviewer reports `state: error` for capability, run
`--check` before concluding anything about the reviewer.

### The failure with no signal at all

**A rule wider than the prose describing it.** `--check` reports what is *loaded*, not what a
loaded pattern can *reach*. AC2's claim is that the pattern **is** the audited argument space,
so a class admitting more than its description says is an audit failure with no detector.

This is not hypothetical either. The shipped `ARG` class admitted `--title-pcre` while the
prose excluded it — found by the security reviewer through **execution**, not through reading,
and fixed structurally by refusing a leading `-` in the class. Nothing would have reported it.

The only known way to find this class of defect is to run the permitted commands against a
real binary and compare what the program accepts with what the rule admits. That is a
deliberate exercise, not a monitor, and it belongs in the schedule below.

## Maintenance Tasks

### Regular schedule

| When | Task |
|---|---|
| Before believing the bound is in force | Run `--check`. `inert: yes` means it is not. This is the whole of it |
| On the first task after arming | Read one reviewer report end to end and confirm the checks it claims are checks it performed. A bounded reviewer that quietly stopped doing something reads identically to one that had nothing to find |
| Whenever a rule is added or widened | Execute the permitted command against the real binary and compare accepted arguments with admitted ones. This is the only detector for the § above |
| Every commit touching a registered script or doc | Refresh the digest in the **same commit** |
| On any `validate` violation | Triage by class before acting — § Troubleshooting |
| On a version bump, for projects with hand-authored rules | Check for `UPGRADE NOTE` — the `off` → `enforce` default change catches exactly these |
| Per task | Nothing scheduled. No cron, no sweep, no retention job. This feature stores nothing beyond the one layer file |

### Preventive maintenance

- **No upgrade path exists for the rule set, by design.** The seeder is create-once. A later
  release that adds or tightens a rule does **not** reach an already-seeded host, and there is
  no drift detector. Reconciliation is manual, against `DEFAULT_RULES` in
  `AgentScope.pm`. The symptom of skipping it is a bounded reviewer denied mid-review.
- The alternative was `merge_seed`, which appends absent ids — so a rule a maintainer had
  **deleted** would resurrect on every re-seed. Create-once trades a missing upgrade path for
  a deletion that stays deleted. `t/tool-check-seed.t` TC-A2 pins that half.
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) — periodic sweep using documented
  methodology.

## Incident Response

### Common issues

**1. "The reviewer says it could not perform a check."**
*Symptom*: `state: error` naming a claim it could not settle and the capability it needed.
*Diagnosis*: run `--check`. If `inert: yes`, the bound is not the cause and this is a genuine
reviewer problem. If armed, the rule set is too narrow for that check.
*Resolution*: add the rule to the **project-local** layer if the need is one repository. Do
**not** reach for `activation: off` first — that disarms everything to fix one command.
*Refuse*: rewriting the reviewer's instructions so it stops attempting the check. That converts
a visible denial into an unperformed check reported as clean, which is the exact laundering the
report contract exists to prevent.

**2. "Everything is denied, including things that were working."**
*Symptom*: every subagent Bash call refused.
*Diagnosis*: `--check`. Look for `dropped:` lines — a set that lints down to empty denies
everything, because an emptied set is a deny and not an absent bound. Also check for
`matcher-raised` / `budget-exhausted`, which reach a session-wide deny **including the main
agent**, deliberately.
*Resolution*: fix the rejected rule against the lint rule named, or `activation: off` to
restore service while you do.
*Refuse*: "fixing" the session-wide deny into a silent pass. It is loud on purpose, and
owner-accepted as loud — a broken control must not fail open. That is the silent-absence
hazard NFR5 names.

**3. "It became enforcing and nobody switched it on."**
*Symptom*: a project that had `agent-scope` rules since Task 241 starts denying after an
update.
*Diagnosis*: `--check` prints `UPGRADE NOTE`. `ACTIVATION_DEFAULT` moved `off` → `enforce`, so
having written rules — which explicitly was **not** opting in — now is.
*Resolution*: set `activation` explicitly to whichever you meant. `observe` shows what would be
blocked while blocking nothing, and is the right first step when you are not sure.

**4. "The bound is off on the whole machine."**
*Symptom*: `inert: yes`, or an `activation: off` nobody remembers setting.
*Diagnosis*: the user-global layer was edited to solve a single-repository problem.
*Resolution*: revert the user-global change and put the fix in
`<root>/.cwf/tool-check/agent-scope/settings.local.json` instead.
*Prevention*: the docs name the project-local layer as the **first** choice for exactly this
reason. It is the remedy the security reviewer asked for.

### Troubleshooting guide

| Symptom | Diagnosis | Resolution |
|---|---|---|
| A denial you think is wrong | Read the deny reason. It names the failed layer's provenance and kind, deliberately **not** the key and value that would lift the bound — its reader is the party under restriction | Add a rule in the project-local layer |
| `sha256` violation on a registered file | Drift or tampering | **Surface it.** Never recompute to make it go away |
| Permission wider than recorded | Recorded modes are a **ceiling** | `cwf-manage fix-security` clamps down. Fix on sight |
| A rule you wrote is not in force | `dropped:` line names the lint rule it failed | Fix against L2–L6 in `tool-check-rules.md` |

### Escalation

Single-maintainer project. The escalation that matters is not a tier but a rule: **anything
that would make an integrity or denial signal quieter goes to the owner before it is done.**

## Repairs that must be refused

Stated as a list because each is the tempting move at the moment it is tempting:

1. **A one-button "fix my rules" tool.** The friction is the feature. Tooling that turns a
   denial into a silent pass is the same class as recomputing a hash to clear a tampering
   signal.
2. **Silencing the session-wide deny.** Owner-accepted as loud. See issue 2.
3. **Widening a rule to unblock a reviewer without re-auditing what the wider class admits.**
   `--title-pcre` is the worked example: the class admitted every option the program has while
   the prose claimed "a file path".
4. **Recomputing digests to clear a violation.** Never.
5. **Instructing a reviewer around a denial** rather than fixing the rule. See issue 1.

## Performance

Measured at `g-`, and there is no ongoing concern. p99 **1,153 µs** at 4 rules — 434×
headroom against the budget — and **2,880 µs** at 40 rules, 174× headroom. The cost is per
subagent Bash call and scales with set size, so the headroom is worth re-measuring only if a
set grows past roughly an order of magnitude beyond 40.

`budget-exhausted` reaching a session-wide deny is the backstop, and it is a correctness
mechanism rather than a performance one.

## Documentation

| Surface | What it owns |
|---|---|
| `.cwf/docs/tool-check-rules.md` | **Normative.** The rule contract, L2–L6 lint, the layer provenances |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | What a bounded reviewer does — tiers, the quoted-title clause, the report contract |
| `.cwf/docs/conventions/subagent-tool-selection.md` | Tiers 3–5 under a bounded Bash |
| `.cwf/docs/reference/cwf-markdown-reader.md` | The rule/CLI coupling, the quoted-title narrowing, why `--title-pcre` is excluded |
| `h-rollout.md` § "The five consequences of arming" | What a maintainer meets on the day they seed |

## Success Criteria
- [x] Monitoring defined, stated as manual, with `--check` named as the single command
- [x] Every failure mode tabulated with how to distinguish it from the healthy case
- [x] The two signal-less failures named rather than omitted
- [x] Maintenance schedule defined, including the manual rule-set reconciliation create-once requires
- [x] Common issues documented with resolutions **and** with the repair to refuse
- [x] Performance recorded with headroom, and the condition for re-measuring
- [ ] **Alerting operational** — **NOT MET, and accepted.** Nothing raises an alarm on its own
- [ ] **Validated in force** — **NOT MET.** No host is armed, so none of this has been
  exercised against a live layer. It is derived from the implementation and the test suite

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None. Two success criteria are unticked: there is no alerting and there never
will be under this design, and nothing here has been validated against an armed host because
no host is armed. Both are consequences of the open owner decision recorded at `h-`.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Written, not exercised.** This is a maintenance plan for a control that is switched on
nowhere. Every table entry derives from the implementation, the 28 lint subtests, and the
adversarial exercise at `g-` — not from operating it.

Two entries are stronger than that, because they record things that actually happened during
this task rather than things predicted: the quoted-title denial was found by the owner's own
adversarial commands, and the `--title-pcre` over-admission was found by a reviewer executing
the helper. Both are in the tables as worked examples for that reason.

One entry is weaker than it looks and is flagged: "run `--check` before believing the bound is
in force" is advice nothing enforces, on a command nothing schedules.

## Lessons Learned

**A maintenance plan written for the previous task was not followed on this one.** Task 252's
`i-maintenance.md` says, in its schedule table: *"First two tasks after this merges — compare
the `# window` record against `**Baseline Commit**` deliberately."* Task 253 is the first task
after it merged. Nobody did, and the mechanism had been dead since the first checkpoint. A
scheduled manual check with no artefact and no reminder is a note, not a schedule. The same
weakness applies to every row of the table above, and saying so is more use than repeating the
format and hoping.

**The state file that decides everything is the one nothing can see.** `validate` is
allowlist-based, so it cannot report on a file it does not know about — in either direction.
A control whose configuration is invisible to the integrity system inherits none of that
system's guarantees, however carefully the code around it is hashed.

**Two failure directions need two different postures.** Too narrow is loud but *misattributed*
— it looks like a bad reviewer. Too wide is silent and has no detector at all. Documentation
that treats them symmetrically would be wrong: the first needs a diagnostic rule ("run
`--check` before blaming the reviewer"), the second needs a deliberate exercise, and neither
substitutes for the other.
