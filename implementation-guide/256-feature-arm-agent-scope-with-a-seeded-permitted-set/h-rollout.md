# Arm agent-scope with a seeded permitted set - Rollout
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.1

## Goal
Carry FR9 acceptance (b) and (c) — the release-note half of the behaviour-change
notice, and the named populations — and state the rollback route. This phase owns
the **only** copy of the notice that reaches a person on the `cwf-manage update`
path, where the installer is frequently run *by* an agent and stdout lands in a
transcript.

## Deployment Strategy

### Release Type
- **Strategy**: single-step release on the trunk. CwF has no staged deployment
  mechanism to use — there is no server, no cohort, and no fleet. A release is a
  squashed commit on `main` and a `v{major}.{minor}.{task_num}` tag; a host
  receives it when its operator runs `cwf-manage update` or re-runs
  `scripts/install.bash`. Phasing is therefore per-host and operator-driven, and
  inventing a percentage rollout here would be describing a control that does not
  exist.
- **Rationale**: the change is strictly narrowing (see the release note below), so
  the risk it carries is *over*-restriction of bounded subagents, not exposure. An
  over-restriction is visible immediately (a reviewer reports a refused check) and
  is reversible per-project without touching the release.
- **Rollback Plan**: see § Rollback Plan. The operator-facing rollback is a
  one-key edit and needs no new release.

### Pre-Deployment Checklist
- [x] Changeset review completed — 5 reviewers in `f-`, 2 in `g-`; three
      implementation defects found and fixed, all recorded in `f-` § Response.
- [x] All tests passing — `prove -r t/` green, 90 files / 1504 assertions (`g-`).
- [x] Integrity clean — `cwf-manage validate` OK; every edited hash-recorded file
      refreshed in the same commit (AC13).
- [x] Documentation updated — `.cwf/docs/tool-check-rules.md` (five false
      statements corrected), `.cwf/docs/conventions/shell-hygiene.md` (the
      two-corpora note).
- [x] Rollback route documented **and asserted** — the disarm clause is emitted by
      `--check` on an enforcing non-inert plugin and suppressed otherwise
      (TC-U8/U9).
- [ ] **Live acceptance (AC9 / FR8, TC-L1–L5) — NOT OBSERVED.** See § Outstanding
      Gate. This is the one unchecked box and it is not a formality.
- [ ] **AC3 (zero would-be-denials at `observe` across a real reviewer run) —
      RUN, AND FAILED: 13 would-be denials in one reviewer run.** See § Outstanding
      Gate.

## Release Notes

### Behaviour change — bounded subagents are now confined to an allowlist

*This is FR9 acceptance (b): the same statement the seeder prints on the run that
arms, repeated here because on the `cwf-manage update` path stdout may never reach
a person.*

Installing or updating CwF now **arms `agent-scope`**. Bounded subagents — CwF's
reviewer agents and anything else the harness marks as a subagent — are confined
to an allowlist for the `Bash` tool. A command that is not on the list is denied.
Before this release they were not confined at all: `agent-scope` shipped with
`ACTIVATION_DEFAULT => 'enforce'` (Task 253) but no layer file existed on any
host, so its effective allowlist was empty, the plugin went `inert`, and it
abstained — fail-open.

**On almost every host, nothing gained capability**: this narrows what bounded
subagents may run, and the main agent is unaffected.

**The one exception, stated here rather than discovered.** If your project already
carries a *trusted* `{repo}/.cwf/tool-check/agent-scope/settings.local.json` with
its own rules, the effective set becomes the **union** of yours and the shipped
one, not the intersection — `merge_rules` is a union by id across trusted layers
(`.cwf/lib/CWF/ToolCheck.pm:111-126`). For that host the change is a **widening**:
it was enforcing your narrow hand-written set and will now also permit the five
shipped rules. If that is not what you want, disable the shipped ids you do not
want with `"enabled": false` entries, or set `activation` per § The off switch.
This population is small, but an absolute safety claim in a release note is the
wrong place to leave an exception unsaid.

The list is written once, at install, to:

    ~/.cwf/tool-check/agent-scope/settings.json

It is **create-once**: an existing file is never rewritten, merged into, or
resurrected. Deleting a rule is the security-preserving edit for an allowlist, so
a re-seed that put it back would be a silent widening.

**The off switch, both scopes.** If a reviewer is refused something it should be
allowed, reach for `"activation": "observe"` before `"off"` — `observe` records
what *would* be denied and refuses nothing. Put either in:

    {repo}/.cwf/tool-check/agent-scope/settings.local.json   (that project only — start here)
    ~/.cwf/tool-check/agent-scope/settings.json              (this host, every project)

The project-local layer is trusted and outranks the user-global one
(`.cwf/lib/CWF/ToolCheck.pm:343-345`), so a single project can opt out without
disarming the host.

To see what is in force:

    .cwf/scripts/hooks/pretooluse-bash-tool-check --check

**No prompt, no confirmation, no consent gate was added**, and none should be.
Editing a JSON layer file is already the documented way to configure this system;
gating a strictly-narrowing change behind consent would be asking permission to
make the host safer, and would leave every host that never answered unbounded.

### The populations this reaches

*FR9 acceptance (c) asked this phase to name the population whose hand-authored
`agent-scope` rules go from `off` to `enforce` at this release, "since for them
the change arrives without a seeding step". Naming it truthfully means saying
where the requirement's premise does not hold.*

1. **Hosts with no `agent-scope` layer file — effectively every host.** These go
   from fail-open-because-inert to enforcing. They are seeded on the next install
   or `cwf-manage update`, and they are the population the notice above is for.
   They receive it on stdout at arm time (exit `0`).

2. **Hosts that already hand-authored `~/.cwf/tool-check/agent-scope/settings.json`
   with a non-empty rule set. This population does not change activation at this
   release, and the `off`→`enforce` transition FR9(c) anticipated does not occur
   for them.** `ACTIVATION_DEFAULT` has been `enforce` since Task 253 and is
   unchanged here, so a hand-authored layer with rules was *already* enforcing.
   What is true, and is what they are owed: the seeder exits `3`, leaves their
   file byte-identical, prints **no** behaviour-change notice — and prints a drift
   report instead (see § Known Limitation). They will not receive the shipped set,
   including this release's new `mdr-frontmatter` permit.

3. **Hosts with a hand-authored layer whose effective rule set is empty** — no
   rules, or every rule dropped by lint. These remain fail-open: the lockout guard
   abstains on an empty effective allowlist and marks the plugin `inert`
   (`AgentScope.pm:700-703`, `:637`). This release does not change them either,
   and `--check` reports `inert: yes` so the state is visible. The related
   invariant on the untrusted checked-in layer — that it may narrow but never to
   empty, because narrowing to empty is not narrowing but a full disarm — is at
   `AgentScope.pm:578-591`.

4. **Hosts where arming is refused (exit `4`).** Enumerated in the next section.

5. **Hosts carrying a trusted project-local layer with its own rules.** The
   widening exception in the release note above. Pre-release they enforced their
   own set; post-seed they enforce the **union** with the shipped one. This is the
   only population for which this release adds capability, and it was missed in
   the first draft of these notes — found by the rollout robustness review.

6. **Hosts where the seeder never ran at all.** `install.bash:314-330` — if
   `.cwf/scripts/command-helpers/tool-check-seed` is absent or not executable, the
   installer logs a `NOTE`, sets `CWF_AGENT_SCOPE_UNARMED`, and proceeds. This is
   distinct from exit `4`: nothing refused, the arming step simply never happened.
   It is reachable by ordinary permission drift, since the helper is recorded
   `0500` and a drop to `0400` makes it non-executable. The closing summary still
   prints `agent-scope: NOT armed on this host`, so it is not silent — but the log
   level is `NOTE` where the exit-`4` path uses `WARNING`, and the two outcomes are
   equally unarmed. Aligning them is a follow-up, not a change made here.

### The refusal-to-arm population (exit `4`)

`seed-agent-scope` refuses rather than arming when any of these hold. Each is
loud, non-fatal, and does **not** abort the install; `post_install` logs a
`[CWF] WARNING` and the closing summary prints `agent-scope: NOT armed on this
host`:

- **Running under `sudo`** (`SUDO_USER` set). With `env_reset`, `HOME` is
  `/root`, so arming would write the wrong home. Re-run without `sudo`.
- **`HOME` unset, or not resolving to an existing path.**
- **`HOME` not owned by the invoking uid**, or **group- or other-writable**. Note
  the deliberate asymmetry: `HOME` is checked on the **write bits only**, not on
  the full `owned_and_private` predicate. `HOME_MODE 0750` is a shipped default on
  Debian-family systems (`/etc/login.defs`), and gating on group-*readable* would
  have meant the feature never engaged on those hosts at all. This was a live
  defect found by the security reviewer in `f-`, not a hypothetical.
- **An existing component of `~/.cwf/tool-check/agent-scope/`** that is not a
  directory owned by the invoking uid with no group/other bits.
- **An existing `settings.json`** that is not a regular file owned by the invoking
  uid with no group/other bits — including a symlink at that path.
- **The publish `link()` failing** for anything other than `EEXIST`.

Exit `3` (already armed) is **not** in this population: it is the ordinary status
of every re-install and every `cwf-manage update` after the first. The caller
proceeds — the opposite of `3`'s meaning elsewhere in CwF, which is why the
contract is enumerated once in the helper's constants.

### Known Limitation — an already-seeded host goes stale

*FR6 / AC7. Recorded here as a limitation, which is the outcome `b-` explicitly
permits, rather than a reconciliation route.*

Because seeding is create-once, a host armed by an earlier release **never
receives rules added by a later one**. There is no merge and there will not be
one: merging is exactly the resurrection create-once exists to prevent, and it
cannot distinguish "this rule is new" from "the operator deleted this rule".

What the operator gets instead is **detection**. On every exit `3` — which is
every upgrade of an already-armed host, precisely the population and the moment
that matters — the seeder prints a drift report against the shipped set:

    tool-check-seed: drift against the shipped set — N absent, N local,
    N with a differing regex, N with differing guidance
    tool-check-seed:   absent: <shipped ids>
    tool-check-seed:   regex differs: <shipped ids>

Shipped ids are named, because they are ours and naming them is the only way the
operator can act on the counts. **Operator-authored ids are counted and never
named** — echoing them would leak layer content onto a surface an agent may read.
A differing regex is the one that can widen what a bounded agent may run;
differing guidance is cosmetic.

The remedy is manual and deliberate: read the drift report, edit the layer file to
add the rules you want, or delete the file and re-run `seed-agent-scope` to take
the shipped set wholesale — accepting that this resurrects anything you had
removed.

**The report is available on demand**, not only at upgrade time: re-running
`tool-check-seed seed-agent-scope` on an armed host exits `3`, writes nothing, and
prints the same drift. Nothing else in this feature says so.

**What the drift report does not see.** Stated here because both § Monitoring and
the paragraph above lean on it, and its blind spots are not obvious:

- **Activation is never reported.** `agent_scope_drift` reads only the target
  file's `rules` array. A host disarmed to `"activation": "off"` prints an
  ordinary drift report on every upgrade and nothing in it says the host is
  unbounded. Only `--check` distinguishes enforcing from disarmed. Treat the drift
  counts as a *rule-set* signal, never as an armed/disarmed one.
- **Widening in the project-local layer is invisible**, by design
  (`tool-check-seed:427-434`) — the report deliberately never echoes
  operator-authored content. So "a differing regex is the one that can widen what
  a bounded agent may run" is true of the layer the report inspects, and the
  *other* trusted layer is the one these notes tell operators to create.
- **A shipped rule disabled with `enabled: false` reports clean.** The body is
  intact, so `regex` and `guidance` compare equal and the rule counts as present.
  The direction is narrowing, so it is not a security hole, but it is a false
  "clean" on exactly the case the report exists to certify.

## Rollout Plan

There are no cohorts to phase through. What follows is the sequence, not a
percentage schedule.

### Step 1: Merge and tag (human-only)
**Precondition: § Outstanding Gate is closed, or the owner has explicitly accepted
it open.** It is not closed as of this writing, and AC3 has since been observed
*failing*. Do not read this plan top-to-bottom and merge at step 1.

Merge to `main` and tag. **Not to be executed by a model** — see `CLAUDE.md`
§ Versioning. The merge command is suggested in `j-`, not run.

### Step 2: The maintainer's own host — an exit condition, not a note
This host is armed at `activation: observe` by hand, for the AC3/FR8 experiment
(§ Outstanding Gate). **Flipping it back is a required step of concluding that
experiment**, and nothing will remind anyone: create-once means the installer will
never touch the file, and per § Known Limitation the drift report never mentions
activation. Left as it is, the one host running this feature's own author is the
host most likely to be permanently unbounded, and the least likely to be noticed.

### Step 3: Other hosts, on their next update
No action required and no announcement channel exists. Each host arms on its next
`cwf-manage update` or install and prints the notice above.

## Monitoring

### What to watch
- **Refused checks in reviewer output.** The signal that the permitted set is too
  narrow is a reviewer reporting a refused command — not a crash, and not a
  silently substituted read. That reporting behaviour is itself FR8(c) and is part
  of what is still unobserved.
- **`--check` on any host in doubt.** It reports, per plugin: both dispositions,
  activation with its resolving layer, `inert`, per-layer parse status, effective
  and overridden ids, and dropped rules with their lint token.
- **The drift counts on exit `3`**, on every upgrade of an already-armed host.

### Alerting
None, and none is appropriate. There is no telemetry in CwF and adding one for
this would be a larger decision than the feature. The refusal is synchronous and
lands in the transcript of the run that hit it.

## Rollback Plan

### Triggers
- A bounded subagent is refused a command it must be able to run, and the refusal
  causes it to report a check it could not perform (correct) or, worse, to
  substitute a read it did not do (the failure mode FR8(c) exists to detect).
- The permitted set turns out to widen something it should not — a regex matching
  more than its `examples` suggest.
- Arming is found to have engaged on a host it should have refused.

### Procedure — graduated, and no release is needed for any step
1. **`observe`, one project.** Set `"activation": "observe"` in
   `{repo}/.cwf/tool-check/agent-scope/settings.local.json`. Refuses nothing;
   records what would have been denied to
   `${TMPDIR}/<dashified-repo-root>-tool-check/observe.log` (plugin, outcome,
   kind and layer only — never the command). **Activation is read once at session
   start**, so this takes effect in the next session, not the current one.
2. **`observe`, host-wide.** The same key in the user-global layer.
3. **`off`.** Same two scopes. `off` is the blunt instrument and is deliberately
   named second in every surface that offers it. **This is the durable disarm** —
   see the note below.
4. **Delete the layer file.** Returns the host to the pre-release state: empty
   effective allowlist, `inert`, fail-open. **This one undoes itself**: the next
   `cwf-manage update` or install re-arms it, because `post_install` calls the
   seeder unconditionally (`install.bash:314-323`) and there is no tombstone. Use
   it when you *want* to be re-seeded — to take a newer shipped set, per § Known
   Limitation — not as a way to stay disarmed.
5. **Revert the release.** Only for a regression in the *hook*, not for a wrong
   rule set. **Reverting alone does not disarm the host.** User-global layer
   discovery and `ACTIVATION_DEFAULT => 'enforce'` both predate this release, so a
   reverted hook still reads the seeded file, still gets five rules, and still
   enforces. To actually stand down, do step 4 **and** revert, in that order. Note
   also that reverting drops the `->utf8` decode this release added while the
   seeded file is UTF-8 and the shipped `guidance` contains em-dashes, so a
   reverted hook's deny reasons carry mojibake — cosmetic, but expected rather
   than alarming.

**The ladder escalates away from permanence, not toward it.** Steps 1–3 are edits
to the layer file, and create-once means no future upgrade will touch them; they
survive indefinitely. Step 4 is reverted by the next update. Step 5 does not
disarm at all on its own. If the goal is "this host stays unbounded", the answer
is step 3.

### What is *not* a rollback route
Re-running `seed-agent-scope` after moving the file aside. That performs by hand
the resurrection create-once exists to prevent, and without a diff of what came
back. The helper deliberately does not suggest it.

## Outstanding Gate

**AC9 / FR8 (TC-L1–L5) is NOT OBSERVED, and AC3 was unattempted at `g-` time.**
Neither has been argued into a pass, and this phase does not do so either.

`g-` could not run them: activation is read once at session start, so a plugin
armed mid-session is believed-on and absent, and that session deliberately did not
arm the real host because arming is create-once and a test-driven write would have
consumed the maintainer's one write with a fixture's rule set.

Since `g-` closed, the owner has hand-placed an `observe`-mode layer at
`~/.cwf/tool-check/agent-scope/settings.json` (0600) and restarted the session.
`--check` confirms it live: `activation: observe (from user-global)`,
`inert: no`, 5 effective rules. `observe` answers AC3's bar directly — a
would-be-denial count — without needing the payload-capture sink, which records
every Bash command including credentials and remains off.

**AC3 was then run against this very file, and it FAILED.** A single live bounded
reviewer, invoked on `h-rollout.md`, produced **13 would-be-denial records**:

    {"kind":null,"layer":"plugin","outcome":"deny","plugin":"agent-scope"}   ×13

Two conclusions, and they point in opposite directions:

- **FR8's detection half is confirmed live, for the first time.**
  `is_subagent_call` fires on real reviewer traffic. This is what Task 253's TC-V1
  never got to see and what `g-` recorded as `NOT OBSERVED`. The plugin engages,
  the layer is read, the rules compile. That is not nothing.
- **AC3's bar — zero would-be-denials — is not met, and is not close.** Every
  record carries `layer: "plugin"`, the allow-on-match default deny, so these are
  commands matching *none* of the five rules rather than a rule misfiring. At
  `enforce` this run would have been 13 refused checks.

**Which of them are wrong is now measured.** The reviewer's transcript holds
**14** Bash calls; classifying all 14 against the live layer by calling the plugin's
own `load()` and `verdict()` — the whole decision path, not a re-implementation of
its rule loop — gives **0 allowed, 14 denied**. Scored by *intent* rather than
conformance — not "did the bound do as specified" but "should this command have
been refused" — the answer turns on **which gate** refused each one:

- **12 of the 14 never reached the allowlist at all.** `verdict()` runs the
  composition pre-filter before any permit is consulted
  (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:711-721`, and stated in prose at
  `.cwf/docs/conventions/subagent-tool-selection.md:69-76`),
  and twelve commands carry `cd … &&`, `; echo`, `| head` or `sleep 1 && git …`.
  The plugin's reason is explicit — *"no allowlist entry can admit a composed
  one"* — so **widening the permitted set cannot fix any of them.** Of the twelve:
  one (`cd <dir> && wc -l *.md`) is already permitted if written un-composed,
  because `wc-lines` covers exactly it; two are `git diff`/`git log` over source
  history, which additionally need a permit that does not exist; and nine are
  `grep`/`ls | grep`, fully served by the `Grep` tool.
- **2 reached the allowlist.** `cwf-markdown-reader sections` invoked by absolute
  helper path with an absolute file argument — an **instructed** command that
  `mdr-sections` does not admit, and **the one demonstrated width miss**; and
  `sed -n`, correctly denied, with `Read` substituting fully.
Ten of the fourteen have a complete tool substitute (`Grep`, `Read`) and are the
bound working, not a defect — but they are not free: each is a deny-and-retry round
trip at `enforce`, recorded separately in `BACKLOG.md`.

**Provenance, and one gap.** The 14 comes from the **transcript**, not from the
observe sink, which recorded **13** for those 14 calls. The missing record is
unexplained and separately recorded; an undercount reads as "the allowlist is
fine", so the count is quoted with its source. Evidence, scripts and the full
classification are in
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`.

**Three routes to that text are blocked; a fourth was overlooked.** Payload-capture
would supply it and remains off, because it records every Bash command including
credentials. Asking the reviewer what it ran was tried and **the reviewer refused
it**, correctly identifying an instruction arriving in a tool-result block,
claiming to be instrumentation for the very feature under review, as a plausible
injection lure. It was right to, and that remains the sharpest thing this task
produced. But the inference drawn from it here — that the credential-bearing sink
is therefore the only sanctioned route — was wrong. The subagent's own transcript
is returned as `output_file` on every `Agent` spawn and carries every `tool_use`
block with its `input.command`.

**State that route with its bound, never bare.** Read *whole*, a transcript carries
full tool **outputs** and environment paths — a strictly broader payload than the
observe record, which by DD11's design withholds command text deliberately. What
was exercised is narrower: an extractor projecting `input.command` alone. The
route is out-of-repo, agent-authored, quotes reviewed content, and is **data** —
reachable only through that projection, and **never read into an agent's context**.

**This is a gate on the merge, not on this phase**, and it is now a firmer gate
than when this section was first written. The release note, the populations, the
limitation and the rollback route are all discharged above. What a reader of these
notes is owed: the bound is asserted end to end by `t/install-bash-reinstall.t`
TC-S1 on a fresh `HOME`, it has now been watched engaging in a live reviewer run,
and the permitted set it engages with is too narrow for that run by a **measured**
margin — though a **narrower** one than first recorded: 12 of the 14 were refused
for shell composition before any permit was consulted, and exactly one is a
demonstrated allowlist-width miss.

## Success Criteria
- [x] Deployment strategy defined with rationale — and the absence of a phasing
      mechanism stated rather than papered over
- [x] Pre-deployment checklist completed, with **both** unmet boxes left unticked
      (AC9 and AC3 — an earlier draft of this line said "the one", which was a
      miscount in the sentence whose whole job is honesty about the count)
- [x] Release note carries FR9 acceptance (b) — the behaviour change, the
      narrowing, the file, both scopes of the off switch, `observe` before `off`
- [x] FR9 acceptance (c) — populations named, including where the requirement's
      premise does not hold
- [x] Refusal-to-arm population enumerated
- [x] FR6 / AC7 — the already-seeded staleness stated plainly as a limitation,
      with the drift report as its detection
- [x] Rollback plan documented, graduated, and requiring no release
- [x] Next steps suggested

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None for this phase. AC9/FR8 live observation is an open gate on the
merge, carried to `j-`.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
No deployment executed. This phase is documentation: the release note, the
populations, the limitation and the rollback route. Merging and tagging are
human-only actions and are not performed here.

**This phase was reviewed after its first draft and materially corrected.** A
robustness review of `h-` itself returned six findings, all six verified against
source and all six applied:

1. **Rollback step 5 was wrong.** It claimed a reverted hook leaves the host
   inert-safe. It does not — layer discovery and `ACTIVATION_DEFAULT => 'enforce'`
   both predate this release, so a revert alone leaves the host enforcing. The
   plan contradicted its own § populations item 2.
2. **Step 4 is undone by the next update** (`install.bash:314-323`, no tombstone),
   so the ladder escalated *away* from permanence while reading as though it
   escalated toward it. `off` is the durable disarm.
3. **Two populations were missing**, one of them falsifying an absolute claim in
   the release note: a host with a trusted project-local layer gets
   `union(shipped, local)` (`ToolCheck.pm:111-126` is a union by id), which is a
   **widening**. Also the seeder-absent path, distinct from exit `4`.
4. **The drift report has three blind spots** the § Known Limitation leaned on
   without stating: activation is never reported, project-local widening is
   invisible by design, and `enabled: false` reports clean.
5. **Step 2 was a note where it needed to be an exit condition** — nothing will
   ever flag the maintainer's own host, left at `observe`.
6. **A miscount** — "the one unmet box" over a checklist with two.

The other substantive finding is in § The populations this reaches, item 2: FR9
acceptance (c) presumed an `off`→`enforce` transition for hosts with hand-authored
rules, and that transition does not occur, because `ACTIVATION_DEFAULT` has been
`enforce` since Task 253. Those hosts were already enforcing. What they actually
face is silent staleness, which is the § Known Limitation, and the drift report is
what addresses it.

## Lessons Learned
- **A requirement that names a population is worth checking for emptiness.**
  FR9(c) was written from the reasonable assumption that arming flips something
  from off to on for everyone. For the hand-authored population it does not, and
  the real exposure for them — never receiving new rules — is a different problem
  with a different mitigation. Answering the requirement literally would have
  produced a true-sounding sentence about a population of zero.
- **The rollback route is the feature's safety valve, and it was the thing most
  nearly broken — twice.** `f-` finding 2 voided the disarm path with an unplanned
  ownership predicate that looked like hardening. Then this phase's own first
  draft described a rollback ladder whose last two rungs did not do what it said:
  step 5 did not disarm at all, and step 4 was undone by the next upgrade. Both
  were caught by review, neither by test. A rollout plan whose rollback steps are
  themselves unexecuted is a plan with a hole in it, and writing the steps down
  confidently is not the same as checking them.
- **A prose phase needs a reviewer as much as a code phase does.** `h-` carries no
  code and passes no test, so nothing would have gone red for any of the six
  findings. Four of them were falsifiable against source in a single read, and the
  one that mattered most — the union-not-intersection widening — contradicted an
  absolute safety claim in a release note. The phases with no automated gate are
  the ones where review is the only gate.
- **Instrumenting an agent is not free, and the well-behaved response looks like
  refusal.** The cheapest way to learn which commands a bounded reviewer ran was
  to ask it. It refused, on correct grounds: an instruction arriving in a
  tool-result block, claiming to instrument the feature under review, is exactly
  the shape of a lure. The refusal was right and it is also a wall — it means the
  only sanctioned diagnostic for a too-narrow allowlist is the sink that records
  every command including credentials.
