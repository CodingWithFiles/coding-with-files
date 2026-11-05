# bound the reviewer role to read-only - Rollout
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.2
- **Review Anchor**: *none recorded — see § "The anchor this file should have carried"*

## Goal
Define how this change reaches installed CwF projects, what a maintainer must decide before
it can do anything at all, what to watch once it does, and how to withdraw it.

## The anchor this file should have carried

Task 252 shipped `**Review Anchor**` one task ago. **Not one was written during Task 253.**
Every reviewer this task ran fell back to `**Baseline Commit**` and saw the full task window;
`f-` went over cap at 1,150 production lines and deferred its code review as a direct result.

Cause: `cwf-checkpoint-commit`'s `record_anchor` refuses to write into a wf file that is
already tracked. Task 253's a-phase checkpoint (`27b4f6e`) staged **all ten** template files
at once, so every later phase's file was already tracked and the guard fired every time. The
guard's premise — recorded at Task 252 `c-design-plan.md:67` as "untracked at that moment" —
held for Task 252 only because its checkpoints staged one file each.

This is stated here, at the top, rather than in a footnote, for two reasons. It is Task 252's
own predicted failure — *"Nothing will go wrong. It will just quietly not work"* — arriving on
the very next task and found by reading rather than by any signal. And it means **this
release's own reviewer coverage was measured against the wrong window**, which is a fact about
this rollout, not a fact about someone else's task. Filed `Very High`:
*"Review Anchor is never written: the tracked-file guard makes Task 252 a no-op"*.

It does not block this release. Its failure direction is wide, and wide is the safe one.

## Deployment Strategy

### Release Type

**Strategy**: single release — merge to `main`, tag, and installed projects take it on their
next `cwf-manage update`. As at Tasks 251 and 252, the template's Blue-green / Rolling /
Canary options are **not applicable rather than unchosen**: all three split live traffic
across a running fleet. CwF ships instruction documents, helper scripts and a hash manifest
into a checkout.

**Rationale, and it is a different argument again from the previous two.** Task 251 shipped an
indivisible contract; Task 252 shipped something that degraded cleanly and said so. This
release ships something that **does nothing at all until a human runs one command**. There is
no rollout dial because there is no rollout: the artefacts land inert, and the maintainer
arms them. Splitting the release would mean splitting an already-inert change.

That property is the release's headline and its principal risk, in that order.

**What actually ships**:

| Artefact | Change |
|---|---|
| `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` | the plugin: `ACTIVATION_DEFAULT => 'enforce'`, `DEFAULT_RULES`, the stored wrapper, L2–L6 pattern lint, the quote-aware pre-filter, rewritten `load()` / `verdict()` |
| `.cwf/scripts/command-helpers/tool-check-seed` | `seed-agent-scope` — create-once, writes the **user-global** layer |
| `.cwf/scripts/hooks/pretooluse-bash-tool-check` | `--check` reporting: `inert:`, `UPGRADE NOTE`, `TRUSTED LAYER DROPPED`, dropped-rule lines, `BROKEN CONFIG`, `STALE DISABLE` |
| `.cwf/lib/CWF/ToolCheck.pm` | comment recording that `agent-scope` departs from the "`off` for fail-closed / allow-on-match" rule |
| `.cwf/docs/tool-check-rules.md` | the rule contract, the lint rules, the layer provenances |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | bounded-Bash tier guidance; the quoted-title clause |
| `.cwf/docs/conventions/subagent-tool-selection.md`, `shell-hygiene.md` | tiers 3–5 under a bounded Bash; the read-only allowlist seed |
| `.cwf/docs/reference/cwf-markdown-reader.md` | the rule/CLI coupling, the quoted-title narrowing, the `--title-pcre` exclusion |
| `.cwf/docs/glossary.md`, `workflow-preamble.md`, `docs/conventions/cross-doc-references.md` | terminology and the restate-or-cite section |
| `.cwf/security/script-hashes.json` | digests refreshed for eleven entries |
| `implementation-guide/cwf-project.json` | `exclude-paths.review` gains `plan-reviews/**` |
| `t/agent-scope-lint.t` | new, 28 subtests |
| `t/reviewer-report-contract.t`, `t/tool-check-seed.t`, `t/pretooluse-bash-tool-check-compose.t`, `t/tool-check-compose.t` | extended for the new contract |

**Compatibility**: nothing on disk is read differently by an un-upgraded project, because the
only file this feature reads is one that does not exist until seeded.

### Pre-Deployment Checklist
- [x] `prove -r t/` **green — 1,461 of 1,461**, 90 files
- [x] `cwf-manage validate` OK on the committed tree
- [x] Digests refreshed in the same commits as the content edits
- [x] Permissions at the recorded ceiling; `validate` clean
- [x] Documentation updated — `tool-check-rules.md` is the normative surface
- [x] Rollback plan stated and cheap (§ Rollback Plan)
- [x] Monitoring defined, and stated as manual (§ Monitoring)
- [x] AC1(a) adversarial exercise performed by someone who did not author the rule set — six
  owner-supplied commands, five denied at five distinct points, one admitted and verified
  read-only by execution
- [ ] **The feature verified in force** — **NOT MET.** Nothing calls `seed-agent-scope`, so
  the bound is active nowhere. TC-V1's live half is unobserved. The mechanism is tested; the
  *deployment* of it is not, because it has not been deployed
- [ ] **TC-R1b written** — **NOT MET.** The owner-accepted session-wide deny on plugin crash
  is documented but not pinned by a test, so nothing fails loudly if someone converts it to a
  silent failure
- [ ] **AC3 fully met** — **PARTIAL.** TC-P1's git limb is denied; the shipped set admits no
  `git log` / `git status`, diverging from the config baseline's stated minimum
- [ ] **Reviewed against the right window** — **NOT MET**, per § "The anchor this file should
  have carried"
- [ ] **Merged to `main`** — human-only, not performed by this phase
- [ ] **Tagged `v1.1.253`** — human-only, not performed by this phase

Four unticked boxes is more than the previous two releases carried, and they are not the same
kind of gap. Three of them (`in force`, `TC-R1b`, `AC3`) all resolve downstream of **one open
owner decision** — whether anything arms the plugin. Until that is answered there is no host
on which to observe the live half, and the argument about which permits the set should carry
is an argument about a set nobody is using. They are recorded unticked rather than argued
away.

## Rollout Plan

**Two phases, and the boundary between them is a human decision, not a date.**

### Phase 1 — Ship inert (this release)

1. **Merge to `main`** — human-only. Models suggest the command and never execute it.
2. **Tag** `v1.1.253` — human-only, on `main`, per the versioning convention.
3. **Installed projects pick it up** on their next `cwf-manage update`.

**What an installed project sees: nothing.** No behaviour changes. `~/.cwf/tool-check/agent-scope/settings.json`
does not exist, `load()` finds no layer, and every subagent's Bash is exactly as unbounded as
it was before the update. The documentation describing the bound ships and is accurate about a
control that is not switched on — which is itself worth stating, because a doc describing an
inactive mechanism reads identically to one describing an active one.

### Phase 2 — Arm (requires an owner decision, not yet taken)

Running `tool-check-seed seed-agent-scope` writes the user-global layer, and **from that
moment every subagent on the machine is bounded**, with activation `enforce` and no exemption
path. `general-purpose`, `Explore` and `Plan` are judged against a reviewer-shaped allowlist
and will be denied.

Whether `cwf-manage update` or `/cwf-init` should do this seeding is **`f-`'s deviation 5 and
is unanswered**. It is filed `Very High` as *"Arm `agent-scope` with the reviewer allowlist it
ships waiting for"*. Both answers are defensible and neither is this phase's to give:

| Answer | Consequence |
|---|---|
| Install seeds it | The bound is real for everyone on upgrade, including projects that never asked for it, machine-wide |
| Install does not seed it | The bound is real for nobody, and the release is documentation plus dormant code |

There is no third state in this version, because there is no per-project or per-agent opt-in.
Per-agent scoping via `~/.cwf/tool-check/{slug}/` is the remedy and is deferred to its own
backlog entry.

### The five consequences of arming

Carried from `f-` § "Rollout notes owed to `h-`", in its order, because they were written to
be read here.

0. **Nothing is bounded until someone runs `seed-agent-scope`.** Notes 1–5 are all conditional
   on it. Stated first because the first draft of those notes led with note 1 as though the
   bound were already in force.
1. **Once seeded, every subagent is bounded**, `enforce`, no exemptions. Recovery, in order of
   preference: `"activation": "observe"` to see what would be blocked while blocking nothing;
   add the rules you need; `"activation": "off"` last. Put any of them in the
   **project-local** layer — `<root>/.cwf/tool-check/agent-scope/settings.local.json` — when
   the problem is one repository. Editing the user-global file disarms the control on the
   whole machine.
2. **The silently-armed population.** `ACTIVATION_DEFAULT` was `'off'`, and writing rules was
   explicitly *not* opting in. Any project that hand-authored `agent-scope` rules since Task
   241 without an `activation` key becomes `enforce` on this version bump. `--check` detects
   exactly that shape and prints `UPGRADE NOTE`.
3. **A plugin crash denies everyone, deliberately.** `matcher-raised` and `budget-exhausted`
   reach a session-wide deny, the main agent included. **Owner-accepted: a loud failure is
   wanted on a broken ship.** Stated as considered, so the first person to hit it files it as
   a bug rather than "fixing" it into a silent failure — the exact silent-absence hazard NFR5
   names. Recovery is `activation: off`.
4. **The integrity residual.** The operative set lives in an untracked, unrecorded file.
   `cwf-manage validate` is allowlist-based: it checks only recorded paths and never scans for
   unexpected files, so a widening there produces no diff, no hash violation and no validate
   signal. `--check` is the only detector, and it is opt-in.
5. **No guided repair, and no upgrade path for the rule set.** Editing the layer file is the
   escape hatch; there is no tooling beyond the create-once seeder. A later release that adds
   or tightens a rule does **not** reach an already-seeded host, and there is no drift
   detector — the symptom is a bounded reviewer denied mid-review. Reconciliation is manual,
   against `DEFAULT_RULES`.

Note 5's create-once behaviour is deliberate and was chosen over a merge: `merge_seed` appends
absent ids, so a rule a maintainer had *deleted* would resurrect on every re-seed. Create-once
trades a missing upgrade path for a deletion that stays deleted. `t/tool-check-seed.t` TC-A2
pins the half that was chosen.

### The starter layer

The literal path and a minimal starter JSON ship with note 1 — `activation` and `rules`,
**not** `exempt-agents`, which is not a key this release has. A project wanting the bound in
one repository only writes it at
`<root>/.cwf/tool-check/agent-scope/settings.local.json`.

### No data migration

Nothing on disk is rewritten. A rollback cannot lose anything, because nothing was
transformed.

## Monitoring

**Manual, and stated as manual.** CwF has no telemetry and this task adds none. What follows
is what a maintainer actually checks — and the first row is the only one that applies in Phase
1, because the rest presuppose a seeded layer.

### What to watch, and where

| Signal | Where it shows | What a bad reading means |
|---|---|---|
| `inert: yes` | `pretooluse-bash-tool-check --check` | Phase 1's expected reading. In Phase 2 it means the seed did not take, or was removed — the bound is off and nothing else in this table has a referent |
| `UPGRADE NOTE` | `--check` | A hand-authored rule set was silently promoted to `enforce` by the version bump. Note 2 |
| `dropped: <id> (… failed pattern lint: <rule>)` | `--check` | A rule was rejected by L2–L6 and is not in force. A set can lint down to empty, which denies everything |
| `TRUSTED LAYER DROPPED` | `--check` | A layer outside the fixed two-key `trusted_layers()` slice supplied rules and was discarded |
| `BROKEN CONFIG` / `STALE DISABLE` | `--check` | The layer is unparseable, or an `activation: off` is still sitting there long after whatever prompted it |
| Reviewers reporting `state: error` for capability | any review report | A bounded reviewer could not perform a check. Either the rule set is too narrow, or the reviewer is correctly refusing to launder an unperformed check into a clean verdict — read the report to tell which |
| `cwf-manage validate` | any run | A `sha256` violation is drift or tampering. Surface it; never recompute |

### The signal that matters most, and why it is weak

**A reviewer reporting `state: error` because no permitted command could perform its check.**
That is the false-positive channel, and this release's own testing found a live instance of
it: `section Goal README.md` runs by hand and is refused when bounded, because both `section`
rules require a quoted title. Any single-word heading is exactly where the quotes get dropped.

It is weak for the same structural reason Task 252's was, in mirror image. The failure is
**permanent and silent**: it fires every time, forever, and its symptom is a reviewer saying
"check not performed" — which reads as reviewer misbehaviour rather than a narrow rule.
Nobody investigates a badly-behaved reviewer by auditing an allowlist they did not know was
switched on.

The mitigation shipped here is an **instruction**, not a mechanism: `cwf-agent-shared-rules.md`
now says to quote the title even when it is one word, and `t/reviewer-report-contract.t`
asserts that clause so the control cannot be silently deleted. That is the owner's explicitly
provisional ruling — reassess if it produces refusals in practice. The alternative was an
unquoted-title branch, which fixes the denial and widens the audited argument space from "a
quoted title plus files" to "any two-or-more non-option tokens". AC2's whole claim is that the
pattern **is** the argument space, so widening it is not free.

**What has no passive signal at all** is the mirror case: a rule that is wider than its prose
claims. This release already found one — `ARG` admitted `--title-pcre` while the prose excluded
it, caught by the security reviewer through execution, and fixed structurally by refusing a
leading `-` in the argument class. Nothing would have reported it. `--check` reports what is
loaded, not what a loaded rule can reach.

## Rollback Plan

### Triggers

1. **A bounded reviewer is denied a read it legitimately needs**, and the denial is not fixable
   by adding a rule to the project-local layer.
2. **`--check` reports `inert: yes` on a host believed to be armed** — the control is off and
   every report produced since is unbounded.
3. **A session-wide deny fires from `matcher-raised` or `budget-exhausted`** and cannot be
   traced to a specific rule. Note 3 makes this loud on purpose; it is a trigger when it is
   not diagnosable, not when it happens.
4. **The rule set lints down to empty** on a host, denying everything.
5. **`cwf-manage validate` cannot be brought clean** on the registered scripts and docs.

**Not triggers**: a denial that is the control working (a reviewer refused a write, refused a
pipeline, refused an unpermitted helper); `inert: yes` in Phase 1, which is the expected
reading; a `state: error` from a reviewer that correctly declined to launder an unperformed
check.

### Procedure

**Rollback here has two tiers, and the cheap one is almost always the right one.**

1. **Disarm, do not revert.** Set `"activation": "off"` in the layer file, or delete the layer
   outright. The feature is inert again in one edit, no merge, no release. Prefer the
   **project-local** layer if the problem is one repository. This is available on any host at
   any time and needs nothing from the maintainer of CwF.
2. **Revert** only if the code itself is the problem — a crash, a lint that rejects valid
   rules, a matcher defect. `git revert` the Task 253 commit range on a branch,
   `cwf-manage validate`, merge as a normal change. Manifest digests revert with their content
   in the same commits, so `validate` is clean either side.
3. **What a revert leaves behind**: seeded layer files on every host that ran the seeder. They
   are untracked, unrecorded, and no reverted code reads them. Inert, and they are evidence —
   do not sweep them.
4. **What a revert costs**: the documentation goes with it, including the bounded-Bash tier
   guidance and the quoted-title clause, which are useful independent of whether the plugin is
   armed. Consider reverting the code and keeping the docs.
5. **Record** the trigger, the reading, and the rule that fired, so a re-attempt has a test
   case rather than a description.

## Success Criteria
- [x] Deployment strategy defined, with the template's inapplicable options argued out
- [x] The single-release rationale re-derived for this change, not inherited from Tasks 251/252
- [x] Pre-deployment checklist completed — including four boxes honestly left unticked
- [x] Release plan specified as two phases, with the human decision named as the boundary
- [x] All five rollout notes owed by `f-` carried here, in order
- [x] Monitoring defined, stated as manual, with the strongest signal's weakness named
- [x] Rollback plan documented, with disarm-before-revert as the cheap tier
- [ ] **The open owner decision taken** — whether install arms the plugin. Not this phase's
- [ ] **Merged to `main`** — human-only action, not performed by this phase
- [ ] **Tagged `v1.1.253`** — human-only action, not performed by this phase

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None blocking `i-`. One open owner decision gates Phase 2 of the rollout and
three of the four unticked checklist boxes: whether anything arms the plugin. Until it is
answered this release ships inert, which is a defensible state and is documented as such —
but it must not be described as a bound that is in force.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Phase 1 planned, not executed.** Merge and tag are human-only and this phase does not
perform them. The suggested merge command is output at the retrospective.

What this phase did produce, beyond the plan:

**Both gates green.** `prove -r t/` — 1,461 tests across 90 files, all passing.
`cwf-manage validate` — OK. Unlike Task 252, whose checklist caught a genuinely red suite,
this one confirmed what the exec phases had established. That is the ordinary outcome and is
recorded as such.

**One real finding, from reading rather than from a gate.** The `**Review Anchor**` field this
file's own `## Task Reference` should have carried is absent, and so is every other one in
this task. Task 252's mechanism has not written a single anchor since it shipped. Three
independent confirmations: the guard's source, `git ls-files` showing all ten wf files tracked
from `27b4f6e`, and Task 252's own files carrying anchors where Task 253's carry none. Filed
`Very High` with three candidate fixes weighed and a test shape that fails against today's
code.

**The gap between "tested" and "deployed" is this release's whole story.** 1,461 passing tests
describe a mechanism that is switched on nowhere. Both statements are true simultaneously, and
the checklist says so in four places rather than letting the green suite imply otherwise.

## Lessons Learned

**A feature that ships inert needs its rollout written around the switch, not the code.** The
template's three-phase percentage split assumes deployment is gradual and automatic. Here the
only meaningful phase boundary is a human running one command, and the honest structure is two
phases with a decision between them. Writing "Phase 1: 10% of users" would have been filling
in a form.

**Task 252's predicted failure arrived one task later and was still found by accident.** Its
rollout said, of a mechanism whose failure mode is silence: *"Nothing will go wrong. It will
just quietly not work."* It then quietly did not work, on the very next task, and the passive
signal it named — comparing the window to the baseline on purpose — was not checked by anyone.
A prediction that accurate deserved a test, not a paragraph. `t/checkpoint-anchor.t` has 14
subtests and none of them covers the shape that actually occurs.

**Two correct instructions can destroy each other silently.** "Stage untracked files at
checkpoint time so nothing is missed" and "write the anchor into the next phase's untracked
file" are both right, were written by different tasks, and neither mentions the other. Their
interaction has no diagnostic beyond a `warn` on a commit nobody reads. This is the same class
as note 4's integrity residual: the failure produces no artefact, so nothing can be reviewed.

**Recording what a release cannot claim is more work than recording what it can.** Four
unticked boxes, each needing its own sentence about why it is unticked and what would tick it.
The alternative — ticking "all tests passing" and stopping — would have been accurate and
would have left a reader believing the reviewer bound was in force. The suite being green says
nothing whatsoever about that.
