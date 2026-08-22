# Audit reviewer docs for re-statement - Implementation Plan
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.1

## Goal
Execute the audit per `c-design-plan.md`, apply the residual edit, and disposition
everything else. The deliverable is findings; the tree change is a five-site deletion plus
one clause.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Supersedes `c-design-plan.md` § "D5": the clause is required, not optional
D5 chose **Option C** (delete the five copies, add nothing) and recorded the one-clause
amendment as an owner's-call extra. Implementation review established that C alone fails
D5's own test, on three independent grounds:

1. **The survivor does not decide the case the copies decided.** `cwf-agent-shared-rules.md`
   § "Tool-tier preference" says "If a tier is unavailable in your tool grant, skip it and
   use the next-highest available option" — that governs *tier ordering*. It does not
   resolve the case the deleted paragraph resolved: an agent about to ask for Bash. Step 4
   requires every "remove" to show the survivor still discriminates the removed copy's
   cases. By that standard C alone does not qualify.
2. **Only one of the two named survivors is resident.** `cwf-agent-shared-rules.md` is
   linked from every agent body. `.cwf/docs/conventions/subagent-tool-selection.md` is
   hop-2 and **elective** — an ~8 KB read a sub-agent may never make. The redundancy
   argument rests on one survivor, not two.
3. **A live regression makes the resident text actively misleading.** Shared rules tier 2
   now tells every agent to run `cwf-markdown-reader` "in preference to `cat`/`sed`/`grep`",
   with no co-located Bash caveat — the correction lives only in the elective hop-2 doc.
   The deleted paragraph is currently the **only resident** statement telling these five
   agents they have no markdown-reader. Deleting it and adding nothing leaves resident text
   nudging them toward a tool they cannot invoke.

**Chosen: Option C-minimal.** Delete the five copies **and** append one clause inside the
existing § "Tool-tier preference", covering both losses: *if your grant omits Bash, use
Read/Grep and do not ask for it.* This is an amendment to a statement that already exists —
the statement count stays at one, so FR4 is still satisfied. Cost per
`c-design-plan.md` § "D4": ~1 line × 5 contexts added against ~3 lines × 4 (exec) and × 1
(plan) removed — net-negative in the exec MAP, roughly break-even in the plan MAP.

**Inclusion-bar check** (`cwf-agent-shared-rules.md` § "Inclusion bar"): the clause passes
both gates — it binds ≥2 agent roles (five), and it is rooted in a documented convention
(`.cwf/docs/conventions/subagent-tool-selection.md` § "Convention"). Stated because an
unexamined one-line addition to that file is exactly what the bar exists to catch.

## Files to Modify
### Primary Changes
- `.claude/agents/cwf-best-practice-reviewer-changeset.md` — delete the 3-line
  withheld-Bash paragraph (lines 13–15) and its trailing blank line
- `.claude/agents/cwf-improvements-reviewer-changeset.md` — same, lines 13–15
- `.claude/agents/cwf-misalignment-reviewer-changeset.md` — same, lines 13–15
- `.claude/agents/cwf-robustness-reviewer-changeset.md` — same, lines 13–15
- `.claude/agents/cwf-plan-reviewer-best-practice.md` — same, lines 12–14 (the plan-worded
  copy: "You read the plan and the listed docs")
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — append the one clause inside the existing
  § "Tool-tier preference"

**Not modified**: `.claude/agents/cwf-security-reviewer-changeset.md` — it grants Bash and
carries no such paragraph. Listed because "all five changeset reviewers" is the wrong set
and the mistake is easy to repeat.

**All six are recorded `0444` in `script-hashes.json`** — read-only before the edit. See
Step 5 for the write/clamp sequence.

### Supporting Changes
- `.cwf/security/script-hashes.json` — re-hash the six edited files
- `implementation-guide/249-discovery-audit-reviewer-docs-for-re-statement/f-implementation-exec.md`
  — carries the tiered corpus and the inventory (the discovery deliverable)
- `BACKLOG.md` — FR7 dispositions and new findings

<!-- Deletes: prose paragraph only; no named symbol (sub, constant, variable, function)
     is removed, so no mechanical symbol sweep applies. -->

## Implementation Steps

### Step 1: Enumerate the corpus and confirm the ceiling (FR1, D0, D1, D3)
- [ ] Enumerate hop-1 from the ten agent bodies (`grep` for `.cwf/docs/**.md` references)
- [ ] Enumerate hop-2 from those four docs, applying D3's **confinement rule**: follow only
      CwF-shipped, hash-recorded paths resolving inside the repo root; record any
      project-provenance or out-of-repo path as data (path + bytes), never follow it
- [ ] Assert hop-3 closure — no new in-scope file appears at the third hop
- [ ] **Add a third corpus source: the alignment set's own shipped sources**
      (`reached-from: alignment set`, `followed: yes`). Bodies → hop-1 → hop-2 does not
      reach them — `docs/conventions/commit-messages.md` and `worktree-process.md` are named
      by no agent body and no hop-1 doc, yet a reviewer can open them. Without this row the
      elective tier is unreachable from the enumeration that is supposed to define it
- [ ] **Restate D3's discriminator as `in-repo, tracked, CwF-authored`**, with
      hash-recording *sufficient but not necessary*. As literally worded ("CwF-shipped,
      hash-recorded") it excludes the five `docs/conventions/*.md` maintainer docs, which
      are not in `script-hashes.json` — yet three of them are already listed as followed
      with byte counts. Leaving the mismatch invites an exec agent to either silently drop
      five in-repo docs or ignore the rule where inconvenient, which is the habit the rule
      exists to prevent. `provenance: project` and out-of-repo stay data-only regardless
- [ ] Emit the tiered corpus table: path | tier (shared/per-agent/lens/elective) |
      loaded-by (sub-agent/caller) | reached-from | followed | bytes
- [ ] Confirm it reproduces the design's byte table. Hop-2 counts already taken:
      `subagent-tool-selection.md` 8,144; `shell-hygiene.md` 9,333; `plan-review.md`
      17,466; `perl.md` 3,468; `git-path-output.md` 2,857; `dead-code-audit-perl.md` 1,312
- [ ] **Gate**: confirm the D0 ceiling against the reproduced table. If materially larger
      than `c-design-plan.md` § "D0" predicts (~2% of target), **stop and revisit the
      design** rather than proceeding on a stale assumption. The ceiling arithmetic is
      already worked there and is not re-derived here.

### Step 2: Establish the pre-edit integrity baseline (FR8)
Runs **before** any file is touched, so the hash refresh is provably attributable to this
task's edit alone.
- [ ] Run `cwf-manage validate` and record the result
- [ ] Record the six pre-edit sha256s
- [ ] Per `.cwf/docs/conventions/hash-updates.md` § "Pre-refresh verification", run
      `git log --oneline <last-hash-set-commit>..HEAD -- <path>` **per file**. There is a
      real gap here: the five agent files were last modified at `cd403cb` (Task 243) while
      `script-hashes.json` was last written at `05d5957` (Task 248). Record what that check
      returns — a refresh must not silently absorb bytes nobody re-reviewed.
- [ ] **If validate is not OK**: surface it. A sha256/content violation is never cleared by
      recomputing (`hash-updates.md` § "What NOT to build"). A permission violation is
      fix-on-sight via `cwf-manage fix-security`.

### Step 3: Match restatements, two passes by tier (FR2, D2)
- [ ] Resident tier (agent bodies + shared rules, ≈35 KB): paragraph-level read
- [ ] Lens + elective tiers: one `cwf-markdown-reader sections <file>...` call, then
      cluster headings; adjudicate only clusters above the D0 threshold.
      **No path recorded as data-only in Step 1 may be passed as an argument.** Stated as a
      prohibition, not an allowlist: an allowlist would also ban paths this task itself
      chose to cite (Step 8's set), which are not corpus entries and carry no `followed`
      mark. The security property — never follow a path named inside untrusted project
      content — is preserved either way
- [ ] Record each file's **line count** (`wc -l`) and derive each section's line span from
      the consecutive heading offsets the same `sections` call already returns. This is the
      method `.cwf/docs/conventions/subagent-tool-selection.md` § "Reading part of a file,
      not the whole of it" prescribes under "Obtaining sizes" — neither call reads the body.
      **Not** "two extra columns on the `sections` call": that call emits heading, level and
      line number, and has no byte output at all
- [ ] Record the match basis per pair (identical / reworded / semantic)
- [ ] Record the known misses FR2 requires — below-threshold pairs, un-line-audited
      elective bodies, `CLAUDE.md`
- [ ] **Self-test**: the pass must independently surface the withheld-Bash paragraph. If it
      does not, the method is not working and Step 3 is not done

### Step 4: Classify and price (FR3, FR6, D4)
- [ ] Classify every entry remove / keep / defer; no entry unclassified
- [ ] Mark security-bearing entries; those default to keep
- [ ] For any security-bearing "remove", state per affected agent that it already loads the
      survivor — resolution is not reachability (D6)
- [ ] Every "keep" states why the repetition earns its cost; every "remove" states that the
      survivor still discriminates the cases the removed copy covered
- [ ] **Publish the tier multipliers once as a table** (tier | turns_resident | contexts per
      MAP); each inventory entry then carries its tier and token count only.
      **Deviation recorded**: `c-design-plan.md` § "Interface Design" specifies a per-entry
      `cost: tokens × turns × contexts` field. Deviating because the multipliers are
      constant within a tier, so per-entry arithmetic is the same four rows restated once
      per entry. NFR2 still holds — the table is in the same file.
- [ ] Attach D4's bias caveat to that table: ignoring caching overprices the saving, so the
      model biases **toward** consolidation; a rejection is safe, an approval is not
      thereby safe

### Step 4a: Probe the elective tier's three levers (D7)
Static only — no reviewer run, no transcript. `b-requirements-plan.md` § "Requirements
deliberately NOT taken" excludes perishable measurement and D1 accepts a bounded range.
**The set is the 17 alignment sources**, not the 11 convention files: 11 conventions + 4
abstractions + `.cwf/docs/glossary.md` + `.cwf/docs/system-metaphors/task-nesting.md`.
Scoped to files marked `followed: yes` in Step 1; a data-only entry is recorded as unscored,
never read to score it.

- [ ] Confirm the design's heading count still holds rather than transcribing it:
      `grep -l '^## Convention' .cwf/docs/conventions/*.md docs/conventions/*.md` should
      return 8 of 11. Record only deviations from the design's list
      (`shell-hygiene.md`, `docs/conventions/commit-messages.md`, `worktree-process.md`
      lack it)
- [ ] **Score M3's coverage over the whole set, not the convention subset.** Verified at
      HEAD: **none** of the 6 non-convention sources carries a `## Convention` heading —
      abstractions use `## Index Entry` / `## What it is` / `## Where it is realised` /
      `## Where it leaks`. So M3's derived-section coverage is **8 of 17**, and the other 9
      fall to fail-open whole reads with no candidate heading. Quoting 8-of-11 into the
      recommendation would overstate E2/E3's reach by roughly half. Record what heading, if
      any, the non-convention shapes would use
- [ ] Run the four-part partial-read test per source; record clears / stays-whole **with the
      reason**
- [ ] **Count the sections a reviewer would need per file** — this is criterion 4's driver
      and the variable the break-even turns on. Bytes alone cannot answer it. Measure the
      **needed** section(s), not the largest one: the two diverge on exactly the files that
      have already caused a mis-score
- [ ] Record the two cases the design already scored, and do not re-score them silently:
      **the glossary** (18,351 B, always in the set, **fails criterion 1** — exploratory
      read, stays whole, which caps E2's ceiling), and **`hash-updates.md`** (imperatives
      across four-plus sections — the break-even case, evidence against blanket conversion)
- [ ] For each of E1, E2, E3 record **confirmed**, **rejected with figures**, or
      **unmeasurable from static evidence, with what would be needed**. The two-outcome
      framing is what pressures a fabricated number
- [ ] **State both terms of the cost comparison, with their price factors.** Resident bytes
      × turns × parallel contexts against added fetch turns — and apply the ~0.1×
      cache-read and ~5× output factors, or explicitly carry Step 4's bias caveat. Raw
      bytes-against-turns overprices residency and underprices the added turn, which biases
      toward the levers under test. The context/turns asymmetry is a **trade-off, not a
      law**: it inverts as the fetch count climbs, and quoting it in one direction is not an
      argument
- [ ] **E1 needs a sufficiency guard, not just a saving.** Its failure mode is a source that
      was applicable and did not get loaded — a false negative the reviewer cannot see.
      Record what a wrongly-excluded source costs alongside what the exclusion saves;
      correctness precedes cost
- [ ] **Completeness gate**: all 17 sources appear in the table with an outcome and a
      reason. A missing row is a failure, not a pass
- [ ] The constraints every lever recommendation must carry — trust boundary, fail-open,
      consumer edit, abstraction relationship — are specified once in Step 7 and detailed in
      `c-design-plan.md` § "D7 — The elective tier's levers, and what the audit can actually
      establish". Cite them; do not restate them here. (An earlier draft restated all four
      in this step, giving three copies of one imperative in the plan whose subject is
      re-statement — and the restated copy had already drifted from D7.)

### Step 5: Apply the residual edit (FR4)
- [ ] Record the arithmetic by citation, not restatement:
      `c-design-plan.md` § "D5 — Withheld-Bash residual: delete the copies, add nothing
      (FR4)", as amended by this plan's "Supersedes" section above
- [ ] **Write sequence, per file**: `chmod u+w` → edit → `chmod 0444`. All six are recorded
      `0444`; the Edit tool fails on them otherwise, and the known failure mode is bumping
      to 0644 to make the edit land and forgetting the clamp
- [ ] Delete the paragraph and its single trailing blank line at the five sites
- [ ] Append the clause inside `cwf-agent-shared-rules.md` § "Tool-tier preference"
- [ ] Run the D6 test on this removal and record it: state each survivor's `loaded-by` tier
      from Step 1's table. Expected: shared rules **resident** (linked from all ten bodies,
      verified); `subagent-tool-selection.md` **elective**. The redundancy rests on the
      resident one
- [ ] **Frame the residual risk correctly**: the deleted paragraph *documented* a control,
      it was not the control. The enforced boundary is the frontmatter `tools:` allowlist —
      prose cannot grant Bash and its absence cannot revoke it. What remains after deletion
      is a **noise** risk (an agent wasting a turn asking for a tool it cannot have), not an
      escalation risk. Recording this prevents a future reader restoring the paragraph on a
      mistaken security rationale
- [ ] **FR5(a)/AC5 disposition, stated not resolved silently**: FR5(a) wants a resolving
      section citation at every removal site. Option C-minimal leaves no text at the five
      sites, so AC5 is satisfied **vacuously** there — the site is gone, and the citations
      that exist live in `f-implementation-exec.md` under Step 8's manual pass. Adding a
      citation per site purely to satisfy the gate would add ten `SectionRefs`-scoped
      citations for no reader benefit and contradict the arithmetic

### Step 6: Reconcile integrity in the same change (FR8)
- [ ] Follow `.cwf/docs/conventions/hash-updates.md` § "How (mechanical, in order)":
      `sha256sum <path>` → hand-edit the matching `sha256` entry **in the same commit** →
      `cwf-manage validate`. Naming the procedure matters: leaving it unnamed is the gap a
      `recompute-hashes`-shaped shortcut gets invented to fill
- [ ] Confirm recorded permissions are unraised (all six back to `0444`)
- [ ] Run `cwf-manage validate` — must be OK. **If not**: surface it, never recompute to
      clear a sha256 violation
- [ ] FR8's "no unrecorded instruction home" check: `git diff --name-status` must show six
      `M` lines and nothing else, and those six must be present in `script-hashes.json`.
      **Deviation recorded**: FR8's acceptance asks for a full enumeration of the
      post-change instruction corpus against the record. Deviating because that clause
      exists to catch a *new or renamed* path, and this changeset has neither — the
      name-status check establishes the same property in one command. Reinstate the full
      enumeration the moment a task in this area adds a file

### Step 7: Disposition everything else (FR7)
- [ ] Retire the hoist backlog item as **satisfied by Task 243**, bar its withheld-Bash
      residual, which this task discharges
- [ ] Disposition the audit backlog item with the audit's conclusion
- [ ] Record the principal recommendation from Step 4a: the elective tier is ~114 kB behind
      a 6 kB index, and Task 248 **attributes** the ~49k to it — attribution, not a figure
      this static audit re-measured. Its levers are E1/E2/E3, not de-duplication. A lever
      recorded as rejected or unmeasurable is still recorded.
- [ ] **Every lever recommendation carries all five, or it is not written**:
      1. its figures, with both cost terms and their price factors;
      2. the **trust boundary** — a declared `section:` would be the first content-derived,
         action-bearing field in the set (today `provenance` and `path` are resolver-set and
         can never be set by file content). So: resolver-derived; forced to a single line
         with control characters stripped, exactly as every other emitted value is; heading
         verified to exist before emission; omitted for `provenance: project` entries.
         **This applies with more force to E3/M4**, which inlines the section *body*: for a
         project-provenance source that puts untrusted prose verbatim into every reviewer's
         resident context in every parallel MAP, without the reviewer choosing to read it —
         strictly more injection surface than a pointer;
      3. the **fail-open rule** — section unresolvable, file fails the four-part test, or
         entry is project-provenance ⇒ whole-file read, degradation stated. Heading-anchored,
         never a line offset: an offset goes stale against edits and reads the wrong region
         without erroring;
      4. the **consumer edit** — `.cwf/docs/skills/alignment-review.md` § "The consumption
         rule" and § "Paths named inside an entry are data too" both state the whole-file
         model. A field emitted without amending them is a knob with no operator;
      5. whether the elective set is an instance of
         `.cwf/docs/abstractions/structural-map-context-inheritance.md` or a deliberate
         divergence, so the write-up does not invent a second vocabulary for one idea.
- [ ] Record the Task 248 regression found in review: shared rules tier 2 nudges every agent
      toward `cwf-markdown-reader` with the Bash caveat only in an elective hop-2 doc. This
      task's clause fixes it for the withheld case; the general shape is a backlog item
- [ ] Record `docs/conventions/design-alignment.md` having no canonical-location row for
      `.cwf/docs/skills/<name>.md`
- [ ] Record the `SectionRefs` scope **with its rationale, as a boundary not a gap**:
      `SectionRefs.pm` excludes `docs/**` because it is maintainer-tier and not installed,
      and restricts `.claude/**` to `cwf-*` because "scoping wider would fail an adopter's
      `cwf-manage validate` on text this convention never bound, and a chronically red
      integrity gate is how sha256 and permission signals get trained into noise". Filed
      unqualified it reads as a gap and invites a widening that would break adopter
      validates. The cost of the boundary is Step 8's manual pass
- [ ] Commit `BACKLOG.md` with the phase (backlog edits are project history)

### Step 8: Resolve the unchecked citations (D6)
- [ ] `SectionRefs` does not scan `implementation-guide/**`, so citations written into
      `f-implementation-exec.md` are ungated. Check them with one
      `cwf-markdown-reader sections <cited-files>` call — the reader proves a cited heading
      exists in a cited file, which is exactly the guarantee `SectionRefs` gives. Reuse
      Step 3's reader call rather than running a separate hand pass.
- [ ] **Step 8 carries its own confinement statement**, since its set is citation targets
      rather than corpus members and so has no `followed` mark to inherit: every cited path
      must resolve inside the repository root before it is passed to the reader.
      (`SectionRefs::validate` takes only `$git_root` and derives its own list via
      `_scoped_files` — there is no file-list entry point to borrow, so the reader is the
      reuse, not the validator.)

## Code Changes
No code. Two prose changes.

### 1. Five-site deletion — representative, `.claude/agents/cwf-robustness-reviewer-changeset.md:13-15`

Removed (verbatim, plus the single blank line that follows it):
```markdown
**Bash is intentionally withheld** from this agent. You read the changeset and
the codebase with the Read/Grep/Glob tools; there is no markdown-reader or
network need. Do not expect Bash; do not ask for it.
```

**After state: nothing. No replacement text is written.** The preceding "Shared rules:
see …" paragraph and the following `## Inputs (from caller)` heading close up. Stated this
plainly because an annotation shown as an "After" block reads as text to insert — which
would add bytes, contradict the arithmetic, and land two `SectionRefs`-scoped citations in
each of five agent prompts for no reader benefit.

### 2. One clause appended inside `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Tool-tier preference"
Wording settled at exec; it must cover both losses — the markdown-reader nudge and the
salience line — in the conditional form the section already uses:
*"If your grant omits Bash, use Read/Grep instead and do not ask for it."*

## Test Coverage
**See e-testing-plan.md for complete test plan**

One acceptance criterion is named here because review identified it as unowned: a
narrow-grant agent run that neither requests Bash nor treats its absence as an error. It
belongs to `e-testing-plan.md`, not to a risk note.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Remediation of the audit's non-residual findings is deliberately not this task's — scoped
out in `a-task-plan.md` and `b-requirements-plan.md`, and recorded to `BACKLOG.md` under
FR7 rather than deferred silently.

**Failure path, defined**: if the owner rejects the clause and requires plain Option C, the
three grounds in "Supersedes" above become live residual risks and go to `BACKLOG.md` —
they must not expire with the task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned steps executed, with ten recorded deviations (see `f-implementation-exec.md`).
The plan's five-site deletion plus one clause landed as planned; the clause's **wording**
did not survive review and was rewritten (the first draft over-claimed against tier 2 and
restored the degraded-fallback framing the convention denies).

**The plan's file list was incomplete.** It was built from `script-hashes.json` plus a
grep of `.claude/` and `.cwf/`, and never swept `t/`. `t/exec-changeset-reviewers.t`
asserted the *presence* of the paragraph being deleted, so `prove -r t/` went red. The
repair became an unplanned Step 5a — and its first attempt (invert in place, add TC-2a)
was itself rejected by three reviewers, because that file's `@LENSES` is a hardcoded
three and covers only three of the five edited definitions.

Three planning claims were falsified against the tree: hop-3 closure does not hold, the
five copies were reworded rather than byte-identical, and "Supersedes" ground 3 was false.

## Lessons Learned
**Before deleting text, grep the whole repo for it — `t/` included.** A file list derived
from the hash manifest and the instruction tree is a list of what you are *editing*, not a
list of what *depends* on what you are editing.

**Put a guard where the roster has one owner.** The withheld-Bash guard was first written
into a test whose lens list is hardcoded; it gated three of five files while reading as
though it gated all of them. `t/reviewer-report-contract.t` derives all ten definitions
from `CWF::Common::changeset_reviewers()`, so the same assertion there covers every
definition and fails when the roster grows.

Verify a plan's factual claims against the tree before relying on them: three of this
plan's claims about the existing files were false.
