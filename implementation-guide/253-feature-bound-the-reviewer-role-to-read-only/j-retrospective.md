# bound the reviewer role to read-only - Retrospective
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-25

## Executive Summary

- **Duration**: 2 days (2026-08-24 → 2026-08-25). Estimated 2–3 days. **On estimate**, which
  is not the interesting number — see § "The estimate was right for the wrong reason".
- **Scope**: the rule set, its home, the lint that keeps it honest, the `--check` reporting
  surface, the documentation and the test suite all shipped. **The arming did not.**
- **Outcome**: **partial, and the unshipped half is the one the owner named.** The task built
  a bound and did not switch it on. `a-task-plan.md` records the owner's ruling verbatim —
  *"`ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the plugin. Both, not either"* —
  and one half shipped.

**Success criteria: 5 of 7 met, 1 partial, 1 not met.**

| # | Criterion (abbreviated) | Verdict |
|---|---|---|
| 1 | A reviewer cannot change the tree **by any means**, including unanticipated ones | **Met** — allow-on-match plus the quote-aware pre-filter refuses the unenumerated case by construction; six owner-supplied adversarial commands denied at five distinct points |
| 2 | A reviewer can still verify a claim against the tree | **Partial** — the read helpers are permitted, but TC-P1's git limb is denied: the shipped set admits no `git log` / `git status` |
| 3 | A refusal says what was refused and how to permit it, without leaving the session | **Met** — and deliberately narrowed: the deny reason names the failed layer's provenance and kind but **not** the key that lifts the bound, because its reader is the party under restriction |
| 4 | **A project that has done nothing is nonetheless bound**, and can determine from one command whether it is | **NOT MET** on the first half; met on the second. `--check` reports the state precisely. The state it reports is `inert: yes` |
| 5 | The permitted set is changeable by a non-maintainer, without editing CwF code, surviving upgrade | **Met** — JSON in a layer the project owns. Survives upgrade *because* the seeder is create-once, which is also why no upgrade can improve it |
| 6 | A project upgrading in can discover it is bounded before being surprised | **Met** — `--check`, `UPGRADE NOTE`, and the five rollout notes |
| 7 | Nothing a reviewer legitimately does is refused, established against **observed** behaviour | **Partial** — the evidence base is prescriptive (derived from what the docs instruct) rather than observed. Recorded at `f-`, not concealed |

## Variance Analysis

### Time and effort

| Phase | Commits | Notable |
|---|---|---|
| a — plan | 1 | Recreated from a `chore`-typed predecessor |
| b — requirements | 2 | FR8 dropped on threat model |
| c — design | 4 revisions | The most-revised phase, by a distance |
| d — implementation plan | 3 revisions | |
| e — testing plan | 3 revisions | |
| f — implementation exec | 1 | Five-lens review, all five returned findings |
| g — testing exec | 2 | Second commit was TC-B4, unblocked by the owner |
| h, i, j | 3 | |

**20 commits over 2 days.** The distribution is the finding: **ten of them are revisions of
plan phases**, concentrated in `c-`. That is not thrash. Every revision came from a review or
an owner ruling landing on a phase that had already been written, and each one changed the
design rather than polishing it.

### The estimate was right for the wrong reason

2–3 days estimated, 2 days spent — but the estimate was for *"the mechanism is built and
tested; this task supplies the rule set"*. What actually consumed the time was neither: it was
the trust model (which layer may widen, which may only narrow), the pattern-lint contract, and
a pre-filter rewrite. The rule set itself — four rules — took almost none of it.

The estimate landing on target while being wrong about the content is worth recording as a
warning against reading it as evidence the model was good.

### Scope changes

**Removed:**
- **FR8, the provenance requirement** — dropped at `b-` on the threat model, with the argument
  recorded (commit `b0516f7`). A clean, argued removal.
- **The L1–L8 pattern-lint set reduced to L2–L6.** Not a de-scope: adopting a stored wrapper
  and a command pre-filter made L1, L7 and L8 unreachable by construction. Fewer rules, same
  property, and the property is now structural rather than checked.
- **DD2 — embedded defaults in Perl — reversed by the owner.** Correct on its own terms:
  *"magic configuration shouldn't be kept in code"*. See § "The reversal that took two other
  requirements with it", because this is the task's central event.

**Added:**
- **`t/agent-scope-lint.t`**, 28 subtests, none of it planned. It exists because the lint
  contract turned out to need one.
- **The quote-aware pre-filter**, replacing a flat byte filter that denied 68 of CwF's own
  shipped headings.
- **The `--check` reporting surface** — `inert:`, `UPGRADE NOTE`, `TRUSTED LAYER DROPPED`,
  dropped-rule lines, `BROKEN CONFIG`, `STALE DISABLE`. Grew from one criterion ("determine
  from one command whether it is bound") into the feature's only observability.
- **A quoted-title instruction clause**, from the owner's own adversarial testing.

### Quality metrics

- **Tests**: 1,461 across 90 files, all passing. 28 new subtests for the lint alone.
- **`cwf-manage validate`**: OK.
- **Performance**: p99 **1,153 µs** at 4 rules (434× headroom), **2,880 µs** at 40 rules
  (174×). Comfortably inside budget at both sizes.
- **Defects found during the task, by who found them**: this is the number worth reading.

| Defect | Found by | Would anything else have caught it? |
|---|---|---|
| Literal `\n`/`\r` control bytes written into a rule | **reading the seeder's output** | No. Every test passed |
| Seeder idempotence broken by a one-sided `->utf8` | `t/tool-check-seed.t` TC-S1 | Yes — the test did its job |
| Flat pre-filter denied 68 shipped headings | executing CwF's own documented invocation | No. Suite green |
| `--title-pcre` admitted while prose excluded it | the **security reviewer**, by execution | No |
| Unquoted single-word title permanently denied | the **owner's** adversarial commands | No |
| `**Review Anchor**` never written since Task 252 | reading, at `h-` | No — and Task 252's own maintenance plan said to check for exactly this |

**Five of six were found by running or reading something, not by a test.** The one the suite
caught was the one where a test already existed for that property. This is the honest shape of
a task whose failure modes are silent, and it is the strongest argument in the file for the
adversarial exercise being a criterion rather than a nicety.

## What Went Well

**The invariant held against the incident.** `a-` was rebuilt specifically because the first
attempt wrote *"a subagent attempting the Task 252 failure … is refused"* — the incident as
the criterion, satisfiable by a git-only rule set. The rewritten criterion 1 asks that an
unanticipated route be refused, and the shipped design satisfies it structurally: allow-on-match
denies the unenumerated case whether or not anyone thought of it. **The single most valuable
thing this task did was rewrite one sentence.**

**Making properties structural rather than checked.** The stored wrapper `\A(?^aa:…)\z` is
written back into `regex`, so lint and matcher bind the same bytes and the `use re '/xms'`
exposure is closed *by construction* rather than by prohibition. That exposure was
**reproduced, not argued** — `use re '/x'` in lexical scope makes bare `\Agit status\z` match
`gitstatus`; the wrapped form does not. Reproducing it retired the prohibition-plus-test option
outright, which is a cheaper way to settle a design argument than debating it.

**The quote walk was attacked, not asserted.** Twelve quoting forms run against `/bin/sh` with
the payload replaced by a marker-creating command. No disagreement between the scanner's quote
state and the shell's. A parser claim that has been executed is worth more than one that has
been reviewed.

**The five-lens review earned its cost at `f-`.** All five returned findings and four of the
five findings acted on were real. Four reviewers independently caught "All success criteria
met" ticked over an unmet criterion — the exact laundering shape this task exists to prevent,
performed by this task on itself.

**The owner's adversarial exercise found what the authors could not.** AC1(a) required the
adversarial commands to come from someone who did not author the rule set, and that condition
was load-bearing rather than ceremonial: six commands found a real defect, in the **opposite
direction** from the one being hunted — a permanent denial rather than an escape.

## What Could Be Improved

### The reversal that took two other requirements with it

**This is the task's central failure and it is a process failure, not a technical one.**

`c-` DD2 embedded the default rules in Perl. That decision was carrying three claims, only one
of which was about where rules live:

1. rules are available from load, so **the plugin is never inert**;
2. therefore **FR7's "install arms" is satisfied** by the install shipping the module —
   `c-design-plan.md:212` says exactly that;
3. therefore **`b-`'s distribution requirement is answered** — every install carries the same
   set, so the per-operator gap `b-` feared does not apply.

The owner reversed DD2 on its own merits, and the reversal is right: *"magic configuration
shouldn't be kept in code"*. But claims 2 and 3 were **load-bearing on the reversed premise
and nothing tracked them**. After the reversal the plugin is inert until seeded, nothing seeds
it, "install arms" is unsatisfied, and `b-`'s distribution answer is simply false. Both were
discovered at `f-`, downstream, by writing the deviations section — not at reversal time.

**A design decision is a node, not a leaf.** Nothing in the workflow asks, when a DD is
reversed, what else was resting on it. DD15 is the smaller worked example in the same shape:
it forbade an `agent-scope` branch in `cwf-init` *because DD2 had no seeder*, and after the
reversal its premise is gone while its prohibition remains, still being cited.

### An owner ruling was reframed as an open decision

The owner's verbatim ruling was *"both, not either"*. By `f-` deviation 5 this had become
*"the question is: does install seed the permitted set, or is manual seeding the shipped
posture? Put to the owner rather than answered here."*

Putting it to the owner is right — a named deliverable is never a unilateral de-scope target,
and it **was** surfaced rather than dropped. But it was surfaced as an *open question* when the
record shows it as an *answered one* whose answer had been invalidated by a later reversal. The
honest framing is: "your ruling was satisfied by DD2; you reversed DD2; the ruling is now
unsatisfied and needs a new mechanism." That is a smaller thing to ask and a more accurate one.

### The evidence base is prescriptive, not observed

Criterion 7 asks for the permitted set to be established *against observed reviewer behaviour
rather than against a description of it*. What shipped was derived from what the docs instruct
reviewers to do. `f-` records this rather than hiding it, but it is exactly the gap that made
the unquoted-title denial possible: the docs say `section "Title" FILE`, so the rule requires
quotes, and no observation would have agreed — a reviewer writing `section Goal README.md` is
following ordinary habit, not the doc.

### Two reviewer reports were destroyed

Re-running `security-review-changeset` overwrote them; the best-practice report was lost
unread. Recorded in BACKLOG. The capture path is monotonic for a *reviewer's own* later
messages but not against a re-run of the harness.

## Key Learnings

### Technical

**Make the property structural and the check becomes unnecessary.** The stored wrapper removed
three lint rules by making their property unreachable. Prohibiting `use re '/x'` and testing
for it would have left a rule that a future edit could satisfy while breaking the property.

**Decide composition over the command, not the pattern.** The flat byte pre-filter inferred
composition from what the pattern looked like and denied 68 of CwF's own headings — CwF's
documented invocation refused by CwF's own control, with a green suite. The quote-aware walk
decides it over the exact command instead.

**Create-once versus merge is a choice between two missing capabilities, not a bug.**
`merge_seed` appends absent ids, so a deleted rule resurrects on every re-seed. Create-once
stops that and gives up the upgrade path. Both halves must be documented or the next
maintainer will "fix" one by reintroducing the other.

**A refusal message has an audience under restriction.** Naming the key and value that lift
the bound is helpful to an author and is a bypass hint to the party being bounded. The
best-practice reviewer caught this and it is a distinction worth carrying to any future
guardrail.

### Process

**A phase set is a quality gate, and choosing it by label bypasses it.** This task exists in
its current form only because its `chore`-typed predecessor had no `b-` and no `c-` — no
requirements phase, therefore no requirement for the design review to check the plan against.
Five plan reviewers examined that earlier plan and none caught the incident-shaped criterion,
**because they reviewed the plan against itself**. Reviewers cannot supply a missing
requirement.

**Two correct instructions, written by different tasks, can silently destroy each other.**
"Stage untracked files at checkpoint time so nothing is missed" and "write the anchor into the
next phase's untracked file" are both right, neither mentions the other, and their interaction
killed Task 252's mechanism on the very next task with no diagnostic beyond a `warn` on a
commit nobody reads.

**A prediction accurate enough to quote deserves a test, not a paragraph.** Task 252's rollout
said of its own feature: *"Nothing will go wrong. It will just quietly not work."* Its
maintenance plan then scheduled the exact check that would have caught it — *"first two tasks
after this merges"* — and this was the first task after it merged. Nobody ran it. A scheduled
manual check with no artefact and no reminder is a note.

**Ticking a box is a claim, and this task caught itself making a false one.** `f-`'s Deferral
Check ticked "all success criteria met" over criterion 4, in the task whose subject is agents
laundering unperformed work into clean verdicts. Four of five reviewers caught it. The lesson
is not "be careful" — it is that the check worked because five independent readers existed.

### Risk mitigation

**Risk 1 (scope drifts back to the incident) was correctly identified and the mitigation
worked.** It is the only high risk that was fully neutralised, and it was neutralised by a
requirement, not by vigilance.

**Risk 2 (an over-tight bound breaks every consuming project) did not materialise — because
the bound is off.** The mitigation was never tested. Recording it as "avoided" would be false.

**Risk 3 (the bound is silently absent) materialised in a form nobody predicted.** The risk
text worried about the harness ceasing to supply `agent_id`/`agent_type`. What actually
happened is that the layer file is never created. Both are "silently absent"; only one was
anticipated, and the mitigation written for it — a positive arming assertion — is precisely
what `--check` provides and precisely what nothing runs.

**Risk 6 (hot-path cost) was over-weighted.** 434× headroom. The mitigation ("measure, don't
invent a threshold") was right and the measurement settled it in one pass.

## Recommendations

### Process improvements

1. **When a design decision is reversed, enumerate what rested on it before accepting the
   reversal.** DD2's reversal silently invalidated FR7's satisfaction argument and `b-`'s
   distribution answer, and DD15's premise. A reversal should be required to state which other
   decisions and requirements cited it. This is the top recommendation and is filed.
2. **A criterion must fail a straw implementation.** *"Would a bound that blocks only the
   observed commands satisfy this?"* is the test that rewrote `a-`, and it generalises: state
   the cheapest implementation that would tick the box and check that it does not.
3. **Never take a task type from a BACKLOG entry verbatim.** `/cwf-new-task` with an explicit
   type bypasses inference entirely. The label decides the phase set, and the phase set is a
   gate.
4. **Adversarial input must come from someone who did not author the thing.** AC1(a)'s
   provenance condition was load-bearing: it found a defect in the opposite direction from the
   one being hunted.

### Tools and techniques

- **Reproduce the exposure rather than arguing about it.** The `use re '/x'` demonstration
  ended a design debate in one test.
- **Execute the parser against the real shell.** Twelve quoting forms against `/bin/sh` is a
  couple of hours and converts a claim into evidence.
- **Read the artefact your generator produced.** The control-byte defect was invisible to every
  test and obvious on sight in the output file.

### Future work

Filed to BACKLOG:

1. **Arm `agent-scope`** — the retired entry's unshipped half, re-filed with the DD2 history
   and the two candidate mechanisms.
2. **`Review Anchor` is never written** (`Very High`, filed at `h-`) — three candidate fixes
   weighed, with a test shape that fails against today's code.
3. **A design-decision reversal has no dependency check** — recommendation 1 above.
4. **TC-R1b is unwritten** — the owner-accepted session-wide deny is documented but unpinned,
   so nothing fails loudly if someone converts it to a silent failure.
5. **The permitted set's evidence base is prescriptive** — replace with observed behaviour, or
   argue the prescriptive base is sufficient and close criterion 7.

Already filed earlier in the task: per-agent scoping via `~/.cwf/tool-check/{slug}/` (the
remedy for rollout note 1), and the destroyed-reviewer-reports entry.

## Status
**Status**: Finished
**Next Action**: Task complete — merge is the owner's, and one decision is outstanding
**Blockers**: None to completing the task. **One decision is outstanding and it is the one the
owner already ruled on**: whether install or `/cwf-init` arms the plugin. Until it is taken,
this release ships a bound that is in force nowhere. That is a defensible state, documented in
four places, and it must not be described as a bound that is on.
**Completion Date**: 2026-08-25
**Sign-off**: Retrospective completed by the workflow; outcomes owner-reviewed

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials

- **Plan chain**: `a-task-plan.md` … `i-maintenance.md` in this directory
- **Plan reviews**: `plan-reviews/design/` (6 revisions × 5 lenses),
  `plan-reviews/implementation/` (2 revisions × 5 lenses)
- **Exec reviews**: `f-` and `g-` § Security / Best-Practice / Improvements / Robustness /
  Misalignment
- **Commits**: `27b4f6e` (a-) … `88cf738` (i-), 20 on `feature/253-bound-the-reviewer-role-to-read-only`
- **Test evidence**: `t/agent-scope-lint.t` (28 subtests), `t/tool-check-seed.t`,
  `t/reviewer-report-contract.t`, `t/pretooluse-bash-tool-check-compose.t`
- **Normative surface shipped**: `.cwf/docs/tool-check-rules.md`
