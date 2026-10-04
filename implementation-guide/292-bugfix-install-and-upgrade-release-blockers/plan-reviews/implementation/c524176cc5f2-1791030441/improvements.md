<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 292
     Plan revision: c524176cc5f24e29432dff9f88da0b3c1ff49fb0   Run key: c524176cc5f2-1791030441
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 one insertion point after legacy detection: applied — single decision point after `:715` with an outcome table; `:741` narrowed to the `eq ''` case.

**Prior context:** I read `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md` in full. I read the previous-phase improvements report in full. Its marker reads improvements and design, so it is for a different artefact. All three of its findings show as applied in `c-`, and none has come back in `d-`:
- the grep test is now a one-off check at g-;
- `cig_software_version` is dropped;
- the base-path callers are recounted as three.

I read the head of the worktree change record. It replaces the template stub with the whole plan, so I reviewed the file itself. I did not read the six supplied source histories, because no improvements question turns on them, and none of the 21 unsupplied paths was needed.

**Checked against code:**
- `cwf-apply-artefacts` `apply_embedded_block` (`:682-759`)
- `CWF::Versioning::base_path_checked` (`:97-200`)
- `template-copier-v2.1:286-303`
- the `cwf-manage` anchors (`:494`, `:522`, `:541`, `:590`)
- the `use lib` depth in `context-manager.d/version`
- the `ArtefactHelpers.pm` exports
- the existing `t/` files the plan names

Both new test files are justified:
- No existing test covers `context-manager.d/version`.
- None of the six `template-copier-*.t` files touches base-path.

**Overall:** the plan follows a design that was already minimal. Each fix lands in its existing owner, the tests go in the existing files, and two dead constants plus one dead script are deleted. I have no premise finding. There is one small cut.

1. **Step 4 asks for the no-block insert "in both manifest branches". It is one insertion point, and it makes an existing condition dead.**
   - Where: Step 4, second checkbox.
   - In the code, the legacy detection (`:710-715`) runs before the split into the installed-entry branch (`:730`) and the no-entry branch (`:738`). The plan's own trigger is "`!defined $on_disk_block` after legacy detection", which can therefore be tested once, just after `:715`, covering both branches.
   - Once that runs, the `!defined $on_disk_block` arm of the condition at `:741` is reachable only for an entry with no sha.
   - **Do instead:**
     - Write the check once, after `:715`: sha present, then either `keep` or insert.
     - Do not edit the two branches separately.
     - Leave `:741` alone, or narrow it to the no-sha case with a comment. Do not add a second copy beside it.
   - **Trade-off:** none against it. One site is less code, and a later change to the gate or the log line cannot drift between two copies.
   - **Related test ambiguity:** the AC case "entry without sha256 + no block ⇒ prompts" only holds when an installed entry exists. With no installed entry, `:741` still inserts silently, as it does today. Say which branch the test covers. Whether no sha plus no entry *should* prompt is a question for the security and robustness lenses.

**Weighed and kept:**
- **`claude_targets_message` in Step 1.** The design said "one new library sub", and this is a second. It earns its place: two Perl callers print the same user-facing text, and settings-merge is the only one whose test checks that text. Without the shared builder, the copy in `cwf-manage` could drift without any test noticing.
- **Step 6's four-way refusal ladder in D5.** I tried to collapse it, but `base_path_checked` returns silently for both absent and non-scalar values. The copier therefore has to test presence itself, so the branches are the minimum. The legacy snake_case refusal is needed because that key is honoured today.
- **Staging `.cwf/version` at both writers in D1.** Settled at design: on update, the later write replaces the earlier one in the index.
- **The 2.2-pool test in Step 5, which copies `.cwf/{scripts,lib,templates}` into a tempdir.** The only alternative is a path-override knob, which would add shipped code for the sake of a test.

```cwf-review
state: findings
summary: plan is near-minimal; the no-block CLAUDE.md insert should be one check right after legacy detection rather than edits in both manifest branches, since that leaves the existing silent-insert condition dead and invites two copies
```