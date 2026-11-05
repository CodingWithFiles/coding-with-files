# Release docs refresh - Implementation Execution
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Template Version**: 2.2
- **Review Anchor**: 48a42486dce5bb94baa461017ee5bf1d290acafa
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–4 of `d-implementation-plan.md`, all executed. Scratch leaf:
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-300/`.

## Step Results

### Step 1: Tooling (scratch, uncommitted)
- **Actual**: `entry-extract` (on `CWF::Backlog::parse_backlog_tree` /
  `find_all_entries_by_title`) takes a title file and an output dir. Exit 0 = one match;
  2 = not exactly one match, nothing written; 3 = extra metadata, everything written
  first. It extracted every target with exit 0, except (c), which exited 3 with
  `Scope:` (empty) and `Risk:` in `extra-metadata.txt`.
- `bm` drives `backlog-manager`. `snap`/`restore` implement the rollback rule.
  `call` keeps a durable copy of every `--<key>-file` input under `replay/`, feeds a
  copy to the leaf, and logs the call only on exit 0. `replay` is for TC-7.
- `readd <x>` runs snapshot, delete, add, read-back `cmp` of every field, then validate.
  On any failure it restores and drops that entry's log lines.
- **Deviations**:
  - `--task-type` and `--priority` are enum flags, not `--<key>-file`s. They are passed
    inline and logged inline.
  - Two bugs in the driver were caught before any call ran (a list-context count, and a
    `--task=300` parsed as a file key). Nothing was written; the partial durable copies
    were removed.

### Step 2: BACKLOG (FR2)
- **Actual**: `replay/calls.log` holds 25 calls that took effect, in this order:
  - retire: a, g, h, m;
  - delete + add: b, c, d, e, f, i, j, k, l, o;
  - add: n.

  `backlog-manager validate` passed after every entry. Every re-add read back
  field-for-field equal to its intended files (NFR5).
  - One rollback was exercised: the first (b) `add` was refused (`--task-type-file`). The
    snapshot was restored, (b)'s delete was dropped from the log, and the entry was redone.
- Every retire is under `--task=300` with a `--note-file`:
  - (a): Tasks 229/299;
  - (g): Task 272;
  - (h): Task 289;
  - (m): Task 275.

  The first retire created `## Task 300: release docs refresh` (Status In Progress) at
  the top of CHANGELOG.md. No other CHANGELOG entry changed.
- Body changes: `evidence/backlog-body-diffs.txt` holds the unified diff of each
  original body against the new one, for (b), (c), (d), (e), (f), (i), (j), (k), (l) and (o).
- **Deviations** (for owner review):
  - **(l) retitled** to "Delete the never-used aggregate and get_workflow_status from
    CWF::StatusAggregator::Core". The old title said the whole module was never used,
    which has been false since 289.3. The new body keeps the module and its hash entry,
    and deletes the two functions and their subtests.
  - **(o) added**: "Implement Interface-Based Version Dispatch for status-aggregator"
    quoted (f)'s old title and its stale "all three families" claim. It was re-added with
    that paragraph rewritten to name (f)'s new title and to say status-aggregator is the
    one remaining family.
    - Its `Task-Type` was `refactor`, which `add` rejects, so it is now `chore`. Its
      other metadata is unchanged.
  - **(f)** drops its closing sentence, which pointed at the (o) text that was removed.
  - **(j)** cites `grep -n '^## Task 243:' CHANGELOG.md` instead of line numbers. Retires
    under 300 shift CHANGELOG, so 7270/7362 would have gone stale on the first retire.
  - **(k)** names the removed sibling as "its former SubagentStop sibling", not
    `subagentstop-payload-capture`, so TC-6's stale-identifier grep stays meaningful.
  - **(e)**: the optional `integration.claude-code` sentence was not added.
  - **(c)** metadata loss, as planned: Scope is dropped. The Risk prose in the new body
    restates the old Risk with its read-side premise corrected.
  - **(d)** keeps `hierarchy-resolver` once, inside the planned "which replaced
    hierarchy-resolver, …" clause. That is a historical mention, and it is TC-6's one
    expected grep hit.

### Step 3: README and other docs (FR1, FR3)
- **README**:
  - The `cwf-manage` list is replaced by a link to
    `COMMANDS.md#installation-management-cwf-manage`.
  - The five per-type chains become one generic a→j chain plus a Type/Skips table, which
    matches `ls .cwf/templates/<type>/`. A sentence makes the symlinks authoritative.
  - The `autoload.yaml` tree line and its config layers are removed; Configuration names
    `cwf-project.json`.
  - **Deviation**: Version Information's `cwf-manage list-releases` sentence is also
    replaced by the COMMANDS link, as TC-2 requires no `list-releases` in README.
- **COMMANDS.md**:
  - added the `check-merges`, `validate [--verbose]`, `approve-phase-set <task-path>`
    and `update-phase-baseline` rows (the last two owner-only, terminal-only);
  - the `/cwf-new-subtask 1 1.1` example now takes a numeric parent;
  - **Deviation**: the phase-skill table listed f before e, the same drift as the README,
    so the rows are swapped.
- **DESIGN.md**: the copier sentence now says that since 262–263 the copier refuses what
  `phase_entry_name` rejects, and that `template_phase_entries` is the one looser reader
  left. Checked against `WorkflowFiles.pm:127–143`.
- **CWF-PROJECT-SPEC.md**:
  - `versioning.main_branch` is documented (default `"main"`; read by
    `CWF::Versioning::main_branch`; not checked by validate);
  - `### Retired: trunk` is added, naming `versioning.main_branch`.
- **CLAUDE.md**: Test is now `prove -r t/`.
- **INSTALL.md**:
  - Method 1 runs `fix-security` after the link loops and before the commit, followed by
    a stop-on-failure paragraph.
  - Method 2 Install copies all four trees, keeps the `chmod u+rx` raise, builds three
    link loops, then runs `fix-security`, followed by the same stop paragraph.
  - Method 2 Update is now "Remove, then Install", linking `#remove-1` and `#install-1`.
    Remove covers four trees and three link sets.
- **design-alignment.md**: `template-copier-v2.1` is dropped from the version-suffix list;
  the `.d/` lists match `ls *.d/`.
- **dead-code-audit-perl.md**: the "list-form invocations" sentence is dropped.

### Step 4: Validation
- `backlog-manager validate`: clean.
- `cwf-manage validate`: OK.
- `prove -r t/`: PASS (156 files, 3187 tests).
- Stale-identifier grep on BACKLOG.md: one hit, the (d) historical mention above.
- No hashed path is touched.

## Blockers Encountered

None. One refused `add` was rolled back per the plan's rule; details are in Step 2.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (AC verification is g-)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable): n/a, chore
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked: none deferred

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Pass 2 Results

FR4, the phase-terminology root fix, folded in by owner decision on 2026-10-05 (d- Step 3b).

### Step 3b: T1–T9
- **T1 glossary** (hashed):
  - added `## phase`, the triple (letter, phase file, skill). It names "workflow step" and
    "wf step" as deprecated synonyms, cites the SDLC norm, and points to
    `.cwf/docs/abstractions/wf-phase.md`;
  - added `## workflow`, the sequence of phases, and also a procedure within a phase;
  - the phase-set entry now reads "lettered phase files";
  - `wf` is now the abbreviation only, naming `wf step files` as deprecated;
  - removed the "Workflow steps / phases" pointer at :13, and added both new terms to
    the Index.
- **T2 rubric**:
  - `## Canonical Step Sets` → `## Default Phase Sets`;
  - column "Step letters" → "Phase letters";
  - "step set(s)" → "phase set(s)" at :6, :119, :122 and :125;
  - "canonical-step-set table" → "default-phase-set table" (:171);
  - "second step list" / "the step set" → "phase" (:174–175).
- **T3 test**: the heading regexes and the die message now name the new heading. The
  comments, subtest name and message say "phase set", and the identifiers are unchanged.
  `prove t/task-type-inference-rubric.t` passes.
- **T4/T5**: the link text and anchor in `workflow-overview.md:45–48`,
  `decomposition-guide.md:78` and `central-template-pool.md:20` (hashed) now read
  `Default Phase Sets` / `#default-phase-sets`.
- **T6**: `.claude/rules/cwf-workflow-files.md`'s description and :11 now say "phase
  file". Refreshed `install-manifest.json` → `cwf-workflow-files.md` to `069e6501…`.
- **T7**: `.cwf/rules-inject.txt` rules 1 and 2 now read "the /cwf-<phase> skills for
  phase files" and "after each phase". It has no shipped copy under `.cwf/templates/`
  (checked).
- **Hash refresh**:
  - Pre-refresh, each file's last commit was its task's own squash (glossary `f422a98f`,
    central-template-pool `332ff83b`, install-manifest `d6daa0b2`), and `validate` was
    OK, so the recorded digests matched the files on disk.
  - New `script-hashes.json` digests:
    - glossary `fb80fce4…`;
    - central-template-pool `db6ed928…`;
    - install-manifest `a5449a24…`.
  - All three files are back at `0400`.
  - `cwf-manage validate`: OK. `prove t/installmanifest-integrity.t`: PASS.
- **T9**: re-added "Settle "phase" vs "workflow step" terminology on the industry norm
  (glossary, docs, code)" at Priority **Very High**. Its body records the Task 300 slice as
  done and narrows scope 1 to the family term. Scope 2 adds the rubric's own `## Step
  Semantics` / `## Always-Required Steps` headings and "Ten Workflow Steps". Two calls
  were logged (27 in all). `readd` read it back and `validate` passed.
- **T8 (owner-applied, done)**: the sandbox denies writes to `.claude/skills`, so the
  owner ran the scratch script `task-300/apply-t8` (both files reported `updated`). It replaces one exact block in
  each of `.claude/skills/cwf-new-task/SKILL.md:72–76` and
  `.claude/skills/cwf-new-subtask/SKILL.md:52–56`, and refuses unless it matches exactly
  once:

  ```
  -   produce an inferred step set `S`, always including the
  +   produce an inferred phase set `S`, always including the
  -3. For each candidate type `T` listed in the rubric's Canonical Step
  +3. For each candidate type `T` listed in the rubric's Default Phase
  -   `|S Δ C_T|` between `S` and the canonical step set `C_T` of `T`.
  +   `|S Δ C_T|` between `S` and the default phase set `C_T` of `T`.
  ```

- **j- gate**: after T8, `git grep -n -i -E 'step[- ]sets?|canonical-step'` and
  `git grep -n 'Canonical Step$'`, excluding `implementation-guide/`, CHANGELOG and
  BACKLOG, both return nothing.

## Pass 3 Results

The owner decided the items left after Pass 2 on 2026-10-06:
- **Skill de-duplication** (Pass 2 Improvements 3, owner-applied). The owner ran the
  scratch script `task-300/apply-skill-dedup` (sha256 `8ad3c080…5525`, its body shown
  before the run). In both `cwf-new-task/SKILL.md` and `cwf-new-subtask/SKILL.md`,
  Type Inference steps 2–4 are now a pointer to the rubric's Resolution Algorithm and
  Ambiguity Prompt Format. Only the unreadable-rubric refusal and the
  no-directory/no-branch rule stay in the skills. The copy had already drifted: it
  lacked the rubric's silent bugfix/discovery tie-break. 14 lines added, 34 removed.
  `prove t/task-type-inference-rubric.t` passes; it pins only the rubric path, which
  stays.
- **README**: v2.0 is to stay for one more release as deprecated, then be removed. Added
  a note under Version Information: v2.0 (`a-plan.md` … `h-retrospective.md`) is
  deprecated, still read in this release, and removed in the next. New tasks use v2.1.
- **CLAUDE.md**: the test command is now `prove -rQ t/`.
- **Kept as is, by owner decision**:
  - the README Type/Skips table, because it is correct;
  - INSTALL's per-method duplication, because it reads better;
  - "Versioned status-aggregator carries its logic twice", which stays open until v2.0
    is removed;
  - "Expand backlog-manager modify beyond --priority", left for the owner to amend
    before the release.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/300-chore-release-docs-refresh/changeset-reviews/implementation-exec/48a42486dce5-1791265656/security.md`

### Best-Practice Review

**State**: no findings

### Improvements Review

**State**: no findings

### Robustness Review

**State**: findings

Report: `implementation-guide/300-chore-release-docs-refresh/changeset-reviews/implementation-exec/48a42486dce5-1791265656/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/300-chore-release-docs-refresh/changeset-reviews/implementation-exec/48a42486dce5-1791265656/misalignment.md`

## Review Dispositions
The review sections above record the Pass 3 round (run `48a42486dce5-1791265656`, which
covers the whole task since the baseline). Earlier reports stay in their own run
directories: Pass 2 in `48a42486dce5-1791238093`, Pass 1 in `48a42486dce5-1791224857`.
All three rounds: `changeset-context: present`, `run-attribution: ok`.

### Pass 3

**Fixed**:
- **Misalignment 1**: `shell-hygiene.md:49` called bare `prove -r t/` "already
  summary-only". It is not: the last full run printed 437 lines, 156 of them per-file
  `ok` lines. A deliberately failing probe test showed that `prove -Q` still prints the
  failure diagnostics (they go to stderr) and the Test Summary Report. The convention
  now prescribes `prove -rQ t/`, matching CLAUDE.md. New sha256 `dc13aadf…` is recorded,
  the file is back at `0400`, and `validate` is OK. `CLAUDE.md:108` and
  `session-hygiene.md:115` name the test gate rather than prescribe an invocation, so
  they are unchanged.
- **Robustness 1**: the rubric's step 5 now reads "unless step 6 applies", so the
  degenerate (≥ 3) refusal takes priority over the prompt. Step 4 and the prompt's
  numeric-pick rule now return the type to the calling skill's flow, instead of
  "proceed to `task-workflow create`", which skipped the skill's validation step.
- **Security 1**: INSTALL's two symlink-check comments now say targets are compared as
  text, so a chain of links is not caught.
- **Security 2**: INSTALL now says `fix-security` checks only the files its manifest
  records (most of `.cwf/` plus the agent links). Unrecorded `.cwf/` files, extra files,
  skills and rules are not checked.

**Recorded** (call 28, validated and read back): Security 1's chained-link bypass and
Robustness 3's silently passing missing root are filed together as "cwf-check-tree-symlinks
misses chained links and passes a missing root" (bugfix, Low). The fix is a change to a
hash-recorded script plus tests, which is out of scope for a docs task. INSTALL's caveat
covers the gap until then.

**Left as decided**: Robustness 2 (the README Type/Skips table) was kept by the owner,
because it is correct.

### Pass 2

**Fixed**:
- **Security 1**: INSTALL's checks prove the copy is intact, not that the source is
  genuine, since the manifest and checkers ship with the source. Both methods now say so,
  and Method 1 says to install from a tag or commit you trust.
- **Robustness 1**: "stop if this fails" was only a comment. In both methods the symlink
  check is now its own block, followed by "If the check exits non-zero, stop here", so a
  pasted block cannot go on to `read-tree` or `cp -r`.
- **Robustness 2**: Method 2 Update now runs the check against the new source before
  Remove.
- **Robustness 3**: both methods now say the check skips a root that does not exist.
- **Robustness 4**: Method 1's recovery now unstages and deletes the laid-down trees
  (`git rm -r -f -q …`), and Method 2's removes the copied trees.
- **Misalignment 2**: the glossary `workflow` entry called it a sequence. It now says
  outcome-dependent transitions, a state machine, not a fixed a-to-j pipeline, matching
  `wf-phase.md`.
- **Improvements 1**: the glossary `phase` entry no longer restates `wf-phase.md`'s
  triple. It points there, and keeps only "phase file" and the canonical-term paragraph.
  New glossary sha256 `fd087867…` recorded, back at `0400`, `validate` OK.
- **Misalignment 3 / Robustness 5**: the dead `#canonical-step-sets` link below now
  points at `#default-phase-sets`.

**Left for the owner**:
- **Misalignment 1 / Improvements 2**: the README Type/Skips table is the same open item
  as Pass 1's Misalignment 1, below.
- **Improvements 3**: both new-task skills restate the rubric's Resolution Algorithm
  (`S`, `|S Δ C_T|`, the distance-0 rule), so a rubric rename needs three edits. This
  predates the task, and `.claude/skills` is owner-edited here. It is a candidate for a
  BACKLOG entry.
- **Improvements 4**: the same item as Pass 1's Improvements 1, below.

### Pass 1

**Fixed in this phase**:
- **Security 1**: INSTALL claimed `fix-security` checks the links. The manifest records
  only `.cwf/` and the 10 `.claude/agents/` files (verified in `script-hashes.json`).
  Both methods now say it checks recorded files' sha256, and that skills and rules are
  not hash-recorded.
- **Security 2**: both manual methods now run `cwf-check-tree-symlinks` over the four
  source roots before `read-tree` or `cp -r`, as `install.bash:233,296` does. The
  invocation was checked: it exits 0 here.
- **Robustness 1**: Method 1 is now `fix-security && git commit`, so a pasted block cannot
  commit a tree that failed.
- **Misalignment 2**: DESIGN.md now names `classify_entry` as the copier's gate. Instead
  of naming one looser reader, it points at the abstraction's "Where it leaks".

**Left for the owner** (advisory; each contradicts or extends an approved plan decision):
- **Misalignment 1 / Improvements**: the README Type/Skips table duplicates the tested
  [Default Phase Sets](../../.cwf/docs/skills/task-type-inference.md#default-phase-sets)
  table. The plan kept it deliberately; the alternative is to link that table instead.
- **Improvements 1**: (j) still restates the body-amend scope that "Extend
  backlog-manager modify to amend entry bodies, not just priority" records. Narrowing it
  would be another delete + re-add.
- **Improvements 2**: (f) could be retired under 300 rather than re-added. The dispatch
  and v2.0-removal entries already cover the remaining work.
- **Improvements 3**: INSTALL repeats the link and `fix-security` block across both
  methods. Kept, because install docs read better as self-contained blocks.
- **Best-practice 1**: CLAUDE.md `prove -r t/` has no quiet flag. The project's
  convention is bare `prove -r t/`.
- **Robustness 2**: TC-7 must run on a clean tree at `HEAD == F`, and restore from `F`.
  Applied as a g- precondition.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR3 are applied. BACKLOG and CHANGELOG were changed only through 25 logged
`backlog-manager` calls:
- 4 retires under Task 300;
- 10 delete + re-adds;
- 1 new entry.

Nine docs were edited, with four fixes from the review applied afterwards. Validation is
green; AC verification is g-.

Pass 2 applied FR4 (T1–T9; T8 was applied by the owner), bringing the logged calls to 27.
It then made the eight Pass 2 review fixes above. The j- gate greps return nothing, and
`validate` is OK.

Pass 3 applied the owner's 2026-10-06 decisions: the skill de-duplication (owner-applied),
the README v2.0 deprecation note and `prove -rQ`. It also made four review fixes (the
shell-hygiene convention, the rubric step order, and two INSTALL wording fixes) and
logged one new BACKLOG entry, 28 calls in all.

## Lessons Learned
Check a convention's claim against the tool before citing it: bare `prove` was
documented as summary-only and is not.
