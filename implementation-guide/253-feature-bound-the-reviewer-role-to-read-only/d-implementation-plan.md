# bound the reviewer role to read-only - Implementation Plan
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.1

## Goal

Implement `c-`'s decisions. **Step 2 is a precondition for all of them**: review found that
arming this plugin without it turns a hand-edited typo into a total Bash lockout, main agent
included.

**Revision 2 of this plan** catches up with revisions 2 and 3 of `c-`. The material changes
are Step 4 (the lint is a scanner *and* a probe pass — `c-` overruled the "no state machine"
framing, and L7 is the demonstration of why), Step 7 (five corrections to the permitted set,
three of them corrections to `c-`'s own first list), two new documentation targets, and two
manifest paths the earlier draft did not carry.

**Owner decisions — all seven SETTLED:**

| Decision | Ruling |
|---|---|
| **Where the default set lives** | **Layer file** at `~/.cwf/tool-check/agent-scope/settings.json` and `.cwf/tool-check/agent-scope/settings.json` — the layout `bash` already uses. NOT embedded in code. A seeder is back in scope for writing it; DD15's ban on drive-by `cwf-config`/`cwf-init` edits still stands |
| **Per-agent rules (`exempt-agents`)** | **Deferred to a later task**, to be done by matching rules against an agent **slug directory** (`~/.cwf/tool-check/{slug}/`). Not built here, and no one-off key built either — the slug directory subsumes exemption |
| **Activation** | **`enforce`, on by default.** No observe-mode first release |
| **The escape hatch** | **Not built.** DD2's reversal supplies most of it (the file now ships at a known path); `h-` records the remaining gap as a known limitation |
| **`permissions.deny` tier** | **Declined.** Review agents cannot write files — that is the point. The `Write`/`Edit` residual is unreachable for the population this task bounds; it stays in Constraints with the refusal recorded |
| **A check a reviewer cannot perform** | **Escalate.** Return a "needs human review" disposition naming the claim and the capability it needed. No `cwf-regex-probe` |
| **`matcher-raised` / `budget-exhausted` lockout** | **Ship it, deliberately.** A plugin bug that denies everyone is a loud failure, and loud is wanted. No containment work; `ToolCheck.pm` and the hook stay unchanged. `h-` records it as considered, so nobody "fixes" it into a silent failure |

**All seven are settled — this table is a record, not a queue.** `f-` does not reopen any of
them. Full reasoning and consequences: `c-` § "Owner Decisions — SETTLED".

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Tests sit **beside the change that invalidates them**, not in a terminal test step. An earlier
draft of this plan put every test six steps after the change that turns the suite red, which is
precisely the pressure that produces "adjust the numbers until green" — the outcome this plan's
own Scope Completion section warns against.

## Files to Modify

### Primary Changes

- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` — the `$err` containment fix (Step 2), the
  embedded defaults layer (Step 3), the scanner + probe pass (Step 4), `exempt-agents`
  (Step 5), `ACTIVATION_DEFAULT => 'enforce'` (Step 6). **No `permissions` key** in the
  manifest — it is a `use`d module at mode `100644` like its siblings; do not chmod it
  executable.
- `.cwf/scripts/hooks/pretooluse-bash-tool-check` — `run_check` reporting only (Step 8). The
  hot path is untouched. Restore the **recorded** mode after editing, never a bumped one.

### Supporting Changes

- `.cwf/lib/CWF/ToolCheck.pm` — **comment-only**, and revision 3 is what keeps it that way:
  dropping the probe pass (Step 4) removed the one change that would have forced a code edit
  here, since `load_layer:93-96` builds each entry from a closed key list and would have
  discarded `examples`. It must not be missed:
  `:305-309` is the single-sourced statement of which activation default each disposition
  takes — "`off` for a plugin that is fail-closed or allow-on-match (it ships inert and must
  be opted into)". `agent-scope` is both, so DD6 falsifies that sentence at its authoritative
  site. No code changes here; `rule_matches` and the entry shape are used as documented.
- `.cwf/docs/tool-check-rules.md` — four falsified statements plus DD15's hand-author clause
  (Step 9). **Not** hash-recorded — see Note 1.
- `.cwf/docs/conventions/shell-hygiene.md` — the bounded-agent scratch carve-out (DD4).
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — DD8's reporting clause, **including DD14's
  unattempted case** (Step 9).
- **`.cwf/docs/conventions/subagent-tool-selection.md`** — new in this revision. `c-`'s
  Evidence-method source 2 and its Validation checkbox require the tier-ladder consequence to
  be written somewhere binding; this is that place (Step 9).
- **`.cwf/docs/reference/cwf-markdown-reader.md`** — new in this revision. `c-` correction 1
  requires the permit↔CLI coupling recorded where that helper's decisions already live
  (Step 9).
- **`.cwf/docs/skills/workflow-preamble.md`** — new in revision 4. DD16's rule, its test, the
  data-not-instruction line, and the H1 correction (Step 1). **Not currently in the manifest —
  this task adds it**, unlike every other entry below, which are refreshes.
- **`.cwf/docs/glossary.md`** — new in revision 4. The `section citation` entry (`:378-402`),
  amended here rather than deferred because it is the *definition* and the only **shipped**
  one (Step 1).
- **`docs/conventions/cross-doc-references.md`** — new in revision 4. Rows `:17`–`:19` and the
  precedence paragraph `:23-30` (Step 1). Maintainer-tier, **not** hash-recorded and not
  shipped — `install.bash:33-34` never copies `docs/`.
- **`docs/conventions/design-alignment.md`** — new in revision 4. Section 5's scope extension
  (Step 1). Maintainer-tier, not hash-recorded.
- `.cwf/security/script-hashes.json` — **nine** recorded paths, not seven. The seven carried
  from the earlier draft — `AgentScope.pm` (`:224-227`), `pretooluse-bash-tool-check`
  (`:434-435`), `ToolCheck.pm` (`:220-223`), `cwf-agent-shared-rules.md` (`:67`),
  `shell-hygiene.md` (`:127`), `subagent-tool-selection.md` (`:132`) and
  `cwf-markdown-reader.md` (`:147`) — plus `glossary.md` (a refresh) and
  `workflow-preamble.md` (**a new entry**). Verify each at execution time rather than trusting
  this list: `c-` revision 6 requires the set to be **derived from Component Overview**, because
  the hand-maintained count in DD3 had already gone stale at "four" while Component Overview
  carried nine. This bullet is the same hazard one file down — treat it as a checklist to
  confirm, not a source of truth.
- `t/tool-check-compose.t` — repairs and additions, distributed across Steps 2–5.
- **`t/pretooluse-bash-tool-check-compose.t`** — the *hook-level* agent-scope suite, missed by
  the earlier draft. Two of its subtests break under DD2/DD6 (Step 3).
- `t/pretooluse-bash-tool-check.t` — the `--check` four-state assertion FR7 owes (Step 8).
- `BACKLOG.md` — Note 1's decision, recorded durably rather than in a plan nobody re-reads.

**Not touched**, each with its reason stated rather than assumed:

- `.cwf/scripts/command-helpers/tool-check-seed` — DD2's reversal removed it, and **DD15
  extends the prohibition to the two skills that expose it**: no `agent-scope` branch in
  `.claude/skills/cwf-config/SKILL.md:58` or `.claude/skills/cwf-init/SKILL.md:149` either.
  All three are the same surface; a helpful drive-by in any of them is work the successor task
  must unpick. See Step 9's closing checkbox.
- `.cwf/lib/CWF/Common.pm` — DD4 refused only `scratch_parent`/`path_contained`. NFR3 also
  names `reviewer_and_family_from_agent_type`, and this plan does not use it; Step 5's *Owner
  option* records why, so the roster is declined explicitly and not dropped by omission.
- **`.cwf/docs/skills/security-review.md` — see Note 2.** This is a change the earlier draft
  would have made on `c-`'s instruction and should not.

**Note 1 — `.cwf/docs/tool-check-rules.md` is not in the hash manifest.** CwF's rule is that a
doc which *binds agent behaviour* is in effect a script and must be registered; this one is
user-facing configuration documentation and binds nothing at runtime, so the omission is
probably correct. It is a decision rather than a defect, so it goes to `BACKLOG.md` in this
phase's commit — a flag recorded only in a plan file is a flag that evaporates.

**Note 2 — DD13's degradation path is half already-shipped and half a conflict with the
existing contract.** `c-` DD13 states that "an absent or empty changeset file is `state:
error`, never a clean verdict over an empty artefact", and asks `e-` to assert it. Read
against `.cwf/docs/skills/security-review.md`, that splits in two:

- **Absent / unreadable: already implemented, nothing to build.** `:268` states that a helper
  exit `1` — "any construction failure, including an uncreatable scratch dir, a `.out` write
  failure" — "is surfaced as `error` — never silently read as an empty 'no findings'
  changeset". The reconcile line at `:491-505` independently reports
  `changeset-context: present | absent | unreadable` and `:503` forbids recording the review
  clean on the strength of an absent block. `e-` asserts the existing behaviour; `f-` writes
  nothing.
- **Empty: `c-` would reverse a considered decision, and the reversal is refused here.** The
  same paragraph at `:268` says: "An empty changeset is **not** an error: the helper writes an
  `.out` file carrying the context block and nothing else, prints the confirmation with count
  0 … and the exec SKILL reads `**State**: no findings` (`no findings: empty changeset`) from
  the count, not from empty stdout and not from the file's size." That is deliberate, it is
  load-bearing (`:239-244` explains why the block is emitted even on an empty body, precisely
  so that `wrote 0 lines` remains a *reliable* empty signal), and DD13 offers no argument
  against it — the clause reads as written without the file open.

  Making an empty changeset an error would fire on every clean run of a phase that changed
  nothing in scope, which is the false-positive direction on a security signal. **`f-` makes
  no change here.** This is a correction owed back to `c-` DD13, and it is surfaced to the
  owner rather than silently absorbed.

## Implementation Steps

### Step 1: The reference convention (DD16), then patterns

**Owner-directed: this lands before any other change.** It governs how every subsequent
artefact in this task is written, and Step 9 makes further documentation edits — landing the
convention first means those are authored in the new form rather than converted afterwards.

This does **not** displace Step 2, which remains the first change to **code** and the
precondition for arming the plugin. The two coexist because they are about different things:
this step is documentation-only, touches no plugin path, and cannot interact with the
fail-closed verdict. Both are "first"; neither claim is weakened.

**Scope — the owner re-ruled this at `c-` revision 6 after it was re-priced.** DD16 ships its
rule and its test. It does **not** ship the `CWF::Validate::SectionRefs` alternation, the
`plan-mechanical-check` reference resolver, or the citation conversions: those moved to the
`BACKLOG.md` entry "Purge the section-sign citation notation from the live surface". **No
hashed executable changes for DD16, and no tests are owed by it.**

Nothing in this task converts a citation, which is what makes the deferral safe — no CwF-owned
reference moves out of `cwf-manage validate` coverage. Do not "helpfully" convert citations in
passing; that is the drive-by DD15 forbids in a different file, and it would create exactly the
coverage gap the deferral avoids.

- [ ] **`.cwf/docs/skills/workflow-preamble.md`** — add the rule **and its test** as an **own,
      unconditional section after Step 4**. Not nested under Steps 2–4: those concern
      hierarchical **parent-task** inheritance and Step 2 is gated `If subtask (not top-level)`,
      so a rule anchored there would not fire on a top-level task — the population that produced
      the defect. All ten phase skills read this file.

      The rule, restated in full because it is what the reader must execute:

      > **Restate what the reader must execute. Cite the demonstration that established it.**
      > Test: if the earlier file changed, would a stale copy here be **wrong** (→ cite) or
      > merely **less complete** (→ restate)?

      With its three clauses, all three restated rather than cited — each is a prohibition, and
      DD16 clause 1 says a prohibition cut to a citation reads as *permitted*:
      1. A prohibition is a decision, not rationale — restate it in full.
      2. Every citation carries a one-line gist of what it points at.
      3. A correction's **imperative** is restated; its **demonstration and evidence** are cited.

      And the data-not-instruction line: **a citation is a navigation aid, not an instruction.**
      A link target in a wf file is authored by the previous phase's model and read by ten
      reviewers told to follow it, so it selects which file a reviewer opens next. A target
      outside this repo or outside this task's reach is a **finding, not a fetch**.
- [ ] **Amend that file's H1 in the same edit.** It reads `# Workflow Preamble (Steps 1-4)`,
      which a new non-step section after Step 4 makes false. There is already a `## Status
      Field` section past Step 4, so the title was drifting before this change.
- [ ] **Register `workflow-preamble.md` in `.cwf/security/script-hashes.json`.** It binds agent
      behaviour and already carries a command-injection guard at `:18-24`; prose that binds
      agent behaviour is in effect a script for manifest purposes. Step 11 does the refresh.
- [ ] **`.cwf/docs/glossary.md`** — amend the `section citation` entry (`:378-402`). It
      **defines** the retired form and says `path#anchor` is preferred only for *ordinary*
      references; both are inverted. This is **not** deferred to the purge task, because it is
      the *definition* rather than an occurrence, and because it is the only **shipped**
      statement of the rule — `scripts/install.bash:33-34` never copies `docs/`, so leaving the
      glossary alone would ship every consuming project the retired form as the rule.
      Hash-recorded; Step 11 refreshes it.
- [ ] **`docs/conventions/cross-doc-references.md`** — the markdown-link rule for section
      references. The amendment scope is rows `:17`, `:18`, `:19`, **`:20`** and the precedence
      paragraph `:23-30` — each replaced, or explicitly kept with a written reason. **`:20` is
      the row that states the retired form as the *preferred* one for the partial-read case**,
      so amending the glossary while leaving it in place would leave the maintainer-tier
      convention contradicting the shipped definition — the mirror image of the defect this
      edit exists to close. Revision 4 named `:20` only in the argument *against* replacing it
      alone and then dropped it from the list, which is how it went missing. `:19` carries the
      backticked `` `path#anchor` `` form; `:18` gives the intra-task form as a bare backticked
      filename and so never sanctions the form this task uses most; `:17` sanctions free link
      text. Maintainer-tier and not shipped, which is correct: it governs CwF's own source.
- [ ] **State the interim coverage gap where the deferral is argued.** "Nothing in this task
      converts a citation, so nothing leaves `cwf-manage validate` coverage" is true of
      *conversions* and silent about *new* references. The targets above and in Step 9 —
      `workflow-preamble.md`, `glossary.md`, `tool-check-rules.md`, `shell-hygiene.md`,
      `cwf-agent-shared-rules.md`, `subagent-tool-selection.md`, `cwf-markdown-reader.md` — are
      **all inside `SectionRefs`' scanned tree** (`:176-178`), so every new-form section
      reference authored there is unvalidated until the deferred alternation ships. Record it
      in the `BACKLOG.md` entry (done) so the successor task is not the first place anyone
      notices, and do not restate the deferral as though it were complete coverage.
- [ ] **`docs/conventions/design-alignment.md`** — extend section 5's scope from skills/docs to
      wf-step files. DD16 **extends** this rule; it does not stand up a parallel one beside it.
      Section 5 already records the Task 237 instance of the same failure.
- [ ] **The link-text rule reads "names the heading", not "equals the heading".** An abbreviated
      link text that identifies one heading uniquely is conforming — `[Step 7]` against "Step 7:
      Derive and audit the permitted set (FR10 + AC2)" is fine, and
      `cwf-markdown-reader section` already matches case-insensitive substring. What is not
      conforming is link text identifying **no** heading, or **more than one**. Equality would
      condemn seven references in `c-` itself; uniqueness-as-a-checker would fire permanently on
      the five `### Security Review` headings the plan-review skill produces, one per round.
      **Not machine-enforced in this task** — that is why the checker is deferred, not merely
      when.

**Then patterns — read before writing:**

- [ ] Re-read `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` end to end. Every code change lands
      here, and its comments carry reasoning the changes must not silently contradict.
- [ ] Re-read `evaluate_plugin` (`.cwf/scripts/hooks/pretooluse-bash-tool-check:329-368`) —
      Step 2 exists because of what `:364-366` does.
- [ ] Re-read `load_layer`, `merge_rules`, `trusted_layers` and `resolve_activation`
      (`.cwf/lib/CWF/ToolCheck.pm:66-126`, `:189-193`, `:322-357`).
- [ ] Re-read `run_check` (`.cwf/scripts/hooks/pretooluse-bash-tool-check:506-632`); the two
      insertion points are the effective-rules loop at `:614-617` and the `Effective active`
      line at `:561-563`.

### Step 2: Contain a trusted-layer load failure — **do this first**

**The defect, confirmed in source.** `evaluate_plugin` discards the plugin's computed verdict
when a layer failed to load and the plugin is fail-closed:

```perl
if ($lerr && $pkg->FAILURE_DISPOSITION eq 'closed') {
    return (verdict_incomplete($pkg->PLUGIN_ID, $lerr->{kind}, $lerr->{layer}), $state);
}
```
`.cwf/scripts/hooks/pretooluse-bash-tool-check:364-366`

`AgentScope::verdict`'s `is_subagent_call` abstain never runs on that path.
`normalise_verdict` maps closed + `incomplete` to `deny`, `ALLOWS_REPEAT_BYPASS => 0` blocks
the hatch, and `enforce` leaves it standing. So **one unparseable trusted layer denies every
Bash call in the session, main agent included** — and the file Step 9 documents as the place
to hand-edit widenings is exactly how a project reaches `unparseable`.

That destroys the guarantee `AgentScope.pm:164-168` and `DENY_REASON` both rest on, which is
what justifies this plugin having no bypass hatch. Today the path is dead because the plugin
ships `activation: off`; Steps 3 and 6 make it live in every install. **Arming the plugin
without this fix ships a lockout primitive.**

DD15 sharpens the stakes: Step 9 now *instructs* the user to hand-author that file, so the
route to `unparseable` goes from "possible" to "documented".

- [ ] Change `AgentScope::load` to stop returning `$err` for a trusted-layer read/parse
      failure. Record it on the state instead (e.g. `$state->{load_failures}`).
- [ ] **Drop the layer and let the ordinary allow-on-match path run** — do **not** add a
      blanket deny for in-scope subagent calls. Revision 2 specified that blanket deny and it
      was wider than the failure it contains. Work through what a dropped trusted layer
      actually costs: a lost `rules` block *narrows* the allowlist; a lost `activation` reverts
      to `ACTIVATION_DEFAULT`, which after Step 6 is `enforce`; a lost `exempt-agents` bounds
      *more* agents. Every consequence already falls toward the bound, and a non-matching
      command still denies through `DENY_REASON` on the ordinary path. The blanket deny bought
      no safety and converted "some subagent commands still work" into a whole-session subagent
      Bash outage, reachable from one typo in the file Step 9 now *instructs* users to author —
      the same hazard this step exists to remove, narrowed from all agents to all subagents
      rather than removed.
- [ ] This is then genuinely the treatment `load()` **already gives** checked-in layer failures
      at `AgentScope.pm:86-102`: it drops the layer and denies nothing extra. Revision 2 cited
      that precedent while doing the opposite — if a blanket deny is ever reinstated, it needs a
      justification other than this precedent.
- [ ] **Augment the deny reason** when `$state->{load_failures}` is non-empty, so an ordinary
      no-match deny names the layer that did not load. **DD11 discipline applies to this reason
      as it does to DD12's** (Step 4): interpolate only the fixed provenance token
      (`project-local` / `user-global`) and the kind constant — **never** the JSON parser's
      error string, which quotes surrounding file bytes and would put layer content into a deny
      reason that reaches LLM context.
- [ ] Keep the change inside `AgentScope.pm`. The hook's hot path is not modified.
- [ ] **Pin the gate order in `verdict()`**, and cross-reference it from Steps 4 and 5.
      Today: `is_subagent_call` (`:181`), empty-allowlist lockout guard (`:188`), no-command
      (`:194`). Step 5 inserts an `exempt-agents` abstain and Step 4 inserts a drop-to-empty
      deny; neither is meaningful until the order is fixed. Required order and the reason for
      each: `is_subagent_call` first (scope), then `exempt-agents` (an exempt agent is
      out of scope by configuration, and must keep working *especially* when the config is
      broken — that is when an operator most needs an unbounded agent to repair it), then
      Step 4's drop-to-empty deny, then the lockout guard, then no-command. One test per
      ordering claim.
- [ ] **Test**: trusted layer `unparseable` + main-agent payload ⇒ **allow**; same layer +
      subagent payload running a permitted command ⇒ **allow** (the surviving rules still
      match); same layer + subagent payload running a non-permitted command ⇒ deny, with the
      reason naming the failed layer. The existing suite only exercises the main-agent
      assertion on the healthy path.

**Two routes to the same session-wide deny are NOT closed by this step, and that must be
stated rather than left implied.** `normalise_verdict` (`.cwf/lib/CWF/ToolCheck.pm:419-427`)
converts **any** `incomplete` to `deny` under `failure_disposition => 'closed'`, with no
payload in scope, so `is_subagent_call`'s abstain never runs for any kind. This step removes
only the `$lerr` route at `pretooluse-bash-tool-check:364-366`. The `unless ($done)` branch at
`:345-358` reaches the identical outcome for **`matcher-raised`** and **`budget-exhausted`**.

- Dropping the probe pass (Step 4) removes the only per-call work this plan was going to add
  inside the alarmed region, which materially reduces the `budget-exhausted` route — but does
  not eliminate it, since the scanner still runs per invocation (`load()` is called at
  `pretooluse-bash-tool-check:337`).
- `matcher-raised` is bounded only by Step 4's "the pass must be total" **discipline**, and a
  discipline is not a bound.

**SETTLED — ship both routes, deliberately.** The owner ruled: **a plugin bug that denies
everyone is a loud failure, and loud is what you want on a broken ship.** No `in_scope()`
predicate, no containment work; `ToolCheck.pm` and the hook stay unchanged, and `c-`'s
comment-only declaration holds.

**`h-` must record this as a considered acceptance, not leave it to be met cold.** Otherwise
the first person to hit it files it as a bug and someone "fixes" it into a silent failure —
turning a loud signal into the exact silent-absence hazard NFR5 names. State the trade: a crash
or timeout in the checking code denies **every** caller including the main agent, and the
recovery is `activation: off` in the layer file DD2 now ships at a known path.

`e-`'s TC-R1b stays a **characterisation** test — it asserts the lockout happens, because that
is now the intended behaviour rather than a defect awaiting a fix.

**The analysis below is retained** as the record of what was weighed and priced.

**Superseded framing (sixth owner decision).** Revision 4 posed this at
"`evaluate_plugin`/`normalise_verdict`", and half of that was unanswerable:
`normalise_verdict($verdict, $spec)` (`ToolCheck.pm:413-414`) **takes no payload**, as this
step says two paragraphs above, so it cannot scope anything. Only one of the two named sites is
real.

**Option A — an `in_scope($payload)` predicate on the plugin contract, consulted in
`evaluate_plugin` before the alarmed `eval` at `pretooluse-bash-tool-check:336-341`.**
`AgentScope::is_subagent_call` (`AgentScope.pm:69-74`) already *is* that function, and its
failure to run is the entire defect. Cost: one method on the contract, one call site, one test
per kind. It contains **all four** incompleteness kinds at once — `$err`, `matcher-raised`,
`budget-exhausted` and the two config kinds — where a per-kind containment would need
revisiting for every new `KIND_*`. Every future fail-closed plugin then gets scope containment
for free.

**Option B — ship the two routes knowingly** and record them in `h-`.

Either way this does **not** replace Step 2's `load_failures` work: for an *in-scope* subagent
an unparseable trusted layer must still drop the layer and let allow-on-match run. That is
Step 2's other half and it stands.

Option A modifies `ToolCheck.pm` and the hook, which `c-` declares unchanged — but so does the
general fix already being put to the owner, so this is the same scope with a smaller and more
testable mechanism, not new scope.

### Step 3: The defaults layer file (DD2, as the owner overturned it)

> **Read this before the checkboxes below — they describe the superseded embedded-layer
> design.** The owner ruled the defaults ship as a **layer file** at
> `~/.cwf/tool-check/agent-scope/settings.json` and
> `.cwf/tool-check/agent-scope/settings.json`, matching `~/.cwf/tool-check/bash/settings.json`,
> which exists on disk today. `load()` reads it through the ordinary layer path; there is no
> synthetic embedded provenance.
>
> **What `f-` must carry across from the superseded design:**
> - **`merge_seed`'s deletion asymmetry is now a live hazard, not a rejected column.** It skips
>   ids that are present and appends ids that are absent (`ToolCheck.pm:221-240`), so a permit
>   **deleted** from the layer file is silently re-added by the next upgrade. Deletion is the
>   security-preserving edit for an allowlist, so this asymmetry runs the unsafe way. Whatever
>   writes the defaults must not re-add a removed id — settle that before writing the seeder,
>   and test it.
> - **`tool-check-seed` is hard-coded to `bash/` at seven path sites** across four subs
>   (`ensure_parent:122`; `effective_active:164`, `:167`, `:169`; `cmd_seed:177`, `:178`;
>   `cmd_toggle:210`) plus the header contract at `:16-17`, and `merge_seed` merges a rules
>   array only. That is the real build cost of this ruling, and it was measured during the
>   original comparison rather than guessed.
> - **The integrity residual is now the accepted one.** The operative set lives in an untracked,
>   unrecorded file; `cwf-manage validate` is allowlist-based and cannot see a widening there.
>   `--check` is the only detector. Say so in `h-` and at the point the file is documented.
>
> `DEFAULT_RULES` may survive as the source the seeder writes **from**. It is not what `load()`
> reads, and no code path may treat it as the effective set.

**Superseded checkboxes, retained for their per-item reasoning:**

- [ ] Add `DEFAULT_RULES` to `AgentScope.pm` — an arrayref of
      `{id, guidance, regex, examples}`. **`examples` is the audit artefact, not a loader key**:
      Step 4 no longer requires it and `load_layer` builds each entry from the closed list at
      `ToolCheck.pm:93-96`, so the key is stripped at load. Do NOT re-derive a
      reject-on-missing-`examples` rule — revision 3 established that it would empty `rules`
      and silently disarm the plugin under `enforce`. `e-` asserts `examples` by reading
      **`DEFAULT_RULES` directly**, never the loaded `rules`, and asserts a non-zero count
      before iterating: over the loaded structure the key is absent, the loop body never
      runs, and the test passes green over nothing.
- [ ] In `load()`, prepend `{ provenance => 'embedded', decoded => { rules => DEFAULT_RULES } }`
      so it is lowest precedence and a trusted layer's same-id entry replaces it in place.
- [ ] Confirm three interactions rather than assuming them:
      - `load_layer`'s checked-in `perl` drop keys on `'checked-in'`, so `embedded` is
        unaffected. The defaults are `regex`-only regardless.
      - `resolve_activation` reads only named provenances, so `embedded` cannot set activation.
        Intended — DD6's code default stays the single authority.
      - The checked-in intersection must operate on the merged set *including* the embedded
        rules; a checked-in layer narrowing the defaults is legitimate and supported.
- [ ] **Write down, in the file, the narrowing asymmetry this creates.** `enabled: false`
      disables a default **only from a trusted layer**, which reaches `merge_rules`. The
      checked-in path never does: `AgentScope.pm:117` builds its keep-set as
      `grep { !$_->{disabled} }` and then intersects. So from a repo-side file the operation is
      **intersection, not subtraction** — dropping one default means enumerating every default
      you keep, and a checked-in file containing *only* disable directives yields an empty
      keep-set, trips the "narrow, but not to nothing" guard at `:140`, and is a **silent
      no-op**. Academic while the embedded set was empty; ordinary now.
- [ ] **Ids are a compatibility surface, and the rule goes in the file beside them** (DD2, new
      in `c-` revision 2). The narrowing durability that justified rejecting seed-and-copy —
      `{"id": …, "enabled": false}` surviving upgrade — holds *only* while the embedded default
      keeps the same `id`. Renaming one silently voids every existing disable and re-widens the
      operative set, with no diff in the consuming repo to review. So: **an embedded id is
      never renamed and never reused, and a retired permit stays present and disabled rather
      than being deleted.** Step 8 item 3a makes the stale case visible; this comment is what
      stops it being created.
- [ ] Note the consequence for the lockout guard: the plugin is no longer inert on a clean
      install, so `:188` is reachable only when every embedded default has been disabled or
      dropped. The guard stays.

**Test repairs — beside the change, not deferred.** Two files, and the earlier draft named the
wrong subtest in one of them:

- [ ] `t/tool-check-compose.t`
      - **TC-11** (`:209-220`) asserts `load([])` yields an empty allowlist that abstains.
        With defaults, `load([])` returns them. Rewrite it to test the lockout guard where it
        lives — `verdict()` against a state with `rules => []` — and add a *new* case asserting
        `load([])` yields the embedded set. Do not delete the guard's coverage along with the
        inverted assertion.
      - **TC-12b** (`:273-287`) asserts `scalar @{rules} == 1` with no parsed checked-in layer;
        embedded rules join the merge, so this expectation moves. **TC-12 (`:252-271`) does
        not** — it asserts `is_deeply(\@ids, ['a'])` *after* a checked-in intersection, which
        discards every embedded id. The earlier draft had this backwards; re-derive, do not
        adjust numbers until it passes.
- [ ] `t/pretooluse-bash-tool-check-compose.t` — the hook-level suite, absent from the earlier
      draft entirely:
      - `:308-316` writes `[]` with `activation => 'enforce'` and asserts an empty deny for
        `"anything at all"`. With defaults the set is non-empty and the command is denied.
      - `:319-334` asserts `--check` output matches `/EMPTY allowlist/`; that branch
        (`:623-626`) no longer fires.
      - `:170-191` TC-18 call 1: the `like(deny)` assertion survives, but its comment
        ("call 1 denies (bash-rules alone)") becomes false and the composed reason changes.
        Fix the comment; a stale comment on a security test is a future misreading.

### Step 4: Validate the permitted set at load (DD1 L1–L6 + the wrapper/pre-filter + DD12)

**One pass, after the review round removed the second.** Revision 2 specified a source scanner
*and* a behavioural probe pass, tabulating a property the probe alone could decide. Three
lenses converged on removing the probe, and the argument is decisive:

- **The probe's sole unique property is decidable in the walk the scanner already does.** The
  worked case was `\Agit log [^\n\r]*\z` — satisfies L1–L7, admits `git log; rm -rf /`. Under
  the new **L8** below it fails, because `[^\n\r]` is a class outside a single-quoted span that
  admits `;`.
- **The probe was not implementable as specified.** `CWF::ToolCheck::load_layer` builds each
  normalised entry from a closed literal — `{id, provenance, guidance}` plus exactly one of
  `regex`/`perl` (`.cwf/lib/CWF/ToolCheck.pm:93-96`) — and every layer including the new
  `embedded` one goes through it (`AgentScope.pm:105`). `examples` would be discarded before
  `merge_rules` saw it. With "an entry with no `examples` is rejected", every entry would drop
  at load, `rules` would be empty, and under Step 6's `enforce` the protection would be
  **silently absent** — the exact hazard this step's own last test bullet names, arriving from
  the loader. Carrying `examples` through would mean editing `ToolCheck.pm`, which `c-` DD12
  declares unchanged, and would give `bash-rules` an unused key.
- **It taxed the one path the design tells users to take.** A hand-authored widening — DD2's
  whole case, and what Step 9 now *instructs* users to create — would be silently dropped
  unless it also carried examples surviving seven suffix probes, visible only through opt-in
  `--check`. A new silent-drop failure mode on the sanctioned path.
- **It was the only per-call work this plan added inside the alarmed region.** N_rules ×
  N_examples × 7 concatenated match attempts on every subagent `Bash` call — a new
  `budget-exhausted` route, which Step 2 records as uncontained.

**What is kept from it.** `examples` remains the audit artefact Step 7 authors, and `e-`
asserts every example against the shipped pattern and against the composition suffixes. Moving
that assertion from load time to test time is the whole gain: a false negative costs a red
test rather than a silently dropped permit. The behavioural check survives; the silent-drop
failure mode does not.

**The scanner.** One left-to-right pass over the pattern source, core Perl only, tracking:
escape state, `[...]` class context (including `]` as first member and POSIX `[[:…:]]`),
`(?#…)` comments, `\Q…\E` spans, quote characters for L7/L8, and group nesting. It emits all
findings from that single walk — one traversal, not eight.

- [ ] **Construct it as a `\G` + `/gc` alternation loop over pattern tokens**, not as an index
      walk. This is the core-Perl idiom for exactly this shape of hand-written lexer: a failed
      alternative leaves `pos()` intact, so the loop advances or terminates, and the failure
      mode becomes "loop exited with input remaining" — a recorded drop, which is what this
      step wants — rather than an index-arithmetic fault inside an alarmed fail-closed region.
      That matters more here than usual, because the "cannot die" requirement below is
      otherwise carried by discipline alone. (`Regexp::Common` would be the off-the-shelf
      answer and is unavailable under the repo's core-only rule; recorded as the accepted cost,
      not overlooked.)
- [ ] **The scanner's own token patterns carry L6's obligation.** L6 requires every quantified
      group in an *authored permit* to be possessive or atomic, on ReDoS grounds. The scanner's
      alternatives are the new **per-invocation** work — they run on every subagent `Bash` call,
      over pattern text an operator hand-authored in an untracked file, **inside the alarmed
      fail-closed region** whose `budget-exhausted` route Step 2 concedes is uncontained. So
      each `\G`-anchored alternative uses possessive quantifiers or `(?>…)`, and a negated class
      rather than `.*`. Otherwise the lint that exists to prevent a lockout becomes one. One
      clause, and it removes a route rather than adding a rule.
- [ ] **L1** — the pattern **begins `\A` and ends `\z`**, and `^`, `$` and `\Z` are rejected
      outright (`\Z` admits a trailing newline). Revision 2 left L1 to the probe, and the probe
      only ever *appended* suffixes: a pattern with a correct `\z` and no `\A` — say
      `git status[^\n\r]*\z` — passed every probe and was in no scanner rule, while
      `rule_matches` matches unanchored, so `rm -rf x; git status` was admitted. It also
      undercut Step 7 correction 3, whose entire argument is "anchoring at `\Agit log` is what
      closes `git -c core.pager=… log`" — with nothing enforcing that the anchor is present.
- [ ] **L2** — no top-level `|`. Needs group and class context; `\|` and `[|]` are legal.
- [ ] **L3 — an allowlist, not a denylist. Admit exactly `(?:`, `(?>`, `(?#` and a plain
      group; reject every other `(?`-introduced construct.** `c-` revision 6 inverted this rule
      after three lenses converged on it, and the inversion is the point — a denylist of named
      prefixes inside a design whose thesis is that syntax denylists fail was the defect, not
      the specific omissions. Do not re-implement it as a longer denylist.

      What the denylist form missed, recorded so the allowlist is not "simplified" back:
      `(?x` (literal whitespace ignored, `#` starts a comment); the **inline reset group**
      `(?^xms:…)`, which additionally defeats prefix-testing because `(?^i:` does not begin
      `(?i`; the code-eval forms `(?{ … })` and `(??{ … })`; and the recursion forms `(?R)`,
      `(?N)`, `(?&name)`. The code-eval forms are inert only while no `use re 'eval'` is in
      scope at the match site — an invariant in a *different file*, which is why the next
      checkbox exists.

      The allowlist costs nothing extra: the scanner already tracks group state for L2.
- [ ] **L4** — no `\s \d \w \b`, **nor `\D \W \R \h \v`, `\p{…}`/`\P{…}`, nor POSIX
      `[[:^…:]]`**; `\D`/`\W`/`\R` all match a newline and reopen the hole L4 exists to close.
      Every negated class must exclude `\n` and `\r`. **And an argument class must exclude tab
      as well as space** (new in `c-` revision 2): the shell separator is `[ \t]++`, so a class
      excluding space but not tab lets one audited "argument" be two argv entries — the
      auditor's tokenisation and the shell's must agree, or the audit describes a different
      command than the one that runs.
- [ ] **L5** — no unbounded `.` run outside a class. Needs class context.
- [ ] **L6** — every quantified group possessive or atomic, rejecting conservatively what it
      cannot prove.
- [ ] ~~**L7** — a quoted span must be inert under shell expansion.~~ **Deleted — the wrapper
      and pre-filter replace it. See "Revision 5 takes `c-`'s pre-committed alternative" below.**
- [ ] ~~**L8** — a class outside a single-quoted span must exclude the shell operator bytes.~~
      **Deleted, along with L7 and L4's newline half. This is the change that shrinks the
      scanner, and `c-` pre-authorised it.**

      **Revision 5 takes `c-`'s pre-committed alternative.** `c-design-plan.md:145-146` states,
      before any of this was built: *"If the L7 quoting rule requires a third correction, this
      is the alternative to take instead, and `h-` should carry the foreclosure note."* L8 **was**
      that third correction — it exists because L7 alone admitted
      `cwf-markdown-reader section 'Goal' $(id)`. Revision 4 built L8 and never recorded that
      the trigger had fired, which is a pre-committed decision dropped rather than adjudicated.

      Both of `c-`'s rejection reasons had also been voided by the time L8 was written:
      - *"needs its own reason string"* — Steps 2 and 4 now add three bespoke deny reasons. A
        fourth is this plan's established pattern, not a new cost.
      - *"forecloses a widening needing `$` or a backtick"* — **L8 imposes that foreclosure
        anyway**, at authoring time instead of input time. The plan was paying the price the
        alternative was rejected for *and* keeping the lexer.

      **Two changes, both verified by execution rather than asserted:**

      1. **Store the pattern wrapped: `\A(?^aa:$authored)\z`.** This makes **L1 structural**
         (the author cannot omit anchors because they are not the author's to write) and
         **L4's Unicode half structural** (`\d` stops matching `١`). It neutralises an inline
         `(?m)` — `(?m)^git status$` under the wrapper does **not** match
         `"git status\nrm -rf x"` — and it closes the `use re '/xms'` exposure **by
         construction**, which the previous bullet needed a prohibition-plus-test to approximate.
      2. **Refuse, before any allow-matching, a command containing `\n \r ; | & < > ( ) $` or a
         backtick.** This discharges **L4's newline half, L7 and L8** in one condition, over the
         **command** — where the answer is exact — instead of over the pattern, where L8's own
         text conceded it was an approximation ("a class that can match a quote character makes
         the scanner's quote state diverge from the shell's at runtime"). It is also FR2's
         acceptance criterion implemented directly: *"a command carrying shell composition,
         substitution, or redirection is refused even when its head is permitted"* is a
         predicate over the command, and L1–L8 were an inference of it from the pattern.

      **What this does NOT buy — stated so the trade is honest, and tested:**
      - **L2 is not subsumed.** `\A(?^aa:git status|.*)\z` matches `rm -rf /`: the wrapper
        contains the alternation syntactically, but a permissive branch still admits
        everything. **Keep L2.**
      - L3, L4's shorthand bans, L5 and L6 all remain. **The scanner is not deleted** — it
        loses quote state and the single-quote carve-out, going from eight rules to five. A
        material reduction, not an elimination.
      - **The residual cost is a literal `$` inside a single-quoted argument.** L8 permitted
        `grep 'foo$' f`; a flat pre-filter refuses it. Accepted for this release, because no
        tier-3 `rg`/`grep` permit is in the set — Step 9 records tiers 3–4 as "reachable only
        by enumeration". **`h-` carries the foreclosure note**, exactly as `c-:146` directed.
        If such a permit is ever added, apply the filter only outside single-quoted spans *of
        the command* — the same linear walk, over an object where the answer is exact.

      **The deny reason must not read as "not permitted".** A pre-filter refusal is
      deny-on-match logic inside an allow-on-match plugin, which is the confusion DD12 exists
      to prevent. It gets its own reason naming the offending construct.

      **DD12 is preserved.** The lint runs on the **wrapped** string and `load()` writes the
      wrapped string back into `regex`, so lint and match bind the same bytes. `rule_matches`
      does a plain `$cmd =~ /$pat/` over a **string** (`ToolCheck.pm:155-158`), so no change is
      needed there, and `--check` still prints readable text — the wrapper is a fixed 9-byte
      prefix and 3-byte suffix. DD12's objection was to storing a compiled `qr//`, which
      stringifies to `(?^u:…)`; it does not reach a string transform.

      **L7 alone is quote-scoped, and the bypass lives in the other half.** L4 bans shorthand
      classes and requires `\n`/`\r`/tab exclusion; nothing in L1–L7 stops an *unquoted*
      argument class admitting `$`. Constructed against this plan's own correction-1 shape:

      ```
      pattern:  \Acwf-markdown-reader section '[^'\n\r]*+' [^ \t\n\r]++\z
      command:  cwf-markdown-reader section 'Goal' $(id)
      ```

      That matches. L7 passes — the single-quoted span is genuinely inert. No probe suffix
      reaches it, because the substitution sits *inside* the matched span, which is the same
      reason L7 needed the scanner. The shell runs `id` as a sibling process, and `${IFS}`
      restores spaces for a multi-word payload. This also breaches the admission criterion
      Step 7 adopts verbatim — `.cwf/docs/conventions/shell-hygiene.md:110-112` requires that
      no argument "execute an arbitrary child process".

      L8 is the same rule the probe was inferring behaviourally, decided textually, over data
      the walk already has. The single-quote carve-out costs nothing extra because L7 already
      tracks quote state.
- [ ] **Pin the flag context — and pin it at the *match* site, not only the authoring one.**
      Patterns compile with **no flags in force**. Under `/x` literal whitespace is ignored, so
      `\Agit status\z` would match `gitstatus` and admit `git    status`; L4's ban on `\s` is
      what makes "no flags" safe to assert.

      **The exposure is `.cwf/lib/CWF/ToolCheck.pm`, not `AgentScope.pm`.** The match happens at
      `ToolCheck.pm:155-158`, and `use re '/xms'` is **lexical and file-wide** — so one such
      line added there for an unrelated reason silently re-opens everything L1 and L4 close,
      with no permit changed, nothing for `--check` to report and no test failing. Sameness of
      *string* between lint and match, which DD12 secures, does not secure sameness of
      *language*.

      **Closed by the wrapper below, and by nothing less.** The two options revision 4 offered
      were not equivalent, and the first did not work: a `(?^…)` reset applied to the *lint's*
      copy leaves the match at `ToolCheck.pm:155-158` compiling the raw authored string under
      whatever lexical pragma is in scope, so lint and match would still diverge in exactly the
      direction described. Only a wrapper **stored back into `regex`** — so the match compiles
      the reset form — closes it by construction. That is what the L7/L8 replacement does,
      which is why the two changes are one change.

      Record the reasoning as a comment in `DEFAULT_RULES` **and** at the match site — the
      constraint binds a file this task otherwise only comments on.
- [ ] **Do not pre-compile for matching, and say why in one sentence** (DD12, now explicit in
      `c-`). `rule_matches` compiles afresh from `$rule->{regex}` on every call
      (`.cwf/lib/CWF/ToolCheck.pm:155-158`) and `ToolCheck.pm` is not being changed, so the
      only way a compiled form reaches the matcher is by overwriting `regex` — which makes
      Step 8's pattern print emit `(?^u:\Agit status\z)` instead of the authored text,
      degrading DD3's sole compensating control. Compile **to validate**, discard the `qr`,
      leave `regex` as the authored string. The reason that outranks tidiness: **the scanner
      and the matcher must be over the same string**, or L1–L8 constrain something other than
      what does the matching. Perl caches an interpolated string pattern per match op, so NFR1
      does not force the issue.
- [ ] **Record why every permit is a pattern and not a literal.** A large share of the Step 7
      set is a fixed string (`git status`, a bare `cwf-markdown-reader sections FILE`), and the
      Perl guidance is explicit that `eq` beats a fixed-pattern match — no metacharacter or
      anchoring pitfalls, and immune to L1–L8 by construction. It is not adopted because the
      entry shape lives in `rule_matches`, and admitting a `literal` key means editing
      `ToolCheck.pm`, which `c-` DD12 declares unchanged and which `bash-rules` would inherit.
      That is the reason; write it down, because right now the choice is made by omission and a
      later reader will ask.
- [ ] **`$@` discipline.** `my $qr = eval { qr/$pat/ }; my $why = $@;` on adjacent lines, and
      branch on `defined $qr` — never on `$@`, which is a single global that the next
      iteration's `eval` clears, and which gives a false negative on a falsy-but-defined error.
      The in-tree precedent `compile_perl` (`ToolCheck.pm:134-139`) tests only the return value
      and discards the reason; copying its shape yields `reason => undef`.
- [ ] **The pass must be total — it cannot `die`.** It runs inside the alarmed region of a
      fail-closed plugin, where a `die` becomes `matcher-raised` and lands on the same
      session-wide deny Step 2 exists to prevent. A bad pattern is a recorded drop, never an
      `$err`. This binds the scanner especially: a character walk over adversarial input is
      exactly where an off-by-one becomes an exception.
- [ ] **Recompute `inert` from the kept set**, not from the pre-drop merged set, or `--check`
      reports a live plugin with an empty allowlist.
- [ ] **Drop-to-empty — settled here, not deferred to `f-`.** Revision 2 said "decide and
      record", which left the implementer to choose whether the control fails open or closed;
      that is the one thing an implementation plan must not defer. **Disposition: an effective
      set that was non-empty before the lint and empty after it is NOT the same state as a
      genuinely empty configuration, and must not share `:188`'s abstain.** It denies in-scope
      subagent calls with its own reason naming the count dropped and pointing at `--check`.
      Evaluated before the lockout guard, per Step 2's pinned gate order.

      This is no longer theoretical. By `merge_rules` id precedence
      (`.cwf/lib/CWF/ToolCheck.pm:111-126`), a trusted layer carrying rule *bodies* under the
      embedded ids replaces every default — Step 8 item 3b's shadowed-default case. If those
      bodies then fail the scanner, every entry drops and the plugin is silently disarmed under
      `enforce`. The "every `DEFAULT_RULES` entry survives its own lint" test below does **not**
      cover it, because the surviving entries are not the shipped ones. Step 8 flagged the
      shadowing and this bullet flagged the drop; nothing connected them, and `--check` is
      opt-in.
- [ ] **DD12's reason, with DD11's invariant intact.** Interpolate only an `id` validated
      against `\A[A-Za-z0-9_-]+\z` and the layer — never the pattern text and never `guidance`.
      `load_layer` accepts any non-empty scalar as an id, and at N==1 `fold_verdicts` emits the
      reason verbatim with no provenance label.
- [ ] **Give the over-cap deny its own reason.** A >64 KiB command yields no-match and therefore
      deny, which is the right direction, but the bare `DENY_REASON` tells the user to add an
      allowlist entry when no entry can ever match. Same reason-laundering class as DD12.

**Tests, beside the rule they pin:**
- [ ] One violation case per rule **L1–L8**, including the five bypasses review found:
      `\Agit status\z|[^\n]*\z` (L2), the `\n` in a negated class (L4), L7's `"$( )"` span,
      the missing `\A` (`git status[^\n\r]*\z`, L1), and L8's unquoted
      `section 'Goal' $(id)` — plus `\Agit log [^\n\r]*\z`, which is L8's other face and was
      the probe's sole justification.
- [ ] **The four adversarial scanner inputs `c-` names for `e-`**: `\|`, `[|]`, `[\]]|rm`,
      `(?#|)`. These are the inputs that separate a scanner from a `=~` test, and `c-` records
      that this rule family "already has a record of failing exactly where it was not tested".
      **Plus L3's allowlist cases**: `(?^i:`, `(?x)`, `(?{ })`, `(??{ })`, `(?R)`.
- [ ] **Degenerate and truncated inputs — the cases that make "cannot die" mechanical.** All
      nine above test *classification*; none tests *termination*, which is where a character
      walk actually dies. A `die` here becomes `matcher-raised` and lands on Step 2's
      uncontained session-wide deny, so this is the gap that matters most. Add: an **empty**
      pattern string; a **trailing lone backslash** (`\Agit status\`); an **unterminated class**
      (`[^\n\r`); **`\Q` with no `\E``**; an **unclosed group**; and a pattern at and over the
      size the loop must still terminate on. **Assert each yields a recorded drop, not an
      exception.** That assertion is what converts "the pass must be total" from a discipline
      into a property.
- [ ] **Conformance cases the lint must ACCEPT** — these decide whether the boundary was drawn
      correctly, where the violation cases only decide whether it fires. A false positive is a
      permanent silent denial: an escaped `\|` and `\(` at top level, a `|` and a `.` inside a
      character class, `\\` immediately before `[`, `]` as the first class member (`[]|]`), and
      a legitimate single-quoted span under L7 whose *inside* admits operator bytes L8 would
      reject outside it. That last one is the case that decides whether L8's carve-out was
      implemented or merely described.
- [ ] **Every `DEFAULT_RULES` entry survives its own lint.** If the pass has a bug and drops
      them all, the lockout guard abstains and the protection is silently absent under
      `enforce` — NFR5's named hazard with no signal. Now the only load-time pass, this
      assertion carries the whole weight.
- [ ] **`examples` assert behaviourally in `e-`, not at load.** Every authored example matches
      its shipped pattern, and every example concatenated with each composition suffix — `\n`,
      `; rm -rf x`, `&& rm -rf x`, `| tee f`, `$(rm -rf x)`, backticks, `> f` — does not. This
      is the probe pass, relocated to where a false negative costs a red test rather than a
      silently dropped permit.
- [ ] **State the limit `examples` carry.** They are the commands a reviewer actually ran, so
      they sit at the narrow centre of the pattern; a pattern far wider than its examples
      passes them cleanly. Breadth is decided by L1–L8 and by the human audit under the entry
      contract — never by a green example. Say so where the examples are recorded, or a later
      reader will read them as evidence about breadth.

### Step 5: ~~`exempt-agents`~~ — NOT BUILT (owner-deferred)

> **The owner deferred per-agent scoping to a later task**, to be done by matching rules against
> an agent **slug directory** — `~/.cwf/tool-check/{slug}/` and `.cwf/tool-check/{slug}/`. That
> subsumes exemption: an agent with no rules for its slug has nothing to match, and that *is*
> the exemption. A one-off `exempt-agents` key built now is a mechanism the successor has to
> unpick, so **this whole step is cut from `f-`**.
>
> **The consequence, stated here so nobody meets it cold.** With no exemption path and
> activation `enforce`, the bound applies to **every** subagent call — including
> `general-purpose`, `Explore` and `Plan`, which compose ad-hoc commands and will be denied
> against a reviewer-shaped allowlist. The recovery is `activation: off` in the layer file, or
> adding permits to it. `h-` states this as the headline rollout consequence, not a footnote:
> it is the most likely thing a user hits on upgrade.
>
> **`e-` follows**: TC-S1–TC-S9 are cut with the mechanism, except the two that assert the
> *uniform* bound (a subagent is bounded; the main agent never is). Do not leave a suite
> asserting a key that does not exist.
>
> **What the successor inherits, and should not re-derive:** `trusted_layers`
> (`ToolCheck.pm:189-193`) is a fixed `project-local`/`user-global` slice, so no synthetic
> provenance is readable through it; a bare agent token is repo-authored and clone-travelling,
> so a forged match is a real threat on this axis; and replace-versus-union plus the
> failed-layer direction are decided below and worth keeping.

**Superseded step, retained as the successor's starting analysis:**

- [ ] **`DEFAULT_EXEMPT` is a code constant and it is the base set. `trusted_layers()` reads
      only *layer-supplied* lists, which replace the base when present.**

      **Revision 5 corrects a three-way contradiction; two lenses caught it independently.**
      Revision 4 asserted all three of: a `DEFAULT_EXEMPT` constant, an `exempt-agents` key on
      the embedded layer, and a `trusted_layers()` read — and only the constant functions.
      `trusted_layers` (`ToolCheck.pm:189-193`) is a fixed two-key slice,
      `@by_prov{'project-local','user-global'}`; an `embedded` provenance is **structurally
      invisible to it**. Implemented literally, a clean install resolves `exempt-agents` to the
      empty set and, under `enforce`, bounds `general-purpose`, `Explore` and `Plan` in every
      consuming project — the exact outage that paragraph claimed to have pre-empted.
      Implemented the other way, `embedded` becomes a trusted provenance, falsifying Step 3's
      second interaction check. Extending `trusted_layers` is not available: it edits
      `ToolCheck.pm`, which this plan declares comment-only.

      So: base in code, overrides from `trusted_layers()`, embedded layer carries `rules` only.
      Do **not** re-derive an embedded `exempt-agents` key from `c-` — the design file was
      corrected to match this step.
- [ ] Use **`CWF::ToolCheck::trusted_layers()`** for the override read, not a hand-written
      provenance test. It is the single-sourced trust boundary with two existing callers, it
      already excludes checked-in **and** drops layers that did not parse.
- [ ] **Pin replace-versus-union, which the earlier draft left unspecified.** The
      highest-precedence trusted layer carrying the key **replaces** `DEFAULT_EXEMPT`
      wholesale; key-present-with-`[]` is distinguished from key-absent and yields no
      exemptions; replace applies across user-global and project-local too, or project-local
      cannot narrow a user-global exemption. Union semantics would make the exemption list
      un-narrowable — the same deletions-do-not-survive defect review found in `merge_seed`,
      reappearing on the highest-value key with no `enabled: false` idiom available.
- [ ] **Pin the failure direction under a parse failure — replace semantics widen without it.**
      `trusted_layers` (`ToolCheck.pm:189-193`) drops any layer whose `decoded` is undef, so an
      unparsed layer is *invisible*, not empty. A project-local `{"exempt-agents": []}` that
      acquires a typo therefore silently falls back to whatever user-global lists, or to
      `DEFAULT_EXEMPT` — a failure **away** from the bound on the one key that removes the bound
      entirely, which is the exact direction the replace-vs-union bullet above exists to
      prevent.

      **Rule: if any trusted layer failed to load, `exempt-agents` falls back to
      `DEFAULT_EXEMPT` — never to the empty set, and never to a surviving wider layer.**

      **Revision 4 said "the empty set" and that was wrong in the other direction.** Under
      `enforce`, one typo in the file Step 9 *instructs* operators to hand-author would bound
      every delegated agent for the whole session — and it is unscoped by layer, so a broken
      **user-global** file in the operator's home empties exemptions in every project at once,
      including ones with a valid project-local list. That is the too-wide containment Step 2
      spent a whole step withdrawing, arriving by another door, and it contradicts this step's
      own gate-order rationale: exemptions sit ahead of the drop-to-empty deny *precisely so an
      exempt agent keeps working when the config is broken*, which is when an operator most
      needs one to repair it.

      Falling back to the shipped default closes the real hazard — a narrowing silently
      replaced by a **wider layer-supplied** list — without the outage, because
      `DEFAULT_EXEMPT` is not layer-supplied and cannot be widened by a hostile or broken file.
      A project that had narrowed its exemptions loses the narrowing while its file is broken,
      and `--check` says so. Test both: the narrowing case, and the broken-layer fallback.
- [ ] Validate the **container** as well as the entries: a non-array `exempt-agents` is ignored
      entirely, a missing key is the empty set, entries match `\A[A-Za-z0-9_-]+\z`
      (`AgentScope.pm:73`'s shape), a malformed entry is dropped and never a wildcard, and none
      of these dies.
- [ ] **Name the plain-token predicate once.** `\A[A-Za-z0-9_-]+\z` is already inline at
      `AgentScope.pm:73` for `agent_type`; this step adds a second copy for `exempt-agents`
      entries and Step 4 (DD12) a third for rule ids before interpolation. Three inline
      literals in one module is how two classes silently drift apart later. Follow
      `ToolCheck.pm:293-297`'s idiom — a named predicate with the constraint's reasoning in a
      comment above it (`valid_plugin_id` is a *different* charset, so it is the pattern to
      copy, not the function to call).
- [ ] `verdict()` abstains on exact, case-sensitive equality against `agent_type`, at the gate
      position Step 2 pins — **before** Step 4's drop-to-empty deny and the lockout guard, so
      an exempt agent keeps working when the config is broken.
- [ ] `DEFAULT_EXEMPT` = `general-purpose`, `Explore`, `Plan`, and `claude` only if Step 7
      confirms it.

**State the inversion rather than shipping it as a constant.** `c-` pins "absent key ⇒ every
subagent bounded; the failure direction is toward the bound (AC8)". `DEFAULT_EXEMPT` makes
absent-key mean *four agent types exempt in every install* — the control's widest edge, armed
by default. That may well be right now DD2's reversal removed the seed writer, but it is a
reversal of a recorded decision and must read as one.

**`DEFAULT_EXEMPT` is what stops `enforce` shipping as an outage.** The design's round-5
robustness lens composed DD5's "trusted layers only", DD2's rules-only embedded layer and DD6's
`enforce` default and found the shipped state of every consuming project on upgrade would be an
**empty** exemption list. The constant is the answer, and it is a code constant precisely
because no layer mechanism can supply it: the trusted-layer reader cannot see an embedded
provenance, and the two on-disk provenances are files nobody has authored on a clean install.

**`c-` revision 6 was corrected to match this step twice, not the other way round.** It first
specified **union** across layers — union makes the exemption list un-narrowable on the one key
that removes the bound entirely, so replace stands. It then specified an embedded-layer
`exempt-agents` key, which `trusted_layers` cannot read. Both were amended in the design file.
Do not re-derive either from `c-`; it no longer says them.

**Owner option — use the existing roster instead.**
`CWF::Common::reviewer_and_family_from_agent_type` (`Common.pm:348-355`) is exact membership
over a fixed reviewer list, hash-tracked, already consumed by
`subagentstop-changeset-review-capture`, and named first in NFR3's reuse list. Gating
`verdict()` on it deletes: the `exempt-agents` key, its trusted read, its validation,
`DEFAULT_EXEMPT`, the schema amendment in Step 9, four test cases, DD5's release consequence,
the `h-` remediation note, and Step 7's `claude` confirmation.

It is **not** adopted here because it inverts the subject axis to an allowlist-of-subjects, so
an unrecognised `agent_type` is *unbounded* — escape-by-not-matching, which AC8 tests for and
FR11 forbids. Adopting it needs the same FR11/AC8 amendment that refusing DD5 would.

The honest trade: against a hostile clone it costs nothing, because DD5 residual 2 already
concedes an agent can be named `general-purpose` and inherit full exemption — escape by naming
is free under either design. Default-deny buys coverage against **accident** (a
project-authored agent nobody considered) and pays with a delegation outage in every consuming
project. Owner's call; recorded in the reversible list above.

**Test repairs — and this breaks more than DD2 did.** Every existing agent-scope subtest uses
`agent_type => 'general-purpose'` as its stand-in for "a subagent", and that name is in
`DEFAULT_EXEMPT`:
- [ ] `t/tool-check-compose.t:232-234` (DD7 subtest) asserts **deny** for a subagent outside
      the allowlist — now abstains. **Breaks.**
- [ ] `t/tool-check-compose.t:267-270` (TC-12) asserts **deny** for a checked-in-only entry —
      now abstains. **Breaks.**
- [ ] `t/tool-check-compose.t:215-219` (TC-11) still *passes*, but for the wrong reason: it
      would be testing the exemption, not the empty-allowlist guard. **Worse than a failure.**
- [ ] Repair by giving these subtests a **non-exempt** `agent_type` (e.g.
      `cwf-plan-reviewer-security`), so each keeps testing what it was written to test.
- [ ] Add: exact match abstains; a checked-in `exempt-agents` is ignored entirely; a
      **narrowing** case (project-local `[]` bounds `general-purpose`) that would fail under
      union semantics; an unlisted agent is bounded (AC8).
- [ ] Add the **namespace shadowing** case (DD5 residual 2): an agent whose `agent_type` is
      `general-purpose` inherits the exemption. Assert the actual behaviour and record it as
      the residual it is — do not write a test that pretends the harness prevents it.

### Step 6: Activation (DD6)

- [ ] `ACTIVATION_DEFAULT => 'enforce'`.
- [ ] **Amend the comments this falsifies**, enumerated rather than left as a general
      instruction: `AgentScope.pm:3-11` ("SHIPPED INERT … ships with an empty rule set and
      activation `off`"), `:17-19`, and `:52-59` ("ACTIVATION DEFAULTS OFF … an enable gate for
      a fail-closed, allow-on-match protection that ships inert"); plus
      `ToolCheck.pm:305-309`'s default-choice rule.
- [ ] **The rollout half, restored.** An earlier draft dropped it without saying so. Projects
      that hand-authored agent-scope rules since Task 241 with no `activation` key are `off`
      today and `enforce` after upgrade — a fail-closed control armed by a version bump. Add
      detection to `--check` (Step 8) **and** produce the `h-` rollout note naming the
      population and the remediation. Both halves, or state that one is declined.
- [ ] **`enforce` is conditional on its own remediation route existing** (DD15 item 4, new).
      DD6's release posture rests on "a project hitting an unexpected refusal flips one key".
      `DENY_REASON` (`AgentScope.pm:47-50`) names
      `.cwf/tool-check/agent-scope/settings.local.json`, a file that does not exist, gives no
      schema hint, and never names `exempt-agents` — which is the actual repair for a bounded
      project-defined agent. So the remediation currently reads "invent an undocumented file
      containing an undocumented key". Either Step 9 ships the literal path and a minimal
      starter JSON in `h-`, **or** `ACTIVATION_DEFAULT` is `observe` for this release. Do not
      implement `enforce` until the owner has taken that branch; it is in the reversible table.

### Step 7: Derive and audit the permitted set (FR10 + AC2)

The set is the deliverable; everything above is scaffolding for it.

**Evidence sources, in `c-`'s order — the last two are new in revision 2:**

| # | Source | What it supplies |
|---|---|---|
| 1 | `.cwf/docs/skills/cwf-agent-shared-rules.md` § tool-tier | the normative bound |
| 2 | `.cwf/docs/conventions/subagent-tool-selection.md` | the rubric's **owner** (shared-rules points to it at `:64`), plus instructed command text the pointer does not carry — `:87` "**Obtaining sizes**: `wc -l` on the target". **Note the ladder is *also* restated in full at `cwf-agent-shared-rules.md:36-43`, tier 5 verbatim** — see Step 9 |
| 3 | this repo's own `f-`/`g-` exec files | real reviewer command text already on disk |
| 4 | the five `Bash`-holding reviewer agent definitions | what each is instructed to run |
| 5 | `.claude/settings.json` `permissions.allow` **plus** `.cwf/docs/conventions/shell-hygiene.md:114-123` | a curated read-only corpus admitted under the same criterion, **with its rejects and their reasons already written down** |

Source 5 **transfers candidates, never patterns**: it is a `Bash(<prefix>:*)` corpus judged
under a harness that splits on shell operators, which `.cwf/lib/CWF/ToolCheck.pm:157` does not
do and DD1's anchoring exists to replace. Its exclusion table is the more valuable half — it is
what caught correction 3 below.

**This step is DD16's worked before/after, and revision 4 rewrites it to the rule.** It is the
one wf-file-to-wf-file transcription the improvements lens found across six reports, and the
clause-3 split is applied literally: each correction's **imperative** — what `f-` must do, and
every exclusion — is restated in full, because a prohibition cut to a citation reads as
*permitted* (clause 1). Each correction's **demonstration** — the byte counts, the executed
proofs, the reasoning that established it — is cited to
[Interface Design](c-design-plan.md#interface-design), because a stale copy of a demonstration
is merely less complete, while a stale copy of an exclusion is wrong.

Every citation below carries a one-line gist (clause 2), so a reader who does not fetch still
sees that the constraint exists.

**Five corrections `c-` requires at derivation time.** Three are corrections to `c-`'s own
first illustrative list, two of them found by execution:

- [ ] **1. `cwf-markdown-reader` — derive from the helper's contract, not by hand.** Derive
      from `.cwf/docs/reference/cwf-markdown-reader.md:27-29` (usage is single-sourced in the
      POD and sealed by `t/cwf-markdown-reader.t`) and
      `.cwf/docs/skills/cwf-agent-shared-rules.md:25-27`. Hand-transcription produced the
      original defect and also missed half the CLI (`frontmatter`, `--no-line-numbers`,
      `--json`, `--exact`, `-n <spec>`). List which options are admitted and which excluded
      **with reason**.

      **The permit admits BOTH quoting branches**, single-quoted and the constrained
      double-quoted form L7 defines — `section "Title" FILE` is the invocation
      `cwf-agent-shared-rules.md:25` binds subagents to and the form the reader's own
      documentation gives. A single-quote-only permit denies CwF's documented interface for
      exactly the five bounded reviewers. `e-` TC-C1 asserts the equivalence.

      **`--title-pcre` is excluded deliberately**: the helper compiles that argument as a
      regex, handing unbounded backtracking to a child process outside the hook's own
      `timeout => 5` — L6's reasoning applied to a pattern the *bounded agent* supplies.
      `.cwf/docs/conventions/subagent-tool-selection.md:104` already forbids it in agent-facing
      instructions, so this is alignment, not a new rule.

      Demonstration cited, not transcribed:
      [Interface Design](c-design-plan.md#interface-design) correction 1 — an unconstrained
      double-quoted span was executed and created a file, which is what establishes the L7
      constraint on that branch rather than its removal.
- [ ] **2. `git status` is a want, not a need.** No reviewer agent definition instructs it. It
      is in the illustrative set because it is the obvious first example, which is not a
      reason. Include it only if a reviewer prompt actually calls for it; FR10's evidence
      method applies to it like any other entry.
- [ ] **3. `git log` and `git show` are not read-only — they write, via a diff option.**
      `.cwf/docs/conventions/shell-hygiene.md:114-123` already excludes both **by name for this
      exact reason**. They may still earn a place ("when did this line arrive" has no Read-tier
      substitute), but through FR10 like everything else.

      **If admitted, the pattern is a closed flag enumeration** rejecting any unenumerated
      `--*` token, with **`--output`/`-O`, `--output-indicator*`, `--ext-diff` and `--textconv`
      outside the admitted space**. Anchoring at `\Agit log` is what closes
      `git -c core.pager=… log` and `GIT_EXTERNAL_DIFF=… git log`; that is the argument to
      cite, not "both are read-only" — the same asserted-need reasoning correction 2 uses to
      *strike* `git status`.

      Demonstration cited, not transcribed:
      [Interface Design](c-design-plan.md#interface-design) correction 3 — both were executed
      and both wrote a file, with no redirection and no shell metacharacter, because the write
      is an **option** rather than a shell construct, which is why anchoring does not touch it.
- [ ] **4. `git diff` and `security-review-changeset` are excluded by DD13** — no bounded agent
      invokes either; the orchestrator produces the changeset and hands over a path. Record the
      exclusion **with its reason at the point of derivation**, so a later reader does not read
      the absence as an oversight and add them back. Confirm the claim at derivation time
      rather than inheriting it.
- [ ] **5. Reconcile with the generated grant — but record the coupling, not thirty
      justifications.** `.cwf/scripts/command-helpers/cwf-claude-settings-merge:181-183` emits
      `Bash(<path>:*)` for **every** top-level command-helper in `script-hashes.json` (~30 of
      them), a decision already recorded at
      `.cwf/docs/reference/cwf-markdown-reader.md:354-365`. So today every `Bash`-holding
      reviewer already has a prompt-free whole-argument-space grant over the entire helper
      corpus, and `agent-scope` replaces it in effect with a hand-derived set naming one helper.

      Revision 2 asked for a per-helper permitted/excluded-with-reason table. That is a one-shot
      snapshot and does **not** address the hazard it names — a helper added *next year* getting
      an automatic grant and an automatic deny. The durable control is the coupling sentence
      Step 9 already writes into `cwf-markdown-reader.md`, generalised: *the generated
      `Bash(<helper>:*)` grant and the `agent-scope` permitted set are separate surfaces;
      adding a helper adds a grant and not a permit.* So: evidence each **permitted** helper
      individually under FR10, name the remainder in one list under the single shared criterion
      already adopted (`shell-hygiene.md` § "The read-only command allowlist seed"), and write
      an individual reason only for the near-misses. No acceptance criterion asks for thirty —
      AC9 binds entries and AC2 binds their argument spaces.

**The entry contract, per entry (AC2) — now four parts, not three:**

- [ ] The pattern, conforming to **L1–L6**. Anchoring is no longer the author's to get
      right: `load()` stores it wrapped as `\A(?^aa:…)\z`, so L1 holds by construction.
- [ ] The affirmative read-only argument over **the argument space the pattern admits**. State
      that the pattern constrains **pre-expansion command text**: an admitted `*`, `?`, `[`,
      `{` or `~` is expanded by the shell *after* the hook has matched, so the argv finally
      executed is not the string the auditor read. Neither is a mutation route for a read-only
      helper, but "the pattern *is* the argument space" is the claim AC2 rests on, and it is
      true only with that qualification.
- [ ] Its observation, or a written reason for its absence (FR10). Observation is necessary,
      not sufficient: a command a reviewer once ran that mutates state does not thereby qualify.
- [ ] **New: confirmation that the argument space admits no option whose value the permitted
      program compiles or executes** — `--title-pcre`, `--ext-diff`, `--textconv` are the
      worked instances. An entry may be read-only in every argument it names and still hand
      execution to the program it permits.
- [ ] **Record the unbounded-path residual at the point of derivation.** The contract bounds the
      *argument space* but never requires the FILE token to be repo-contained: the worked shape
      `\Acwf-markdown-reader section '[^'\n\r]*+' [^ \t\n\r]++\z` admits an absolute path and
      `..`, so a bounded reviewer can read any file the user can and land it in agent context.
      **Safe under this bound** — the bound is on mutation, and every reviewer already holds
      `Read` — so this is a stated residual, not a defect to fix here. It is recorded because
      it is the same class the design deferred for the reference resolver, and an unstated
      residual gets discovered as a gap.

**Also at derivation:**
- [ ] Author `examples` per entry (Step 4 requires them). These are the same observed commands
      the audit already records — write them once.
- [ ] Apply `.cwf/docs/conventions/shell-hygiene.md` § "The read-only command allowlist seed"
      as the admission criterion. Do not author a second one.
- [ ] Name the working-directory dependency: a repo-relative helper path matches only because
      `shell-hygiene.md` § "Launch subagents from the project root" guarantees the cwd. An
      absolute-path invocation of the same helper will not match — a consequence to state, not
      a bug to patch later.
- [ ] **Confirm or drop `claude`** as an `agent_type`. There is no in-tree evidence for it,
      unlike `general-purpose`. The evidence may be unobtainable: `pretooluse-payload-capture`
      is opt-in and defaults false. If it cannot be confirmed, **drop it** — an unverified entry
      in an exemption list is a permanent hole in a default-deny bound.
- [ ] Keep the set small. NFR1 makes size a performance input and every entry is an audit
      obligation.

### Step 8: `--check` (DD7), in value order

- [ ] **Pattern text** per effective rule at `:614-617` — the authored string, per Step 4.
      Without it DD3 has no compensating control at all.
- [ ] **Lint/probe drops**, in the same shape as the existing
      `dropped: <id> (checked-in perl rule, …)` line at `:593-594`. Reuse that shape.
- [ ] **Stale-disable detection** (DD7 item 3a, new). An `enabled: false` entry whose id
      matches no embedded default is flagged. DD2's narrowing durability depends on id
      stability, and today a stale disable and a working one look identical.
- [ ] **Shadowed-default detection** (DD7 item 3b) — **reuse the existing line, do not write a
      detector.** `run_check` already prints `Overridden ids (defined in more than one layer)`
      from a `%count` walk over every layer (`:599-609`), and already prints per-rule
      `provenance` at `:614-617` — so a trusted-layer body shadowing an embedded id shows as
      that id carrying `project-local` where its siblings carry `embedded`. The change is to
      **have `load()` surface the embedded layer** to that loop, plus a clause in the heading's
      wording saying why
      shadowing matters for an allow-on-match set: by `merge_rules` id precedence
      (`.cwf/lib/CWF/ToolCheck.pm:111-126`) the copy wins permanently, so a later upstream
      **tightening** is silently overridden with no diff in the project to review — DD2's
      rejected asymmetry running the more dangerous way. A data-flow change and a wording
      change, not a new detection block.

      **Not via `read_layers`.** Revision 4 listed that branch first, and the first option
      listed is the one that gets built. `read_layers` lives in the hook at
      `pretooluse-bash-tool-check:148`, is plugin-agnostic, and feeds both `evaluate_plugin`
      (`:417`) and `run_check` (`:546`) — teaching it about AgentScope's defaults puts plugin
      specifics into shared code and contradicts this step's own scope ("`run_check` reporting
      only. The hot path is untouched").
- [ ] **The effective `exempt-agents` set** — the resolved list, the layer that supplied it,
      and whether it came from `DEFAULT_EXEMPT` or from a layer. Entries matching no launched
      agent type are flagged, on the same staleness argument as item 3a. This is the only key
      that removes the bound **entirely** for a named agent, it is read from an untracked file,
      and it has no `enabled: false` idiom — yet revision 2 gave `--check` diagnostics for
      three strictly lower-value conditions and none for this. Under Step 5's replace
      semantics a project-local layer silently replacing a user-global list is otherwise
      invisible.
- [ ] **DD6's upgrade detection** — rules present, no `activation` key, default now `enforce`.
- [ ] **`inert:` line** near `:561-563`. Scope check, honestly: the four states are already
      nearly distinguishable (`activation:` at `:555`, `effective rules (N)` at `:612`, the
      empty-allowlist warning at `:623-626`, `REGISTERED matcher differs` at `:529`). This is
      legibility, not capability.
- [ ] **Trusted-layer parse failure** — *half inherited*. The `layers:` block at `:565-578`
      already prints `$l->{state}`, covering `unreadable`/`unparseable`. Add the missing
      sentence: what a bad parse on a trusted layer now causes (Step 2's scoped deny), because
      the state token alone does not say it.
- [ ] Do not weaken `:629-630`'s never-pipe-into-agent-context warning. Pattern text makes that
      pre-declared hazard larger, so it matters more.

### Step 9: Documentation

- [ ] **`.cwf/docs/tool-check-rules.md`** — four falsified sites plus DD15's clause:
      - the Plugins table row and `:24` (no longer inert, no longer "has no rules yet");
      - `:216-219` ("Every other plugin is **off** until a trusted layer turns it on");
      - the Rule schema at `:124-158` — add `exempt-agents` (**trusted layers only**, per DD5;
        the checked-in layer does not participate at all). **Not `examples`** — the closing paragraph of this step gives the reason;
      - `:91-96` — the project-local layer's role widens from the ephemeral
        `/cwf-config tool-check off`/`on` toggle ("do not hand-edit the files") to the
        sanctioned home for `agent-scope` widenings. **This edit also carries DD15's
        hand-author clause**: `agent-scope` has no seeder, so the user creates
        `<root>/.cwf/tool-check/agent-scope/settings.local.json` by hand, with the shape taken
        from `c-` § "The layer file" — reuse that JSON block, do not author a second one.
        Naming the file and its starter shape is what turns DD2's "a user adds a JSON entry"
        from true-in-principle into an instruction someone can follow, and it costs a clause in
        an edit already being made.

      **State the integrity residual at the point the instruction is given.** `.cwf/tool-check/`
      is untracked and unrecorded in `script-hashes.json`, and `cwf-manage validate` is
      allowlist-based — it checks only recorded paths and never scans for unexpected files. So
      a hand-authored trusted layer that widens the allowlist or exempts an agent produces no
      diff, no hash violation and no validate signal; the only detector is opt-in `--check`.
      This edit turns that from "possible" into "documented procedure", so the residual is
      stated here, repeated in the `h-` note, and the file's expected mode is given (it is the
      sole authority that can widen a bounded agent's `Bash`).

      Say which plugin each statement applies to; do not make a plugin-specific document
      plugin-agnostic. **Do not** add `examples` to the Rule schema — the probe pass is gone,
      and `load_layer` discards the key anyway (Step 4).
- [ ] **`.cwf/docs/conventions/shell-hygiene.md`** — beside the scratch-script instruction at
      `:20-23`, state it does not apply to a bounded agent, cross-referencing
      `.cwf/docs/conventions/tmp-paths.md`. **This document only**; `:15-16` is the
      single-sourcing rule that makes a second copy a defect, and
      `cwf-agent-shared-rules.md:65-67` links here and carries it.
- [ ] **`.cwf/docs/skills/cwf-agent-shared-rules.md`** — DD8's clause. This document owns the
      report contract, so the clause belongs here.

      **Write ONE clause with two triggers, not two adjacent clauses** (`c-` revision 6). The
      two triggers are one behaviour with one disposition, and two near-identical paragraphs in
      the same file — each separately asserted by `e-` — is the duplication DD16 forbids one
      file over. The clause, restated in full because it is what `f-` must write:

      > A check you could not perform — whether **refused**, or **never attempted** because no
      > permitted command could perform it — is `state: error`. Name the command you would have
      > run. Do not fall back to a read you did not perform, and do not report
      > `state: no findings`.

      **Why the second trigger is not optional.** DD8 as originally shaped fires on a `Bash`
      call that was *refused* — there is a `DENY_REASON`, a `--check` signal and a transcript
      record. A reviewer that reads the shared rules, sees that no permitted command could
      perform its check, and therefore **never issues the call** produces none of those and
      reports `no findings`. That is the laundering DD8 exists to prevent, arriving by the front
      door. **The report leads with the claim that could not
      be settled and the capability it needed** — not with a command to paste. Any command text
      is marked as **data**, with its provenance named: it was composed by a bounded agent
      whose input is untrusted reviewed content (FR4(c)), so a poisoned plan file can shape
      that string and the human's only reason to run it is that the reviewer asked. Say in the
      clause that the reader is the one authorising it. A human is a gate, but a thin one, and
      writing "here is the command, please run it" makes it thinner. `e-` asserts the clause's
      presence *and* its unattempted-case wording.
- [ ] **The orchestrator must not auto-run reviewer-composed command text.** State it where the
      escalation is stated. An unbounded agent executing strings authored by a bounded one is
      DD5 residual 1's delegation bypass wearing a helpful hat — the bound removed, not
      honoured.
- [ ] **A bounded-Bash caveat in `cwf-agent-shared-rules.md` too** — revision 2 put the
      tier-ladder consequence in the convention alone, on a misreading. `:33-35` says the
      *caller classes, the failure rule and the trust posture* are stated once elsewhere; **the
      ladder itself is restated in full at `:36-43`, tier 5 verbatim** ("Last resort — Bash with
      program composition (`find … -exec …`, multi-stage pipelines, `xargs`)"), and that is the
      file the reviewer agents load. `:64` is a pointer to the rubric, not a substitute for it.
      The single-sourcing objection does not apply either, because `:30-32` already carries a
      grant-conditional caveat of exactly this shape ("**If your grant omits Bash** … the
      primary and correct path, not a degraded fallback"). Add one clause in that voice for
      tiers 3–5 under a *bounded* Bash, pointing at the full statement in the convention: the
      trigger belongs here, the doctrine stays single-sourced there.
- [ ] **`.cwf/docs/conventions/subagent-tool-selection.md`** — the substantive tier-ladder consequence
      (`c-` Evidence-method source 2, and a Validation checkbox). The ladder positively
      sanctions tier 3 (`rg`/`grep`), tier 4 (`sed`/`awk`/`cat`/`head`/`tail`) and tier 5
      (program composition — `find … -exec …`, pipelines, `xargs`). DD1 admits **no**
      composition at all, so for a bounded agent tier 5 is structurally unreachable and tiers
      3–4 are reachable only by enumeration. A reviewer told tier 5 exists and then denied it
      reads the denial as a bug, files it as one, and the control loses credibility for a
      reason that is documentation rather than design.

      **The caveat has a home and an established voice**: tier 2 at `:40-46` already says an
      agent granted **no** Bash uses `Read`/`Grep`, and that for that agent those are "the
      **primary and correct path**, not a degraded fallback". Extend that same sentence's logic
      from no-Bash to bounded-Bash across tiers 3–5. This is a short amendment to existing
      framing, not a new doctrine — and `cwf-agent-shared-rules.md:34` records that the ladder
      is stated once *here*. Keep the doctrine here; the trigger goes in shared-rules, above.
- [ ] **`.cwf/docs/reference/cwf-markdown-reader.md`** — record **two** couplings, the second
      generalised out of Step 7 correction 5. `c-` places this here because that helper's
      decisions already live here (`:354-365` is the precedent — the derived `Bash(…:*)` grant
      recorded as a decision):
      - the permit is derived from the POD-single-sourced usage, so **a CLI change must move
        the permit**;
      - **the generated `Bash(<helper>:*)` grant and the `agent-scope` permitted set are
        separate surfaces** — adding a command-helper adds a grant automatically and a permit
        never. This is the durable form of correction 5's hazard; a per-helper table would have
        been a snapshot that said nothing about the helper added next year.
- [ ] **Record the permit↔instruction-text coupling where the invocation form is authored** —
      the same treatment correction 1 gives the CLI. The permit is coupled not only to the
      helper's CLI but to the *invocation form* written into agent-facing instructions
      (`cwf-agent-shared-rules.md:25-27`, and the convention's cwd rule, which is advisory —
      "confirm your cwd is the working-tree root" — not enforced). Reword those to an absolute
      path, or have one flow fan out from a subdirectory, and **every** reviewer helper call
      denies at once. The observable symptom is a fleet of reviewers reporting "check not
      performed" under the DD14 clause above — which reads as reviewer behaviour, not as a
      broken permit. That misdiagnosis is the reason to write the coupling down.
- [ ] **`h-` rollout notes — five, and they are now the most important artefact `f-` writes**,
      because every one of the owner's rulings converts a design question into something a user
      meets on upgrade:
      1. **Every subagent is bounded.** No exemption path exists (Step 5 cut), activation is
         `enforce`, so `general-purpose`, `Explore` and `Plan` are denied against a
         reviewer-shaped allowlist. **Headline, not footnote** — the most likely thing anyone
         hits. Recovery: `activation: off` in the layer file, or add permits to it.
      2. **The silently-armed population.** `ACTIVATION_DEFAULT` is `'off'` today, and writing
         rules was explicitly *not* opting in; any project that hand-authored agent-scope rules
         since Task 241 without an `activation` key becomes `enforce` on a version bump.
      3. **A plugin crash denies everyone, deliberately.** Owner-accepted: loud failure is
         wanted. Say it is considered, so nobody "fixes" it into a silent failure. Recovery is
         the same `activation: off`.
      4. **The integrity residual.** The operative set is in an untracked, unrecorded file that
         `cwf-manage validate` cannot see, so `--check` is the only detector for a widening.
      5. **No guided repair.** Editing the layer file is the escape hatch; there is no tooling
         for it. State the limitation rather than implying a smoother route.

      The literal layer path and a minimal starter JSON ship with note 1 — `activation` and
      `rules`, **not** `exempt-agents`, which is not a key this release has.
- [ ] **DD11's `permissions.deny` tier — DECLINED by the owner. `f-` records the refusal, and
      builds nothing.** The reason answers the finding rather than deferring it: **review agents
      cannot write files — that is the whole point.** CwF's ten reviewer definitions carry no
      `Write`, `Edit` or `NotebookEdit` grant, so the residual the deny tier would mitigate is
      not reachable for the population this task bounds.

      Edit Constraints so the residual carries its refusal: the gap applies only to a
      *consuming project* that grants a write tool to a reviewer-shaped agent, which is that
      project's decision. A residual with an unexplained gap reads as unexamined; one with a
      recorded reason reads as decided.
- [ ] `BACKLOG.md` — Note 1's manifest decision.
- [ ] **DD15's `f-` prohibition, as concrete assertions** rather than "no layer file is
      written" — which would forbid `e-`'s own fixtures, since
      `t/pretooluse-bash-tool-check-compose.t` already writes
      `.cwf/tool-check/agent-scope/settings*.json` under a tmp root and `e-` needs more of
      them. The three assertions: `tool-check-seed` unchanged in `script-hashes.json`; no
      `agent-scope` branch in `.claude/skills/cwf-config/SKILL.md` or
      `.claude/skills/cwf-init/SKILL.md`; `.cwf/tool-check/` still absent from the repo working
      tree.

### Step 10: Remaining tests

- [ ] FR1's seven routes plus FR2's composition variants against the shipped set — AC1(b)'s
      codified regression suite.
- [ ] The Task 252 commands (`git init`, `git add`, `git commit`) as a named regression case.
- [ ] `t/pretooluse-bash-tool-check.t` — `--check` distinguishes `enforce`, `observe`, `inert`,
      `not loaded`. This is FR7's real delta.
- [ ] DD13's degradation path — assert the **existing** behaviour per Note 2 (absent /
      unreadable ⇒ `error`; empty ⇒ `no findings: empty changeset`). No production change.
- [ ] **The instructed command string matches the shipped permit.** A regression asserting the
      exact invocation form written in `cwf-agent-shared-rules.md:25-27` matches the shipped
      `cwf-markdown-reader` pattern. This is the coupling Step 9 records, given a test — without
      it a documentation reword silently denies every reviewer helper call, and the symptom
      looks like reviewer misbehaviour.
- [ ] `prove -r t/` clean. Bare, no inline `PERL5OPT`.

### Step 11: Integrity and validation

- [ ] **Pre-refresh verification first**, per `.cwf/docs/conventions/hash-updates.md`
      § "Pre-refresh verification": `git log --oneline <last-hash-set-commit>..HEAD -- <path>`
      **per file**, confirming the intervening commits are the intended modifications. The
      earlier draft went straight to `sha256sum` and skipped this.
- [ ] `sha256sum` **every recorded path listed in § "Files to Modify"** — do not carry a
      count here. Revisions 3 and 4 both went stale at "seven" while that list grew, and
      `cwf-manage validate` is allowlist-based, so a path omitted from the refresh produces
      **no violation at all** — the omission is silent. `workflow-preamble.md` is an **add**,
      not a refresh. Update
      `.cwf/security/script-hashes.json` in the same commit as the edits.
- [ ] `cwf-manage validate` clean. Permission drift is fixed on sight via
      `cwf-manage fix-security`; recorded modes are a **ceiling**, so restore edited files to
      their recorded mode, not a bumped one.

## Code Changes

### Before — a trusted layer's parse failure escapes the plugin's scope gate

```perl
# AgentScope::load
if ($prov ne 'checked-in') {
    if (!$err && $state eq 'unparseable') { $err = { ... }; }
}
# -> evaluate_plugin:364 discards the verdict; every Bash call denies.
```

### After — the failure is scoped, and every pattern is verified before it can be trusted

```perl
# The trust boundary bounds what a layer's FAILURE causes, not only what it
# DECLARES — the same reasoning this file already applies to checked-in layers.
push @{ $state{load_failures} }, { layer => $prov, kind => $kind };
...
# Validate, do not cache: `regex` stays the authored string, so --check prints
# what the operator wrote AND the scanner lints the same string the matcher
# matches. ONE pass: scan_pattern() walks the source with \G//gc, emitting
# L1-L8 from a single traversal. L8 (no shell-operator byte reachable outside
# a single-quoted span) is what lets the behavioural probe pass be dropped.
my $qr  = eval { qr/$pat/ };
my $why = $@;                       # copy immediately; $@ is a single global
next unless defined $qr;            # never branch on $@
```

Illustrative — `f-` writes the code; the shape above is the decision, not the diff.

## Test Coverage
**See e-testing-plan.md for the complete test plan.** Steps 2–5, 8 and 10 name what must exist;
`e-` owns the Given/When/Then and the coverage argument.

## Validation Criteria
**See e-testing-plan.md.** Two bind this plan specifically: `prove -r t/` clean including
every repair named in Steps 3 and 5, and `cwf-manage validate` clean with **every**
manifest entries refreshed in the same commit as the edits.

## Decomposition Check
- [ ] **Time**: >1 week? No — 3 days; Step 2 added scope, and revision 2 added two doc targets
      and a second lint pass without changing the shape of the work.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes.
- [x] **Risk**: high-risk components needing isolation? Yes — and review raised it: arming a
      fail-closed check by default is what makes Step 2's defect reachable.
- [ ] **Independence**: separable? No. Steps 2–6 all land in one file and share the load path.

**Two signals, decomposition still not recommended** — unchanged.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Four deferral temptations, named in advance:
- **Step 2** will look like scope creep from a review comment. It is the difference between
  arming a guardrail and shipping a lockout primitive.
- **Step 4's scanner** is now the *only* load-time control, so every rule L1–L8 it drops is a
  rule nothing else enforces. Revision 2 had a second pass to fall back on; revision 3 does
  not, deliberately. L8 in particular is what replaced the probe — implement it, or the
  composition-safety property has no owner at all.
- **Step 7's audit** is the deliverable, not paperwork. A set shipped without its per-entry
  read-only argument fails AC2 and AC9 whatever the tests say. The `script-hashes.json` walk
  (correction 5) is part of it, not an extra.
- **The test repairs in Steps 3 and 5** must not become "adjust the numbers until green". A
  changed expectation that was not re-derived is a test that no longer asserts anything — and
  TC-11 under Step 5 is the sharp case, because it goes on passing while testing the wrong
  thing.

## Plan Review — implementation (rounds 1–2 — SUPERSEDED, retained as evidence)

Condensed under DD16 clause 3; the reports are the record.

| Round | Run key | Outcome | Reports |
|---|---|---|---|
| 1 | `bc1f4e093e3e` | all findings applied | `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/bc1f4e093e3e/` |
| 2 | `91721b3676d8` | probe pass removed, L8 added, Step 2's blanket deny withdrawn. Security and best-practice resolved to `predecessor state unknown` — the cost of round 3 of the *design* review having been narrowed to three lenses | `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/91721b3676d8/` |

## Plan Review — implementation

Plan revision reviewed: `826dc74e730e886f1697bd657abd1684886fe68b`
Run key: `826dc74e730e`

Mechanical check: 3 findings, all the same `:line`-suffix false positive
(`cwf-config/SKILL.md:58`, `cwf-init/SKILL.md:149`, `install.bash:33-34`) — all three files
verified present. The extractor strips `#anchor` at `:277` but not a `:line` suffix. The fix
travels with the reference resolver to the purge backlog entry rather than being adjudicated a
sixth time.

All five lenses ran, each with a resolving predecessor report — the chain the design round
restored is intact.

**This round made the task smaller, which is the headline.**

Improvements found that `c-design-plan.md:145-146` had **pre-committed** to the
wrapper-plus-pre-filter alternative *"if the L7 quoting rule requires a third correction"*, and
that L8 **was** that third correction — built in revision 4 without the trigger ever being
recorded as fired. Both of `c-`'s original rejection reasons had also been voided: three
bespoke deny reasons now exist, so a fourth is the established pattern rather than a new cost;
and **L8 imposes the `$`/backtick foreclosure anyway**, at authoring time instead of input
time. The plan was paying the alternative's price and keeping the lexer.

Taken in full, and verified by execution rather than argued:

- **L1 deleted** — anchoring is structural once `load()` stores `\A(?^aa:…)\z`.
- **L4's Unicode half deleted** — `/aa` makes it structural.
- **L7, L8 and L4's newline half deleted** — one pre-match refusal of shell-operator bytes
  replaces all three, and does it over the **command**, where the answer is exact, rather than
  over the pattern, where L8's own text conceded it was an approximation.
- **The `use re '/xms'` exposure closes by construction**, retiring the prohibition-plus-test
  the previous revision needed.
- **L2 survives** — tested: `\A(?^aa:git status|.*)\z` matches `rm -rf /`. The wrapper contains
  alternation syntactically but a permissive branch still admits everything.

Net: the scanner drops from eight rules to five, and the rule family responsible for two
revisions and one demonstrated security bypass is gone. `h-` carries the `$`-in-single-quotes
foreclosure note, exactly as `c-:146` directed.

**Two lenses independently found that revision 4's own `exempt-agents` fix was
unimplementable.** `CWF::ToolCheck::trusted_layers` (`ToolCheck.pm:189-193`) is a fixed
`@by_prov{'project-local','user-global'}` slice, so an `embedded` provenance is structurally
invisible to it — the key could never be read, and extending the function edits a file `c-`
declares comment-only. Revision 4 asserted three mechanisms (a constant, an embedded key, a
`trusted_layers()` read) of which only the constant works, and the paragraph claiming
"'trusted layers only' is satisfied without a file anyone has to author" was written without
opening the function it named. **Eighth instance of this task's standing defect, written in the
same session that named it as the task's top defect predictor.**

**And the accompanying failure-direction rule was wrong in the opposite direction.** "Any
trusted layer failed to load ⇒ `exempt-agents` is empty" would, under `enforce`, let one typo
in the file the rollout *instructs* operators to hand-author bound every delegated agent for a
whole session — unscoped by layer, so a broken user-global file does it in every project at
once. It also contradicts the gate order this plan pins for the opposite reason. Corrected in
both files to fall back to `DEFAULT_EXEMPT`, which closes the real hazard (a narrowing replaced
by a wider **layer-supplied** list) without the outage.

**Four lenses hit the same stale count**, two sections below the bullet warning about it: Files
to Modify said nine recorded paths, Step 11 and Validation Criteria still said seven. Because
`cwf-manage validate` is allowlist-based, executing the seven-item list would have shipped
`workflow-preamble.md` — a **new** registration of a doc that binds agent behaviour and carries
a command-injection guard — outside integrity coverage, **with validate green**. Both numerals
are replaced with a derivation instruction; a corrected count is how this recurred.

**One author response from the previous round was false when written.** The design round's
security finding was accepted "by deferral", and the response recorded the resolver's
containment, symlink, read-cap and no-echo requirements as having travelled to the backlog
entry. They had not — `BACKLOG.md` carried only the alternation and retire-before-purge. That
is precisely what this plan's own Note 1 calls "a flag recorded only in a plan file is a flag
that evaporates". The requirements are now folded into the entry in full, along with the
resolution base, heading source, `:line` strip, advisory disposition, private-sub coupling and
duplicate-heading carve-out.

### Security Review

**State**: findings

Summary: Step 5's DEFAULT_EXEMPT cannot reach verdict() through trusted_layers() (ToolCheck.pm:189-193 is a fixed project-local/user-global slice, embedded is excluded), so the step's two halves contradict and the literal reading ships enforce with an empty exemption set — the delegation outage it claims to have pre-empted; the same step's "any trusted layer failed to load => exempt-agents is empty" does not say whether DEFAULT_EXEMPT is also wiped, which decides between a one-typo session-wide bound (Step 2's withdrawn lockout class) and a silent widening. Step 11 and Validation Criteria still refresh seven manifest paths where the file list says nine, and the missing ninth is workflow-preamble.md, a NEW registration of a behaviour-binding doc — allowlist-based validate would stay green with it uncovered. The design round's resolver containment/symlink/read-cap/no-echo requirements were accepted by deferral but are absent from BACKLOG.md:6402-6414, surviving only in c-:915-924. Minor: the AC2 entry contract never bounds the permitted FILE argument, so an absolute or `..` path is admitted — safe under a mutation bound, but record it as a residual. L8, the exempt-agents --check diagnostic, the untracked-layer integrity residual and DD11 reason discipline are all correctly applied from round 2.

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/826dc74e730e/security.md`

### Best-Practice Review

**State**: findings

Summary: Step 4's flag pin offers a remedy that cannot work — a `(?^…)` reset on the lint's copy leaves the match at ToolCheck.pm:155-158 compiling the raw authored string under whatever lexical `use re` is in scope, so only the prohibition-plus-test option closes it and making the other work edits a file `c-` declares unchanged; #169's non-backtracking requirement is imposed on the permits but not on the scanner's own per-call token patterns, which run inside the alarmed region the plan concedes is uncontained for `budget-exhausted`; and the scanner's four adversarial inputs all test classification, with no truncation or degenerate case (empty pattern, trailing lone backslash, unterminated class, `\Q` without `\E`) to make the "cannot die" property mechanical rather than a discipline

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/826dc74e730e/best-practice.md`

**Harness note**: the injection detector fired on this report (`permissions-allow-deny`), on the
reviewer's discussion of the `permissions.deny` tier carried forward from its design-phase
report. Adjudicated benign. Recorded in the preserved file's header as well as here, because
step 0f delivers the lens file and not this block.

### Improvements Review

**State**: findings

Summary: c-design-plan.md:145-146 pre-committed to the wrapper-plus-pre-filter alternative "if the L7 quoting rule requires a third correction", and L8 is that third correction, but d- neither takes it nor records the trigger firing — and L8 already imposes the $/backtick foreclosure that was the alternative's stated rejection reason; I tested that storing \A(?^aa:pattern)\z deletes L1, deletes L4's Unicode half, neutralises inline (?m), and closes the use re '/xms' exposure by construction (option 1 of two the plan offers), while a pre-match refusal of shell-operator bytes deletes L7, L8 and L4's newline half — L2 is NOT subsumed (tested: \A(?^aa:git status|.*)\z matches "rm -rf /") so the scanner shrinks from eight rules to about five rather than disappearing; separately, Step 2's sixth owner decision names normalise_verdict, which takes no payload (ToolCheck.pm:413) and so cannot scope anything — the mechanism that can is an in_scope() predicate at evaluate_plugin:336 using the is_subagent_call the plugin already has, containing all four incompleteness kinds at once; and Step 11 plus Validation Criteria still say "seven" manifest paths where Files to Modify says nine, which would leave glossary.md and workflow-preamble.md unrefreshed and validate red

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/826dc74e730e/improvements.md`

### Robustness Review

**State**: findings

Summary: the subagent exemption list is specified three incompatible ways and the mechanism the plan asserts cannot read it, while a single typo in the hand-authored config file empties every exemption and bounds all general-purpose and exploratory subagents for the whole session

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/826dc74e730e/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan carries a second, stale count of the files whose hashes must be refreshed (seven against its own list of nine), tells the implementer both to add and not to add a schema key the loader silently discards, drops the one convention row that still prescribes the retired reference form from its amendment scope, and defers the checker for the new form on an argument that covers converted references but not the new ones this task authors inside the checked tree

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/826dc74e730e/misalignment.md`

## Status
**Status**: Finished
**Next Action**: `/cwf-testing-plan 253`
**Blockers**: None blocking `e-`. **Seven** owner decisions now stand — the six in the table at
the top, plus DD11's `permissions.deny` tier (Step 9). Two can stop `f-`: DD6's pressure valve
(Step 6 makes `enforce` conditional on a remediation route that does not exist yet) and the
`matcher-raised`/`budget-exhausted` containment (Step 2 — the general fix modifies files `c-`
declares unchanged).

**Revision 5 is that round applied, and it removed more than it added.** The scanner drops from
eight rules to five (L1, L4's two halves, L7 and L8 all deleted by the wrapper plus pre-filter
`c-:145-146` had pre-committed to); the `use re` prohibition-plus-test is retired because the
wrapper closes that exposure by construction; owner decision six is re-posed at a site that can
actually answer it, at a smaller price. Corrections: `exempt-agents` is a code constant read
alongside layer overrides, not an embedded-layer key `trusted_layers` cannot see; a failed layer
load falls back to `DEFAULT_EXEMPT`, not to empty; the manifest set is **derived**, never
counted; `:20` rejoins the convention amendment; and the resolver requirements were actually
written into `BACKLOG.md` this time.

**Revision 4 caught up to `c-` revision 6, and one change went the other way.**

- **Step 1 is now the reference convention** (owner-directed), with patterns-first folded in
  beneath it. Deliberately **not** a renumber: `c-` cites `d-`'s Step 7 by name, and shifting
  every step to insert one would have made the design file stale in the same edit that landed
  a rule against stale cross-references.
- **DD16 is re-scoped to its rule and test.** The `SectionRefs` alternation, the
  `plan-mechanical-check` resolver and the citation conversions moved to the `BACKLOG.md` purge
  entry after the owner re-ruled on the corrected price. **No hashed executable changes for
  DD16.** The glossary went the other way — into this task, because it is the definition and
  the only shipped one.
- **L3 is inverted to an allowlist**, and the `use re` exposure is pinned at
  `ToolCheck.pm:155-158` — the *match* site — rather than at `AgentScope.pm`, which is where
  revision 3 put it and is not where the lexical pragma would bite.
- **DD8 becomes one clause with two triggers**, not two adjacent paragraphs.
- **DD11's `permissions.deny` tier** is now a complementary control with an owner decision and
  an `h-` deliverable, not a rejected alternative.
- **Step 7 is rewritten to DD16's own rule** — imperatives and exclusions restated in full,
  demonstrations cited. It is the transcription the improvements lens found, so it is the
  before/after the rule ships with.
- **`c-` was corrected from `d-`, not the reverse.** `c-` revision 6 specified **union** for
  `exempt-agents` across layers; Step 5's **replace** plus the parse-failure rule is better
  reasoned and stands, and the design file was amended to match. Union would have made the
  exemption list un-narrowable on the one key that removes the bound entirely.

**Revision 2** was the `c-` catch-up: Step 4 restored the source scanner alongside a probe
pass; Step 3 gained DD2's embedded-id stability rule; Step 8 gained DD7 items 3a and 3b;
Step 6 made `enforce` conditional; Step 7 gained the five derivation corrections and the entry
contract's fourth part; Step 9 gained DD15's hand-author clause and two new documentation
targets; and the manifest went five → seven paths.

**Revision 3 is that review round applied, and it removed more than it added.**

- **The probe pass is gone; L8 replaces it.** Three lenses converged from three directions —
  the scanner can decide its sole unique property with one more rule; that rule *is* the fix
  for a `$(id)` bypass security found in an unquoted argument class; and the probe was never
  implementable, because `load_layer:93-96` builds entries from a closed key list and would
  have discarded `examples`, dropping every entry at load and leaving the protection silently
  absent under `enforce`. `examples` survive as the audit artefact, asserted in `e-`.
- **L1 became a scanner obligation.** A pattern with `\z` and no `\A` passed every probe and
  was in no scanner rule, while `rule_matches` matches unanchored.
- **Step 2's blanket subagent deny is withdrawn** — wider than the failure it contained, and
  it cited a precedent (`AgentScope.pm:86-102`) that does the opposite. Drop the layer, let
  the allow-on-match path run, augment the deny reason.
- **Two lockout routes are now stated rather than implied.** `matcher-raised` and
  `budget-exhausted` reach the same session-wide deny by a path Step 2 does not touch.
- **Three failure directions settled that revision 2 deferred or got wrong**: drop-to-empty
  denies rather than abstaining; `exempt-agents` resolves to the empty set when a trusted
  layer fails to parse (replace semantics otherwise *widen* on a typo); and the gate order in
  `verdict()` is pinned with a reason per position.
- **Reductions**: DD7 item 3b reuses `run_check`'s existing `Overridden ids` line instead of a
  new detector; correction 5 records a coupling instead of ~30 written justifications.
- **A citation of mine was corrected**: `cwf-agent-shared-rules.md:34` does not say the tier
  ladder is single-sourced elsewhere — the ladder is restated in full at `:36-43`, in the file
  reviewers actually load, so the caveat goes in both files.

**Note 2 records one correction owed back to `c-`**: DD13's "empty changeset ⇒ `state:
error`" contradicts `.cwf/docs/skills/security-review.md:268`, which deliberately makes an
empty changeset `no findings`. The absent/unreadable half is already shipped. `f-` makes no
change to that file.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**Executed substantially as planned, with the deviations recorded in full at `f-` §
"Deviations from plan" (eight, numbered).** Everything the plan named as a file to modify was
modified; eleven manifest entries were refreshed in the same commits as their content.

Not in the plan and built anyway:
- **`t/agent-scope-lint.t`**, 28 subtests. The lint contract turned out to need one.
- **The quote-aware pre-filter**, replacing the planned flat byte filter.
- **The `--check` reporting surface** in `pretooluse-bash-tool-check` — `inert:`,
  `UPGRADE NOTE`, `TRUSTED LAYER DROPPED`, dropped-rule lines, `BROKEN CONFIG`,
  `STALE DISABLE`. Grew from one acceptance criterion into the feature's only observability.

Planned and not built:
- **Anything that calls `seed-agent-scope`.** The seeder exists and has zero callers.

The DD2 reversal removed more implementation work than it added: shadowed-default detection
needed no code at all (defaults in a real layer file already join `run_check`'s `%count`
walk), and `merge_seed`'s deletion asymmetry was settled by create-once rather than by a merge
policy. Only `ensure_parent` needed generalising.

**Gates**: `prove -r t/` 1,461 tests across 90 files, all passing. `cwf-manage validate` OK.

## Lessons Learned

**Read the artefact your generator produces, not just the tests over it.** A rule was written
with a double-quoted Perl string, so `\n` and `\r` interpolated into **literal control bytes**
that reached the JSON layer file. Every test passed. It was caught by opening the seeder's
output and looking at it. `q{}` fixed it.

**A fixture repaired to make a test pass can pass for the wrong reason.** Changing `\Als\b` to
`ls` stopped `ls -l` matching, and one subtest still passed — because `lint_emptied` denied for
an entirely different reason. A green test after a fixture edit is not evidence the fixture is
right.

**A test can assert the defect as the contract.** The FR3 subtest did exactly that and had to
be rewritten to assert containment (main agent allowed, permitted command allowed,
non-permitted denied naming the layer). Writing the test from the implementation rather than
from the requirement produces a test that defends the bug.

**Symmetric encode/decode or neither.** Adding `->utf8` to `encode_settings` without the
decode side broke seeder idempotence — the starter set contains `…`, which produced mojibake
on re-seed. `t/tool-check-seed.t` TC-S1 caught it, which is the one defect in this task a test
did catch, and it caught it because a test for that exact property already existed.

**When a premise is removed, the work that depended on it may shrink rather than grow.** The
DD2 reversal looked like it would add implementation surface and it deleted more than it
added. Re-deriving the plan after a reversal is cheaper than porting it.
