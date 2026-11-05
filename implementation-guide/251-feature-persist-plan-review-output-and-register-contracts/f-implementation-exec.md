# Persist plan-review output and register contracts - Implementation Execution
**Task**: 251 (feature)

## Task Reference
- **Task ID**: internal-251
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/251-persist-plan-review-output-and-register-contracts
- **Template Version**: 2.2

## Goal
Execute d-implementation-plan.md: register the four review-contract docs, add the
plan-review recording and preservation rules, and fold in chained lens review (FR5).

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

### Step 0: Baseline
- **Planned**: `validate` clean before any edit; `git log` pre-refresh verification on
  `glossary.md`.
- **Actual**: `[CWF] validate: OK`. No pre-existing violation, so nothing was laundered by
  Step 2c's refresh. `glossary.md` last changed at `05d5957` (Task 248);
  `script-hashes.json` last changed at `b2c5320` (Task 250), which is later — so every
  change to the file since its digest was set is accounted for.
- **Deviations**: none.

### Step 1: Content edits
- **Planned**: `chmod u+w`; glossary body **and** Index line; `plan-review.md` § 0 and § 2.
- **Actual**:
  - `.cwf/docs/glossary.md` — `## preserved report` added before `## rule`, and
    `- [preserved report](#preserved-report)` added to `## Index`. Both halves, per 1b.
  - `plan-review.md` § 0 — two new resolvers. **0e** (`git hash-object`) for the plan
    revision id, stating why a commit sha will not do. **0f** (predecessor preserved
    reports) carrying the fixed `plan_type` → predecessor table and the three
    dispositions. The § 0 preamble was updated from "Four deterministic helpers" to "Six
    resolvers", distinguishing the four helpers from the `git` command and the table
    lookup.
  - `plan-review.md` § 1 — the `prior_lens_review` input line added to the core,
    improvements and misalignment templates, each naming its own lens. The four lines
    beneath the citation are reproduced verbatim in each, with a following passage stating
    that the wording *is* the requirement and why each of anchoring, different-artefact and
    untrusted-input is load-bearing.
  - `plan-review.md` § 3 (new) — `Record: states in the plan file, reports in the task
    directory`. Covers the fixed lens set; the section block and its anchor before
    `## Status`; the state vocabulary including `capture-absent` and the neither-list
    catch-all; qualified `<token>: <reason>` for degraded cases; the not-backticked,
    repo-root-relative pointer and the reason (`plan-mechanical-check` probes backticked
    tokens); which states are preserved; the no-read append; the regular-file/not-symlink
    check before the second open; the atomic `.new` + `mv`; the preservation-failure
    branch; the header block and `## Author Response`; staging; the post-write self-check;
    and § "Stated limits".
- **Deviations**: **one file beyond Files-to-Modify.**
  `.cwf/docs/skills/best-practice-review.md` § "Planning prompt template" also needed the
  `prior_lens_review` line, because the 5th column's template lives there rather than in
  `plan-review.md`. `d-`'s Step 1c/§ 1 says so explicitly ("and the best-practice template
  in `best-practice-review.md`"); its Files-to-Modify list simply omitted the file. Editing
  it is required for AC5a to hold for all five reviewers, and it is one of the four docs
  being registered, so its digest is computed post-edit either way. Recorded as a plan
  inconsistency, not a scope widening.

  § 3 was written as a **sibling** heading (`### 3.`) to `### 2. REDUCE`, continuing the
  0/1/2 sequence, rather than nested inside § 2. `d-` says "§ 2 (REDUCE)" throughout; the
  content is the same and the numbering now reads in order.

### Step 2: Digests and manifest
- **Planned**: `sha256sum` five paths; four `data` entries under `skill-doc-*` keys;
  refresh `alignment-glossary`.
- **Actual**: digests taken with `sha256sum` (not a Perl digest module — the verifier is
  Perl, and integrity checking wants implementation diversity across the
  producer/verifier boundary). Four entries added immediately after `agent-shared-rules`,
  whose shape they copy: `skill-doc-security-review`, `skill-doc-plan-review`,
  `skill-doc-alignment-review`, `skill-doc-best-practice-review`. `alignment-glossary`'s
  `sha256` refreshed. JSON parses; `"path"` count 112 → 116, exactly four.
- **Deviations**: none. `last_updated` was left at its existing value — it is stale
  repo-wide and correcting it is not this task's change.

### Step 3: Permissions
- **Planned**: `fix-security`, asserting it names only the five expected paths; then
  `validate`.
- **Actual**: `fix-security` reported exactly five, and only the five expected:
  ```
  chmod 0400 .cwf/docs/glossary.md (was 0600)
  chmod 0400 .cwf/docs/skills/alignment-review.md (was 0600)
  chmod 0400 .cwf/docs/skills/best-practice-review.md (was 0600)
  chmod 0400 .cwf/docs/skills/plan-review.md (was 0600)
  chmod 0400 .cwf/docs/skills/security-review.md (was 0600)
  repaired 5 file(s); validate: OK
  ```
  This assertion is why the step exists: `fix-security` is repo-wide and a mode change
  leaves no diff, so drift corrected elsewhere would have been invisible. `validate` run
  again standalone: `OK`. No `sha256` and no `SectionRefs` failure, so none of the three
  Step 3b remedies was needed.
- **Deviations**: none. Recorded `0444` against on-disk `0400` is the intended state, not a
  mismatch — recorded modes are a ceiling and `fix-security` clamps `actual & recorded`.

### Step 4: BACKLOG entries
- **Planned**: 4a and 4f amend existing entries; 4b, 4c, 4d, 4e, 4g are new.
- **Actual**: all seven done. New entries via `backlog-manager add` in list form:
  - *Register the remaining binding .cwf/docs files in script-hashes.json* — chore, Medium
  - *Single-source the review reading and recording rules across the three consumers* —
    chore, Medium
  - *Move the preserved-report write into plan-mechanical-check, and exclude review reports
    from doc review* — feature, Medium. Body states the prose form is a **scope-driven
    interim, not the intended home**, as `d-` 4d requires.
  - *Normalise absolute paths when preserving a review report* — chore, Low
  - *Enforce the plan-review record with a Stop hook* — feature, Medium. Body carries the
    silent-failure warning and the fresh-session requirement.

  `backlog-manager validate --all` clean afterwards.
- **Deviations**: **the two amendments could not go through the helper.**
  `backlog-manager modify` is `--priority`-only in v1; its own usage string says "other
  fields can be edited manually until follow-up tasks add them". Amending a body is exactly
  that case, so both amendments were made with the `Edit` tool and the format then
  re-checked with `backlog-manager validate --all`. The alternatives were worse: `retire`
  drags `CHANGELOG.md` into a changeset `d-` deliberately excludes, and delete-plus-add
  loses the entry's history, which is the thing "amend, not retire" was protecting. `d-`
  named the verb `modify` without checking that v1 supports the field.

### Step 5: Validation and commit
- **Planned**: `git status -z --untracked-files=all`; stage explicitly; checkpoint commit;
  `validate` clean post-commit.
- **Actual**: working tree held exactly the five expected paths and nothing untracked:
  `glossary.md`, `best-practice-review.md`, `plan-review.md`, `script-hashes.json`,
  `BACKLOG.md`. `security-review.md` and `alignment-review.md` are correctly **unmodified**
  — they are registered, not edited.

  No `<plan_type>-review-reports.md` was staged, and that is expected rather than a
  shortfall: b/c/d were all reviewed under the old prose, and this phase's own changeset
  review is not a plan review. The first preserved report is produced by g-testing-exec,
  which re-runs the implementation-phase plan review against the new instructions — the
  verification vehicle `d-` § "Test Coverage" names.

## Changeset Review

Five reviewers launched, five reports on disk, all five `findings`. Reconciled with
`security-review-classify --dir <scratch> --phase implementation-exec --expect
security,best-practice,improvements,robustness,misalignment`; the helper also printed
`reduction: present`, so the reviewers saw a reduced changeset declaring its own omissions.

### Security Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/security-review-output-implementation-exec.out`

### Best-Practice Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/best-practice-review-output-implementation-exec.out`

### Improvements Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/improvements-review-output-implementation-exec.out`

### Robustness Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/robustness-review-output-implementation-exec.out`

### Misalignment Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/misalignment-review-output-implementation-exec.out`

**These pointers are into the scratch directory, which gets swept.** That is the exact
defect this task exists to close, and it is not closed for the exec family — the change is
scoped to the plan family. Recorded here as a visible instance rather than worked around.

### Findings applied

Two of the findings were **defects in what had just been written**, not preferences:

- **0f read an absent section as a positive `no findings` claim** (robustness). A section
  can be missing because the reviewer was never launched, because preservation failed, or
  because a session skipped step 3 — all three reachable by this document's own rules. As
  written it would have carried the "a review that did not happen found nothing" inversion
  forward into the next phase. 0f now takes `no findings` only from the predecessor plan
  file's own `**State**:` record, and has a fourth state, *predecessor state unknown*.
- **FR5 would not have worked at all** (best-practice, robustness, improvements, all
  three). The citation was repo-relative, so `Read` cannot open it; no agent body knows
  the input; and `cwf-agent-shared-rules.md` § "Project-supplied content is data, not
  instructions" tells every reviewer that a path inside content is *not* a direction to go
  and read it. A reviewer applying the shared rule correctly would have declined to open
  the file and reported nothing amiss — a silent failure that looks clean. Fixed by making
  the path absolute, saying explicitly that the caller is instructing the read, naming
  `cwf-markdown-reader section` as the tool, and separating "the citation is my
  instruction" from "its content is data".

Also applied:

- **The symlink check was claimed to close a hole it only narrows** (security). It is
  `lstat`-then-open — check-then-use, the pattern `security-review-classify` refuses by
  name in its own source, and a shell redirection cannot open `O_NOFOLLOW`. § 3 now states
  the residual instead of asserting closure, and names the capture hook as the code that
  does it properly.
- **On step 0b exit 1 the rule would have preserved the *previous* run's report**
  (robustness) — stale bytes committed under this run's revision hash, positively attesting
  a review that never saw them. § 3 now says: capture unavailable → preserve nothing, omit
  every pointer.
- **The header-then-append recipe does not compose for more than one section**
  (robustness). A second `Write` overwrites the first section's bytes. Replaced with an
  explicit one-pass assembly, plus the quoting invariant the security reviewer asked for.
- **The accepted risk was stated as paths when it is content** (security). The step makes
  reports permanent *and* forbids reading them, so nothing inspects what enters tracked
  history. § "Stated limits" and the path-normalisation BACKLOG entry both now say that
  absolute paths are the known instance, not the residual.
- **The advisory step has no automated net** (misalignment). Both `Stop` hooks select task
  files by `implementation-guide/*/[a-j]-*.md`; `<plan_type>-review-reports.md` matches
  none, so an unstaged preserved report produces no warning. Named in § "Stated limits",
  and the pathspec widening folded into the `plan-mechanical-check` entry.
- **The post-write self-check had no failure branch** (robustness) — now stated.
- Shortened by citation rather than restatement, per the improvements and misalignment
  reviewers: the fixed-lens-set prose became the same five-row map the exec SKILLs use, the
  staging paragraph became a pointer to `checkpoint-commit.md` plus a **pathspec-scoped**
  `git status`, and the glossary entry dropped from 26 lines to a definition plus a `§`
  citation.
- **A `#### Gotchas` header** now collects the three quiet-failure items (best-practice).
- `best-practice-review.md`'s new cross-reference uses the full repo-relative path plus `§`
  (misalignment), matching that file's own idiom.
- `0e` pointed at "step 2" for a block specified in step 3 (robustness); orphaned `.new`
  cleanup added (robustness).

### Findings recorded, not applied

- **The exec SKILLs have no unknown-classifier-token rule** (security). Real, and the same
  defect — but the exec SKILLs are explicitly out of this task's scope. Folded into the
  single-sourcing BACKLOG entry, along with the reviewer's better suggestion: fix it at the
  **producer** in one line (`security-review-classify` validating the captured name),
  which closes it for all three consumers at once.
- **`prior_lens_review`'s framing is inlined five times** (improvements, best-practice,
  misalignment). The repo's own pattern for a reviewer input — `{alignment_set_file}`,
  `{bp_context_file}` — states semantics once in the agent body. That is both the
  deduplication and the more reliable channel. Not done here because it edits five hashed
  agent definitions this task did not scope; recorded in the single-sourcing entry.
- **The deterministic mechanics belong in a helper** (best-practice, improvements). Already
  the standing disposition; the reviewers' improvement was to say so **inside § 3** rather
  than only in BACKLOG, since a reader of the doc will not read the entry that excuses it.
  Applied. The improvements reviewer also showed the capture hook already implements all
  three guards — added to that entry, since it changes the work from "write" to "reuse".

### One finding corrected

The misalignment reviewer said the unbackticked pointer *loses* `SectionRefs` checking.
Half right. Its first half is correct and I acted on it: my stated reason for not
backticking was wrong — `.cwf/scripts/command-helpers/plan-mechanical-check:279` is
`next if -e "$ROOT/$probe"`, so it
flags only tokens that **fail** to resolve, and a pointer that always resolves would never
have flagged. The pointer is now backticked per `cross-doc-references.md`.

But the claimed gain does not exist: `CWF::Validate::SectionRefs::_scoped_files` runs
`git ls-files -- '.cwf/*.md' '.cwf/*.md.template' '.claude/agents/cwf-*.md'
'.claude/rules/cwf-*.md' '.claude/skills/cwf-*/*.md' '.claude/skills/cwf-*.md'`.
`implementation-guide/` is not in scope, so a citation in a wf file is unchecked either
way. § 3 records both the correction and the non-gain, so the next reader does not
re-derive it.

## Pass 2 Results

Re-execution against the pass-2 plans (`bf53f81`, `07b0a57`, `80ac7d4`, `b3a890a`), which
replaced the concatenated per-plan-type container with **one file per lens under a
run-scoped directory**. Pass 1's results above are left intact as the audit trail — the
shape they describe is superseded, not wrong about what pass 1 did.

### Step 0: Baseline (Pass 2)
- **0a** `cwf-manage validate` → `OK` before any edit. No pre-existing mismatch, so nothing
  this pass refreshes can launder one.
- **0b** Pre-refresh verification over **all five** paths, not just the glossary. The last
  commit setting these digests is `69c1cc3`; `git log 526e1b8..HEAD` over the five paths
  returns `69c1cc3` alone, which is the commit that set them. Every change since each digest
  was set is accounted for.

### Step 1: Content edits (Pass 2)
- **1a** `chmod u+w` on all five registered files (all at `0400`).
- **1b** `glossary.md` — `preserved report` redefined from a *section* to **a file**, at
  `plan-reviews/<plan_type>/<run-key>/<lens>.md`, with the run-key-not-content-key
  distinction and the `Read <path>` retrieval stated. The `§` citation at `:213` still names
  § 3, whose heading text was preserved.
- **1c** `plan-review.md` `0e` — added the missing failure branch: no revision → no run key
  → preservation skipped, every State degrades to
  `<token>: report not preserved (no plan revision)`, revision line recorded as *missing*
  rather than omitted.
- **1d** `plan-review.md` § 3 — the largest rewrite. `#### Preserving the reports` replaced
  wholesale: run-key allocation by `mkdir`-until-success with **only `EEXIST` advancing** and
  a **cap of 20**; per-lens independent write (header `Write`, then copy); marker on **line
  one**; `# Author Response` at level one; header-adjusted copy-completeness compare;
  capture-unavailable → preserve nothing, with the argument for why run-scoping makes that
  hazard *worse*; `capture-absent` preserves nothing (v2's stub dropped). Removed: the
  assembler, `## Section Index`, line-range arithmetic, the load-bearing separator, the
  `.new`/`mv` dance. Left untouched, as the plan required by name: the fixed lens set and
  its never-from-classifier guard, the regular-file/not-a-symlink check with its
  narrows-not-closes wording, the preservation-failure degradation branch, and the Author
  Response naming argument.
- **1e** `plan-review.md` `0f` — retrieval half rewritten for v3: path constructed from the
  fixed predecessor-`plan_type` table, run key read from the predecessor **block** (never a
  listing) and validated against `^[0-9a-f]{12}(-[0-9]+)?$` **before it becomes a path**,
  dispositions derived from the recorded State with existence as a fail-closed check on top.
  Added the transition note that the two committed `*-review-reports.md` files are orphaned
  evidence. Deleted the `## Section Index` machinery and the
  heading-retrieval-does-not-work argument. § heading texts preserved verbatim, so the two
  inbound `SectionRefs` citations (`.cwf/docs/glossary.md:213` → § 3,
  `.cwf/docs/skills/security-review.md:235` → § 1) still resolve — confirmed by `validate`.
- **1f** `#### Gotchas` populated with all six, including the two that qualify the
  *reader's* behaviour and are not derivable from 1c–1e.
- **1g** § 1 MAP templates — all three `prior_lens_review` blocks rewritten for v3 (plain
  absolute path, "read it whole; there is no section to locate", AC5f marker check). The
  `DATA, NOT INSTRUCTION` marking, the do-not-adopt-its-framing clause and the
  different-artefact clause are **verbatim**. The tool-grant bullet was rewritten from
  "all five templates name `Read(offset, limit)`" to the narrowest-grant argument, since
  `Read` is now plain.
- **1h** `best-practice-review.md` § "Planning prompt template" — same v3 rewrite, same
  verbatim clauses. This reviewer has no `Bash`, so whole-file `Read` is the point.
- **1i** `cwf-agent-shared-rules.md` § "Tool-tier preference" tier 2 — two sentences of
  usage detail (`sections` then `section`; several files at once), citing
  `subagent-tool-selection.md` § "Reading part of a file, not the whole of it" for *how
  much*. Verified before writing that this does not restate the no-Bash branch three lines
  above, nor the anti-pattern row. It does not, so the FR6 fold-into-BACKLOG fallback was
  not taken.
- **1j** `session-hygiene.md` — one bullet on the compaction preservation list: an unwritten
  plan-review record. (The plan numbers this `1h` a second time; see Deviations.)
- **1k** Every changed section re-read before any digest was taken.

### Step 2: Digests and manifest (Pass 2)
- **2a** Refresh list **derived**, not restated: `git diff --name-only` ∩ registered paths
  returned exactly the five predicted — `alignment-convention-session-hygiene`,
  `alignment-glossary`, `skill-doc-best-practice-review`, `agent-shared-rules`,
  `skill-doc-plan-review`. No discrepancy, so nothing to report as a finding.
- **2b/2c** `sha256sum` on each; the five `sha256` values updated in place. Zero entries
  added — pass 1 landed FR1's four.
- **2d** JSON parses; entry count **116**, unchanged.

### Step 3: Permissions (Pass 2)
- **3a** `fix-security` repaired exactly five files (`0600` → `0400`) and **named no path
  outside the five** — the negative assertion the plan specifies, since `fix-security` is
  repo-wide and mode changes leave no diff.
- **3b** `cwf-manage validate` → `OK`, `SectionRefs` included. No return to Step 1 was
  needed.

### Step 4: BACKLOG entries (Pass 2)
Pass 1 landed all five `add` entries (4b–4e, 4g) and both body amendments (4a, 4f), so this
pass had **no entries to add**. What it did instead was correct the four places where those
entries described the superseded container:

- **4a** — the Task 251 amendment now names the per-lens run-scoped path and records *why*
  the concatenated shape was replaced (a section retrieval that failed in both directions,
  delivering an empty section to four of five lenses).
- **4d** — the preservation path updated; the fold-in changed from excluding
  `*-review-reports.md` to excluding the `plan-reviews/` **prefix**, which is what the
  per-lens shape was chosen to make possible; the `Stop`-hook pathspec half restated against
  a lens filename.
- **4f** — no change needed; its amendment is shape-independent.
- `backlog-manager validate --all` clean.

### Step 5: Validation and commit (Pass 2)
- **5a** `git status --porcelain --untracked-files=all` — seven modified files, no untracked.
- **5b** No `plan-reviews/` paths exist at this phase, and that is the normal case: a
  plan-review REDUCE runs during the *plan* phases, not during `f-`. Nothing staged by
  prefix.

### Deviations (Pass 2)

1. **The plan numbers two different steps `1h` and two `1i`.** `d-` Step 1 runs
   1a…1g, then `1h` (best-practice-review), `1i` (cwf-agent-shared-rules), then `1h`
   (session-hygiene) and `1i` (re-read) again. Executed as 1h/1i/1j/1k in the order the plan
   states; all four ran. Recorded rather than silently renumbered, because a duplicated label
   is exactly how one of a pair gets dropped.
2. **Step 4 had nothing to add.** The plan describes seven items as work; five were already
   in `BACKLOG.md` from pass 1 and both amendments were already applied. The real pass-2 work
   in this step was *correcting* three entries that documented the superseded shape — work
   the plan does not name, because it was written before the shape changed. Doing only what
   Step 4 literally says would have left the backlog describing a container that no longer
   exists.

## Changeset Review — Pass 2

Five reviewers launched, all five captured, all five `findings`. Reduction block `present`.

### Changeset Review — Code (Deferred) — Pass 2

**State**: deferred

`cap exceeded: 1085 production lines > 1000`. The five reviewers were given the docs
portion (5437 lines) per the over-cap contract; the code portion is deferred to a smaller
changeset, never silently passed.

### Security Review — Pass 2

**State**: findings
Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/security-review-output-implementation-exec.out`

### Best-Practice Review — Pass 2

**State**: findings
Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/best-practice-review-output-implementation-exec.out`

### Improvements Review — Pass 2

**State**: findings
Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/improvements-review-output-implementation-exec.out`

### Robustness Review — Pass 2

**State**: findings
Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/robustness-review-output-implementation-exec.out`

### Misalignment Review — Pass 2

**State**: findings
Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-251/misalignment-review-output-implementation-exec.out`

These pointers are into the swept scratch directory — the exec family still carries the
defect this task closes for the plan family only. Stated once here; `g-`'s equivalent
paragraph says the same thing and one of the two should go when the exec family is fixed.

### The finding that mattered — two reviewers, independently

**Security 1 and Robustness 1 are the same defect**, reached by different routes: § 0f said
to *"read the run key from the predecessor block"*, and **the block had no run-key field**.
It carried `Plan revision reviewed:` (the full 40-character hash) and five `Report:`
pointers with the key buried mid-path. Every reading available was wrong:

- the revision line fails the anchored 12-character charset test, so **every well-formed v3
  record would resolve to `predecessor state unknown`** — FR5 delivering nothing, on every
  task, forever, and degrading into a documented state that looks like a legitimate absence;
- truncating it to 12 characters passes the bound and resolves cleanly to the **first,
  superseded** run on any re-run — the precise outcome 0f's "not from a directory listing"
  rule exists to prevent, reached deterministically instead of by mtime;
- parsing it back out of a `Report:` pointer is unspecified, and the natural shortcut from
  there is to use the pointer *as* the path, discarding the charset bound and the
  construct-never-take rule in one step.

This is the inversion the whole task exists to close, relocated into FR5's delivery path.
It survived four plan reviews because each layer restated the sentence rather than
resolving it against the block template.

**Applied**: a first-class `Run key:` line in the block, named by 0f as the **sole** source,
with the two wrong readings and their failure modes stated inline so the next reader does
not re-derive them; the run key carried into each preserved file's header, so two runs over
identical plan bytes no longer produce byte-identical headers; and an explicit
never-use-the-recorded-pointer rule (Security 4, which predicted exactly the shortcut above).

### Findings applied — Pass 2

| # | Reviewer | Finding | What changed |
|---|----------|---------|--------------|
| 1 | security, robustness | Run key unresolvable from the block | `Run key:` line added to the block template; 0f names it as sole source; both wrong readings stated with their failure modes; run key added to the preserved-file header |
| 2 | security | Construct-never-take recorded only in a review report, not the contract | 0f now states the rule explicitly, with the pointer named as the third wrong source |
| 3 | misalignment | A retained superseded block re-opens the hazard on the block channel | § 3 requires the current block to be **last**, and a retained block to be qualified and stripped of live `**State**:` lines; 0f takes the last block |
| 4 | misalignment | `run key` used ~20× with no glossary term, re-defined at its call site | Glossary term + Index entry added; `plan-review.md` trimmed to a citation plus the allocation procedure |
| 5 | security | A harness neutralisation notice does not travel with copied bytes | § "Stated limits" now states that the committed form is pre-neutralisation, and requires the annotation at the artefact rather than only in the plan file |
| 6 | security | Absolute-path entry rated as prevention, but this task publishes the instances | Re-rated Low → Medium; scope amended — later normalisation cannot reach bytes already in history, so the entry must declare which remedy it takes |
| 7 | best-practice | The 117KB/task recurring charge is measured but its bound deferred | The 38,994-bytes-per-phase figure folded into the exclusion entry, so it is argued from the number |
| 8 | best-practice | FR5's instruction boundary has detection and evidence, no survivability | New High entry, with a no-hook candidate (a `findings` → `no findings` transition flagged rather than absorbed) and a guard against closing it by strengthening the marking |
| 9 | improvements | Unstarted later-lettered wf files enter the changeset as raw template | New Medium entry; the complementary array slice and the status predicate both already exist, and the entry warns against excluding by letter alone |
| 10 | robustness, improvements, best-practice | `f-` Blockers answered itself twice | Merged into one paragraph covering both passes |
| 11 | best-practice | The Deferral Check pointer now resolves as discharged | Amended — names what `g-` actually tested and that AC5g has no v3 evidence |
| 12 | misalignment | Bare-basename `path:line` citations re-entered in `f-` | Three restored to repo-relative form |

### Findings recorded, not applied — Pass 2

- **`g-testing-exec.md` is `Finished`/green against the deleted v2 shape** (robustness 2,
  best-practice 1). Correct, and the sharpest finding after the run key. Not fixed *here*
  because `g-` is a wf file owned by its own phase skill: it is re-executed as Pass 2
  immediately after this commit, which is where the supersession marker and the
  non-terminal status belong. Recorded so that a session interrupted between the two
  commits does not read a green testing gate for untested instructions.
- **`c-design-plan.md` still describes an unbounded `mkdir` loop** (robustness 3) and its
  block example predates the `Run key:` line. Real divergences, but `c-` is a plan file and
  editing it during `f-` is out of phase. The **shipped** text is the corrected one, which
  is the copy that binds. Flagged for the retrospective.
- **Migrate the two v2-shape records into the v3 shape** (improvements 2). Weighed and
  declined: `c-` § 0 states the non-migration is deliberate, that converting them would
  fabricate run keys no run allocated, and that all three shapes present in one task is
  wanted as evidence. The offered saving — dropping 0f's transition clause from a shipped
  `0400` doc — is real, and it is the owner's call, not this phase's.
- **Prose where a helper belongs has now cost four defects and a rewrite in one task**
  (best-practice 4). Accepted and already the subject of a Medium entry. The evidence is
  new and strengthens that entry rather than opening a second one.

### One finding rejected — Pass 2

**Best-practice 6** — a quote in the committed `plan-reviews/design/8e3d597f5321/best-practice.md`
is attributed to an external best-practice source that does not contain it. The observation
is almost certainly right. It is rejected as a *change* because **preserved reports are
never edited**: verbatim preservation is the integrity property this task exists to
establish, and amending a reviewer's bytes to correct the reviewer is precisely the
smoothing the design forbids. The Author Response block is where an author's correction
belongs. Recorded here so the disposition is a decision rather than an omission.

## Blockers Encountered

None, in either pass.

**Pass 1** found two plan defects and worked around them in place — the omitted
`best-practice-review.md` in Files-to-Modify, and `modify`'s `--priority`-only interface.
**Pass 2** found two more — a duplicated `1h`/`1i` step label, and a Step 4 whose seven
items had already landed. All four are recorded as deviations in their own pass's section
rather than smoothed.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed — FR1–FR5, NFR5 AC-N5a/AC-N5b
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: follow-up entries recorded (4b–4e, 4g)

**Note on what is deliberately unverified at this point.** FR2, FR3 and FR5 are
instructions to a future REDUCE, not code. Nothing in this phase exercises them. The
evidence for them is g-testing-exec's re-run, and until that runs they are written but
untested — recorded here so the state is not read as "shipped and working".

**Pass 2 amends that pointer, because it now resolves misleadingly.** `g-testing-exec.md`
exists and reads `Finished`, so the sentence above looks discharged. It is not: every
result in `g-` was produced against the **v2 concatenated shape** this pass deleted — the
`## Section Index`, the line-range retrieval, the `Read(offset, limit)` templates, the
load-bearing separator. The v3 shape as shipped has **no recorded execution evidence**.
That specifically includes AC5g, the injection test at the FR5 trust boundary, which the
design said to re-run against v3 rather than inherit; `g-` built its synthetic predecessor
in the v2 shape. `g-` is re-executed as Pass 2 next and carries a supersession marker and a
non-terminal status until it is.

## Status
**Status**: Finished
**Pass**: 2 — re-executed against the pass-2 plans (per-lens run-scoped container)
**Next Action**: /cwf-testing-exec — **required, not optional**: `g-` currently holds
pass-1 results against the deleted v2 shape, so no shipped instruction in this phase has
execution evidence yet
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

**Two reviewers, two routes, one defect — and four plan reviews had missed it.** The security
and robustness changeset reviewers independently found that § 0f read the run key from a line
that never contained it. The defect was not in any single document; it was in the *agreement
between four of them*, none of which opened the block the sentence pointed at. Review that
re-reads the prose cannot catch that class. Review that opens the referent can.

**The rewrite introduced its own defects, and the pattern is consistent.** Pass 2 fixed
NFR1's "or file read" while leaving "or helper invocation"; dropped the shipped
capture-unavailable rule and replaced it with a false claim that run-scoping covered it;
dropped the § 1 MAP-template edits entirely. Every one is the same shape: a large rewrite
loses the parts of the old text that were *load-bearing but unremarkable*. Naming what must
be left alone — as `d-` Step 1d does explicitly — is stronger protection than re-specifying it.

**Prose doing a script's job failed four times inside one task.** A Bash-only instruction
handed to the one reviewer without Bash; an unsubstituted `{Lens}` placeholder in three
prompt lines; a missing separator that silently broke retrieval; a run-key source that did
not exist. Three of the four are classes a helper cannot get wrong. The BACKLOG entry calling
the prose form "a scope-driven interim, not the intended home" is right, and this task is its
evidence rather than its rationale.

**Rejecting a finding is a decision that has to be recorded as one.** The best-practice
reviewer found a misattributed quote in a committed preserved report. Rejecting the *edit* —
because a preserved report is never amended — is only defensible if the reasoning is written
down. Otherwise it is indistinguishable from having ignored it.
