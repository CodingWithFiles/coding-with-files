## What I checked

I read the changeset in full, then grepped the tree for the code it could have reused: every `opendir`/`readdir` over a template tree (`.cwf/lib`, `.cwf/scripts`, `t/`), every `[a-j]` phase-name pattern, the existing `__FILE__`-relative path resolvers in `CWF::Common`, the test-side fixture builders, and the `$SIG{__WARN__}` capture idiom. I also read `c-design-plan.md` § D7 so I would not re-raise scope the owner already settled.

**Production side reuses well, and I have no finding against it.** `phase_entry_name` is genuinely one definition with two callers — the producer at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles.pm:142` and the gate at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Templates.pm:55`, which calls it rather than restating the regex. `V21::supported_types` is a pure delegation, not a copy. The one lister the diff deletes (`Core::discover_templates`) was genuinely dead. The three surviving listers — `template-copier-v2.1:238` and `template-copier-v2.0:163` (which I confirmed are line-for-line identical 52-line twins) and `get_phase_sequence` at `template-copier-v2.1:292` with its own inline `/^([a-j])-.*\.template$/` — are each argued in D7 and recorded in a backlog entry. That is a scope carve-out, not a defect, so I am not counting it. Likewise the type-list encodings at `template-copier-v2.1:227` and `CWF::Backlog::_load_supported_types`, which the owner explicitly put out of scope.

The duplication this diff actually *introduces* is all on the test side.

## Findings

**1. Two temp templates-tree builders now exist, and the new one is bypassed by three hand-rolled blocks.**
`create_templates_tree` (`/home/matt/repo/coding-with-files/t/lib/CWFTest/Fixtures.pm:81-108`, 28 lines) was justified in `e-testing-plan.md` as "one home, not five hand-rolled copies". It did not achieve that. `make_fixture` (`/home/matt/repo/coding-with-files/t/validate-templates.t:26-33`, plus `write_file` at `:17-22`) already builds the same pool-plus-type-directory shape and survives untouched — and the new TC-12 added by this diff uses *it*, then hand-rolls the entry loop at `/home/matt/repo/coding-with-files/t/validate-templates.t:211-215`, which is the body of `create_templates_tree`'s loop written out again. The same happens twice more inside the file that does use the builder: `/home/matt/repo/coding-with-files/t/workflowfiles-v21.t:131-135` (symlink + pool file, because the builder cannot be re-invoked to add an entry) and `:247-249`.

The two builders differ only in returned layout — `make_fixture` returns a root containing `.cwf/templates`, `create_templates_tree` returns the templates directory itself — and TC-12 proves both shapes are wanted off one tree, since it calls `validate($root)` and `template_phase_entries("$root/.cwf/templates", 'feature')` on the tree `make_fixture` built. One builder that creates the `.cwf/templates` layout and returns both paths, with an add-one-entry entry point, would let `make_fixture`, `write_file`'s callers in the new subtest, and all three inline blocks go — net less code than the diff ships. R3.

**2. `@FULL` re-encodes the ten phase names for a test that never reads the tree.**
`/home/matt/repo/coding-with-files/t/workflowfiles-v21.t:30-33` writes out all ten `a-`–`j-` template names. Its only consumer is TC-7 at `:224`. Every assertion in TC-7 is `like($@, qr/task type must match/)` — the croak fires at `WorkflowFiles.pm:125` before any path is formed, so the ten-entry tree is built and never listed. `create_templates_tree($tmp, 'feature')` with no entries (a case the builder's own POD documents at `Fixtures.pm:75`) or a single entry gives an identical test. Four lines that re-state the exact fact this task exists to keep in one place, in the test file that proves it is kept in one place. Cheap to delete; the requirements-phase improvements reviewer flagged this same shape ("a frozen five-type literal test fixture reinstates the hand-maintained copy being deleted") and it survived in miniature.

**3. `warnings_from` is the sixth file-local copy of the warning-capture idiom.**
`/home/matt/repo/coding-with-files/t/workflowfiles-v21.t:22-28` joins `t/common.t:24`, `:34`, `:45`, `:268`, `t/checkpoint-anchor.t:525`, `:540`, `:583`, `:637` and `t/validate-consistency.t:197`. Rule of Three was passed long ago, and this task is already extending `t/lib/CWFTest/Fixtures.pm` and its `@EXPORT_OK` — so a `capture_warnings` export was available at close to zero marginal cost, in the exact file the diff already touches. Advisory: I would not retrofit the nine existing sites in this task, but adding the shared helper here rather than a sixth copy is strictly less new code.

**4. Minor — `CWF::Validate::Templates` now depends on both modules where one would do.**
`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Templates.pm:24-25` imports `supported_types` from `CWF::WorkflowFiles::V21` and separately loads `CWF::WorkflowFiles` for `phase_entry_name`. Since the diff makes `V21::supported_types` a bare passthrough to `CWF::WorkflowFiles::supported_types` (`V21.pm:93-94`), taking both names from `CWF::WorkflowFiles` drops a module from this validator's chain and one `use` line. It needs `supported_types` added to that module's `@EXPORT_OK` (`WorkflowFiles.pm:57-58` currently exports only the two new names), so it is two lines net, not a clear win — reported for completeness, not pressed.

## Watch item, not a finding

`$TEMPLATES_DIR` at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles/V21.pm:56-59` hand-counts `'/../../../templates'`, which is the second instance of the `dirname(__FILE__)`-to-`.cwf/` idiom in the tree (the first is `$MARKDOWN_READER`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm:512-513`, at a different depth). Two is not yet duplication under the Rule of Three, so I am not calling it — but note that the depth got written wrong in the plan and was only caught during exec (recorded in `f-implementation-exec.md` § Step 3, deviation 1), which is precisely the failure a shared `cwf_root()` in `CWF::Common` removes. If a third `..`-chain appears, that is the moment.

Everything above is advisory; nothing here blocks.

```cwf-review
state: findings
summary: a second temp templates-tree builder duplicates the existing one, three hand-rolled entry blocks bypass it, and a ten-name phase-list fixture literal is never read by its only test
```