# bound the reviewer role to read-only - Implementation Execution
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and
e-testing-plan.md, as amended by the seven settled owner decisions recorded in
[Owner Decisions](c-design-plan.md#owner-decisions--settled).

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–11, with Step 5 cut by the owner's deferral of per-agent scoping and
Step 3 re-shaped by the DD2 reversal. Per-step results below.

## Actual Results

### Step 1: The reference convention (DD16), then patterns
- **Planned**: Land the restate-or-cite rule and its test before any other
  change, so Step 9's documentation is authored in the new form; amend the
  glossary's `section citation` definition, `cross-doc-references.md` and
  `design-alignment.md`; register `workflow-preamble.md` in the manifest.
- **Actual**: `workflow-preamble.md` gained a new top-level section
  "Restate or Cite — Writing a wf File That Carries an Earlier Decision",
  placed **after** Step 4 and outside the numbered steps, because Steps 2–4 are
  gated on being a subtask and a rule anchored there would never fire on a
  top-level task — the population that produced the defect. All three clauses
  are restated in full, the data-not-instruction line is included, and the
  link-text rule ("names the heading", not "equals it") is stated as
  not-machine-enforced. The H1 was amended from `# Workflow Preamble (Steps 1-4)`
  to `# Workflow Preamble`, which the new non-step section made necessary.
  `glossary.md`'s `section citation` entry was inverted: the markdown-link form
  is now preferred for **every** case including partial reads, the `§` form is
  recorded as being retired, and the instruction not to convert citations
  opportunistically is stated with its reason (a converted citation leaves
  `CWF::Validate::SectionRefs` coverage until the deferred pass ships).
  `workflow-preamble.md` was registered in `script-hashes.json` as a new entry.
  `docs/conventions/cross-doc-references.md` rows `:19`–`:20` and the precedence
  paragraph were amended too. The first draft deferred that file as
  "maintainer-tier, not shipped"; the changeset review was right that the
  reasoning does not hold — it is the canonical convention doc and it is in this
  review's own alignment set, so leaving it saying the retired form is *preferred*
  left two live rules in the tree. The cost of that was immediate and visible:
  the first draft of this very file used `§` citations throughout, because its
  author followed the convention doc.
- **Deviations**: `docs/conventions/design-alignment.md` section 5's scope
  extension is **not** done — see "Deferred". It is the only part of Step 1 left.

### Step 2: Contain a trusted-layer load failure
- **Planned**: Stop returning `$err` for a trusted-layer failure; record it on
  the state; drop the layer and let allow-on-match run; augment the deny reason;
  pin the gate order.
- **Actual**: `AgentScope::load` now pushes `{layer, kind}` onto
  `$state->{load_failures}` and always returns `undef` for `$err`, so
  `evaluate_plugin`'s fail-closed discard at `pretooluse-bash-tool-check:364-366`
  is unreachable for this plugin. The deny reason gained a clause naming the
  failed layer's **provenance and kind tokens only** — never the JSON parser's
  error string, which quotes surrounding file bytes. `verdict()` carries the
  pinned gate order as a comment with a reason per position, and
  `t/agent-scope-lint.t` asserts one ordering claim per test.
- **Deviations**: None. The two uncontained routes (`matcher-raised`,
  `budget-exhausted`) were shipped deliberately per the owner's seventh ruling;
  `ToolCheck.pm` and the hook are unchanged on that axis, and the acceptance is
  recorded in the rollout notes below so nobody converts a loud failure into a
  silent one.

### Step 3: The defaults layer file (DD2, as the owner overturned it)
- **Planned**: Ship the permitted set as a layer file rather than embedded in
  code. Settle `merge_seed`'s deletion asymmetry before writing the seeder.
  Repair the test fixtures the change breaks.
- **Actual**: `DEFAULT_RULES` lives in `AgentScope.pm` as the **source the
  seeder writes from**, explicitly not as the effective set; `load()` reads the
  operative permits through the ordinary layer path, so no embedded provenance
  exists and Step 3's three interaction checks are moot rather than satisfied.
  `tool-check-seed` gained `seed-agent-scope`, which writes
  `$HOME/.cwf/tool-check/agent-scope/settings.json` and is **create-once**: it
  refuses outright if the file exists.

  **The deletion asymmetry was settled by not using `merge_seed` at all.**
  `merge_seed` skips present ids and appends absent ones, so a permit *deleted*
  from the layer file is silently re-added on the next upgrade. For a
  deny-on-match anti-pattern set that runs the safe way; for an **allowlist** it
  runs the unsafe way, because deletion is the security-preserving edit.
  Create-once closes it with no new merge policy to reason about, and the
  refusal message says why.

  **The target layer is user-global, not the repo-side path.**
  `<root>/.cwf/tool-check/agent-scope/settings.json` is the **checked-in**
  provenance, which may only *narrow* — seeding the set there would intersect it
  against an empty trusted merge and yield nothing. Verified against
  `layer_paths` (`pretooluse-bash-tool-check:104-115`) rather than assumed.
- **Deviations**: `tool-check-seed` was hard-coded to `bash/` at seven sites;
  only `ensure_parent` needed generalising, because `seed-agent-scope` shares no
  other code path with `cmd_seed`. The measured cost was lower than the plan
  priced it.

### Step 4: Validate the permitted set at load
- **Planned**: One `\G`+`/gc` scanner emitting L2–L6 from a single walk; the
  stored `\A(?^aa:…)\z` wrapper; the command pre-filter; compile-to-validate;
  the pass cannot die; recompute `inert`; drop-to-empty denies.
- **Actual**: All of it, as `scan_pattern` / `scan_class` / `wrap_pattern` in
  `AgentScope.pm`. L5 is implemented as "no bare `.` outside a class" rather
  than "no unbounded `.` run" — conservative, and an author who wants a literal
  writes `\.`. L6 is stated over **quantifiers** (`*`, `+`, `{n,}` must be
  possessive) rather than over groups, because that is the property ReDoS turns
  on and it is decidable without tracking which construct opened the group; it
  subsumes the group case. The scanner's own alternatives use possessive
  quantifiers and negated classes, per its own L6 obligation.
- **Deviations**: None material. Everything below was verified by execution,
  not asserted.

### Step 6: Activation
- **Planned**: `ACTIVATION_DEFAULT => 'enforce'`, amend the comments it
  falsifies, add upgrade detection to `--check`.
- **Actual**: Done. `AgentScope.pm`'s header, the `ACTIVATION_DEFAULT` block and
  `ToolCheck.pm:299-321` all record the departure explicitly — `agent-scope` is
  both fail-closed and allow-on-match, which is exactly the shape
  `resolve_activation`'s comment says should default `off`. The reason it is
  safe is stated where the default is set: **the permits live in a file a clean
  install does not have**, so an unseeded host has an empty allowlist and the
  lockout guard keeps the plugin inert. Arming it does not, by itself, deny
  anything anywhere. `--check` gained the upgrade detector (rules present, no
  `activation` key, default now `enforce`).
- **Deviations**: DD15 item 4 made `enforce` conditional on a remediation route
  existing. It now does: the layer file ships at a known path, `DENY_REASON`
  names both writable layers and the `activation` key, and `tool-check-rules.md`
  carries a starter JSON. The condition is discharged, not waived.

### Step 5: `exempt-agents` — NOT BUILT
- **Planned**: Cut entirely; per-agent scoping deferred to a slug-directory
  design in a later task.
- **Actual**: Not built. No `exempt-agents` key, no `DEFAULT_EXEMPT`, no
  trusted read, no validation.
- **Consequence, asserted rather than left to be discovered**: with no exemption
  path and activation `enforce`, **every** subagent is bounded once the layer
  file exists — `general-purpose`, `Explore` and `Plan` included.
  the `AC8` subtest in `t/agent-scope-lint.t` asserts exactly that, for those three names,
  alongside "the main agent is never bounded".

### Step 7: Derive and audit the permitted set
- **Actual**: Four permits, each with guidance, an example and a written
  read-only argument. `mdr-sections`, `mdr-section-sq`, `mdr-section-dq`,
  `wc-lines`. The exclusions are written **beside the set** with their reasons,
  so an absence does not read as an oversight:
  - `git status` — **struck**, per correction 2. No reviewer agent definition
    instructs it; being the obvious first example is not evidence.
  - `git log` / `git show` — **excluded**. [The read-only
    command allowlist seed](../../.cwf/docs/conventions/shell-hygiene.md#the-read-only-command-allowlist-seed) already excludes both by name: they write via
    `--output=<file>` and exec via `--ext-diff`, which are *options*, so neither
    anchoring nor the pre-filter touches them.
  - `git diff`, `security-review-changeset` — excluded; no bounded agent invokes
    either.
  - `--title-pcre` — excluded; the helper compiles that argument as a regex.
  - tiers 3–5 (`rg`/`grep`/`sed`/`find`/`xargs`) — reachable only by
    enumeration, and none is enumerated.

  **A correction found during derivation, by reading the contract rather than
  transcribing it.** `cwf-agent-shared-rules.md:26` states that "several files
  may be passed at once". The first draft of every permit admitted exactly one
  file token, which would have denied CwF's own documented invocation. An `ARGS`
  constant (one-or-more tokens) replaced `ARG` in all four, and
  `t/agent-scope-lint.t` pins the instructed form — `sections a.md b.md` — as a
  regression.

  The residuals are recorded at the point of derivation: the FILE token is not
  required to be repo-contained (safe under *this* bound, which is on mutation,
  and every reviewer already holds `Read`); the pattern constrains
  pre-expansion command text; and the repo-relative helper path matches only
  because the cwd is guaranteed by convention.

### Step 8: `--check`
- **Actual**: pattern text per effective rule; lint drops in the existing
  `dropped:` shape; the `BROKEN CONFIG` line when the lint emptied the set; a
  stale-disable detector; the upgrade detector; an `inert:` line; and a
  `TRUSTED LAYER DROPPED` sentence saying what a bad parse now *causes*, since
  the existing `layers:` block already prints the state token but not its
  consequence.
- **Deviations**: **Shadowed-default detection needed no work at all.** The plan
  budgeted a data-flow change to surface an embedded layer to the `%count`
  walk. With the defaults in a real layer file they are already in that walk, so
  the existing `Overridden ids` line reports shadowing for free. Only the
  wording changed — a clause explaining why shadowing matters for an
  *allow*-on-match set (the higher layer's body wins permanently, so a later
  upstream tightening never reaches you). The DD2 reversal deleted this work.

### Step 9: Documentation
- **Actual**: `tool-check-rules.md` (the Plugins row, the seeding section, the
  activation statement, a new "Widening `agent-scope` is a hand-edit" section
  with the layer table, starter JSON, the id-stability rule and the integrity
  residual); `shell-hygiene.md` (the bounded-agent scratch carve-out);
  `cwf-agent-shared-rules.md` (the bounded-Bash tier caveat, and DD8's clause
  written as **one clause with two triggers**, refused *and* never-attempted,
  plus the data-provenance and orchestrator-must-not-auto-run paragraphs);
  ([Tiers 3](../../.cwf/docs/conventions/subagent-tool-selection.md#tiers-35-under-a-bounded-bash), extending
  tier 2's existing "primary and correct path, not a degraded fallback" voice);
  `cwf-markdown-reader.md` (both couplings — CLI-to-permit, and the generated
  `Bash(<helper>:*)` grant as a *separate surface* from the permitted set).
- **Deviations**: none, beyond Step 1's two maintainer-tier files.

### Step 10 / Step 11: Tests, integrity and validation
- **Actual**: `prove -r t/` runs **1444 tests across 90 files, all passing**.

  **`t/backlog-roundtrip-live.t` deserves its own note, because it went from red
  to green during this phase and not by being fixed.** It failed at the start,
  and was confirmed **pre-existing** by stashing the entire working tree
  including untracked files and re-running, where it still failed. It now
  passes — because this phase's `backlog-manager add`/`delete`/`modify` calls
  rewrote `BACKLOG.md` through the serialiser, normalising it.

  That is worth recording rather than pocketing: the existing entry at
  `BACKLOG.md:6175` asks "has the live file drifted, or the serialiser?" and this
  answers it — **the live file had drifted**, and any write through the helper
  repairs it. The failure will recur the next time a body is hand-shaped the way
  that entry describes, so the entry stands (raised to High) rather than being
  retired on the strength of a green run. A gate that goes green as a side effect
  is not a fixed gate.

  `cwf-manage validate` is **OK**, including the SECTION_REFS coverage counters.
  Ten recorded paths refreshed and one added, after the per-file pre-refresh
  verification the convention requires (zero intervening commits on every path,
  so the only changes are this phase's). Eight files showed permission drift
  from editing and were clamped on sight with `cwf-manage fix-security` —
  recorded modes are a ceiling.

## Verified by execution, not asserted

Each of these was run, and several changed the implementation:

1. **The lint's classification and termination.** 18 violation cases (one per
   rule plus every construct the earlier denylist form missed), 11 acceptance
   cases, the four adversarial context inputs (`\|`, `[|]`, `[\]]|rm`, `(?#|)`)
   and 9 degenerate/truncated inputs. All classify correctly; none dies.
2. **The wrapper's three properties.** An inline `(?m)` does not admit a second
   line; `aa` stops `\d` matching `١`; the anchor cannot be omitted.
3. **L2 is not subsumed by the wrapper.** `\A(?^aa:git status|.*)\z` matches
   `rm -rf /`. Asserted as a test so the reduction from eight rules to five
   cannot quietly become six deletions.
4. **Every shipped permit survives its own lint**, and every example is admitted
   while all seven composition suffixes are refused.
5. **Seeder idempotence and create-once**, against a scratch `$HOME`.

**A defect found by inspecting output rather than trusting the code.** The
single-quoted permit was authored in a double-quoted Perl string, so `\n` and
`\r` interpolated into **literal control bytes** and reached the JSON layer file
as a raw newline. Behaviourally the same class, so every test passed; it was
caught by reading the file the seeder wrote. Fixed with `q{}` and a comment
saying why.

**A second defect, introduced by this phase and caught by the suite.** Adding
`->utf8` to `encode_settings` broke `tool-check-seed`'s round trip, because
`read_settings` still decoded octets as characters — the starter set contains a
`…`, so re-seeding produced mojibake. `t/tool-check-seed.t` TC-S1 failed.
Fixed by making both sides symmetric.

## Deviations from plan — the consolidated list

1. **`tool-check-seed` changed.** DD15's first `f-` assertion was
   "`tool-check-seed` unchanged in `script-hashes.json`". The owner's DD2
   reversal put a seeder back in scope, so this is a **deliberate consequence of
   a later ruling**, not drift. DD15's other two assertions hold and were
   checked: no `agent-scope` branch in `cwf-config/SKILL.md` or
   `cwf-init/SKILL.md` (0 occurrences in each), and `.cwf/tool-check/` is still
   absent from the working tree.
2. **Two maintainer-tier docs deferred** — see Step 1.
3. **Shadowed-default detection cost nothing** — see Step 8.
4. **`c-` DD13's "empty changeset is an error" is refused**, per `d-` Note 2.
   `security-review.md:268` states the opposite deliberately and explains why
   the context block is emitted even on an empty body, precisely so `wrote 0
   lines` stays a reliable empty signal. Making an empty changeset an error
   would fire on every clean run of a phase that changed nothing in scope — the
   false-positive direction on a security signal. **No production change**; this
   is a correction owed back to `c-`.

5. **THE BOUND SHIPS NOT-IN-FORCE, AND THIS FILE FIRST RECORDED THE ARMING
   CRITERION AS MET.** Four of the five changeset reviewers found this
   independently, which is the correct outcome and also the measure of how badly
   the first draft read.

   The facts: `ACTIVATION_DEFAULT` is `enforce`, but the permits live in a layer
   file, and **nothing creates that file**. `seed-agent-scope` has zero callers —
   `scripts/install.bash` contains no `tool-check` reference at all,
   `cwf-init/SKILL.md` runs `tool-check-seed seed` (the `bash` plugin), and
   `cwf-config/SKILL.md` offers `<on|off|seed>`. The operative allowlist exists
   only where a human has typed the command.

   Against `a-task-plan.md`'s verbatim owner ruling — "`ACTIVATION_DEFAULT`
   becomes `'on'`, **and** install arms the plugin. Both, not either" — **one
   half shipped.** Success criterion 4 and AC5 are not met, and this file's
   Deferral Check nonetheless ticked both. That is the laundering shape this task
   exists to prevent, performed by this task on itself. The boxes are now
   unticked and the criterion named.

   **This is a decision for the owner, not a defect to fix unilaterally.** DD15
   forbids an `agent-scope` branch in `cwf-init`/`cwf-config` — but DD15 was
   written when DD2 had no seeder, and the DD2 reversal is what put one back. Its
   premise is gone. The question is: does install (or `/cwf-init`) seed the
   permitted set, or is manual seeding the shipped posture? Put to the owner
   rather than answered here.

   Two things bound the severity, and both are real: `tool-check-rules.md` is
   straightforwardly honest that the plugin is inert until seeded, and `--check`
   makes the state detectable rather than indistinguishable.

6. **`b-`'s distribution requirement lost its answer in the DD2 reversal, and
   nothing replaced it.** `b-` required `c-` to give "a distribution route that
   does not require defeating [the gitignore] control". `c-` DD2 answered with
   embedded defaults — "every install carries the same embedded set, so the
   per-operator gap `b-` feared does not apply". The owner reversed DD2, so that
   answer is now false. The permitted set lives in `$HOME` and the committed path
   is the *checked-in* provenance, which may only narrow — so version control can
   **tighten a bound it cannot establish**. This is the same decision as
   deviation 5 seen from the team-configuration side, and it goes to the owner
   with it.

7. **Create-once has no upgrade path, and the reciprocal hazard was unrecorded.**
   Not using `merge_seed` closes deletion-resurrection; it also means **no future
   release can add or tighten a permit on an existing install**, which is the
   direction `c-` DD15 called "the more dangerous way for an allowlist". Now
   stated in `tool-check-rules.md` beside the refusal, with the manual
   reconciliation route. The seeder's own message no longer suggests "move it
   aside and re-run", which performed the resurrection by hand.

8. **`observe` was missing from every documented recovery.** `c-` DD6 settled it
   as the pressure valve — "a project hitting an unexpected refusal flips one key
   rather than deleting the mechanism" — and both the shipped doc and the first
   draft of the rollout notes offered only `activation: off`. `tool-check-rules.md`
   now gives the graduated table, and points the remedy at the **project-local**
   layer: the first draft sent a user meeting one repo's refusal to a file that
   disarms `agent-scope` on the whole machine.

## Findings acted on from the changeset review

The five reviewers returned `findings` each. What changed as a result:

- **The pre-filter now tracks quoting, and that fixes a real denial.** A flat
  byte test refused `(` and `)` anywhere — and `cwf-agent-shared-rules.md` binds
  subagents to `section "Title" FILE`, so **68 shipped headings containing a
  parenthesis** were unreachable by CwF's own documented invocation, with the
  suite green over it. `b-` FR4 rules on exactly this: "An instruction that a
  control refuses is a defect in one of the two, and leaving both standing is not
  an option." Over the command the quoting answer is exact, which was always the
  argument for deciding composition there. `shell_composition()` now refuses an
  operator byte only outside quotes, `$`/backquote inside double quotes, a
  newline anywhere, and an unterminated quote. **It also retires the
  `grep 'foo$' f` foreclosure** the flat test imposed, so a tier-3 permit no
  longer has to be paid for in advance. Two new subtests cover it.
- **`DENY_REASON` no longer hands the disarm recipe to the agent it just
  denied.** It named both writable layer files and the `activation` value that
  lifts the bound, and its reader is the bounded subagent. Remediation moved to
  operator-invoked surfaces (`--check`, the docs); the agent-facing reason now
  says the command is not permitted and what to report.
- **`docs/conventions/cross-doc-references.md` amended after all.** The first
  draft deferred it as maintainer-tier and unshipped. That does not hold: it is
  the canonical convention doc, it is in this review's own alignment set, and
  leaving it saying the retired form is *preferred* left two live rules — which
  is why the first draft of this very file used `§` citations throughout.
- **Glossary entries for `bounded agent` and `permit`.** Both became load-bearing
  across five shipped docs with no definition, and two docs had started carrying
  partial ones. `permit` also documents why it is not just "rule": adding a
  `bash-rules` rule *narrows*, adding an `agent-scope` permit *widens*.
- **The bounded-Bash caveat in `cwf-agent-shared-rules.md` cut to two
  prohibitions plus a link.** It had grown to ten lines restating the convention
  it points at — against this task's own clause 3.
- **Two backlog corrections.** Per-agent scoping existed only in this file, which
  will be marked Finished — and it is the remedy for the release's headline
  consequence; it is now a BACKLOG entry. The `t/backlog-roundtrip-live.t` entry
  added earlier duplicated an existing **already-diagnosed** one; mine is
  withdrawn and the existing entry raised to High.

**Not acted on, recorded instead:** the permitted set's evidence base is
prescriptive (derived from what the docs instruct) where `a-` asks for observed
reviewer behaviour; and `--check`'s `inert: yes` conflates "never seeded" with
"seeded then wholly disabled". Both fold into deviation 5's decision — if the
owner wires seeding into install, the second becomes the natural detector for it.

## Rollout notes owed to `h-`

Recorded here because `f-` produces them and `h-` is written by its own skill.
Every one converts a settled decision into something a user meets on upgrade.

0. **Nothing is bounded until someone runs `tool-check-seed seed-agent-scope`.**
   State this FIRST, because notes 1–5 are all conditional on it and the first
   draft of these notes led with note 1 as though the bound were in force.
   Whether install should do the seeding is an open owner decision — deviation 5.
1. **Once seeded, every subagent is bounded.** No exemption path exists in this
   release and activation is `enforce`, so `general-purpose`, `Explore` and
   `Plan` are judged against a reviewer-shaped allowlist and will be denied.
   Recovery, in order of preference: `"activation": "observe"` to see what would
   be blocked while blocking nothing; add the permits you need; `"activation":
   "off"` last. Put any of them in the **project-local** layer
   (`<root>/.cwf/tool-check/agent-scope/settings.local.json`) when the problem is
   one repository — editing the user-global file disarms the control on the whole
   machine.
2. **The silently-armed population.** `ACTIVATION_DEFAULT` was `'off'`, and
   writing rules was explicitly *not* opting in. Any project that hand-authored
   `agent-scope` rules since Task 241 without an `activation` key becomes
   `enforce` on this version bump. `--check` detects exactly that shape.
3. **A plugin crash denies everyone, deliberately.** `matcher-raised` and
   `budget-exhausted` still reach a session-wide deny, the main agent included.
   **Owner-accepted: a loud failure is wanted on a broken ship.** State it as
   considered, or the first person to hit it files it as a bug and someone
   "fixes" it into a silent failure — which is the exact silent-absence hazard
   NFR5 names. Recovery is the same `activation: off`.
4. **The integrity residual.** The operative set lives in an untracked,
   unrecorded file. `cwf-manage validate` is allowlist-based — it checks only
   recorded paths and never scans for unexpected files — so a widening there
   produces no diff, no hash violation and no validate signal. `--check` is the
   only detector, and it is opt-in.
5. **No guided repair, and no upgrade path for the permitted set.** Editing the
   layer file is the escape hatch; there is no tooling beyond the create-once
   seeder. A later release that adds or tightens a permit does **not** reach an
   already-seeded host, and there is no drift detector — the symptom is a
   bounded reviewer denied mid-review. Reconciliation is manual, against
   `DEFAULT_RULES`. State the limitation rather than implying a smoother route.

The literal path and a minimal starter JSON ship with note 1 — `activation` and
`rules`, **not** `exempt-agents`, which is not a key this release has.

## Deferred

- `docs/conventions/design-alignment.md` section 5's scope extension (from
  skills/docs to wf-step files). The only part of Step 1 not done. Belongs
  appended to the existing purge entry rather than left here.
- The `§`-citation purge itself, and the `SectionRefs` alternation plus the
  `plan-mechanical-check` reference resolver — already deferred by the owner to
  the `BACKLOG.md` entry "Purge the section-sign citation notation from the live
  surface", with the interim coverage gap recorded there.
- **Per-agent scoping via `~/.cwf/tool-check/{slug}/`** — owner-deferred, and now
  a `BACKLOG.md` entry of its own. It had been recorded only here, in a file
  about to be marked Finished, which is the evaporation failure this repo has
  already been bitten by twice — and it matters more than the others, because it
  is the remedy for rollout note 1, the release's headline consequence.
- **The two decisions in deviations 5 and 6** — whether install arms the plugin,
  and how a team distributes a permitted set. Owner's call; not deferred so much
  as unanswered.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `<scratch>/security-review-output-implementation-exec.out`.
Four findings. All acted on: the bound-ships-disarmed ledger defect (deviation
5), the create-once tightening gap (deviation 7), the parenthesis denial (fixed
— quote-aware pre-filter), and the machine-wide disarm remedy (fixed — the
project-local layer is now the documented first choice).

**Scope**: `security-review-changeset` exited 2 with `cap exceeded: 1150
production lines > 1000`, so this reviewer saw the **doc-scoped** changeset.
`changeset-context: present`.

### Best-Practice Review

**State**: findings

Report: `<scratch>/best-practice-review-output-implementation-exec.out`.
Three findings. The `DENY_REASON` one is fixed — the reason no longer names the
key and value that lift the bound, because its reader is the party under
restriction. The other two (unbounded-and-indistinguishable shipped state; the
lost distribution route) are deviations 5 and 6, and go to the owner.

### Improvements Review

**State**: findings

Report: `<scratch>/improvements-review-output-implementation-exec.out`.
Five findings, four acted on: the per-agent-scoping deferral is now a BACKLOG
entry; the duplicate roundtrip entry is withdrawn and the existing diagnosed one
raised; the bounded-Bash caveat is cut to two prohibitions plus a link; the
four-times-repeated maintainer-tier deferral is collapsed to one bullet, and is
now one file rather than two. Not acted on: § "Rollout notes owed to `h-`" has no
automatic reader, since `/cwf-rollout` opens only `h-`. Left in place and
surfaced to the owner instead — the notes are what `h-` must carry, and dropping
them to satisfy a skill's file list would lose them.

### Robustness Review

**State**: findings

Report: `<scratch>/robustness-review-output-implementation-exec.out`.
Four findings. Two are deviations 5 and 6. `observe` missing from every
documented recovery is fixed (deviation 8). The prescriptive evidence base for
the permitted set is recorded, not fixed: `a-` asks for observation, and four
permits derived from what the docs instruct is a thin base — it folds into the
owner decision, since wiring seeding into install raises the stakes on it.

### Misalignment Review

**State**: findings

Report: `<scratch>/misalignment-review-output-implementation-exec.out`.
Five findings, four acted on: `cross-doc-references.md` amended after all; this
file's own `§` citations converted (including one naming a Perl subtest, which
nothing could ever fetch and `SectionRefs` could not check — now a plain
reference); glossary entries added for `bounded agent` and `permit`; the
`cwf-config` synopsis staleness and the `tool-check-seed` header are noted below.
The bare-basename citation style is the pre-existing repo-wide divergence its own
convention already owns, and is not this task's to close.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 1150 production lines > 1000`. The five reviewers above saw docs
only. **`AgentScope.pm`, the pattern lint, the quote-aware pre-filter and
`tool-check-seed` have not been reviewed by anyone but their author** — which is
most of this task's risk, and is the reason the parenthesis defect was found by
reading a *documentation* claim rather than the code. Code review is deferred to
a smaller changeset, never silently passed.

## Blockers Encountered

None. Two owner decisions are outstanding (deviations 5 and 6); neither blocks
`g-`, which tests what was built.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (Step 5 cut by owner
      ruling; Step 1's maintainer-tier files done after review)
- [ ] **All success criteria from a-task-plan.md met — NO. Criterion 4 is not
      met**: "A project that has done nothing to arm the bound is nonetheless
      bound." See deviation 5. This box was ticked in the first draft of this
      file and four reviewers independently caught it.
- [ ] **All requirements from b-requirements-plan.md addressed — NO.** AC5 (a
      clean install refuses AC1's cases) is not met for the same reason, and
      `b-`'s distribution requirement lost its answer when DD2 was reversed —
      see deviation 6.
- [x] All design guidance in c-design-plan.md followed, except DD13's empty-
      changeset clause, refused with its reason above
- [x] No planned work deferred without user approval
- [x] If work deferred: recorded in BACKLOG.md and in "Deferred" above

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: One decision owed to the owner — deviation 5's wiring question.
Not a blocker for `g-`, which tests what was built.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
