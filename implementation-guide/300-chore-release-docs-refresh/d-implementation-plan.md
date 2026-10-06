# Release docs refresh - Implementation Plan
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Template Version**: 2.1
- **Review Anchor**: e89a8ca5bcd205dbaf79071093007f1518f9caf2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Carry out FR1–FR3 of `b-requirements-plan.md`, and FR4 (folded in by owner decision on
2026-10-05, after f-/g- Pass 1), as decided below. Docs and BACKLOG/CHANGELOG data, plus
for FR4 one test (`t/task-type-inference-rubric.t`) and four recorded files:
- `.cwf/docs/glossary.md`, `.cwf/docs/abstractions/central-template-pool.md` and
  `.cwf/install-manifest.json` in `script-hashes.json`;
- `.claude/rules/cwf-workflow-files.md` in `install-manifest.json`.

No FR1–FR3 target is recorded. `.claude/skills/` is sandbox write-denied, so T8 is
owner-applied.

## Workflow
Verify each claim against its source → edit → per-item check → commit message explains "why"

## Files to Modify
### Primary Changes
- `README.md`: FR1(a)–(c)
- `BACKLOG.md` and `CHANGELOG.md`: **only through `backlog-manager`** (FR2)
- `COMMANDS.md`, `DESIGN.md`, `CWF-PROJECT-SPEC.md`, `CLAUDE.md`, `INSTALL.md`,
  `docs/conventions/design-alignment.md`, `docs/dead-code-audit-perl.md`: FR3(a)–(g)

- FR4: `.cwf/docs/glossary.md`, `.cwf/docs/skills/task-type-inference.md`,
  `t/task-type-inference-rubric.t`, `.cwf/docs/workflow/workflow-overview.md`,
  `.cwf/docs/workflow/decomposition-guide.md`,
  `.cwf/docs/abstractions/central-template-pool.md`, `.claude/rules/cwf-workflow-files.md`,
  `.cwf/rules-inject.txt`; BACKLOG via `backlog-manager`

### Supporting Changes
- `.cwf/security/script-hashes.json`: the `sha256` of `glossary.md` and
  `central-template-pool.md`, refreshed in the same commit as their edits
  (`.cwf/docs/conventions/hash-updates.md` "How").
- `.cwf/install-manifest.json`: its `cwf-rules-bundle` records
  `files.cwf-workflow-files.md`'s sha256, which `t/installmanifest-integrity.t` (INV-1)
  checks against the file on disk. T6 refreshes it, and therefore also refreshes
  `install-manifest`'s own sha256 in `script-hashes.json`. No other FR4 target is in
  either manifest (both were checked).
- All three hashed files (`glossary.md`, `central-template-pool.md` and
  `install-manifest.json`) are recorded and on disk at `0400`. They take `u+w` to edit
  and go back to `0400` afterwards (`chmod 0400`, or `cwf-manage fix-security`) before
  the commit.
- T9 reuses the Pass 1 scratch tools `bm` and `readd` (see f- Step 1).
- One one-off script in the task scratch leaf, never committed: `entry-extract`, built on
  `CWF::Backlog`, under `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-300/`.
- Body substitutions use the Edit tool on the extracted `body.txt`. Edit already refuses
  an `old_string` that is absent or not unique.

## Decisions (resolving b-'s deferred choices)

### FR1 — README
- **(a) Phase chains (NFR3).** Replace the five per-type chains with:
  - one generic chain in the real order (a plan → b requirements → c design → d
    implementation plan → e testing plan → f implementation exec → g testing exec →
    h rollout → i maintenance → j retrospective);
  - a compact per-type "skips" line, built from `.cwf/templates/<type>/` at baseline:

    | Type | Skips |
    |---|---|
    | feature | nothing |
    | bugfix | h, i |
    | discovery | h, i |
    | hotfix | c, i |
    | chore | c, h, i |

  - a sentence naming the symlinks as authoritative.

  The README is the adopter's entry point, so the at-a-glance view stays. Only the drifting
  copy goes.
- **(b) `cwf-manage` list.** Remove the README list and point at
  `[Installation Management](COMMANDS.md#installation-management-cwf-manage)`, the curated
  reference. Use a markdown link, not the retired `§` form (`docs/conventions/cross-doc-references.md`). COMMANDS.md's table is re-synced against
  `cwf-manage help` (FR3(a)).
- **(c) `autoload.yaml`.** Remove all three mentions: tree :188 and config :203–204.
  - Evidence that it is vestigial: `.cwf/autoload.yaml` maps `utils/*.md` files under a
    `.cwf/utils/` that does not exist, plus a `cwf-substep` skill that does not exist. No
    code under `.cwf/` reads it.
  - Two places still cite it: `.claude/skills/cwf-config/SKILL.md`, which `cat`s it, and
    `.cwf/docs/skills/best-practice-review.md:183`, which names `~/.cwf/autoload.yaml` as a
    config layer. The latter is a shipped doc that may be hashed. (n)'s body lists both.
  - The Configuration section then names `implementation-guide/cwf-project.json` (spec in
    `CWF-PROJECT-SPEC.md`) as the configuration.
  - The vestigial file and the skill text are **not** changed here. A new BACKLOG entry
    records them: **FR2(n)**.

### FR2 — BACKLOG outcomes
Entries are selected by exact title (`--exact-title-file`), not by `--id`.
`retrospective-extras.md` step 8.2 prefers `--id`, but here `entry-extract` already
guarantees exactly one match by title, and the title is what f- records. **Every retire is `retire --task=300`** (owner
decision): the cleanup happens in this task, so this task's CHANGELOG entry records it.
- A closed task's CHANGELOG entry is never appended to.
- The `--note-file` names the task that delivered or obviated the entry.

| Item | Exact title (baseline) | Outcome |
|---|---|---|
| (a) | Add validate_temp_path_allowlist for transient-file callers | retire; note: obviated (Task 229 `scratch_dir`/`tmp-paths`; Task 299 `read_free_text_file`) |
| (b) | Make path-allowlists overridable in cwf-project.json | delete + re-add; new body: write list only; narrow-only; absolute/`..` refusals not overridable |
| (c) | Resolve symlinks in validate_path_allowlist | delete + re-add, new title `Resolve symlinks in validate_write_path_allowlist`, new body (write side, two callers, read side closed by Task 299) |
| (d) | Standardize Exit Codes to errno-Style Values | delete + re-add, 2 substitutions (helper names → `context-manager.d/*`; current inconsistency examples) |
| (e) | Prune vestigial blocks from the live implementation-guide/cwf-project.json | delete + re-add, 1 substitution (`templates` block gone since Task 260; `%WORKFLOW_FILES` gone since Task 261) |
| (f) | Versioned command-helpers duplicate their Core module: template-copier, status-aggregator and context-inheritance all carry three implementations | delete + re-add, new title `Versioned status-aggregator carries its logic twice`; template-copier resolved (Task 282), context-inheritance resolved (Task 275); the dead Core copy is cross-referenced to (l), not restated |
| (g) | CWF::Common has run_quiet but no run_capture, so five git-capture helpers exist with four contracts | retire; note: delivered by Task 272 (`capture_git`) |
| (h) | Five task-tree enumerators still hand-roll opendir/readdir instead of the shared CWF::TaskPath functions | retire; note: delivered by Task 289 (`walk_task_tree`; `TaskLayout::compare`'s `opendir` lists one task dir, not the tree) |
| (i) | resolve_num now dies on an unreadable ancestor directory; audit the helper top levels that call it | delete + re-add, 1 substitution (typed `CWF::TaskPath::Unreadable`; untrapped callers listed) |
| (j) | Expand backlog-manager modify beyond --priority | delete + re-add; list-form credit → `--<key>-file`; Task 243 line refs → 7270/7362; names the `modify --help` "edited manually" contradiction |
| (k) | Payload-capture caps conflate sink bounding with measurement fidelity | delete + re-add, 6 substitutions (one surviving hook; sink is the `${TMPDIR:-/tmp}` state dir) |

The verification found more stale entries. These go beyond b-'s (a)–(k) list, but within
the stated goal, and are **flagged to the owner** at plan review:
- **(l)** "Delete the never-used CWF::StatusAggregator::Core and its test" (baseline :10875).
  It is used since Task 289.3 (`view_scope`, `unreadable_text`, `EX_UNREADABLE`), so only
  `aggregate`/`get_workflow_status` are dead. Delete + re-add with the narrowed claim. (l)
  is the one entry that owns deleting those two functions; (f) cross-references it.
- **(m)** "CWF::ContextInheritance::Core has no production caller and is a candidate for
  deletion, not convergence" (baseline :9408). False
  since Task 275. Retire; note: obviated by Task 275.
- **(n)** New entry, via `add`: "`.cwf/autoload.yaml` and `/cwf-config` describe a config
  layer nothing reads". Chore, Low.

The substitution texts for (c)–(f) and (i)–(m) come from the requirements-time
verification. f- records each entry's change once, as the `diff` of the original against
the new body.

**Metadata loss, accepted.**
- (c) carries two extra fields, `### Scope:` (empty) and `### Risk:`, which `add` cannot
  write. Risk moves into the body as prose, and Scope is dropped. This is the one deviation
  from NFR5's field-preservation, and it is recorded in f-.
- (d) has no Status or Identified-in to preserve.

### FR4 — Phase terminology root fix (added 2026-10-05)
**Why:** the glossary defines "phase" only through "step". The `wf` entry defines
"wf step files", the phase-set entry builds on that, and :13 lists "Workflow steps /
phases" as one concept. The injected rules and the rules file repeat "wf step files" on
every turn, so "step set" keeps reappearing.

**Scope (owner-chosen slice of "Settle 'phase' vs 'workflow step' terminology on the
industry norm (glossary, docs, code)"):**
- the glossary root;
- every "step set(s)" in the shipped docs and the rubric test;
- the rules file and the injected rules.

Everything else in that entry stays there, re-prioritised **Very High**, to be done before
release (owner).

| Item | File | Change |
|---|---|---|
| T1 | `glossary.md` (hashed) | Add `## phase`: the lettered a–j unit, the triple (letter, phase file, skill), linking `.cwf/docs/abstractions/wf-phase.md`; "wf step" / "workflow step" are deprecated synonyms. Add `## workflow`: the sequence of phases a task runs, and a procedure within a phase; not a synonym for a phase. Phase set: "lettered wf step files" → "lettered phase files". `wf`: the abbreviation only, with "phase files" as the example and `wf step files` named as the deprecated form. :13 is removed from "Not defined here", because phase is now defined here. Add both terms to the Index. Refresh the sha256. |
| T2 | `task-type-inference.md` | Heading `## Canonical Step Sets` → `## Default Phase Sets` (the glossary's phase set: "the type's default"). Table column "Step letters" → "Phase letters". "step set(s)" → "phase set(s)" at :6 ("canonical step set" → "default phase set"), :119, :122, :125, :171 ("canonical-step-set table" → "default-phase-set table") and :174–175 ("second step list" / "the step set" → "phase"). The inferred `S` is an *inferred phase set*: inferred says where it came from, as recorded does. |
| T3 | `t/task-type-inference-rubric.t` | Heading regexes :63, :64 and :133 follow T2. "step set" in comments :10, :55, :61, :168, subtest name :152 and message :159 → "phase set". Identifiers (`discover_steps`, `@steps`) are code-identifier scope and stay with the entry. |
| T4 | `workflow-overview.md:45–48` | "canonical per-type step sets" → "default per-type phase sets"; link text and anchor → `Default Phase Sets` / `#default-phase-sets`; "the step set is derived" → "the phase set". |
| T5 | `decomposition-guide.md:78`, `central-template-pool.md:20` (hashed) | Link text and anchor as T4; refresh `central-template-pool.md`'s sha256. |
| T6 | `.claude/rules/cwf-workflow-files.md` | Description and :11 "workflow step file(s)" → "phase file(s)". Refresh its sha256 in `install-manifest.json`, then that file's own sha256 in `script-hashes.json`. |
| T7 | `.cwf/rules-inject.txt` | Rule 1: "Use /cwf-{step} skills for wf step files" → "Use the /cwf-<phase> skills for phase files". Rule 2: "after each wf phase" → "after each phase". |
| T8 | `.claude/skills/cwf-new-task/SKILL.md:72–76`, `cwf-new-subtask/SKILL.md:52–56` | **Owner-applied** (the sandbox denies writes to `.claude/skills`): "inferred step set" → "inferred phase set"; "rubric's Canonical Step Sets table" → "rubric's Default Phase Sets table"; "canonical step set `C_T`" → "default phase set `C_T`". f- writes the exact old/new lines. Until they are applied, both skills name a heading that no longer exists, so this must happen inside the task, before j-. |
| T9 | BACKLOG | Delete + re-add the terminology entry under the same title, Priority **Very High**. The body keeps its census, norm and remaining scope, records the Task 300 slice as done, and keeps the phase-*family* term in its glossary scope. Same snapshot, log and read-back rules as Step 2. |

`implementation-guide/` history and CHANGELOG are not rewritten (the entry's scope 5).

## Implementation Steps
### Step 1: Tooling (scratch, uncommitted)
- [ ] Write `entry-extract`, a core-Perl script in the scratch leaf, on
  `use lib '.cwf/lib'; use CWF::Backlog`. Chmod it, then execute it.
  - It uses `parse_backlog_tree` and `find_all_entries_by_title`. The parser is the one
    `add` and `validate` use, so it is fence-aware, recognises metadata only in the leading
    block, and handles `## ` lines inside bodies.
  - Input: an exact title.
  - Output: from the parsed entry, `title.txt`, `task-type.txt`, `priority.txt`,
    `status.txt` and `identified-in.txt` (each if present), plus `body.txt` holding the
    body with its subsections, into a named scratch subdir, mode 0600.
  - Exits non-zero, writing nothing, when the title matches anything other than exactly
    one entry.
  - When the entry has a metadata key `add` cannot carry (the (c) case), it **first writes
    every output**, with the extra keys going to `extra-metadata.txt`, then exits with a
    distinct non-zero code. The original body and the `Risk` text therefore remain
    available for the diff and the prose carry-over.
- [ ] Keep a call log at `task-300/replay/calls.log`.
  - It holds **only calls that took effect**, one per line, in order. A refused call is
    not logged. An undone call is removed from the log when it is undone.
  - Keep a durable copy of every `--<key>-file` input under `task-300/replay/`, because
    `backlog-manager` removes the consumed file on success.
  - The AC4 replay feeds `backlog-manager` **copies** of those files, never the durable
    originals.

### Step 2: BACKLOG (FR2) — one entry at a time
**One rollback rule covers every mutating call** (delete, add, retire, and the (n) add):
- **Before** the call, snapshot `BACKLOG.md` and `CHANGELOG.md` into `task-300/snap/`.
- **On any failure from the call onwards** (a refused call, a read-back mismatch, or a
  non-zero `validate`):
  1. restore both files from `snap/`;
  2. remove that entry's calls from `calls.log`;
  3. redo the entry.
- Never use `git checkout`. Nothing is committed between entries, so a checkout would also
  undo earlier entries and leave earlier retires half-applied. This supersedes b-'s
  `git checkout -- BACKLOG.md` loss guard.

For each re-add:
1. Snapshot `BACKLOG.md` and `CHANGELOG.md` into `task-300/snap/`, then `entry-extract`
   the entry into scratch. Together these are the loss guard.
2. Build the new body: copy the original `body.txt` and apply each substitution with the
   Edit tool. Write the full body for (b) and (c).
3. `diff` the original body against the new one, and record that diff in f-.
4. Copy the inputs into the leaf, then run
   `backlog-manager delete --exact-title-file=… --confirm`.
5. Run `backlog-manager add --title-file … --task-type … --priority … --body-file …
   [--status-file …] [--identified-in-file …]`.
   - If `add` refuses, apply the rollback rule, fix the body, and repeat from 4.
6. Run `entry-extract` on the new entry and `diff` against the intended files (NFR5
   read-back).
7. `backlog-manager validate`.

For each retire: snapshot, then `backlog-manager retire --exact-title-file=… --task=300
--note-file=…`, then `validate`. The first retire creates the Task 300 CHANGELOG entry.
At j-, step 8.1 of `.cwf/docs/skills/retrospective-extras.md` ("Update CHANGELOG.md")
extends that entry instead of creating a second one.

For (n): snapshot, `add`, then `validate`.

### Step 3: README and other docs (FR1, FR3)
- [ ] README: apply FR1(a)–(c) as decided above.
- [ ] COMMANDS.md:
  - re-sync the `cwf-manage` table to `cwf-manage help`: add `check-merges`,
    `validate [--verbose]`, `approve-phase-set <task-path>` and `update-phase-baseline`,
    marking the last two owner-only and terminal-only;
  - fix :113 to `/cwf-new-subtask 1 1.1 "first component"`.
- [ ] DESIGN.md:55–59: replace "the copiers still apply their own, looser, filter… backlog
  work" with the current state.
  - Since Tasks 262/263 `template-copier-v2.1` refuses any entry `phase_entry_name`
    rejects, and keeps no filter of its own.
  - The one looser reader left is the enumerator `template_phase_entries`. Confirm against
    `.cwf/lib/CWF/WorkflowFiles.pm:135–143` before writing.
- [ ] CWF-PROJECT-SPEC.md:
  - add `main_branch` (optional string, default `"main"`, read by
    `CWF::Versioning::main_branch`) under `versioning`;
  - add a `### Retired: trunk` subsection, matching the `source-management` one, naming
    `versioning.main_branch` as its replacement (`CWF::Validate::Config` `@RETIRED_KEYS`).
- [ ] CLAUDE.md:15: `**Test**: \`prove -r t/\``.
- [ ] INSTALL.md:
  - Method 2 Install copies all four trees (`.cwf`, `.claude/skills`, `.claude/rules`,
    `.claude/agents`) and creates all three symlink sets, matching Method 1.
  - It mirrors the installer's raise-then-clamp order (`scripts/install.bash:311–343`):
    - **keep** the `chmod u+rx` raise, because `fix-security` only lowers bits and `cp -r`
      may drop the exec bit;
    - run `.cwf/scripts/cwf-manage fix-security` **after** the symlink loops, because the
      manifest records the `.claude/` links;
    - say that a non-zero exit means stop: remove the `cwf-*` links and do not start Claude
      Code in that repo until it is reinstalled from a checked source.
  - Method 2 Update becomes "run Remove, then Install from the newer source", so the
    four-tree enumeration lives once. Remove covers all four trees and three link sets.
  - Method 1 gets the same `fix-security` line and stop-on-failure sentence after its
    symlink loops and before `git commit`, because `checkout-index` applies git modes that
    exceed the recorded owner-only ceilings.
- [ ] `docs/conventions/design-alignment.md`:
  - :198: `template-copier-v2.1` no longer dispatches (v2.0 deleted, Task 282), so remove
    it from the version-suffix list;
  - :203–204: `task-workflow.d/{create,delete,next-num}`,
    `workflow-manager.d/{control,gate,status}`.
- [ ] `docs/dead-code-audit-perl.md`:8: drop "Worked examples use list-form invocations".
  The examples are plain shell `grep` lines.

### Step 3b: FR4 (Pass 2)
- [ ] Apply T1–T7 in that order. For each recorded file:
  1. run a pre-refresh `git log <last-hash-set-commit>..HEAD -- <path>`;
  2. `sha256sum` it and edit its manifest entry in the same change;
  3. restore `0400` on the three hashed files.
- [ ] Run `prove t/task-type-inference-rubric.t` immediately after T2+T3; they must land
  together. Run `prove t/installmanifest-integrity.t` immediately after T6.
- [ ] T9 through `bm`/`readd` (snapshot, delete, add, read-back, validate). Extend
  `replay/calls.log` so the AC4 replay still reproduces BACKLOG/CHANGELOG from the
  baseline.
- [ ] Write T8's exact old/new lines into f- and ask the owner to apply them. Do not
  start j- until both of these, excluding `implementation-guide/`, CHANGELOG and
  BACKLOG, return nothing:
  - `git grep -n -i -E 'step[- ]sets?|canonical-step'`, which catches the old anchor and
    the hyphenated forms;
  - `git grep -n 'Canonical Step$'`, which catches the heading name wrapped across
    lines in the two skills.

### Step 4: Validation
- [ ] `backlog-manager validate`, `cwf-manage validate`, `prove -r t/`.
- [ ] Per-entry checks (b- FR2) and the AC4 replay; see e-testing-plan.md.

## Code Changes
No production code. Documentation, BACKLOG/CHANGELOG data, manifest hash entries, and
for FR4 the heading regexes, comments and messages in `t/task-type-inference-rubric.t`.
The scratch scripts are tooling and are not committed.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
One signal fires (Independence), so no decomposition. That is unchanged from a- and b-.

## Plan Review — implementation

Plan revision reviewed: `b1a4e8d43c446c0af17279c3f59dddb413439bf8`
Run key: `b1a4e8d43c44-1791230616`

### Security Review

**State**: findings

Summary: the two read-only (0400) hashed docs edited for the terminology fix need write permission added, and the plan never restores 0400 afterwards, so they would exceed their recorded permission ceiling until validate flags it

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/implementation/b1a4e8d43c44-1791230616/security.md`

### Best-Practice Review

**State**: no findings

Summary: docs-only plan; the reworded rule and injected-rule files stay short directives, the CLAUDE.md test command and the scratch/test Perl edits fit the Claude Code and Perl sources; Go and Postgres sources do not apply

### Improvements Review

**State**: findings

Summary: phase-terminology fold-in is the smallest slice that clears its own grep gate and reuses existing scratch tooling; only plan-text drift remains — the goal still says no code changes though a test file is now edited, and two reused scratch tools go unnamed in the tooling list

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/implementation/b1a4e8d43c44-1791230616/improvements.md`

### Robustness Review

**State**: findings

Summary: editing the shipped rules file breaks the install-manifest integrity test, because its recorded hash (and that manifest's own hash) is not in the refresh list; the 'step set' pre-retrospective grep misses hyphenated and anchor forms

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/implementation/b1a4e8d43c44-1791230616/robustness.md`

### Misalignment Review

**State**: findings

Summary: the phase-terminology fix reuses the existing hash-refresh, backlog and glossary machinery correctly, but its before-retrospective "step set" grep misses the old anchor, the hyphenated "canonical-step-set" and the heading broken across lines in the two owner-edited skills

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/implementation/b1a4e8d43c44-1791230616/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed over three passes; one deviation (`shell-hygiene.md`, hash refreshed in its
commit). See f-implementation-exec.md.

## Lessons Learned
Listing every hash-recorded path a step touches up front (`nfr4`) made the deviation
visible the moment it happened.
