<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 312.1
     Window start: 6f1f35e6eb90a2122a48e44810492c8abd78d0f1   Run key: 6f1f35e6eb90-1795564273
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied. Both citations are now `[Applying the model](../../conventions/standing-requirements.md#applying-the-model)`, which the convention asks for in new references. That gives up SectionRefs checking for these two; the anchor was checked by hand against line 48.
- misalignment-2: applied. All four pointer comments backtick their filename.

Misalignment review, task 312.1, implementation-exec (first round)

Note on the alignment set: it shows `defects: 1`. The `central-template-pool` entry's applies-when text was truncated. I treated the entry as applying, because this change edits pool templates. `filtered: 1` (decimal numbering) is not relevant here. `dropped: 0`.

What I checked and found clean:
- **`.cwf/docs/conventions/hash-updates.md`:** the four edited phase docs had their `sha256` entries refreshed in the same change, and their permissions were clamped back to the recorded 0400 with `fix-security`. The pool templates and the test file have no hash entries, so nothing was missed.
- **`.cwf/docs/abstractions/central-template-pool.md`:** each slot is added once, in the shared pool, and the chore route is reached through the existing symlink set. TC-P confirms that no c- file is created.
- **`.cwf/docs/conventions/standing-requirements.md`:** the phase docs point to the convention rather than restating it. The cited section "Applying the model" exists (line 48), and so does the "A task's own factors" bullet (line 60). TC-Q checks that the convention's wording is not copied.
- **Test reuse:** the new subtests use the file's existing `make_repo`, `create_task` and `section_of`, and `CWFTest::Fixtures::must_read_text`, called fully qualified as the file already does at its lines 220 and 235. They also use the existing `$REPO` and `$CONVENTION`. Nothing is reinvented.
- **Terminology:** "edit-line" already appears in `.cwf/docs/skills/security-review.md` (in its "Counting basis and cap value" paragraph), and `implementation-planning.md` defines it in place by pointing there. No new term is coined.
- **`.cwf/docs/conventions/tmp-paths.md`:** the scratch path written into e- follows the per-project parent layout.
- **Out of scope:** `docs/conventions/perl.md` does not apply, because the test is under `t/`, not `.cwf/`. The empty root dotfiles in the diff are sandbox mount artefacts, not part of the task.

## Findings

1. **New cross-file citations use the retired `§ "Heading"` form**
   - **Where:** `.cwf/docs/workflow/phases/design.md:26` and `.cwf/docs/workflow/phases/requirements.md:22`, both citing `.cwf/docs/conventions/standing-requirements.md` § "Applying the model".
   - **What the conventions say:** `docs/conventions/cross-doc-references.md` (the Task 253 paragraph) says to write new references as markdown links. The shipped `.cwf/docs/glossary.md` § "section citation" (lines 891–903) says the `§` notation is being retired.
   - **What the docs already do:** each of the four phase docs uses the link form on line 3 (`[Phases](../phases.md)`), and these two citations are the only `§` uses in those files.
   - **Suggested form:** `[Applying the model](../../conventions/standing-requirements.md#applying-the-model)`.
   - **What the change would lose:** the same convention says a link citation is not yet checked by `CWF::Validate::SectionRefs` ("until the alternation ships"), and f- Step 3 shows that check catching a broken citation in this very change. Converting trades that check for being able to follow the link. The convention still says to write new references as links; the owner decides.

   Grade: Correct, minor

2. **Template pointer comments name phase docs as bare, unbackticked filenames**
   - **Where:** `.cwf/templates/pool/a-task-plan.md.template:18` (`see planning.md, "Objectives prompt"`), `b-requirements-plan.md.template:23`, `c-design-plan.md.template:19` and `d-implementation-plan.md.template:15`.
   - **What diverges:** the existing pointer in the same a- template, at line 29, writes `` See `planning.md`, "Open-decisions gate … ``. `docs/conventions/cross-doc-references.md` asks for the inline-backtick form for paths and rejects plain-prose paths.
   - **Fix:** backtick the filename in all four comments to match line 29.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: two new phase-doc citations use the retired section-sign form where the docs already use links, and four template comments leave phase-doc filenames unbackticked unlike the existing a- pointer
```