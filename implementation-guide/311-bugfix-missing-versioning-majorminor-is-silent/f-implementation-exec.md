# Missing versioning major_minor is silent - Implementation Execution
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Review Anchor**: d257d6414a33f72a3211f32e1e9d7d9bc528fd04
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
Steps 1–6 of d-, as one changeset (one phase commit). The full suite (`prove -rQ t/`)
passed and `cwf-manage validate` was OK at the end. Every hashed file edited has its
entry refreshed.

## Step Results

### Step 1: The reader and the rule (D1–D3)
- **Actual**: `Versioning.pm` gains `project_config_at`, `project_config`,
  `config_problem_phrase`, `major_minor_problem`, `_major_minor_line` and
  `_reset_config_warning`. `read_config` is the demanding wrapper. `base_path_checked`
  reads through `project_config(prog => $prefix)`. `base_path_status` caps at 60, then
  applies `printable`, and marks a cut with `...`. `t/versioning.t` gains the TC-U cases;
  TC-V1 and TC-V2 now expect the fixed lines. TC-V3 and TC-V4 pass unchanged.
- **Deviations**:
  - `trunk_ref` is **not** moved onto `project_config_at`. Its refusal messages carry
    `cannot parse <path>: …` and `cannot open <path>`, which `t/versioning.t` TC-6–TC-9,
    `t/security-review-changeset.t` TC-23 and `t/task-workflow-delete-merged.t:309-327`
    pin, and e- (NFR5) requires those to pass unchanged. The ladder would drop that
    wording. It still refuses on every unusable class.
  - The `base_path_status` test at `t/versioning.t:475` and TC-G5 in
    `t/gitattributes-entry.t` now expect the `printable` form (`a\x{1b}[31m\x{a}b`,
    `a\x{a}b`) instead of the old space-stripped form. This is the D3 change, not a
    regression.

### Step 2: Validate (D2)
- **Actual**: `_validate_versioning_block` uses `major_minor_problem`. An absent block,
  an absent key and a malformed value are each one `versioning.major_minor` violation; a
  non-object block stays one `versioning` violation. The shown value goes through
  `printable`. TC-1, TC-X1 (now two assertions) and the TC-4a joint test with
  `cwf-version-next` were added to `t/validate-config.t`.
- **Fixtures**: `create_config` and `repo_with` (`t/lib/CWFTest/Fixtures.pm`),
  `ValidateTree` `$CONFIG`, and `t/validate-config.t` `base_cfg` plus its one inline
  config gain `"versioning":{"major_minor":"v0.1"}`. `t/cwf-project-template.t` TC-3
  asserts exactly the one absent-`versioning` violation. The validate-walker golden file
  is byte-identical. No other suite needed the block.

### Step 3: Move the callers (D4)
- **Actual**: `security-review-changeset` `declared_rules` and `config_max_lines` call
  `my ($cfg) = CWF::Versioning::project_config(prog => $PROG)`. `cwf-apply-artefacts`
  `derive_base_path` reads through `project_config_at(config_path($root))` and keeps its
  `log_warn` tokens. The TC23 pin in `t/security-review-changeset.t` is rewritten: the
  reader set, `base_path_checked` → `project_config`, `project_config` →
  `config_path`, and `project_config_at` → only its argument. New cases: TC-2 (AC2,
  three `versioning` shapes, with exclusion and cap effective), TC-3/TC-3a (one line
  per class, no config bytes, built-in exclusions only, default cap; none when absent),
  and TC-7 (a `cwf-project.local.json` overlay changes nothing).
- **Deviations**: TC-2/TC-3 cover `security-review-changeset`. `review-report-preserve`
  reaches the same reader through `CWF::ReportPreserve`, and TC-3h covers that path in
  the hook. There is no separate `t/review-report-preserve.t` case. TC-A (apply-artefacts,
  nothing at the path) is covered by the existing `t/gitattributes-entry.t` absent-config
  case, which still passes.

### Step 4: The hook (D3)
- **Actual**: `_preserve_at_capture` sets `local $SIG{__WARN__}` inside its `eval`.
  The handler drops the trailing newline, replaces `[\x00-\x1f\x7f]` with a space, and
  calls `warn_nonwrite`, which writes to the log and stderr. TC-3h covers an unusable
  config and a base-path holding `..`, U+009B, U+202E and `\n`: one ASCII line in each
  sink, no `SECRET`, no forged line, and the report lands under `implementation-guide/`.

### Step 5: The seed (D5)
- **Actual**: new `cwf-version-seed`, mode 0500, registered in the manifest.
  `t/cwf-version-seed.t` covers: the v3.11 derivation; three no-candidate cases; a git
  failure; kept-existing, with and without `--fresh`; the no-`--fresh` recovery line;
  `--help`; an unknown argument; no repo; no config; two unusable classes; a read-only
  config; and the manifest entry.
- **Deviations**:
  - An unknown argument exits **1**, per c- D5 and `cwf-version-next`. e- TC-5c said 2.
  - The success line reads `(next minor after <tag>)`, per e- TC-5, not c- D5's
    `(from tag <tag>)`.
  - Refusals exit through a `fail` helper (print, then `exit 1`), because `die` exits
    with errno.
  - The git failure is driven by a `git` shim on `PATH` that fails `for-each-ref` only.
    Breaking a real repository fails discovery first.
  - The seed checks `-w` before writing, because `write_json`'s rename replaces a
    read-only file in a writable directory.
  - The seed adds a `'preserve'` write site. `t/artefacthelpers.t`'s call-site pin goes
    from 9 to 10 and names it, since the destination is the project-owned config.
  - The tag list is split with `/([^\n]+)/g`, as in `checkpoints-branch-manager`.
    `validate`'s Perl line-model rule refuses `split /\n/`.

### Step 6: Documents, owner patch, backlog
- **Actual**:
  - `versioning-standard.md` says the key is required and gains the `cwf-version-seed`
    row; `CWF-PROJECT-SPEC.md` makes `versioning`/`major_minor` required in both places;
    `security-review.md:357` names `project_config`. The hash is refreshed where one is
    registered.
  - Backlog entries are added: "Converge the multi-path config readers (load_config,
    alignment-resolve) on project_config" and "versioning.last_released and
    CWF::Common::parse_semver accept a trailing newline and non-ASCII digits".
  - The owner patch is at
    `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-311/claude-dir.patch`:
    two files, five added lines, and one allowlist line. `git apply --stat --check`
    passes. The owner's application is recorded under Blockers.

### Round 1 fixes (run `d40e53b356dc-1795356707`, 12 findings, all applied)
- **`cwf-version-seed`:**
  - `fail()` now builds the `cwf-version-seed: ` prefix itself; the missing space was found
    by three lenses.
  - The file name comes from the new `CWF::Versioning::config_shown()`.
  - A present block with no valid `major_minor` prints that it must be set by hand, and
    writes nothing.
  - A write failure now includes `write_json`'s error.
  - The post-derivation `major_minor_problem` check is removed because it could never
    fail. This departs from c- D5.
- **`ReviewCapture` warn handler:** it escapes every character outside printable ASCII
  itself. It uses an inline `\x{..}` escape, not `printable`, which would escape the
  caller's `'` and `\` a second time.
- **`Validate::Config`:** `_scalar_repr` escapes through `printable`, and
  `versioning.major_minor` now goes through it, so every value it shows is escaped.
- **Stale `read_config` comments:** the one in `security-review-changeset:917` and those
  in the TC23 test are corrected.
- **Tests:**
  - `t/cwf-version-seed.t` uses `create_git_repo`, pins one refusal line exactly, covers
    the broken-block cases, and keeps only the mode check.
  - `t/pretooluse-changeset-review-capture.t` gains a unit case for the handler.
- The suite is green and validate is OK after the fixes.

### Round 2 fixes (run `a4ef69389414-1795357468`, 4 findings, all applied)
- **Validate:** an absent `versioning.major_minor` shows `(missing)` again, which is
  validate's word for an absent field. TC-X1 pins it.
- **Hook warn handler:** it calls `CWF::IO::display`, the shared escape for text shown to a
  person. It covers C0, C1, DEL, line separators and bidi, and does not escape a caller's
  `'` or `\` a second time.
- **Seed, present but unusable:** the message prints `CWF::Versioning::major_minor_line`,
  which round 1 kept private as `_major_minor_line`. It now names the case and its fix.
- **Seed, write failure:** the message drops Carp's `at FILE line N.` tail and passes
  through `display`, because `File::Temp->new` (`.cwf/lib/CWF/IO.pm:424`) croaks outside the
  escaped paths.

### Round 3 fixes (run `4cc449b90516-1795357856`, at the round limit; g- reviews these)
- **security-1, applied:** the hook warn handler is back to escaping every character
  outside `\x20-\x7e` inline. `display()` misses U+061C and the zero-width format
  characters. The unit case now plants both.
- **best-practice-1, applied:** a `null` `versioning` block is absent, as
  `major_minor_problem` treats it, so `--fresh` seeds it. TC-5a pins this.
- **misalignment-1, applied:** the citation above now uses the full repo path.
- **improvements-1, backlog `ER1Bz0m5jWCCC0ZgkHLafw`:** the raw `File::Temp` croak in
  `write_bytes` is a shared-library fix, so it is out of scope for this bugfix. The same
  entry records `display()`'s escape-set gap.

### FR6 audit (D7)
Searches: `git grep -e 'read_config(' -e 'load_config(' -e 'project_config' -e
'read_json(.*config' -- .cwf/scripts .cwf/lib`, and `git grep -e 'eval *{ *read_config'
-e 'read_config();' -- .cwf/`.

| Reader | Reads | Outcome |
|---|---|---|
| `security-review-changeset` `declared_rules`, `config_max_lines` | exclusions, cap | `project_config(prog)` |
| `base_path_checked` (changeset helper, `CWF::ReportPreserve`) | `base-path` | `project_config(prog)` |
| `cwf-apply-artefacts` `derive_base_path` | `base-path` | `project_config_at` |
| `trunk_ref` | `main_branch` | own ladder kept (see Step 1 deviation); refuses on unusable |
| `cwf-version-next`/`-bump`/`-tag`, `next_version`, `current_version`, `bump_to`, `tag_at`, `phase_setting` | versioning paths | `read_config` (demanding), unchanged |
| `CWF::WorkflowFiles::load_config` (`TaskState`, `plan-round-resolve`, `best-practice-resolve`, `template-copier-v2.1`) | multi-path | unchanged; backlog entry |
| `alignment-resolve` `resolve_project_docs_root` | `alignment.project-docs-path` | unchanged; same backlog entry |
| `cwf-claude-settings-merge` | `sandbox` (byte round-trip) | unchanged (c- D4) |

No `eval { read_config() }` remains. Every remaining `read_config()` call is on a
versioning path.

## Blockers Encountered
- **Owner patch (d- Step 6):** resolved. The owner ran `owner-show.sh` (`git apply --stat
  --check` passed: 2 files, 5 insertions) and read the printed diff. They then ran
  `owner-apply.sh`, and `git status` shows `.claude/settings.json` and
  `.claude/skills/cwf-init/SKILL.md` modified (2026-11-22).

## Deferral Check
Before marking status=Finished, verify:
- [ ] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed (if applicable)
- [ ] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `4cc449b90516-1795357856`

### Security Review

**State**: findings

Summary: the review-capture warn handler now escapes via display(), which misses the U+061C bidi mark and zero-width format characters; safe today because both reachable warnings are ASCII, but widen display's escape set

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/changeset-reviews/implementation-exec/4cc449b90516-1795357856/security.md`

### Best-Practice Review

**State**: findings

Summary: for a config whose versioning key is null, the seed helper prints "present but unusable" followed by the shared line "no versioning block", a self-contradicting message that the test pins; all other round-2 fixes match the Perl practice sources

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/changeset-reviews/implementation-exec/4cc449b90516-1795357856/best-practice.md`

### Improvements Review

**State**: findings

Summary: the seed strips Carp's tail and escapes the write error itself because File::Temp's croak in the shared atomic-write routine is the one failure there not reported in its usual escaped one-line form; fixing it there fixes all 24 callers and drops the seed-only regex

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/changeset-reviews/implementation-exec/4cc449b90516-1795357856/improvements.md`

### Robustness Review

**State**: no findings

Summary: the seed's write-failure text now drops Carp's line tail and goes through display, which is safe to apply twice; the capture warning handler uses display under UTF-8 stderr; the shared major_minor line handles every problem case; no fragile paths added

### Misalignment Review

**State**: findings

Summary: code changes reuse CWF::IO display and the shared major_minor_line table and keep validate's "(missing)" wording; only the f-exec note cites CWF/IO.pm:424 without its .cwf/lib/ prefix, against the repo-path citation rule

Report: `implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/changeset-reviews/implementation-exec/4cc449b90516-1795357856/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).

## Review: Owner Choice (Waived)

**State**: waived

Round-limit fixes (security-1 strict escape, best-practice-1 null block, a citation path) are reviewed at g-; suite green, validate OK.

```text
round 4cc449b90516-1795357856 digest-of-round 8c1da9b65c13
digest 9e20369a645d
```
