# fix context-manager inheritance path arg - Implementation Plan
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.1
- **Review Anchor**: 8febcee1588900af3d9cd056cf026e1dd4b93910
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement the design in `c-design-plan.md` (D1–D11, D13, D14; D12 is superseded) so that
requirements FR1–FR9 hold and AC1–AC12 pass.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Owner decisions (settled 2026-09-23; restated from b)
1. NFR1 allows at most two enumerations.
2. `hierarchy` JSON `parent_path` → `parent_num`, the old key dropped, with a CHANGELOG
   entry at retrospective.
3. Superseded by 6.
4. Dead code is dropped: `CWF::TemplateCopier::Core`, `t/templatecopier.t` and
   `template-copier-v2.0`.
5. The subtask Branch bug is folded in.
6. The branch has one producer (`format_branch`), and `source-management` is retired.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm`:
  - D3 ancestry check in `resolve_any`.
  - `resolve_any` keeps the matched directory's `full_path`/`type`/`slug`/`format` when
    merging.
  - New exported `reason_class`.
  - D13: `parse_dirname` becomes `/\A(\d+(?:\.\d+)*)-(\w+)-(.+)\z/aa`, with its
    invariant comment rewritten and a slug-not-validated note in its header.
  - D5: `parent_path` → `parent_num`, glossary-term comments, and argument names.
- `.cwf/lib/CWF/VersionRouter.pm`: D2, `detect_version` resolves any task-id and returns
  only `v2.0` or `v2.1`, else the default.
- Trampolines `.cwf/scripts/command-helpers/context-manager.d/inheritance` and
  `.cwf/scripts/command-helpers/workflow-manager.d/status`: pass the first non-dash argv
  element to `detect_version`.
- Backends `.cwf/scripts/command-helpers/context-inheritance-v2.{0,1}` and
  `.cwf/scripts/command-helpers/status-aggregator-v2.{0,1}`: `resolve_arg` with
  `$base_dir`, `reason_class` exit codes, input-free errors.
- `reason_class` readers, with their exit codes unchanged:
  `.cwf/scripts/command-helpers/context-manager.d/hierarchy:50`,
  `.cwf/scripts/command-helpers/workflow-manager.d/control:62`,
  `.cwf/scripts/command-helpers/workflow-manager.d/gate:61`.
- `.cwf/scripts/command-helpers/context-manager.d/hierarchy`: D6, JSON key `parent_num`.
- `.cwf/templates/pool/{a..j}-*.md.template` (10 files): D8 `**Tracker ID**: {{trackerId}}`.
- `.cwf/scripts/command-helpers/template-copier-v2.1`:
  - D8 `$vars{trackerId}`.
  - D13: in `compute_variables`, a refusal unless the destination basename equals
    `"$task_num-$task_type-$slug"`, then `branchName = format_branch(...)`. The config
    read and the description fallback are removed.
  - The usage examples at `:23-24,166-167` become element-shaped.
- `.cwf/lib/CWF/Validate/Config.pm`:
  - D13: `source-management` is no longer required.
  - A present block is pushed to a new `obsolete_keys()` accumulator (key path and file,
    never the value).
- `.cwf/scripts/cwf-manage`: print `CWF::Validate::Config::obsolete_keys()` beside the
  `off_set_files` loop at `:738`, reported and not a violation.
- **Deleted** (D14):
  - `.cwf/lib/CWF/TemplateCopier/Core.pm`
  - `t/templatecopier.t`
  - `.cwf/scripts/command-helpers/template-copier-v2.0`

### Supporting Changes
- `.cwf/docs/glossary.md`:
  - D1 entries `task-num`, `task-path`, `task-id` and `tracker id`;
  - index lines;
  - the "Not defined here" edit;
  - the `slug` entry corrected from "truncating" to "refused past `SLUG_MAX_LEN` (50)",
    plus its canonical form.
- `.cwf/docs/skills/workflow-preamble.md`: `## Task-num Validation`, `<task-num>`, and
  Step 2's three outcomes.
- `.cwf/docs/context/tools.md`: helper names, the three outcomes, and removal of the `!`
  template.
- `.cwf/docs/skills/retrospective-extras.md`: `parent_num` (184–193) and `--task-num=`
  examples.
- `.cwf/docs/abstractions/central-template-pool.md:70`: drop the `template-copier-v2.0`
  reference (D14).
- `.cwf/lib/CWF/WorkflowFiles.pm:116` comment (D14).
- Skills:
  - `.claude/skills/cwf-*/SKILL.md`: D7 `<task-num>` placeholders and D4 flag examples;
    `cwf-new-subtask` `<parent-num>`.
  - `cwf-status`: the screen and allowlist, plus the prose rationale from D7.
  - `cwf-delete-task` and `cwf-extract` placeholders.
  - `cwf-init/SKILL.md:52` and `cwf-security-check/SKILL.md:33` stop naming
    `source-management`.
- `COMMANDS.md`, `README.md` (placeholders; the `source-management` block at 211–213
  removed), `.cwf/docs/workflow/decomposition-guide.md` (line 67).
- Config: `source-management` block removed from `.cwf/templates/cwf-project.json.template`
  and `implementation-guide/cwf-project.json`. `CWF-PROJECT-SPEC.md` is updated to
  match (S7). It is not hashed.
- `.claude/skills/cwf-new-task/SKILL.md` and `cwf-new-subtask/SKILL.md`: no
  `--destination`, and the checkout uses the copier's printed `Branch:` (S7).
- Helper usage texts (D4): `alignment-resolve`, `best-practice-resolve`,
  `plan-mechanical-check`, `workflow-manager.d/{control,gate}`, `task-workflow.d/delete`,
  `cwf-checkpoint-commit`.
- Tests touched by the design:
  - `t/template-copier-standing-requirements.t`: `:118` `out-$type` becomes
    element-shaped, and `:13-17` comment.
  - `t/template-copier-symlink-refusal.t:108,286`: element-shaped destinations.
  - `t/template-copier-baseline-default.t`: destinations.
  - `t/cwf-project-template.t:59-61`: assert the block is **absent**.
  - `t/lib/CWFTest/Fixtures.pm:375-376`: drop the block.
  - `t/validate-config.t`: `source-management` no longer required; obsolete accessor.
  - `t/cwf-claude-settings-merge.t:610` and `t/pretooluse-planning-write-guard.t:59`:
    fixture configs, block dropped. They are only config scaffolding.
- New and extended tests per the e-plan: `t/inheritance-task-id.t`, `t/taskpath.t`,
  `t/versionrouter.t`, `t/taskpath-parent-branch-ancestry.t`, and a live-copier test.
- **New**: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/sweep-classification.md`.
- `BACKLOG.md`, at retrospective:
  - retire "CWF::TemplateCopier::Core is dead production code with a live test suite" and
    "TemplateCopier's slug extractor cannot parse a subtask number…";
  - add the D7 follow-up (a PreToolUse guard on skill-argument composition);
  - note on "parse_dirname and resolve_num anchor with ^...$…" that the `parse_dirname`
    half is done.
- **Owner action** (D14): remove the `template-copier-v2.0` allowlist entry at
  `.claude/settings.json:114`. The file is write-protected from this session; exec records
  whether it was done.
- `.cwf/security/script-hashes.json`:
  - **refresh** sha256 for every hashed path touched:
    - docs: `glossary.md`, `workflow-preamble.md`, `retrospective-extras.md`,
      `central-template-pool.md`;
    - lib: `TaskPath.pm`, `Validate/Config.pm`, `VersionRouter.pm`, `WorkflowFiles.pm`;
    - scripts: `context-inheritance-v2.{0,1}`, `context-manager.d/{hierarchy,inheritance}`,
      `status-aggregator-v2.{0,1}`, `template-copier-v2.1`,
      `workflow-manager.d/{control,gate,status}`, `alignment-resolve`,
      `best-practice-resolve`, `plan-mechanical-check`, `cwf-checkpoint-commit`,
      `task-workflow.d/delete`, `cwf-manage`;
  - **remove** the entries for `CWF::TemplateCopier::Core` and `template-copier-v2.0`.
  - Not hashed: the pool templates, `cwf-project.json.template`, `tools.md`,
    `decomposition-guide.md` and the skills.
  - S10 greps each further edited file against the manifest.

- **Deletes**: parent_path, taskId, CWF::TemplateCopier::Core

## Implementation Steps

Commits are grouped for the exec review cap: **group A** is code and tests (S1–S7, and S10
for those files); **group B** is docs and the sweep (S8, S9, and S10–S11 for those files).
Each group is green on its own.

### S0: Baselines and tooling (before any edit)
- [ ] Record the sweep command verbatim:
      `git grep -z -n -i -E 'task[-_ ]?path|task[-_ ]?id\b|taskId|parent[-_ ]?path|<parent-path>|\{task-path\}|source-management|branch-naming' -- .cwf .claude/skills .claude/agents .claude/rules t COMMANDS.md README.md INSTALL.md CLAUDE.md CWF-PROJECT-SPEC.md`
      The pathspec gains `CWF-PROJECT-SPEC.md`, and the patterns gain the retired
      setting (misalignment round 2).
- [ ] Write core-Perl scratch scripts under
      `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-282/`:
  - `sweep-record.pl` writes the skeleton of the record, keyed by file and line text;
  - `sweep-compare.pl` re-runs the command, matches each hit by (file, line text) against
    `keep` rows or the post-change text of `changed` rows, prints every unmatched hit,
    and exits non-zero if there is one.
- [ ] Record the FR6 external-interface inventory at the head of the record:
  - positional and flag forms of the listed helpers;
  - `hierarchy` JSON keys;
  - skill argument forms;
  - `template-copier-v2.1` flags.

### S1: Tests first (red)
- [ ] Write the tests of the **revised** e-plan: the round-1 e-plan's TC-13 (the D12
      placeholder) and its 3a case are dropped there, and cases for AC9–AC12, D13 and D14
      are added. Confirm each fails for its stated reason.

### S2: `CWF::TaskPath`
- [ ] Tighten `parse_dirname` (D13).
- [ ] Merge fix in `resolve_any`: override `full_path`, `type` and `slug` from the matched
      record, and set `format` from `detect_format` on the matched `full_path`.
- [ ] Ancestry check (D3), after the merge:
  - split the raw input on `/` and drop `''` and `.`;
  - take the contiguous run ending before the leaf where `parse_dirname` returns a
    result;
  - compare with `eq` against `basename` of each ancestor, walking `dirname` of the
    matched `full_path`;
  - on mismatch or overlength, return the no-match reason.
- [ ] A comment on the ancestry check says why it walks `dirname` rather than calling
      `find_ancestors`: that would mean another enumeration, and could pick a same-num
      sibling.
- [ ] Add `reason_class`, and update the REASON-TOKEN CONTRACT comment.
- [ ] `parent_path` → `parent_num`, with its readers and comments. The header and form
      block use glossary terms.

### S3: Router and trampolines
- [ ] `detect_version`: call `resolve_any`, accept only `v2.0`/`v2.1`, otherwise the
      default. No `eval`.
- [ ] Trampolines: `my ($id) = grep { !/\A-/ } @ARGV;` then `detect_version($id // '')`.

### S4: Backends
- [ ] Keep the `find_base_dir` check (exit 1) first, then call
      `resolve_arg(undef, undef, $positional, $base_dir)`. Exit
      `reason_class($err) eq 'unresolved' ? 2 : 1`, with no echo.
- [ ] Inheritance: a missing argument keeps its usage message, and `--format=json` is
      detected anywhere in the args.
- [ ] Aggregators: resolution stays inside the positional guard, so no positional still
      means a sweep. `build_tree` gets `$task_num`.
- [ ] `hierarchy`, `control` and `gate` use `reason_class`.

### S5: `hierarchy` JSON (D6)
- [ ] Emit `parent_num` in place of `parent_path`. The markdown `Parent:` line uses it.

### S6: Tracker field (D8)
- [ ] Ten pool templates: `- **Tracker ID**: {{trackerId}}`.
- [ ] `template-copier-v2.1`: `$vars{trackerId}`.

### S7: One branch producer, setting retired (D13) and dead code removed (D14)
- [ ] `template-copier-v2.1` `parse_parameters` (placement refinement of D13: this is
      where `$slug` and `destination` are both in scope, beside the existing slug
      refusals at `:122-129`, and it runs before `find_templates_directory`):
  - **`--task-num` is validated** with `CWF::TaskPath::validate`, which is already
    `\A…\z/aa` digits and dots, straight after the required-parameter check. It refuses
    with a fixed message that does not echo the value (security round 2). This also
    closes the `../` escape in `construct_destination:218`.
  - After `:131-135`, set `$params{slug} = $slug`. Then refuse unless
    `basename($params{destination}) eq "$task_num-$task_type-$slug"`.
  - The refusal message **names the expected element**, which is safe because it is built
    only from the validated num, the type and `generate_slug` output, so no raw input is
    echoed (robustness round 2). It never names the received basename.
- [ ] `compute_variables`: `$vars{branchName} = format_branch($p->{task_num},
      $p->{task_type}, $p->{slug})`. Delete the `load_config` branch read, the private
      regex and the fallback.
- [ ] The copier prints `Branch: <branchName>` beside its existing
      `Template files copied to:` line (`:771`), and adds a `branch` key to its
      `--format=json` output.
- [ ] **Skills stop composing the destination** (robustness round 2; deterministic work
      goes in code):
  - `cwf-new-task/SKILL.md` Step 3 drops `--destination` from the `task-workflow create`
    call. `construct_destination` builds it, subtask nesting included.
  - Step 4 checks out the `Branch:` value the copier printed, not a hand-composed
    `<type>/<num>-<slug>`.
  - `cwf-new-subtask/SKILL.md:80-91` gets the same two edits.
- [ ] Usage examples at `:23-24` and `:166-167` become element-shaped.
- [ ] `Validate/Config.pm`: drop the `source-management` requirement. Add an
      `obsolete_keys` accumulator and accessor on the `off_set_files` model, recording
      `(file, 'source-management')`.
- [ ] `cwf-manage`: a print loop for `obsolete_keys` beside `:738`.
- [ ] Remove the block from `cwf-project.json.template`, `implementation-guide/cwf-project.json`
      and README (211–213).
- [ ] `CWF-PROJECT-SPEC.md`, the config schema's source of truth (misalignment round 2):
      remove the `source-management` required section (`:41-47`), both example blocks
      (`:113-114`, `:124-125`) and the copier description (`:151`, `:160`).
- [ ] Update the fixtures and tests listed under Supporting Changes.
- [ ] `git rm` `Core.pm`, `t/templatecopier.t` and `template-copier-v2.0`.
- [ ] Update `WorkflowFiles.pm:116`, `central-template-pool.md:70` and the
      `standing-requirements.t:13-17` comment.

### S8: Docs and skills
- [ ] Glossary: new entries, and the `slug` entry corrected.
- [ ] Preamble: heading, `<task-num>`, and the Step 2 outcomes.
- [ ] `tools.md`: D11.
- [ ] Skills and top-level docs: D4 and D7 placeholders and flags, the `cwf-status`
      screen, and `source-management` removed from `cwf-init` and `cwf-security-check`.
- [ ] `retrospective-extras.md` uses `parent_num`.
- [ ] Helper usage texts: D4.

### S9: Sweep the rest (D10)
- [ ] Classify every row and record the post-change text. Run `sweep-compare.pl` until it
      exits 0.

### S10: Hashes and permissions
- [ ] For each refreshed path: pre-refresh verification, then `sha256sum`, then edit the
      entry, in the same commit as the edit. Remove the entries for deleted files in the
      deletion commit.
- [ ] Restore each edited script's recorded mode. `.pm` files without a `permissions` key
      are left unchanged.
- [ ] Run `cwf-manage validate` and clamp any drift. **Any sha256 mismatch not explained
      by this task's edits is surfaced to the owner, never recomputed.**

### S11: Rename and removal audit (design-alignment.md §3)
- [ ] Run steps 1–5 for each renamed or removed artefact: the tracker field and
      variable, the preamble heading, `parent_path`, skill placeholders,
      `source-management`, and the three deleted files. Record the results.
- [ ] Step 5 checks generated output:
  - create a top-level and a subtask task in a fixture repo through
    `task-workflow create`, and grep the generated files for `Task ID`, `taskId` and
    `{task`;
  - check that the `**Branch**` line equals the `format_branch` result;
  - grep `context-manager hierarchy 282 --format=json` output for `parent_path`.

### S12: Full gates
- [ ] `prove -r t/` passes, and `cwf-manage validate` reports OK.

## Code Changes
### Before (`template-copier-v2.1:463-482`)
```perl
my $pattern = $config->{'source-management'}{'branch-naming-convention'} // '';
my $basename = basename($params->{destination});
my $slug;
if ($basename =~ /^\d+-[^-]+-(.+)$/) { $slug = $1 }
else { $slug = $params->{description} }
my $branch = $pattern;
$branch =~ s/\{task-type\}/$params->{task_type}/g;
...
$vars{branchName} = $branch;
```

### After (`parse_parameters`, then `compute_variables`)
```perl
die_msg("--task-num must be a task-num (digits and dots, e.g. 7 or 7.1)")
    unless validate($params{task_num});
...
$params{slug} = $slug;
my $want = "$params{task_num}-$params{task_type}-$slug";
die_msg("--destination must end in the task-path element '$want' "
      . "(built from --task-num, --task-type and --description); omit it to have it built")
    unless basename($params{destination}) eq $want;
...
$vars{branchName} = format_branch($params->{task_num}, $params->{task_type}, $params->{slug});
```

## Test Coverage
**See e-testing-plan.md for the complete test plan**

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
2 of 5 signals, unchanged. Not decomposing. Exec review is split by commit group
(A code, B docs and sweep) if the cap binds.

## Plan Review — implementation (round 1, superseded by round 2 below)

Plan revision reviewed: `0ab942c087d65db5f6fb10b57dc4acd6c73b1a0d`
Run key: `0ab942c087d6-1790173464`

Retained as evidence; states stripped. Round 1 outcome, as prose: best-practice,
improvements, robustness and misalignment reported findings, all applied or taken to the
owner (Author Response blocks in each lens file); security reported none. It reviewed the
plan before owner decisions 1–6.

## Plan Review — implementation

Plan revision reviewed: `1cfd2de86f7bf6e651fa47dc8de14845d2572d5a`
Run key: `1cfd2de86f7b-1790197720`

### Security Review

**State**: findings

Summary: the template copier accepts any --task-num unchecked and uses it in the destination path and in the branch name the new single branch producer builds, so a crafted number can escape the task directory or carry shell metacharacters into a later git checkout

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/implementation/1cfd2de86f7b-1790197720/security.md`

### Best-Practice Review

**State**: no findings

Summary: round-2 plan conforms to the Perl sources: prior exit-code and /aa findings applied, the new destination refusal uses an exact comparison with a fixed input-free message, and the obsolete-key report copies the existing lexical-array-plus-accessor pattern

### Improvements Review

**State**: findings

Summary: the tests-first step follows a testing plan that still specifies the superseded branch-placeholder alias and has no tests for the copier refusal, obsolete-key report or deletions; the destination-name refusal is better placed where the copier already computes and checks the slug

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/implementation/1cfd2de86f7b-1790197720/improvements.md`

### Robustness Review

**State**: findings

Summary: the new copier basename-equality refusal will reject ordinary new-task/new-subtask runs whenever the model-composed destination slug differs from generate_slug (e.g. apostrophes), and its fixed message gives no expected value to recover with; skills are not changed to omit --destination or to take the slug from the script

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/implementation/1cfd2de86f7b-1790197720/robustness.md`

### Misalignment Review

**State**: findings

Summary: the config-schema spec CWF-PROJECT-SPEC.md still declares the retired source-management block required and shows {task-id} branch patterns, but it is not in the plan's edit list and sits outside the sweep's pathspec, so the sweep gate would pass with it stale

Report: `implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/plan-reviews/implementation/1cfd2de86f7b-1790197720/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
S1–S12 executed; deviations are recorded in `f-implementation-exec.md`. The owner removed
the `template-copier-v2.0` allowlist entry from `.claude/settings.json`.

## Lessons Learned
A resolver's cost must be planned per call site. `resolve_any`'s whole-tree scan was fine
for one-shot helpers, but on `inheritance`, which runs every phase, it cost 9×.
