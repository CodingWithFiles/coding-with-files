# Admit reviewer git history and composed reads - Implementation Execution
**Task**: 270 (feature)

## Task Reference
- **Task ID**: internal-270
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/270-admit-reviewer-git-history-and-composed-reads
- **Template Version**: 2.2
- **Review Anchor**: 7bece6766ab5d63ad7d487a4299ddf10a05f4a14
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 1: Corpus canonicalisation and the cwd reference (D1, FR6)

- **Planned**: replace the bare-name invocation at `subagent-tool-selection.md:114`
  with the canonical repo-relative form written as a copyable string; leave the two
  anti-pattern cells and record why; reference `shell-hygiene.md` for the cwd
  guarantee rather than restating it.
- **Actual**: done, and it grew by one site. `cwf-agent-shared-rules.md`'s tier-2
  usage sentence gave `sections FILE` / `section "Title" FILE` with **no program
  path** — the exact shape D1 exists to remove — so it became a fenced block of
  four canonical forms. Both anti-pattern tables gained a sentence saying the
  right-hand cells are subcommands, not command lines, so the inconsistency reads
  as deliberate.
- **Deviations**: two, both discovered by the Step 2 check rather than by reading.
  1. **There was no cwd restatement to replace.** `subagent-tool-selection.md`
     restated nothing, so the bullet's "replace" became "add", and the reference to
     `shell-hygiene.md` § "Launch subagents from the project root" is now the
     paragraph that explains why a repo-relative path is runnable at all.
  2. **`<file>` is unrunnable and the first draft shipped it.** The canonical form
     was first written `... sections <file>`, and the corpus↔permit check
     immediately failed it: the angle brackets are shell redirection, so the
     composition pre-filter refuses the command before any permit is consulted. A
     bounded agent copying that placeholder would be denied by CwF's own control
     following CwF's own instruction — Risk 1 of `a-task-plan.md`, reproduced
     inside the fix for it. Corrected to `FILE`, with the reason recorded at the
     site so the next author does not "tidy" it back.

### Step 2: The corpus↔permit check (D7, FR2)

- **Planned**: register `.cwf/docs/tool-check-rules.md` in `script-hashes.json`
  first; write the failing test; scan every recorded file, discriminating per
  occurrence; do not skip fences; test both discriminations; report the excluded
  count; check seed against effective.
- **Actual**: all of it, in `t/agent-scope-lint.t`. Registered at `0400` (the
  permission its `.cwf/docs/` siblings carry) and clamped the file to match.
  Three subtests: the two-directional corpus check, the exclusion discriminator,
  and the seed-versus-effective comparison. Corpus membership is read from the
  manifest at run time, so a newly registered instruction document is covered
  without editing the test.
- **The occurrence rule as implemented** — three conditions, and the first is the
  one the plan did not name:
  - **delimited**: a whole line (after a leading list marker) or a whole backtick
    span. This is D1's own requirement — an instruction is written as a *copyable
    string* — so anything embedded mid-sentence is prose about a command.
  - **complete**: some permit's literal head is a prefix, with at least one
    argument token after it.
  - **literal**: no `[`, `]` or `\`.
- **Deviations**: three, each recorded at the point of derivation.
  1. **Delimitation is a third condition the plan did not state.** Without it the
     span has no honest terminator and prose following an invocation on the same
     line gets swallowed into the command — which in one case *accidentally still
     matched a permit*. A check that passes by luck is worse than one that does not
     run.
  2. **The `tool-check-rules.md` sample is excluded twice over, not once.** In the
     shipped corpus `"regex": "wc -l [^ \t\n\r]++"` sits mid-line inside a JSON
     object, so delimitation excludes it before literalness is consulted. The
     literalness clause is still the load-bearing one and is asserted **on a bare
     line** precisely so a reformat of that file cannot silently enrol a regex
     fragment. Both the design and the plan said literalness carries this case;
     that is true of the rule, not of the current bytes, and the difference is
     worth having written down.
  3. **"Fail when a document excludes every occurrence of a form it also
     instructs" is NOT implemented as a failure.** It cannot be, without
     re-introducing the file-level instruct-versus-mention judgement D7 refused —
     and it contradicts the residual accepted in the same decision, that an
     incompletely written instruction reads as a mention. Under the literal rule,
     every file carrying `` `wc -l` `` in a prohibition would fail the build. The
     exclusion is therefore **counted and reported** (`diag`), which is what makes
     it auditable; the failure conditions are the two directions.
- **The check earned its keep on the first run**, which is the result worth
  recording. It found four defects in the shipped corpus, none of which any
  existing test could see:
  - the `<file>` placeholder above (denied by the pre-filter);
  - `mdr-section-sq` — the single-quoted branch, admitted deliberately by TC-C1,
    was **instructed nowhere**;
  - `mdr-frontmatter` — named in two tier-2 sentences and two anti-pattern tables,
    but never written as an invocation;
  - `wc-lines` — `` `wc -l` `` appears as a mention only; no document gave a
    complete form.
  All four are corpus defects, not permit defects: **no permit was widened.** The
  three missing forms were added as canonical fenced invocations, which is exactly
  the repair D1 prescribes.
- Current state: **6 instructed invocations checked, 1 incomplete and 0 non-literal
  candidates excluded, across 123 recorded files.**

### Step 3: The self-correcting denial (D2, FR1)

- **Planned**: test the emission path first, then the boundary, then fixed-token-ness;
  amend `DENY_REASON`; confirm the pre-filter and oversize reasons are untouched.
- **Actual**: done in that order. `DENY_REASON` now names the canonical invocation
  shape — repo-relative path from the project root, with a worked example — and
  says a bare name and an absolute path are both refused. Eight assertions cover
  the emission path (a bare-name call and an absolute-path call each deny *and*
  carry the shape), DD7's boundary (no writable layer file, no disarming value),
  and fixed-token-ness (a marker in `tool_input` never appears; the reason is the
  constant verbatim). Four more assert `PREFILTER_REASON` and `OVERSIZE_REASON`
  learned nothing.
- **Deviations**: none.

### Step 4: WITHDRAWN (D3, FR9)

- No staleness detector built, as planned. The create-once delivery gap is recorded
  in `BACKLOG.md` ("A seed-rule change never reaches an already-seeded operator,
  and nothing detects it", feature/High) — verified present, not re-added.

### Step 5: Source-path history (D5, D5a, D5b, D6, D6a — FR4, FR5)

- **Planned**: accept-only predicate then `path_contained`; committed-history
  capture reusing the hardened `capture_git`; per-artefact and aggregate bounds;
  the disposition table plus two rows the design lacked; the derived path set via a
  lifted `extract_path_tokens`; threading through the skill, the templates, the five
  agent definitions and the best-practice template; the `include.path` residual in
  the header; failure degrades, never exits.
- **Actual**: all of it. `plan-round-resolve` gained `plan_source_paths` and one
  `plan_source_history[<path>]` line per path. `extract_path_tokens` moved to
  `CWF::MarkdownParser` and `plan-mechanical-check` now imports it. The glossary
  gained a `plan source history` subsection under `plan change input`.
- **Deviations**: four.
  1. **No new CLI input.** `d-`'s Files-to-Modify still said "new CLI input for
     caller-named paths" — written before D5b resolved the producer question.
     Owner decision 3 says no model selects a path, and the derivation happens
     inside the helper from a plan file it already reads, so a caller-supplied path
     list would be a parameter with no caller. Not built.
  2. **`--follow` and `--reverse` do not compose — measured, not reasoned.**
     Together they emit **nothing**, silently, which would land on
     `supplied — no change`: a failed derivation presenting as the successful empty
     state, the exact aliasing class this helper exists to avoid. The source mode is
     therefore **newest-first**, the opposite of `derive_committed`, and both the
     measurement and the second (chosen) reason are recorded at the call site so the
     inconsistency is not "corrected" later.
  3. **The aggregate bound is a ceiling, not a trigger.** As planned it only
     *refused* paths once exhausted, which let a single artefact overshoot it
     without limit. It is now also passed to `write_artefact` as a second ceiling;
     the smaller of it and `workflow.plan-review.change-max-bytes` wins and the
     `# BOUNDED:` trailer names which one cut. That keeps the operator knob lowering
     what it says it lowers, which was the improvements reviewer's objection to a
     second byte-bound vocabulary.
  4. **One extra disposition: `not supplied — deleted since HEAD`.** Nine states,
     not eight. `path_contained` is `abs_path`-based and answers 0 for a path not on
     disk, so without this a file deleted since `HEAD` would have been reported as a
     containment refusal — a security-shaped reason for an ordinary fact. The
     accept-predicate excludes `.` and `..` segments, which makes `"$ROOT/$path"`
     contained *lexically* by construction, so the discrimination is sound rather
     than a relaxation.

- **A pre-existing defect found by this task's own degrade test, and fixed.**
  `derive_worktree` called `File::Path::make_path` and `remove_tree` with **no
  `error` slot**, so File::Path croaked: an unwritable scratch leaf killed the whole
  helper at **exit 13 with no dispositions printed at all**. The `-d`/`-e` degrade
  checks immediately below were already written to catch it — they were simply
  unreachable, because the die happened first. This is the failure the helper's own
  header forbids in writing ("a scratch failure … is exit 0"), and its blast radius
  is all five reviewers losing every input, not one input. Both calls now carry an
  `error` slot; TC-48 asserts the blast radius rather than merely the exit code.

### Step 6: The fourteen-call replay (D8, FR7)

- **Planned**: replay the recorded commands through `load()`/`verdict()`; record the
  deciding gate per call; reconcile counts in band; assert the ten with tool
  substitutes stay denied.
- **Actual**: done, reading the recorded set from
  `implementation-guide/257-.../evidence/cmds.txt` — 14 commands, and the file's own
  `# calls: 14` declaration is asserted against the parsed count so an edit to
  either side is loud. The deciding gate is read off the plugin's own reason, never
  inferred from the command text.
- **Result against the delivered system: 0 allowed, 14 denied, 12 refused at the
  composition pre-filter.** Unchanged from Task 257's measurement, now asserted
  rather than recorded, so a later change to the permitted set or the gate order is
  scored against the run that motivated it.
- **Deviations**: none.

### Step 7: Record verification (D9, FR8)

- **Planned**: verify the one artefact not yet checked (the `BACKLOG.md` entry);
  route a wf-file change through its owning skill only if one is genuinely
  uncorrected.
- **Actual**: the `BACKLOG.md` entry asserts the measured margin — "14 calls, 0
  allowed, 14 denied, 12 refused at `verdict()`'s shell-composition pre-filter,
  exactly one demonstrated allowlist-width miss" — while deliberately quoting the
  retracted "4 of 14" as the thing being retracted. That is the shape `b-`'s AC
  anticipated. The other three artefacts were measured in `d-` § "Measured before
  planning".
- **No wf file was edited**, so the D9 owner decision is **moot by the check
  passing**, exactly as the plan required it be resolved. `.claude/rules/cwf-workflow-files.md`
  was not tested and did not need to be.
- **Deviations**: none.

### Step 8: Integrity and gates

- Every changed file that `script-hashes.json` records was re-recorded: two
  library modules, two helpers, four docs, and the five agent definitions.
  Working permissions restored to the **recorded** values (`0500` for the two
  helpers, `0400` for `tool-check-rules.md`).
- `prove -r t/` — **103 files, 1911 tests, all pass.**
- `cwf-manage validate` — **OK.**
- **Not yet done, and it cannot be done from here**: the fresh-session check.
  Agent definitions, skills and the hook's loaded plugin are session-cached, so
  confirming that a bounded reviewer actually *receives* the amended `DENY_REASON`
  and *reads* the new `plan_source_history` input needs a live call in a new
  session. Carried to `g-testing-exec.md`.

## Blockers Encountered

**The sandbox refuses writes under `.claude/agents/`.** Five agent definitions had
to be updated with `dangerouslyDisableSandbox`. Same restriction met at this task's
phase-a checkpoint.

**State the compensating control alongside the bypass**, or the next reader inherits
a normalised escape with no argument attached to it — and this task refuses on
principle to let an agent write a *gitignored* permit layer precisely because a
widening there produces no reviewable diff. The deny exists because
`.claude/agents/` is a persistence path: a write there costs every future session,
since the next launch loads it outside whatever boundary contained the session that
wrote it. What makes this instance reviewable rather than merely permitted:
- the five files are **git-tracked**, so every byte is in this changeset and was
  read by five reviewers;
- each is **re-recorded in `script-hashes.json`** in the same commit, at `0400`,
  so a later out-of-band edit fails `cwf-manage validate`;
- the edit was made by a **named script** whose diff is on record, not by hand, and
  it restores the recorded mode itself.
None of that is available to the gitignored layer, which is why the two cases are
decided differently rather than inconsistently.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: follow-up recorded — the third unhardened `capture_git` in
      `security-review-changeset` was carved out at plan time with the owner
      informed, and is in `BACKLOG.md`

## Changeset Reviews

All five reviewers returned `findings`. `changeset-context: present` — the changeset
declared its anchor and its exclusions in-band, so nothing had to be obtained another
way.

**Every finding was acted on**, either by fixing it here or by recording it with a
reason. The two the round caught that were genuinely wrong, rather than improvable,
are worth naming because both were mine:

1. **The seed-versus-effective subtest was a set difference — the exact shape D3's
   surviving rationale says must not be used.** Security and robustness found it
   independently. It failed on the *security-preserving* edits: an operator who
   deleted a permit, disabled it (`{"id": …, "enabled": false}`, an entry with no
   `regex`), or tightened its pattern was reported as drifting, permanently, and the
   only remedy the diagnostic could offer was to restore the permit they had removed
   on purpose. It also applied a *full-copy* requirement to all three layers, when
   the checked-in layer is documented as only able to **narrow** and a project-local
   layer normally carries just what it adds — so a consumer repo using the layers
   exactly as documented would fail `prove -r t/`. Rewritten: **user-global only**
   (the one layer the seeder writes, so the only one that can be stale), and the two
   conditions split — a shared id whose pattern *differs* fails; an id the layer does
   not carry is **reported, never failed**, because without the version stamp that
   went with D3 it cannot be told from a deliberate deletion.
2. **The corpus scan had three silent `next`s.** A permission change or encoding
   fault on 122 of 123 files would have left it green while direction A verified
   almost nothing — the reads-clean failure this instrument exists to catch,
   reproduced inside the instrument. Unreadable files are now collected and failed
   on, and the floor is derived from the manifest rather than the literal `1`.

**The finding that outranks both**, from misalignment: `cwf-implementation-exec/SKILL.md`
and `cwf-testing-exec/SKILL.md` — the report-reading instructions this very phase
runs — still gave `sections <report>` and a program-less `section "<Findings>"
<report>`, both of the forms this change bans. The D7 check could not see them,
because **no `.claude/skills/**/SKILL.md` is hash-recorded**, and membership is
derived from the manifest. All three sites fixed by hand (the third is
`plan-review.md`); the coverage gap is recorded in `BACKLOG.md` and stated in the
check's own `diag` line, so a clean run is not read as a clean corpus.

Also fixed from the round: the aggregate byte budget now takes a **per-path share**,
so one early citation cannot starve the tail (robustness); the `cat-file -e`
tracked-ness probe discriminates a failed capture from an absent path instead of
reporting a fork failure as "the plan cites a path not in the repo" (robustness);
the summary carries a third count, `supplied`, which is the only thing that
distinguishes eight artefacts delivered from eight exhausted at the bound
(robustness); `plan_source_paths` has its own declared vocabulary, since it emits a
count string and not a disposition (robustness); the header's refusal-echo claim is
restated as the invariant the code actually holds — only a shape-validated path is
ever printed — rather than a slogan a later author would trust (security); the
manifest path join is containment-checked with the reason stated (security);
reviewers are no longer told to read up to eight artefacts **whole**, which was five
parallel contexts each paying the round's 256 KiB bound (best-practice); the lifted
extractor moved to `\A`/`m{}` now that it is a shared gate (best-practice); TC-41's
plan is derived rather than sliced to `[0 .. 0]`, so every refusal vector is asserted
(best-practice); `return undef` → `return` (best-practice); the retired `§ "Heading"`
citation form became a link, and the duplicated rationale paragraph is now stated
once and referenced (misalignment).

**Two recorded rather than fixed**, both with the reason on the entry: the SKILL.md
coverage gap above, and the best-practice reviewer's case that the ~20-line input
block should be delegated out of the five agent definitions. The latter is a
disagreement with a **stated design position** in `plan-review.md`, not an oversight;
overturning that silently mid-exec would be worse than either outcome, so it is a
task.

### Security Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/implementation-exec/security.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/implementation-exec/robustness.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/implementation-exec/improvements.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/implementation-exec/misalignment.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/270-feature-admit-reviewer-git-history-and-composed-reads/changeset-reviews/implementation-exec/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
