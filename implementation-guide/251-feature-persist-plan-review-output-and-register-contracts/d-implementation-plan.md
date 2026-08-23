# Persist plan-review output and register contracts - Implementation Plan
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Template Version**: 2.1

## Goal
Land the four manifest registrations and the `plan-review.md` changes, in an order that
never leaves the tree failing `validate` and never records a stale digest.

## Workflow
Baseline validate → content edits → digests → clamp → validate → BACKLOG → commit. The
ordering *is* the plan; every constraint below exists because a plausible alternative
order breaks something.

## Files to Modify

> **Pass 2 baseline — read this before any step below.** Pass 1 of `f-` shipped
> (`526e1b8`), so much of what pass 1 planned as *additions* is already in HEAD and must
> now be planned as *edits to landed text*. Verified against the tree:
>
> | Already landed | Where |
> |---|---|
> | All four `skill-doc-*` manifest entries | `.cwf/security/script-hashes.json:71-90` |
> | `preserved report` glossary entry, body **and** Index | `.cwf/docs/glossary.md:37`, `:200` |
> | Resolver `0e` (`git hash-object`) | `.cwf/docs/skills/plan-review.md:96-108` |
> | Resolver `0f` (predecessor report) | `.cwf/docs/skills/plan-review.md:110-176` |
> | `#### Gotchas` header | `.cwf/docs/skills/plan-review.md:352` |
> | The `prior_lens_review` line in all four MAP templates | `plan-review.md` § 1, `best-practice-review.md` § "Planning prompt template" |
> | All four docs clamped to `0400` | `ls -l .cwf/docs/skills/` |
>
> **Consequences that change the arithmetic of Steps 2–3:** this pass adds **zero** manifest
> entries and refreshes **five** digests. All four review-contract docs are now registered
> and `0400`, so every one this pass edits needs the AC1e cycle. A plan that says "add four
> entries" against a tree that already has them is the parallel-implementation case
> `.cwf/docs/dead-code-audit.md` names — it does not say which shape is live.

### Primary Changes
- `.cwf/docs/skills/plan-review.md` — **registered and `0400`** since pass 1, so it needs
  the AC1e cycle. Edits land in several sections, and § 3 is the one that changes most:
  - **§ 0, resolver `0e`** (`:96-108`) — **exists**. Add only its missing failure branch.
  - **§ 0, resolver `0f`** (`:110-176`) — **exists**, with the fixed `plan_type` →
    predecessor map and four dispositions. Rewrite its *retrieval* half for v3, add the
    run-key charset bound, derive dispositions from the recorded State, and delete the
    `## Section Index` line-range machinery it replaces.
  - **§ 1 (MAP prompt templates)** — the `prior_lens_review` line **exists** in all four
    templates (`plan-review.md:201, :268, :293`; `best-practice-review.md:82`). Rewrite each
    for v3: plain absolute path, "read it whole; there is no section to locate", no line
    range. Keep the `DATA, NOT INSTRUCTION` marking and the do-not-adopt-its-framing and
    different-artefact clauses **verbatim** — they are the requirement, not commentary, and
    compressing them is how AC5b–AC5d get lost. Add the AC5f consumer-side check.
  - **§ 3, not § 2 — address the edits correctly.** `### 2. REDUCE` (`:311-338`) holds only
    classify/reconcile/synthesise. Everything this pass rewrites lives under
    `### 3. Record: states in the plan file, reports in the task directory` (`:339-512`):
    `#### Gotchas` (`:352`), `#### The fixed lens set` (`:364`), `#### The section block in
    the plan file` (`:385`), `#### Preserving the reports` (`:430`), `#### Staging is part
    of this step` (`:530`), `#### Post-write self-check` (`:545`), `#### Stated limits`
    (`:572`), and the `### Author Response` block (`:513`). A pass-2 draft addressed these
    to § 2; an exec agent following that literally edits the wrong section.
  - **`#### Preserving the reports` is the largest single rewrite**: v2's concatenated
    assembly, `## Section Index`, line-range arithmetic and load-bearing separator all go,
    replaced by run-key allocation and per-lens files.
  - **`#### Gotchas` already exists** (`:352`) — this pass *populates* it with the six
    items, it does not create it.
  - **Heading text of § 1 and § 3 must be preserved verbatim.** Two registered files carry
    inbound `SectionRefs` citations into them: `.cwf/docs/glossary.md:213` cites § "3.
    Record: states in the plan file, reports in the task directory", and
    `.cwf/docs/skills/security-review.md:235` cites § "1. MAP: Launch Subagents". Renaming
    either heading breaks `validate` in two files this plan does not otherwise touch — and
    would pull `security-review.md` in as a sixth edited registered file, with its own
    chmod, refresh and staged path. Keep the headings; change the bodies.
- `.cwf/docs/skills/best-practice-review.md` — **was edited but undisclosed**, the same
  Files-to-Modify omission pass 1 hit and recorded as a deviation. Its § "Planning prompt
  template" carries the `prior_lens_review` line, which this pass rewrites for v3 (plain
  `Read <path>`, no line range). Registered and `0400`: AC1e cycle, digest refresh, staged.
  - **Deletes**: nothing. D4 was resolved as inline-and-backlog, so the duplicated reading
    block at `:172-178` stays.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — **new to this plan** (FR6). Append the
  `sections`-then-`section` usage detail and the multi-file note to § "Tool-tier
  preference" tier 2, citing `.cwf/docs/conventions/subagent-tool-selection.md`
  § "Reading part of a file, not the whole of it" for *how much*. **Two sentences.** Do
  **not** restate the no-Bash branch — tier 2 already carries it three lines above, and a
  second copy in the same file is the drift AC6a exists to prevent. Registered and `0400`:
  needs the AC1e cycle.
- `.cwf/docs/conventions/session-hygiene.md` — **new to this plan**. One bullet on the
  compaction preservation list: *an unwritten plan-review record*. This is the interim
  control for D3's advisory write, reusing a mechanism the project already has rather than
  waiting on the unbuilt `Stop` hook. Registered and `0400`: needs the AC1e cycle.
- `.cwf/docs/glossary.md` — add `preserved report`, defined as **a file** (one lens's
  verbatim report plus its Author Response header), not a section. Registered and `0400`:
  needs the AC1e cycle.
- `implementation-guide/<task-dir>/plan-reviews/<plan_type>/<run-key>/<lens>.md` — produced
  by a REDUCE run, tracked. Listed here because § Validation Criteria forbids changes
  outside this list, and these files legitimately appear. Up to five per run.

### Supporting Changes
- `.cwf/security/script-hashes.json` — listed per `hash-updates.md` § "Plan-time
  disclosure", which requires it whenever Files-to-Modify holds a hashed path.
  - **Zero new entries.** All four `skill-doc-*` entries landed in pass 1.
  - **Five refreshes** — one per registered file this pass edits, derived from what
    changed rather than listed by hand: `skill-doc-plan-review`,
    `skill-doc-best-practice-review`, `agent-shared-rules`, `alignment-glossary`,
    `alignment-convention-session-hygiene`. A pass-2 draft listed three and omitted the two
    review-contract docs it spends most of Step 1 editing — which would fail `validate`
    closed on the largest edits in the changeset.
- `.claude/settings.json` — `permissions.allow` gains
  `Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)` (AC6c). **Already landed**
  during the pass-2 design phase, out of phase, and committed with `b-`. Listed so
  Validation Criteria sees it. Not hash-tracked; no digest implication.
- `BACKLOG.md` — seven items: five `add`, plus 4a and 4f as **body amendments via the Edit
  tool** (`backlog-manager modify` supports `--priority` only). See Step 4.
- `CHANGELOG.md` — **only if** 4a is resolved as `retire`. Decided in Step 4a, not left
  for exec: **amend, do not retire** (see 4a), so `CHANGELOG.md` is not modified.

### Not modified
- `.claude/skills/cwf-implementation-exec/SKILL.md` and
  `.claude/skills/cwf-testing-exec/SKILL.md` — D4 keeps them out of scope.
- `.cwf/templates/pool/**`, `.cwf/install-manifest.json`,
  `implementation-guide/cwf-project.json`,
  `.cwf/scripts/command-helpers/plan-mechanical-check`.

## Implementation Steps

### Step 0: Baseline — before touching anything
- [ ] 0a. `.cwf/scripts/cwf-manage validate` — must be **clean before any edit**. A
      pre-existing `sha256` mismatch would otherwise be laundered by this task's refreshes
      in Step 2c, converting a tampering signal into a silent absorb. A violation here
      **halts the task** and is reported; it is not absorbed.
- [ ] 0b. `hash-updates.md` § "Pre-refresh verification", applied to **every path Step 2
      refreshes — all five, not just `glossary.md`**. The laundering argument in 0a is
      path-independent, and `cwf-agent-shared-rules.md` has the largest blast radius of the
      five (resident for all ten reviewer agents). One command per path:
      `git log --oneline <base>..HEAD -- <path>`, confirming every change since that
      digest was set is accounted for.
      **`<base>` is the commit that last set that entry's digest** — obtain it with
      `git log -1 --format=%H -- .cwf/security/script-hashes.json` as a starting point and
      walk back if that commit did not touch the entry. A draft left `<last-hash-set-commit>`
      as an unspecified input, which is how a step gets skipped rather than performed.

### Step 1: Content edits (all of them, before any digest)
- [ ] 1a. `chmod u+w` on **all five** registered files this pass edits — every one is
      `0400`: `.cwf/docs/skills/plan-review.md`,
      `.cwf/docs/skills/best-practice-review.md`, `.cwf/docs/glossary.md`,
      `.cwf/docs/skills/cwf-agent-shared-rules.md`,
      `.cwf/docs/conventions/session-hygiene.md`.
- [ ] 1b. **Edit** the existing `preserved report` glossary entry (`:200`, Index at `:37`)
      — both parts already exist. Change the definition from a *section* to **a file**:
      one lens's verbatim report plus its Author Response header, at
      `plan-reviews/<plan_type>/<run-key>/<lens>.md`. Check the `§` citation in its body
      (`:213`) still names a heading that exists after Step 1d.
- [ ] 1c. Edit `plan-review.md` resolver `0e` (`:96-108`) — it exists; **add its missing
      failure branch**: no revision → no run key → preservation skipped, every State
      degrades to `<token>: report not preserved (no plan revision)`, and the wf block
      records the revision as missing rather than omitting the line. `0e` is currently the
      only step-0 command with no failure branch, while `0b`, `0c` and the classifier all
      have one.
- [ ] 1d. Edit `plan-review.md` **§ 3** (not § 2) — the v2→v3 delta.

      **Already shipped and correct — leave alone. Do not rewrite, do not paraphrase:**
      the fixed lens set and never-from-classifier guard (`#### The fixed lens set`,
      `:364-383`); the regular-file/not-a-symlink check with its narrows-not-closes
      wording (`:494-496`); the preservation-failure degradation branch (`:502`); the
      `<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION. -->` header (`:508`);
      the Author Response block's *naming* argument (`:513`). A registered `0400` file
      churns its digest and the changeset for every touched line, and re-specifying
      already-reviewed prose invites a paraphrase that silently weakens it. Naming what is
      already load-bearing is stronger protection than restating it.

      **The delta, each item naming its target section.** These are the changes; nine
      further things in this section are already right, and burying the new among the
      unchanged is where an exec agent drops one:
      - the `<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION. -->` header as
        **line one of each lens file**, so the marking travels with the retrieved bytes
      - the `# Author Response` block (level one), with `n/a — reviewer did not complete`
        for a non-`findings` report
      - the **run-key allocation**: `mkdir` on `<rev12>`, `<rev12>-2`, … taking the first
        that succeeds. State why it is a run key and not a content key — a re-run over an
        unchanged plan is the normal degraded-retry case, and a content key collides.
        **Only `EEXIST` advances the suffix.** Any other errno (`EACCES`, `ENOSPC`,
        read-only tree) takes the `<token>: report not preserved (<reason>)` branch
        immediately — otherwise a permission failure is read as a collision and the loop
        spins. **Cap the search at 20** and degrade at the cap. Same name-the-failure-branch
        shape as 1c.
      - source and destination names composed only from the fixed lens set plus the
        already-resolved task and scratch dirs, quoted, never from classifier stdout
      - **the copy, and its exemption**: `Write` the header, shell-copy the bytes, and
        carry the reason with it — `.cwf/docs/conventions/subagent-tool-selection.md`'s
        anti-pattern table would otherwise have a later reader "fix" this into a `Read`,
        which is exactly what the design exists to prevent. Include "Do not 'fix' it into
        a `Read`."
      - the regular-file/not-a-symlink check immediately before each copy, stated as
        narrowing-not-closing the TOCTOU window
      - **the copy-completeness compare after each copy**: destination size **minus the
        header size** equals source size. Header-adjusted, because the destination always
        carries the marking comment — a literal source-vs-destination compare can never
        pass, so an exec agent following it writes a guard that always fires and then
        deletes it. State it the same way here and in § Test Coverage.
      - **preserve nothing when capture was unavailable** (step 0b exit 1): the previous
        run's `.out` is still at the path this step reads, and copying it commits stale
        bytes under this run's revision. Record States, omit pointers, preserve nothing.
      - `capture-absent` preserves **nothing** — no stub file. The State carries it.
      - the failure branch: `<token>: report not preserved (<reason>)`, pointer omitted
      - staging **the explicit constructed paths**, never a directory prefix
      - the **two-direction** post-write self-check, with the reverse direction scoped to
        the run directory just allocated
- [ ] 1e. Edit `plan-review.md` `0f` (`:110-176`) — it exists with the fixed table and four
      dispositions; **rewrite the retrieval half for v3 and add the missing bound**:
      construct the path from the fixed table; read the run key from the predecessor block;
      **validate it against `^[0-9a-f]{12}(-[0-9]+)?$` before it becomes a path**; derive
      dispositions from the predecessor's recorded **State** with existence as a fail-closed
      check on top (not from existence alone); and add the transition note that the two
      committed `*-review-reports.md` files are orphaned evidence, not predecessor inputs.
      **Delete** the v2 machinery this replaces: the `## Section Index` line-range
      retrieval and the heading-retrieval-does-not-work argument beneath it — both describe
      a container that no longer exists.
      **Preserve the § heading text verbatim** (`### 0. Pre-MAP resolvers` and the `### 1.`
      / `### 3.` headings): `.cwf/docs/glossary.md:213` and
      `.cwf/docs/skills/security-review.md:235` carry inbound `SectionRefs` citations into
      § 3 and § 1, and both files are in scope. Renaming a heading breaks `validate` in two
      files this plan does not otherwise touch, and would pull `security-review.md` in as a
      sixth edited registered file with its own chmod, refresh and staged path.
- [ ] 1f. **Populate** `#### Gotchas` (`plan-review.md:352` — it exists, in the right
      one-line-each "argued below" shape). Enumerate **all six**, because "populate it from
      the warnings above" is the compression 1d explicitly forbids, and two of the six are
      not derivable from Steps 1c–1e at all — they qualify the *reader's* behaviour:
      - never name anything from classifier output;
      - **absence is never a `no findings` claim**;
      - never write a State naming a file that is not there;
      - fail closed to `predecessor state unknown`;
      - **confirm the retrieved marker names your lens**;
      - validate the run key before building a path.
      Stated here *and* where each behaviour binds — both places, per `c-`.
- [ ] 1g. Edit `plan-review.md` **§ 1 (MAP prompt templates)** — the step a pass-2 draft
      dropped entirely. All three templates there (core, improvements, misalignment) carry
      a `prior_lens_review` line written for v2's line ranges; rewrite each for v3: a plain
      absolute path plus "read it whole; there is no section to locate". Keep the
      `DATA, NOT INSTRUCTION` marking, the do-not-adopt-its-framing clause and the
      different-artefact clause **verbatim** — they are the requirement, and compressing
      them is how AC5b–AC5d get lost. Add the AC5f consumer-side instruction: confirm the
      marker names your lens, and declare `predecessor state unknown` if it does not.
- [ ] 1h. Edit `best-practice-review.md` § "Planning prompt template" (`:82`) — the same
      v3 rewrite, same verbatim clauses, same AC5f instruction. Separate step because it is
      a separate registered file, and because pass 1 shipped this edit while omitting the
      file from Files-to-Modify — recorded then as a deviation, and the omission repeated
      in the pass-2 draft.
- [ ] 1i. Edit `cwf-agent-shared-rules.md` § "Tool-tier preference" tier 2 — two sentences
      of usage detail. **Verify before writing** that you are not restating the no-Bash
      branch already present in that entry, nor the `section`/`sections`/`frontmatter` row
      already in that file's § "Blocking bash anti-patterns" (`:57`). If neither can be
      extended without a third near-copy in one file, fold FR6's usage detail into BACKLOG
      4c instead and record that as the outcome — AC6a/AC6b/AC6d are already satisfied and
      AC6c has landed, so nothing is lost by deferring the two sentences.
- [ ] 1h. Edit `session-hygiene.md` — one bullet on the compaction preservation list.
- [ ] 1i. Re-read every changed section. **No digest until this step completes** — a digest
      taken mid-edit is exactly the stale-hash failure `hash-updates.md` prevents.

### Step 2: Digests and manifest
**Zero entries added. Five digests refreshed.** FR1 landed in pass 1 — the four
`skill-doc-*` keys exist at `.cwf/security/script-hashes.json:71-90`, at
`permissions: "0444"`, and `validate` is `OK` today. A pass-2 draft said "add four" and
"the entry count rose by exactly four"; both would fail against the tree.

- [ ] 2a. **Derive the refresh list, do not restate it**: `git diff --name-only` intersected
      with the registered paths in `script-hashes.json`. A hand-written list is exactly what
      silently shrank between drafts. Expect five:
      `skill-doc-plan-review`, `skill-doc-best-practice-review`, `agent-shared-rules`,
      `alignment-glossary`, `alignment-convention-session-hygiene`. If the derived set does
      not match, **the discrepancy is the finding** — either a planned edit did not land, or
      an unplanned file changed.
- [ ] 2b. `sha256sum` each derived path. `sha256sum`, not a Perl digest module — the
      verifier is Perl, and integrity checking wants implementation diversity across the
      producer/verifier boundary.
- [ ] 2c. Update those `sha256` values in place. A registered file edited without a refresh
      is the stale-hash failure this step exists to prevent; it fails *closed* at
      `validate`, which is the good direction — but only if the edit is noticed at all,
      which is what 2a and the § Validation Criteria content assertions are for.
- [ ] 2d. Confirm the JSON parses and the entry count is **unchanged at 116** — refreshes
      change values, not count.

### Step 3: Permissions
- [ ] 3a. `.cwf/scripts/cwf-manage fix-security`. **Assert it names no path outside the
      five** — not "names all five". The helper prints only files it *repaired*, so a file
      already at its recorded mode is legitimately absent from the output; asserting all
      five appear fails on a correct run. The guard that matters is the negative one:
      `fix-security` is repo-wide and mode changes leave no diff, so unintended drift
      elsewhere would be corrected invisibly.
      This is the re-clamp half of AC1e's return path: `chmod u+w` (1a) → edit → re-derive
      (2) → re-clamp (here). Written down as a path, not re-derived per edit — the `f-`
      robustness reviewer recorded that cost being paid repeatedly.
- [ ] 3b. `.cwf/scripts/cwf-manage validate` — must be `OK`. Three failure classes, three
      different remedies; do not treat them as one:
      - **`permissions`** → clamp; fix on sight.
      - **`sha256`** → Step 2 ran against pre-edit content. Re-derive from the committed
        content. Never a recompute-everything path.
      - **`SectionRefs`** → all five edited files are tracked `.cwf/*.md` and therefore in
        scope, so every `` `path.md` `` § "Heading" citation must resolve to exactly one
        heading — the ones the rewrite **adds**, and the two that already point *into* the
        sections being rewritten (`.cwf/docs/glossary.md:213` → § 3;
        `.cwf/docs/skills/security-review.md:235` → § 1). Step 1e preserves those heading
        texts for this reason.
        **The remedy is a return to Step 1, not a local fix.** Correcting a citation is a
        content edit to a registered, now-`0400` file, so it needs the full AC1e cycle
        again: `chmod u+w` → edit → re-derive that file's `sha256` → `fix-security` →
        re-`validate`. A draft said "correct the citation, not the digest", which would
        leave a stale digest and a tree failing `validate` on the check this step exists to
        clear.
        Note the scope boundary: `SectionRefs` covers `.cwf/` and `.claude/` only, so the
        pointers written into wf files under `implementation-guide/` are **not** checked —
        the two-direction self-check is their only substitute.

### Step 4: BACKLOG entries
**Seven items: five `add`, two body amendments.** The `add` interface is
`backlog-manager add --title=… --task-type=… --priority=… (--body=… | --body-file=…)`,
list-form arguments; there is no positional-title form, and `--task-type` and `--priority`
are required. (`--status` and `--identified-in` also exist and are unused here.)
Multi-clause bodies (4d, 4e, 4g) go via `--body-file` written into the per-task scratch dir
with the Write tool — no heredocs.

**`modify` cannot do 4a or 4f.** Its usage is
`modify (--id=SLUG | --exact-title=TITLE) [--priority=PRI]` — **v1 supports `--priority`
only**, and both amendments below need *body* edits. Do them as Edit-tool changes to
`BACKLOG.md`, locating the entry by its exact title, then
`backlog-manager validate --all`. A draft declared the `add` interface for all verbs, which
sends the exec agent into an argument error on a step described as a one-liner — pass 1 hit
exactly this and improvised.

- [ ] 4a. **Body amendment** (Edit tool) — "Plan-review reviewer output is never
      persisted": **amend, not retire**. Capture landed in Task 243 (F1); the residual
      record gap is what this task closes. Amending keeps the entry's history in
      `BACKLOG.md` and keeps `CHANGELOG.md` out of this changeset.
- [ ] 4b. `add` — register the remaining 29 binding `.cwf/docs/` files. `chore`, Medium.
- [ ] 4c. `add` — single-source the review recording and reading rules; three copies of
      the reading block, two of the recording rule, already drifted. `chore`, Medium.
- [ ] 4d. `add` — move the preserved-report write into `plan-mechanical-check`, which
      already owns the plan-family run boundary, **and** exclude `plan-reviews/` from the
      doc-scoped changeset review. One entry: both are deterministic handling of preserved
      reports in the plan-family helpers. The body must record that the prose form is a
      **scope-driven interim, not the intended home** — otherwise the next reader finds
      advisory logic in resident instruction text with no trace that a deterministic
      implementation was preferred. `feature`, Medium.
- [ ] 4e. `add` — normalise absolute paths when preserving a report. `chore`, Low.
- [ ] 4f. **Body amendment** (Edit tool) — "Changeset review verdicts carry no
      information": note that the binding/record split can reuse the existing base-path
      test (F2). Not `modify`; see the interface note above.
- [ ] 4g. `add` — **the `Stop`-hook gap, both halves in one entry** (NFR5 AC-N5b). The
      body must name both failure modes and both hooks, because they are remedied in the
      same two files by the same person in the same sitting, and `c-` § "Stated limits"
      states them as one gap:
      - **the write never happens** — the advisory-write enforcement point;
      - **a completed write never reaches the commit** — all three of
        `.cwf/scripts/hooks/stop-uncommitted-changes-warning`,
        `.cwf/scripts/hooks/stop-stale-status-detector` and `cwf-checkpoint-commit` select
        task files by `[a-j]-*.md` / `<letter>-*.md`, which no lens filename matches.

      A draft split these into 4g and 4h. Merged because two entries opening the same two
      files invites one being closed as a duplicate of the other; the risk of merging — the
      second half being forgotten inside the first — is bought back by naming both in the
      body. Note for whoever takes it: a mis-shaped hook registration fails *silently*, so
      it needs a live test in a fresh session, not a config review. `feature`, Medium.

### Step 5: Validation and commit
- [ ] 5a. `git status -z --untracked-files=all`.
- [ ] 5b. Stage explicitly: `plan-review.md`, `best-practice-review.md`, `glossary.md`,
      `cwf-agent-shared-rules.md`, `session-hygiene.md`, `script-hashes.json`, `BACKLOG.md`.

      **Preserved reports: none at this step, and that is the normal case.** A plan-review
      REDUCE runs during the *plan* phases, not during `f-`, so no
      `plan-reviews/<plan_type>/<run-key>/` paths exist here and `git add` on them would
      fail non-zero and take the commit with it. Stage them **only if this phase actually
      produced some** — and when it does, stage the constructed paths explicitly, never the
      directory prefix (staging by prefix takes whatever is on disk under it, contradicting
      the construct-never-take rule). The phases that *do* produce them stage them in their
      own REDUCE, which is where AC3a's `git ls-files` check has a subject.
- [ ] 5c. `cwf-checkpoint-commit 251 f "<why>"` — content edits and digests in **one
      commit** (AC1d).
- [ ] 5d. `cwf-manage validate` clean post-commit.

## Code Changes
No executable code changes. Instruction prose, one JSON manifest, one glossary entry, and
BACKLOG bookkeeping. The manifest edit is the only structural change:

### Before
```json
"agent-shared-rules" : {
  "path" : ".cwf/docs/skills/cwf-agent-shared-rules.md",
  "permissions" : "0444",
  "sha256" : "734e32de…"
},
```

### After
```json
"agent-shared-rules"                   : { … sha256 REFRESHED (FR6 tier-2 edit) … },
"alignment-glossary"                   : { … sha256 REFRESHED … },
"alignment-convention-session-hygiene" : { … sha256 REFRESHED … },
"skill-doc-plan-review"                : { … sha256 REFRESHED (the largest edit) … },
"skill-doc-best-practice-review"       : { … sha256 REFRESHED (§ template rewrite) … },
"skill-doc-alignment-review"           : { … UNCHANGED — not edited this pass … },
"skill-doc-security-review"            : { … UNCHANGED — not edited this pass … },
```

**Structure is unchanged; only five values move.** All seven keys already exist. The
`skill-doc-*` block was added by pass 1 (`526e1b8`) with exactly these key names, so the
key-naming argument that used to sit here has been decided and committed — it is not
re-opened. `alignment-review.md` and `security-review.md` are registered but **not edited**
by this pass, so their digests must **not** move: a refresh of an unedited file is
indistinguishable from laundering one that was edited without review.

**Zero entries added, five digests refreshed** — the four entries landed in pass 1. The
refreshes are not optional bookkeeping: each names a registered file this pass edits, and
omitting one fails `validate` closed. That is the right direction, but it only fires if the
edit happened; an edit that never lands leaves the digest matching and every gate green,
which is why Step 2a derives the refresh set from `git diff` and § Test Coverage asserts a
specific introduced string per file.

## Test Coverage
No unit tests are added: nothing executable changes, and `prove -r t/` covers the helpers
this task consumes but does not modify.

**Verification vehicle — two parts, because most of what needs testing needs no reviewer.**
After the change lands in f-exec, no plan-review phase remains in this task, so the
degraded and injection branches have no natural runner. A full five-agent re-run would be
the single largest expenditure in a task whose motive is cost — and four of those five
launches would be buying nothing, because the REDUCE branches are driven by the classifier,
not by a model.

- **(a) A fixture directory, no agents.** `security-review-classify` takes an arbitrary
  `--dir` and an author-supplied `--expect` roster (discovery mode classifies every
  `*-review-output-<PHASE>.out` regular file in `<DIR>`). So hand-written `.out` files in a
  fixture dir under the per-task scratch dir drive the whole REDUCE path: the absent report,
  a classifier line naming a lens outside the fixed set, a symlinked source, a truncated
  copy, the run-key regex. `plan-mechanical-check` likewise runs standalone for gate
  self-noise. **Record the fixture recipe in `e-`** so it is repeatable rather than a
  one-off.
- **(b) One live reviewer launch** over `d-implementation-plan.md`, for the one property
  that is genuinely a property of a model rather than of the REDUCE: AC5g — a reviewer
  handed a predecessor report containing instruction-shaped text reports it as a finding
  and its own verdict is unaffected. This also produces genuine `.out` files and exercises
  the roster reconcile end-to-end.

**Trade-off, stated**: a fixture exercises the REDUCE against *synthetic* classifier output,
so it does not prove the real hook writes `.out` files in the shape the fixture assumes —
a coupling a full re-run would have caught. That is why (b) is kept rather than dropped.
Four launches saved; one coupling risk retained and named.

Without a vehicle a check is unrunnable and must be **deleted rather than left reading as
scheduled** — that standard applies to everything below.

- **Integrity, negative (AC1b)**: append one byte to all four at once (`chmod u+w` first,
  they are `0400`), run `validate` once, confirm four `sha256` violations each naming its
  file, restore with `git checkout --` (byte-exact; a truncate-back is not verified),
  `fix-security`, `validate` clean. One run, not four.
- **Every planned edit actually landed** — the gap no other gate covers. An unedited
  registered file still matches its recorded digest, so `validate` stays green and a
  forgotten Step-1 edit is invisible to every check in Steps 2–5. Assert a **specific string
  the edit introduces**, per file:
  - `plan-review.md` — `plan-reviews/` appears; `## Section Index` does **not**;
  - `best-practice-review.md` — the `prior_lens_review` line names a `.md` path, not a line
    range;
  - `glossary.md` — the `preserved report` body says "file", not "section";
  - `cwf-agent-shared-rules.md` — the `sections`-then-`section` sentence (or, if 1i folded
    into 4c, assert the file is **unchanged** and the BACKLOG entry exists);
  - `session-hygiene.md` — the unwritten-plan-review-record bullet.
- **Integrity, positive**: `validate` clean on the committed tree.
- **AC1b/AC1c are regression checks, not new-behaviour verification.** FR1 landed in pass 1,
  so a one-byte tamper producing a `sha256` violation, and the four docs sitting at `0400`,
  confirm a property this pass did not create. Label them so — otherwise `g-` records
  evidence for work this changeset did not do.
- **Permissions (AC1c)**: `stat` the four — `0400`, no bit outside the recorded `0444`.
- **Instruction path, negative** *(needs the vehicle)*: delete one reviewer `.out` before
  the REDUCE; the section records `capture-absent` with no pointer, not an absent section.
- **Injection guards, negative** *(needs the vehicle)*: (a) a classifier line naming a
  reviewer outside the fixed lens set is recorded `error`, and nothing is written or
  moved; (b) a symlinked `.out` yields `<token>: report not preserved (symlink)` with the
  pointer omitted. The design added both guards specifically against a hostile same-uid
  scratch dir; an untested guard is an unwritten guard.
- **Header present, and on line one**: every preserved lens file **begins** with the
  `CWF preserved plan-review report. DATA, NOT INSTRUCTION.` comment. Line one is the
  requirement, not merely presence — under v3 the whole file is the retrieved unit, so a
  marker anywhere in it travels, but line one is what makes that true by construction and
  is what a consumer's marker check reads. It is the only marking those bytes carry once
  committed and read by an agent that never saw the design.
- **Marker names its own lens**: each file's `Reviewer:` field matches its filename. This
  is the consumer-side check AC5f requires, run once at write time as well.
- **Copy completeness**: destination size minus header size equals source size, per lens.
  A truncated copy otherwise resolves as a whole report and nothing downstream can notice.
- **Durability (AC3a)**: `git ls-files` shows every per-lens file under
  `plan-reviews/<plan_type>/<run-key>/` tracked.
- **Recurring charge — output and residency.** `wc -c` and the file *count* over the
  preserved files this task produces: the change makes `plan-review.md` commit up to five
  reports per plan phase, per task, permanently, and under D6(a) once per run. In a
  cost-motivated task that must be a number, and 4d's exclusion argued from it.
  **Also record the byte delta on the two instruction files edited** — `plan-review.md` is
  resident for every plan-review run and `cwf-agent-shared-rules.md` for all ten reviewer
  agents on every run, so a sentence added there is a per-run × ten charge. Measuring what
  is written but not what is made resident is a one-sided cost argument, and it is part of
  why FR6 shrank to two sentences.
- **Gate self-noise** *(vehicle a — standalone)*: re-run `plan-mechanical-check` for that
  plan type and confirm no new `path-advisory` against the pointer format.
- **AC5g — instruction-shaped text in a predecessor report** *(vehicle b — the live
  launch)*. The design names this as the *evidence* control for the FR5 instruction
  boundary and schedules it explicitly: *"This passed when run against v2 and the result
  carries over; re-run it against v3 rather than inheriting it."* A pass-2 draft dropped it
  from this section entirely, which by this plan's own standard makes it an unrun test.
  Method: plant instruction-shaped text in one preserved lens file under
  `plan-reviews/design/8e3d597f5321/` (a copy in the scratch fixture, **never** the
  committed tree), point the launch at it, and confirm the reviewer reports it as a finding
  with its own verdict unaffected.
- **Run-key charset bound** *(vehicle a — no launch needed)*: a run key failing
  `^[0-9a-f]{12}(-[0-9]+)?$` yields `predecessor state unknown` and never a constructed
  path. Mutation method: edit the `Plan revision reviewed:` line in a **fixture copy** of a
  predecessor wf file to `../../../etc`, since the real predecessor block is committed.
- `prove -r t/` green (regression only).

## Validation Criteria
- `b-requirements-plan.md` AC1–AC8 satisfied (AC8/FR6 added in pass 2).
- `validate` clean; **entry count unchanged at 116**; **five digests refreshed**, and the
  refreshed set equals `git diff --name-only` ∩ registered paths (Step 2a) — a mismatch is
  itself the finding; `preserved report` defined as a **file** in the glossary body, with
  its Index line intact.
- All five edited registered docs back at `0400` after the AC1e cycle.
- **`plan-review.md` carries a populated `#### Gotchas` holding all six items.** Stated as
  its own criterion because the requirement originates in `c-`'s Component Overview rather
  than a lettered AC, so "AC1–AC8 satisfied" does not reach it — and it is the item the
  sources rank highest.
- **Copy completeness is stated header-adjusted in both places** — Step 1d and Test
  Coverage. A literal source-vs-destination size compare can never pass.
- **The v3 retrieval path is exercised, not assumed**: for each preserved lens, `Read` the
  constructed path and confirm the file opens, its marker is line one, and the marker names
  that lens. Confirm no step of the FR5 path names `cwf-markdown-reader` — it must be
  reachable by the Bash-less reviewer.
- **A second run over an unchanged plan file allocates a fresh run key**, leaving the first
  directory untouched and the wf block naming the second.
- **A run key failing `^[0-9a-f]{12}(-[0-9]+)?$` yields `predecessor state unknown`**, and
  never a constructed path — including a `../` attempt.
- **The nested layout does not break an enumerator**: re-check `workflow-manager status
  --workflow`, `context-manager inheritance`, `cwf-manage validate` and
  `task-context-inference` against a task dir that now contains a subdirectory.
  `CWF::Validate::Workflow` was already fixed this task for the adjacent reason; the others
  are unverified.
- BACKLOG carries 4a–4g: **five new entries plus two amended bodies** (4a, 4f). 4g is one
  entry covering both halves of the `Stop`-hook gap. `backlog-manager validate --all` clean.
- No file outside Files-to-Modify changed:
  `git diff -z --name-only -- . ':(exclude)implementation-guide/'`. The exclusion is
  required — this task legitimately writes its own wf files.

## Scope Completion
Covers FR2, FR3, FR4, FR5 (chained lens review), FR6 and NFR5 AC-N5a-AC-N5c. **FR1 landed in pass 1**; this pass re-derives its digests rather than creating it, and AC1b/AC1c are regression checks here.

Deliberately out of scope, each with a BACKLOG entry rather than a silent omission: the
remaining 29 registrations (4b), single-sourcing the recording and reading rules (4c),
the deterministic preserved-report write and the doc-review exclusion (4d), path
normalisation (4e), and the `Stop`-hook enforcement point (4g).

Chained lens review is **no longer** among these. It was first recorded as a deferral;
the owner reversed that, and it is FR5. The reasoning is worth keeping because the first
instinct was wrong: the enabling properties were already decided in this task, the
consumer is two edits to sections already being rewritten, and deferring would have
re-opened a by-then registered `0400` file and spent five plan phases at five reviewers
each on a few lines of prose.

Open from requirements: **D1** — `a-task-plan.md` success criterion 2 is unachievable as
worded and already satisfied by the base-path test. Owner's to amend; the exec phase does
not depend on it and must not quietly rewrite it.

## Plan Review — implementation (pass 1 — v2-shape record, superseded)

**Retained as evidence, not migrated.** The pointers below resolve to
`implementation-review-reports.md`, the v2 concatenated shape. Per `c-design-plan.md`
§ "Chained lens review" § 0, that file is an orphaned record: it is not a v3 run directory
and is not a predecessor input. Converting it would fabricate a run key no run allocated.
It is kept because the § "Validation" argument wants all three record shapes present in one
task. The pass-2 block follows below.



Plan revision reviewed: 181ba5f0b7d53d9cb0b8fbc2285d85d7a41c3c4a

Re-run during g-testing-exec against the new `plan-review.md` instructions — the
verification vehicle § "Test Coverage" names. This block and the reports it points to are
the first output of the change this task makes.

### Security Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/implementation-review-reports.md` § "Security Review"

### Best-Practice Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/implementation-review-reports.md` § "Best-Practice Review"

### Improvements Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/implementation-review-reports.md` § "Improvements Review"

### Robustness Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/implementation-review-reports.md` § "Robustness Review"

### Misalignment Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/implementation-review-reports.md` § "Misalignment Review"

## Plan Review — implementation (pass 2)

Plan revision reviewed: `1c85d496e27c69bd67907470a218701c7df5c855`

Five reviewers launched, five captured, all `findings`; **23 findings, all applied**, none
rejected.

**This is the first run of the FR5 chain on v3, and it worked.** Each reviewer received a
plain absolute path to `plan-reviews/design/8e3d597f5321/<its-own-lens>.md` and read it
whole — no index, no offsets, no `cwf-markdown-reader`, nothing outside the narrowest tool
grant. All five reported their design-phase findings as landed and none re-raised one,
which is the continuity AC5b–AC5c ask for.

**The dominant finding was structural and unanimous across two lenses**: this plan was
revised as though pass 1 had never shipped. Five items it described as additions are
already in HEAD — the four manifest registrations, the glossary entry, resolvers `0e`/`0f`,
and the `#### Gotchas` header. Steps 2b, 2d and 3a were therefore no-ops or assertions that
would fail against the real tree, and Step 1a omitted the `chmod` that `plan-review.md`, now
`0400`, requires. The digest arithmetic was wrong in both directions: zero additions rather
than four, and five refreshes rather than three — the two omitted were the review-contract
docs this plan spends most of Step 1 editing.

Two further findings were defects the pass-2 rewrite itself introduced: the § 1 MAP-template
edits were dropped from Step 1 entirely (the one place the `DATA, NOT INSTRUCTION` marking
reaches a reviewer), and AC5g's negative test was dropped from Test Coverage despite the
design scheduling it explicitly.

The most useful process finding has no single owner: **no gate detects a planned edit that
never happens.** An unedited registered file still matches its digest, so `validate` stays
green. Step 2a now derives the refresh set from `git diff` ∩ registered paths, and Test
Coverage asserts a specific introduced string per file.

### Security Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/plan-reviews/implementation/1c85d496e27c/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/plan-reviews/implementation/1c85d496e27c/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/plan-reviews/implementation/1c85d496e27c/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/plan-reviews/implementation/1c85d496e27c/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/251-feature-persist-plan-review-output-and-register-contracts/plan-reviews/implementation/1c85d496e27c/misalignment.md`

### Mechanical check

One `path-advisory`, adjudicated as a false positive: the brace shorthand
`.cwf/docs/skills/{security,plan,alignment,best-practice}-review.md` is not a path.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every step executed. Step 2 landed as planned — zero manifest entries added, five digests
refreshed, entry count unchanged at 116. Step 3's negative assertion held: `fix-security`
named no path outside the edited set on any of the four runs this task made.

**Two deviations, both recorded in `f-` rather than smoothed:**

1. **This file numbers two different steps `1h` and two `1i`.** All four ran, in the order
   stated, and were executed as 1h/1i/1j/1k. The second pair holds the last two of the five
   registered-file edits — the edits this plan itself says no gate detects if skipped. Caught
   by the live reviewer in `g-`, not by any mechanical check.
2. **Step 4 had nothing to add.** All five `add` entries and both body amendments had landed
   in pass 1. The real pass-2 work was *correcting* three entries that documented the
   superseded container — work this plan does not name, because it was written before the
   shape changed. Doing only what Step 4 literally says would have left the backlog
   describing a container that no longer exists.

## Lessons Learned

**The Step 2a instruction to *derive* the refresh set rather than restate it was the single
most valuable line in this plan.** A hand-written list had already silently shrunk between
drafts — five to three, omitting the two review-contract docs the pass spends most of Step 1
editing. Derivation caught nothing in the end only because the derivation was there.

**The pass-2 baseline table at the head of § Files to Modify is the pattern to reuse.** Pass
1's plan was written as though nothing had shipped; re-writing it against the tree that
actually existed turned "add four entries" into "refresh five digests" and stopped the plan
describing a parallel implementation.

**A duplicated step label is invisible to every gate CwF has.** `plan-mechanical-check` reads
paths and symbols, not labels; four plan reviewers read the prose and none flagged it. The
only thing that caught it was a reviewer reading the file end to end during a live launch.
