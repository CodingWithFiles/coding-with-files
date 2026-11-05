# fix context-manager inheritance path arg - Testing Plan
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.2
- **Review Anchor**: 00a1f556e1716147fa99c1174a82b9c917ed2405

## Goal
Verify AC1–AC8 (`b-requirements-plan.md`) against the design (`c-design-plan.md`
D1–D12) as implemented per `d-implementation-plan.md` S0–S12.

## Test Strategy
### Test Levels
- **Unit**: `CWF::TaskPath` (ancestry check, merge fix, `reason_class`, `parent_num`) and
  `CWF::VersionRouter::detect_version`. These use hermetic `$base_dir` fixtures, the way
  `t/taskpath.t:256-286` already does.
- **Integration (script-level)**: `context-manager inheritance|hierarchy` and
  `workflow-manager status` run as processes in a fixture git repo, with exit codes,
  stdout and stderr asserted. `template-copier-v2.1` is driven the same way.
- **System**: the sweep comparator over the real tree; `cwf-manage validate`; and
  output-artefact greps (rename-audit step 5).
- **Acceptance**: each TC maps to an AC, listed below.

### Test Coverage Targets
- Every AC has at least one automated TC, except AC4's skill-text parts and the
  `cwf-status` screen. Those are prose instructions to a model, so they are checked by a
  recorded grep and a manual run, as noted.
- Every failure mode FR3 names is tested in both text and JSON output.
- Both inheritance backends (v2.0, v2.1) and both status backends are exercised.
- Regression: the full `prove -r t/` suite and `cwf-manage validate`.

## Test Cases
### Fixture (shared by TC-1 to TC-9)
A temp git repo holding an `implementation-guide/` with:
- `1-chore-parent/` (v2.1 files), containing `1.1-bugfix-child/` (v2.1);
- `2-feature-old/` (v2.0 files: `a-plan.md`, `d-implementation.md`), containing
  `2.1-bugfix-oldchild/` (v2.0);
- `3-feature-top/` (v2.1, top-level, no children);
- a duplicate-num pair `4-feature-alpha/` and `4-bugfix-beta/`;
- `5-chore-legacy/` (v1.0: `plan.md` only).

Each script-level test runs with the fixture repo as its cwd.

### Functional Test Cases
- **TC-1 (AC2, FR2): inheritance accepts the task-ids of a v2.1 subtask**
  - **Given** the fixture.
  - **When** `context-manager inheritance` is run with `1.1`, then
    `<abs>/implementation-guide/1-chore-parent/1.1-bugfix-child`, then
    `1-chore-parent/1.1-bugfix-child`.
  - **Then** each exits 0, and all three stdouts are identical and name parent
    `1-chore-parent`.
- **TC-2 (AC2): the same for a v2.0 subtask, routed to the v2.0 backend**
  - **Given** the fixture.
  - **When** it is run with `2.1`, then with the absolute path to `2.1-bugfix-oldchild`.
  - **Then** both exit 0 with identical stdout, and the output shape is the v2.0 backend's
    (its parent-file list uses v2.0 names).
- **TC-3 (AC2, FR3): top-level keeps its own exit status**
  - **When** it is run with `3`, `3-feature-top` and the absolute path.
  - **Then** each exits **3**, prints the "no parent tasks" reason and no map, in text and
    in `--format=json`.
- **TC-4 (AC3, FR3, NFR4): failures are distinct from top-level, and never echoed**
  - **When** each input below is run, in both text and `--format=json`: no argument, `''`,
    `99`, `4` (duplicate num), `alpha-ambiguous` (a slug fixture made ambiguous),
    `../x`, `1;touch PWNED`, `9-chore-wrong/1.1-bugfix-child` (wrong ancestor),
    `9-chore-wrong//1.1-bugfix-child` (empty component), and
    `1-chore-parent/1-chore-parent/1.1-bugfix-child` (overlength).
  - **Then** the exit is 1 or 2 per `reason_class` (never 0 or 3), stdout has no map (and
    no JSON parent array), stderr starts `Error:`, and stderr does **not** contain the
    input string (checked for inputs longer than 2 characters). No `PWNED` file exists
    afterwards.
- **TC-5 (AC3, NFR4): the backends refuse directly-supplied unresolved input without
  echoing it**
  - **When** `context-inheritance-v2.1` and `-v2.0` are run directly with `9-x-y` and
    `1;touch PWNED`.
  - **Then** the exit is non-zero and the input is not echoed.
- **TC-6 (FR4, D2, robustness): status accepts task-ids and still sweeps**
  - **When** `workflow-manager status` is run with no argument; then with `1.1`; then with
    the absolute path of `1.1`; then `--workflow <abs path of 2.1>` (option first); then
    with `99`.
  - **Then**:
    - no argument exits 0 and lists every fixture task (the sweep);
    - `1.1` and its absolute path give identical output;
    - the option-first call exits 0 and shows `2.1`'s v2.0 phase files;
    - `99` exits 2 without echoing the input.
- **TC-7 (D2): `detect_version` routing**
  - **When** it is called on `2-feature-old`, `2.1`, `1.1-bugfix-child`, `--workflow`,
    `5` (v1.0), `99` and `''`.
  - **Then** it returns `v2.0`, `v2.0`, `v2.1`, `v2.1` (the default), `v2.1` (v1.0 is not
    routable), `v2.1`, and `v2.1`.
- **TC-8 (D3): the ancestry check, at unit level**, via `resolve_any($input, $base)`:
  - **Resolves to 1.1**: the full task-path; the suffix `1-chore-parent/1.1-bugfix-child`;
    an absolute prefix; `implementation-guide/1-chore-parent/1.1-bugfix-child`; legacy
    `1/1.1`; `a/./1-chore-parent/1.1-bugfix-child`; `9-chore-z/junk/1.1-bugfix-child`
    (non-element breaks the run, so it is accepted).
  - **No-match reason**: `9-chore-wrong/1.1-bugfix-child`; `9-chore-wrong//1.1-bugfix-child`;
    the overlength chain.
  - **Not classified as an element (so not compared)**: a component whose leading digit is
    non-ASCII (e.g. `١-chore-parent`), which the `/aa` flag excludes.
- **TC-9 (robustness 4): a duplicate task-num keeps the matched directory**
  - **When** `resolve_any('alpha', $base)` and `resolve_any('4-bugfix-beta', $base)`.
  - **Then** `full_path`, `type` and `slug` are those of `4-feature-alpha` and
    `4-bugfix-beta` respectively, whatever the enumeration order.
- **TC-10 (best-practice 1): `reason_class`**
  - `missing task identifier` gives `missing`; `invalid identifier: contains whitespace`
    gives `invalid`; `conflicting task identifiers (…)` gives `conflicting`;
    `no task matches …`, `ambiguous …` and `cannot enumerate …` give `unresolved`;
    `something invalid later` gives `unresolved`, because the match is anchored.
  - `hierarchy`, `control` and `gate` keep their existing exit codes. Their existing tests
    pass unchanged.
- **TC-11 (D6, AC7): `hierarchy` JSON**
  - `context-manager hierarchy 1.1 --format=json` has `"parent_num": "1"` and no
    `parent_path` key. For `3` it has `"parent_num": ""`. Markdown prints `Parent: 1`.
  - `t/taskpath-parent-branch-ancestry.t` and `t/taskpath.t` assert `parent_num`.
- **TC-12 (AC6, D8): tracker field through the live copier**
  - **When** `task-workflow create` (which runs `template-copier-v2.1`) creates a task in a
    fixture repo.
  - **Then** every generated wf file has `- **Tracker ID**: internal-<num>`, and none has
    `Task ID` or `{{`.
- **TC-13 (AC9, FR7, D13): one branch producer, at any depth**
  - **Given** a fixture repo with task `7-chore-parent` and **no** `source-management`
    block in its config.
  - **When** `task-workflow create` runs **without** `--destination`, once for
    `--task-num=8 --task-type=feature --description="Add a thing"` and once for
    `--task-num=7.1 --task-type=bugfix --description="Fix a thing"`.
  - **Then**:
    - the directories are `8-feature-add-a-thing` and
      `7-chore-parent/7.1-bugfix-fix-a-thing`;
    - each `a-task-plan.md` has `**Branch**:` equal to
      `format_branch(num, type, slug)`, i.e. `feature/8-add-a-thing` and
      `bugfix/7.1-fix-a-thing`;
    - stdout prints the same value on a `Branch:` line, and `--format=json` carries it as
      `branch`.
- **TC-14 (AC9, NFR4, D13): copier refusals write nothing and echo no input**
  - **When** `template-copier-v2.1` is run with each of the following:
    - `--task-num=../x`;
    - `--task-num='1;touch PWNED'`;
    - `--task-num=7.1` with `--destination=…/7.2-bugfix-fix-a-thing` (num mismatch);
    - `--task-type=bugfix` with `…/7.1-feature-fix-a-thing` (type mismatch);
    - `…/7.1-bugfix-a$b` (slug not generated);
    - `…/7.1-bugfix-fix a thing` (space);
    - `…/7.1-bugfix--fix` (double hyphen);
    - a description whose slug exceeds 50 characters.
  - **Then**:
    - each exits non-zero, and no destination directory or file exists afterwards;
    - stderr never contains the received basename or num;
    - for the destination mismatches, stderr names the expected element (e.g.
      `7.1-bugfix-fix-a-thing`);
    - no `PWNED` file exists.
- **TC-15 (AC11, FR9): `source-management` retired**
  - **When** `cwf-manage validate` is run in a fixture repo whose config has no
    `source-management`.
  - **Then** it exits 0 with no config violation.
  - **When** the config carries `source-management` with a sentinel value.
  - **Then** it exits 0 and prints one obsolete line naming the file and
    `source-management`, and the sentinel value appears nowhere in the output.
  - `t/validate-config.t` asserts the `obsolete_keys` accessor, and
    `t/cwf-project-template.t` asserts the block is absent from the shipped template.
- **TC-16 (AC10, FR8, D14): dead copies gone**
  - `.cwf/lib/CWF/TemplateCopier/Core.pm`, `t/templatecopier.t` and
    `.cwf/scripts/command-helpers/template-copier-v2.0` do not exist.
  - `script-hashes.json` has no entry for them.
  - `git grep -z -l -E 'TemplateCopier::Core|template-copier-v2\.0'` over the live surface
    finds nothing, apart from the `.claude/settings.json` allowlist entry if the owner
    action is still pending, which is recorded in g.
  - `cwf-manage validate` passes.
- **TC-17 (AC1, AC4, D11), docs, by recorded grep**:
  - the glossary `slug` entry says "refused past" and not "truncating";
  - `CWF-PROJECT-SPEC.md` has no `source-management` and no `{task-id}`.
  The remaining checks:
  - `.cwf/docs/glossary.md` has `## task-num`, `## task-path`, `## task-id` and
    `## tracker id`, and line 11 no longer delegates task path or number;
  - the preamble has `## Task-num Validation` and no `## Task Path Validation`;
  - `tools.md` has no `$ARGUMENTS` and no `|| echo "No parent`;
  - no live-surface file matches `2>/dev/null \|\| echo .*[Nn]o parent`;
  - `CWF::Validate::SectionRefs` (inside `cwf-manage validate`) reports no stale citation
    of the renamed heading.
- **TC-18 (D7): the `cwf-status` screen, manual, recorded in g**
  - **When** `/cwf-status` is invoked with `282`, `282 --workflow`, `--limit=3`,
    `282; ls` and `--sort=evil`.
  - **Then** the first three run, and the last two are refused without echoing the
    offending word.
  - This is a skill instruction, so it is not unit-testable. The transcript excerpt is
    recorded in g.
- **TC-19 (AC5): the sweep**
  - `sweep-compare.pl` exits 0 against the committed `sweep-classification.md`.
  - The record's rename-audit section has an entry for each renamed artefact, including
    the step-5 output greps: the generated wf file has no `Task ID`; the
    `hierarchy --format=json` output has no `parent_path`.
- **TC-20 (AC7, FR6): the external-interface inventory**
  - **When** every invocation form recorded in the S0 inventory is re-run after the change.
  - **Then** each gives the same exit status and output shape as at baseline, except the
    owner-approved breaks (decision 2: `parent_path`), which are listed as such.

### Non-Functional Test Cases
- **Performance (NFR1, amended per decision 1)**:
  - Time `context-manager inheritance 275.2` and `workflow-manager status 282` on this
    repo, 10 runs each, at baseline `9ca7520c` (via a `git worktree` of the baseline) and
    after the change.
  - **Pass (AC12)**: median after ≤ baseline median + one measured `enumerate_tasks`
    duration (measured separately), i.e. at most one added enumeration.
- **Security (NFR4)**:
  - TC-4 and TC-5 cover no-echo and metacharacters, and TC-8 the ASCII-only classifier.
  - `cwf-manage validate` passes with no sha256 violation outside this task's recorded
    refreshes, each of which has its pre-refresh `git log` verification recorded in f.
- **Usability (NFR2)**: TC-4's stderr reasons use the glossary terms (`task-num`, `slug`,
  `branch`, `dir name` → `task-path`), checked by eye in g against the glossary.
- **Reliability (NFR5)**: `prove -r t/` fully green, and `cwf-manage validate` OK.

## Test Environment
### Setup Requirements
- Fixture repos built with `File::Temp::tempdir(CLEANUP => 1)` and `git init`, using core
  Perl only. Scripts are invoked by absolute path from the working tree.
- No test writes into the live scratch dir or the live `implementation-guide/` (BACKLOG
  "Test isolation guard…").
- Baseline timings come from a disposable worktree of `9ca7520c`, created and removed with
  `git worktree add/remove`. It is never `cd`'d into by the persistent shell: commands use
  absolute paths.

### Automation
- New: `t/inheritance-task-id.t` (TC-1 to TC-6, TC-11).
- New: `t/template-copier-branch.t` (TC-12, TC-13, TC-14), driving `task-workflow create`
  and `template-copier-v2.1` in a fixture repo.
- Extended:
  - `t/taskpath.t` (TC-8, TC-9, TC-10, and tightened `parse_dirname`: a trailing newline and
    a non-ASCII digit are refused);
  - `t/versionrouter.t` (TC-7);
  - `t/validate-config.t` and `t/cwf-project-template.t` (TC-15);
  - `t/taskpath-parent-branch-ancestry.t` (TC-11).
- Updated so that they still reach the refusals they target: the element-shaped
  destinations in `t/template-copier-standing-requirements.t`,
  `t/template-copier-symlink-refusal.t` and `t/template-copier-baseline-default.t`, and
  the config fixtures in `t/lib/CWFTest/Fixtures.pm`, `t/cwf-claude-settings-merge.t` and
  `t/pretooluse-planning-write-guard.t`. Each existing refusal test must still assert its
  own refusal message: a test now failing earlier on the new basename check is a broken
  test, not a pass.
- Deleted: `t/templatecopier.t` (D14).
- Run with bare `prove -r t/`. TC-16, TC-17, TC-19 and TC-20 are scripted from scratch,
  and their output is recorded in g.

## Validation Criteria
- [ ] TC-1 to TC-17, TC-19 and TC-20 pass. TC-18 is recorded as passing by manual run.
- [ ] NFR1 timing within the amended bound.
- [ ] `prove -r t/` fully green; `cwf-manage validate` OK.
- [ ] No sha256 violation smoothed; recorded permissions restored.

## Decomposition Check
No new signals. This testing plan is sized to the one task.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified. Owner decisions 1–6 are taken; the `settings.json`
allowlist removal is an owner action, tracked in g.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All TCs pass; TC-4's shared-task-num case became TC-4b (baseline behaviour), per
`g-testing-exec.md`.

## Lessons Learned
A refusal TC must pin the refusal's reason. TC-14's rows asserted only that the input was
refused, and they stayed green with the check under test deleted (round 4).
