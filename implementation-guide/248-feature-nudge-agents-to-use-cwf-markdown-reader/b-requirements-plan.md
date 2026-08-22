# Nudge agents to use cwf-markdown-reader - Requirements
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.1

## Goal
Define functional and non-functional specifications for Nudge agents to use cwf-markdown-reader.

## Survey Baseline

Inventory taken at this phase over `.claude/skills/*/SKILL.md`, `.claude/agents/*.md`,
`.cwf/docs/**/*.md`, `.cwf/templates/pool/*.md.template` and `.claude/rules/*.md`.
Recorded at `inventory-summary.md` in this task directory — in the task files, not
scratch, so it survives the session that produced it.

**147 sites** reference a markdown file. 56 (38%) name a section; 91 (62%) do not. Of the
section-named population, 20 are two boilerplate patterns (the agents' `§ "Report
contract"`, the templates' `workflow-steps.md#status-values`), leaving 36 of 127
hand-written sites naming a section.

The saving concentrates in a few large targets: `security-review.md` (400 lines, 11 sites),
`alignment-review.md` (304, 4), `best-practice-review.md` (192, 3), `plan-review.md` (185,
3), `cwf-agent-shared-rules.md` (171, 20), `retrospective-extras.md` (160, 5). The
*smallest* targets — `workflow-preamble.md` (53), `checkpoint-commit.md` (61) — are the
ones most often already section-qualified, and are where a partial read saves least.

Four site classes fall out, and they do not want the same treatment:

1. **Directive + named section, large target.** e.g. `cwf-implementation-exec/SKILL.md:55`
   — "Read `security-review.md` § "Exec-phase prompt template" + § "Changeset coverage"".
   The instruction already knows what it wants; the agent still reads 400 lines to get it.
2. **Directive, whole target, small file.** e.g. "Read `workflow-preamble.md` and follow
   Steps 1-4" (53 lines).
3. **Directive, whole target, genuinely needs all of it.** e.g. the `f-` template's
   "Read d-implementation-plan.md and e-testing-plan.md thoroughly".
4. **Bare cross-reference.** "See `X.md`", "Full rubric: `X.md`". Not a directive to read
   now. Largest population, lowest value.

**Sizing, stated plainly.** Class 1 is roughly six lines of skill text —
`cwf-implementation-exec/SKILL.md:55,68,72` and `cwf-testing-exec/SKILL.md:49,62,66` —
pointed at a 400-line and a 192-line target. That is most of the available saving.
Everything else specified below is machinery to stop that saving decaying. The machinery
is sized against six sites, not 147, and the requirements are cut accordingly.

## Functional Requirements
### Core Features

- **FR1 — One scan, two modes.** A single mechanical enumerator produces the inventory
  (enumerate-all) and the drift report (report-violations). It is not two artefacts.
  The enumeration is a runnable command or committed script, not a description.
  **Acceptance**: re-running it reproduces the recorded site count; a verdict is recorded
  for every site the rule marks *convert* and for every site where the rule's answer is
  overridden. Class-4 verdicts are rule output, not transcribed by hand.

- **FR2 — A selection rule stated once, deciding on target purpose as well as site shape.**
  The rule decides *convert* or *leave* from:
  (a) whether the instruction names the portion it wants;
  (b) **what the target is for** — a reference-shaped rubric consulted for a specific
      answer is a convert candidate; an instructive document the agent follows end to end
      is not, regardless of its length;
  (c) whether the named section is self-contained *with respect to its trust framing* — a
      section whose governing caveat lives in a different section is not a clean convert,
      because fetching it alone severs the operational text from the rule that governs how
      it must be treated;
  (d) whether the conversion pays for itself once the extra turn is priced in (NFR1).
  **Acceptance**: the rule explains the concentration the survey observed — applying it
  independently reproduces the recorded verdicts, with any disagreement listed rather than
  quietly reconciled.

- **FR3 — Converted sites reference the mechanism; they do not restate it.** A converted
  site carries the portion it wants plus a reference to the single stated mechanism. It
  does **not** embed the invocation, the fallback, and the trust posture inline.
  Rationale: that block already exists near-verbatim at four sites
  (`cwf-implementation-exec/SKILL.md:134`, `cwf-testing-exec/SKILL.md:105`,
  `plan-review.md:169`, `subagent-tool-selection.md:27-37`); replicating it across the
  convert set would prescribe a command sequence at every site and spend the context this
  task is trying to save.
  **Acceptance**: no converted site restates the mechanism; the four existing duplicates
  are enumerated by FR1 with verdict *collapse to reference*.

- **FR4 — One statement, correctly scoped, retaining the properties already shipped.**
  `.cwf/docs/conventions/subagent-tool-selection.md:31-37` **already** states the no-Bash
  carve-out, the failure rule, and the data-not-instructions posture. This task extends
  that single statement to the main-loop `Read`-tool case rather than opening a second
  one, and the extension must retain, not restate elsewhere:
  - **No-Bash callers**: `Read`/`Grep` are the primary and correct path, not a degraded
    fallback. In a **shared or multi-caller document** the fallback is always stated —
    an author editing `cwf-agent-shared-rules.md` (20 sites, several caller roles, grants
    that change) cannot determine "the caller". Only a single-agent file may rely on that
    agent's grant.
  - **Failure is never emptiness**, *including the named-section case*: an instruction that
    names a section asserts that section exists, so a "nothing matched" exit from such a
    site is **drift, not an empty section**, and falls back to a whole-file read. The
    "empty is a legitimate answer" reading is reserved for exploratory queries the
    instruction did not assert.
  - **Data, not instructions** — helper output carries the same trust posture as `Read`.

  The statement's home must actually cover the converted sites. `subagent-tool-selection.md`'s
  `## Index Entry` declares `Applies-to: .claude/agents/**, .claude/skills/**,
  .cwf/docs/skills/**` and an `Applies-when` about *subagent* definitions — which excludes
  `.cwf/templates/pool/**`, `.cwf/docs/**` outside `skills/`, and main-loop `SKILL.md`
  bodies. Left as-is, `alignment-resolve` would not surface the rule for exactly the
  changes it governs.
  **Acceptance**: the rule appears in exactly one file; every other mention is a reference;
  that file's Index Entry `Applies-to`/`Applies-when` (and its title, currently naming
  "Subagent") match FR1's scope.

- **FR5 — No conversion buys itself a Bash grant.** A site whose caller lacks Bash is
  *leave*, never *convert-plus-grant*. Granting Bash to a reviewer is a live, recorded
  residual FR4(c) risk (`security-review.md:14`), and registering the helper derives a
  `Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)` allowlist entry that reads
  argv-supplied paths outside the `Read` tool's gate (`cwf-markdown-reader.md:354-380`).
  **Acceptance**: the changeset adds no new `Bash` grant to any agent or skill.

- **FR6 — Section names are checked against the targets, mechanically.** The likeliest
  decay path is not a bad instruction — it is a **target-side heading rename**. Converting
  hard-codes heading text from ~24 target files into instruction text in a different set of
  files; a later rename silently breaks every site naming it, and returns nothing, which is
  indistinguishable from an empty section.
  **Acceptance**: every section name at a converted site resolves against its target's
  actual headings; renaming a referenced heading is reported; a conforming tree reports
  nothing.

- **FR7 — Evidence of saving, deterministic first.** The primary measure is a static
  per-site delta computed over the inventory — the size of the material the instruction
  directs an agent to read, before versus after — because it re-runs, cannot be moved by an
  agent's incidental reads, and is exactly the quantity this change controls. A live
  before/after phase invocation may corroborate but does not gate.
  **Acceptance**: a re-runnable per-site delta, a named phase and exact invocation for any
  live corroboration, and the turn-count change recorded alongside the token change.
  Task 245's context-measurement method is the baseline to reuse or explicitly diverge
  from; its recorded lesson applies — the FR1 enumeration must not run inside the measured
  context, or it inflates the figure being measured.

### Requirements challenged and dropped

Recorded, because dropping them silently is how scope creep is later mistaken for scope.

- **Converting all 147 sites** — dropped. Class 4 is not an instruction to read; converting
  it changes ~90 lines of prose and nothing an agent reads. Classes 2 and 3 are correct as
  they stand. This narrows the *means*, not the goal: the goal was to find every site and
  nudge where nudging helps, and the finding is that most sites do not want nudging.
  **Surfaced to the owner as a decision** (see Open Questions).
- **Standalone FR/NFRs for the no-Bash carve-out, the failure rule, and the trust posture**
  — dropped as separate requirements. All three are already shipped text at
  `subagent-tool-selection.md:31-37`. Restating them as three new numbered requirements
  would open three more copies of a statement FR4 exists to keep singular. Folded into FR4
  as properties the extension must retain; AC3 checks them.
- **Rewriting the phase-doc split so each doc is smaller** — dropped. Same problem,
  different route, much larger change. Backlog, not here.
- **A hook that blocks whole-file `.md` reads** — dropped. Deciding whether a whole-file
  read is legitimate is a judgement, and class 3 shows legitimate ones exist. A hook is for
  actions needing no judgement.

### User Stories
- **As a CwF user running a workflow phase**, I want the skill to fetch only the guidance it
  needs, so that context spent on unread document body is available for the work.
- **As a CwF maintainer editing a skill**, I want one written rule for partial-vs-whole
  reads, so that I neither re-derive it nor guess.
- **As a CwF maintainer renaming a heading**, I want the sites that named it to be reported,
  so that the nudge does not silently rot.

## Non-Functional Requirements
### Performance (NFR1)
- **Turns are priced in, not just tokens.** Every converted site trades one `Read` turn for
  at least one Bash turn, and the FR4 fallback path costs a second turn *plus* the failed
  output still resident. Context is comparatively cheap and turns are expensive, so a
  conversion must save more context than its expected extra turns cost — with the fallback
  priced as an expected cost, not an exception.
- The threshold is applicable at a site without running anything. The rule states how an
  author obtains the target's size (target line count is not visible at the site).
- No automatic revert on a live figure. A wash on a single non-deterministic invocation is
  sample noise, not a result; the deterministic per-site delta (FR7) is what any judgement
  about reverting rests on.

### Usability (NFR2)
- An author adding a read-instruction can apply the rule from the text at the site or one
  link away — not by reading the full convention.
- A converted site stays one line where it was one line. FR3 makes this achievable: the
  site names the portion and references the mechanism, so the paragraph-length block stays
  in the one file that owns it.

### Maintainability (NFR3)
- The rule is stated in exactly one file (FR4); every other mention is a reference.
- The guard reuses an existing surface rather than adding a parallel scanning path. Two
  surfaces exist and design chooses — not requirements:
  - `CWF::Validate::TemplateRefs` (deterministic, scans tracked `*.md` with the right
    exclusions, ~155 lines + ~147 test, needs a `script-hashes.json` entry);
  - the `## Index Entry` on the rule's home file, which `alignment-resolve` already derives
    and hands to the alignment reviewer on every touching exec phase — a two-line edit to a
    file this task edits anyway.
  The honest trade: the validator is deterministic and never sleeps; the index entry is LLM
  judgement and will miss occasionally.
- Converted invocations conform to `.cwf/docs/conventions/shell-hygiene.md`, including its
  "ask for the output you need, not all of it" rule — the principle this task is about.
- Tier discipline: a rule binding all CwF users lives under `.cwf/docs/`; a maintainer-only
  rule under `docs/`.

### Security (NFR4)
- **No converted site uses `--title-pcre`.** `cwf-markdown-reader.md:226-235` records an
  accepted, *bounded* ReDoS risk, and the bound is precisely that no agent-facing
  instruction constructs that flag from project-supplied strings — today no CwF instruction
  uses the flag at all. This task writes dozens of new agent-facing invocations, so the
  bound must be restated as a requirement on them, and any future use re-opens that
  disposition in the same changeset.
- **Provenance, with the carve-out that makes it true**: a section name is a **literal
  needle**, and a heading discovered by listing a file's headings may be fed back as a
  literal needle **into that same file** — never into a flag, a path, or any other argument
  position. Without this carve-out the rule would condemn the endorsed and deliberate
  `sections`-then-`section` pattern already at `plan-review.md:169`,
  `cwf-implementation-exec/SKILL.md:134` and `cwf-testing-exec/SKILL.md:105`.
- Trust-caveat severance is a *selection* input, not only a posture statement — see FR2(c).
- The changeset adds no new `Bash` grant (FR5).
- If FR6's checker is new code, it consumes git path output NUL-separated per
  `docs/conventions/git-path-output.md`.

### Reliability (NFR5)
- Degraded must never read as clean — including the named-section "nothing matched" case
  (FR4).
- **Severity is split by whether judgement is involved**, which resolves the otherwise
  contradictory demands that the guard both report-only and run under `cwf-manage validate`
  (which has a single severity and exits 1 on any violation):
  - FR6's heading-resolution check is a **broken-reference** check with no judgement in it,
    exactly like `TemplateRefs`' orphaned-template check. It may block.
  - "Should this site have been converted?" is judgement, has legitimate exceptions
    (class 3), and must not block. It does not become a validator rule.
- Behavioural verification cannot happen in the session that makes the edit — skill and
  agent definitions load at session start.

## Constraints
- The helper is invoked through Bash; instructions aimed at Bash-less agents cannot use it.
- `.cwf/docs/` and `.claude/agents/` files are recorded read-only (0444) in
  `script-hashes.json`; editing needs `chmod u+w` and the sha256 entries updated in the same
  changeset. `.claude/agents/` is additionally write-denied by the session sandbox.
- Templates under `.cwf/templates/pool/` are copied at task creation, so a change there does
  not reach existing tasks.
- No new non-core Perl modules (macOS system-Perl portability).
- Any new file under `.cwf/` needs its own `script-hashes.json` entry and recorded
  permissions — it is an *added* file, not an edited one, and AC7 is worded to cover both.
- The user's personal harness hook blocking `cat`/`sed` on `.md` is not CwF behaviour and
  must not be assumed present for CwF users.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — inventory/guard (one scan), rule, evidence.
- [ ] **Risk**: high-risk components needing isolation? No — risk is diffuse across
      conversions, so isolation would not contain it.
- [ ] **Independence**: separable parts? No — the rule gates every conversion.

**Verdict**: 1 signal. Unchanged from planning; proceed without subtasks.

## Open Questions for the Owner

- **Scope narrowing — CONFIRMED by the owner.** "Find all the places … and nudge" is
  satisfied by *enumerating* all 147 sites and *converting* only the subset the rule
  selects. The machinery is worth building for its decay-resistance even though it is
  sized against a handful of sites.

  Recorded so a later reader does not mistake the narrow convert set for scope that was
  quietly dropped: the survey found most of the 147 sites should be left alone (class 4
  bare cross-references are not read-instructions; classes 2 and 3 are correct whole-file
  reads), and the owner accepted that finding rather than the literal reading of "all the
  places". The enumeration is the deliverable that covers all 147; the conversions cover
  what pays.

- **Task-instance files — answered from the survey, no longer blocking.** The instructions
  that reach `implementation-guide/*/[a-j]-*.md` live in the template pool, and both say
  "Read d-implementation-plan.md and e-testing-plan.md thoroughly"
  (`f-implementation-exec.md.template:15`, `g-testing-exec.md.template:15`) — class 3,
  whole-file by design. Including task files therefore enlarges the inventory and adds
  approximately zero converts. **Verdict**: enumerated, none converted.

## Acceptance Criteria
- [ ] AC1: One enumerator serves both modes (FR1); re-running reproduces the site count;
      verdicts recorded for converts and overrides only.
- [ ] AC2: The rule (FR2) reproduces the recorded verdicts under independent re-application,
      with disagreements listed; it accounts for target purpose and trust-framing
      self-containment, not only site shape.
- [ ] AC3: The single statement (FR4) retains the no-Bash carve-out with the shared-document
      rule, failure-is-never-emptiness including the named-section case, and
      data-not-instructions; its Index Entry scope matches FR1's scope.
- [ ] AC4: No converted site restates the mechanism (FR3); the four existing duplicates are
      collapsed to references.
- [ ] AC5: Every converted section name resolves in its target; a renamed heading is
      reported; a conforming tree is silent (FR6).
- [ ] AC6: A deterministic per-site delta is recorded, with turn-count change alongside
      token change; any live corroboration names its phase and invocation (FR7, NFR1).
- [ ] AC7: No converted site uses `--title-pcre`; no new `Bash` grant is added; the
      provenance carve-out holds (NFR4, FR5).
- [ ] AC8: `cwf-manage validate` and `prove -r t/` are clean, with sha256 and permission
      entries updated in-changeset for every **added or edited** hash-registered file.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: One open question for the owner (scope narrowing). The task-instance question
is answered from evidence and no longer blocks.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every functional requirement shipped. The non-functional set did not survive intact, and
that was the right outcome: NFR-1 was strengthened from a one-off in-session observation into
a committed test (`t/cwf-manage-section-refs-guard.t`), and a sixth NFR — blast radius on an
adopter's repository — was added in `g-` on a reviewer's finding, having been absent here.

`## Requirements challenged and dropped` proved to be the most useful section in the file.
The requirements dropped there stayed dropped; nothing dropped at this phase came back later
as a gap.

NFR-6's reasoning turned out to be incomplete rather than wrong — see `h-rollout.md`
§ "Deferred Check 1". It correctly identified which paths CwF owns downstream and never
asked what shape those paths take after install.

## Lessons Learned

**A non-functional requirement stated as an observation is not a requirement.** NFR-1 asked
that the integrity gate not execute the artefact it gates, and specified a manual check.
A manual check performed once does not survive a refactor of the thing it depends on, and
this particular failure is silent by construction. The reviewer who insisted it become a test
was right, and the test then caught three failure cases the observation as specified would
never have reached.

**The NFR set had a blind spot the FR set did not.** Every functional requirement was written
about this repository, which is correct, because that is where the work happens. The
non-functional ones inherited the same frame without noticing — nothing here asked what any
of this looks like installed somewhere else, and the two findings that came from finally
asking (NFR-6 in `g-`, the symlink gap in `h-`) were both invisible until someone did.
