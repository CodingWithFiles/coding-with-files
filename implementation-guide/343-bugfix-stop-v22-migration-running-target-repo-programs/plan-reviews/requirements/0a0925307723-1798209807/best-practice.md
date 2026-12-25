<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 343
     Window start: 0a092530772366ea349e2afe7d9f03358ca9174f   Run key: 0a0925307723-1798209807
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; as robustness-3's first part (Correct)
- best-practice-2: applied — minor; as misalignment-1, with the submodule row's "Today" qualified the same way (Correct)

## Scope

I reviewed the plan as it stands, using the changeset and last round's report for this lens as context.

**Sources read this round**
- **requirements**: all seven topic files in `~/analysis/requirements-best-practice/best-practice-analysis/` (not the glossary or bibliography).
- **software-design**: `existing-systems.md`.
- **claude-code**: `security-requirements.md`.
- **perl**: only the headings of `testing-debugging.md`.

I listed the file names of the golang, postgres, product-development and agentic-saas sources, and of the rest of the perl, software-design and claude-code ones. I opened none of them, judging by name that they do not bear on this requirements plan. Nothing I tried to read was unreadable.

I also read:
- the parts of `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` that check for a dirty tree, resume a stopped run and write files, plus its help
- `status_records`, `paths_differing_from_head` and `pinned_git` in `.cwf/lib/CWF/Common.pm`
- the dirty-tree and symlink tests in `t/migrate-v21-to-v22.t`

I ran no git command and no test. I did not open the `phases.md` history, because no finding turns on it.

**Last round's three findings are resolved in the current text**
- The git floor is now 2.11, tied to the status call's own flag. From knowledge, not measured, that is the right release.
- Hidden edits and mode-only changes each have a row. The reason given for accepting a mode-only change holds: `write_one` writes with `mode => 'preserve'` when the file exists.
- AC4 now asks how the survey list was made.

**Also conforms**
- FR1, FR2, FR3 and FR5 state outcomes, not mechanisms.
- FR5 is a separate requirement, as "Split Compound Requirements" asks, and AC6 makes it verifiable.

## Findings

1. **FR4's "whole rule" leaves out the resume of a stopped `--write`**
   - **What the plan does**: FR4 says the migration "refuses to write to a tree that differs from HEAD" and that its table "is the whole rule for what counts". The table refuses any tracked file whose bytes differ, and any untracked file.
   - **What it misses**: a `--write` that stopped part way, re-run at the same HEAD, meets a tree that differs from HEAD in both ways. The migration accepts that tree when every difference is its own output. `roll_back` calls `changed_paths($tree, $old)`, which leaves out paths that hold bytes the stopped run composed. It also stops skipping an ignored file at a path that run writes, so the "ignored file: accepted" row does not hold there either.
   - **Why it matters**: read literally, FR4 forbids the documented resume. AC5 keeps the existing tests unchanged, and one of them requires it ("a partly written tree is undone and redone"). FR4 and AC5 therefore conflict.
   - **Conflicts with**: `~/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md` (Unambiguous) and `elicitation.md` in the same directory ("Find What Users Rely On Before Replacing Something").
   - **Do**: add one sentence to FR4: the table applies to a fresh write, and undoing a stopped run still accepts that run's own output and nothing else.

   Grade: Correct, minor

2. **The symlink row's "Today: same" is wrong for a link under a review directory**
   - **What the plan does**: the table says a symlink whose target equals HEAD's is "accepted", and that this is today's behaviour.
   - **What the code does**: that is true only outside the phase and review files. For those, `changed_paths` passes the path to `paths_differing_from_head`, which counts anything that is not a regular file at HEAD as differing. A committed symlink at `plan-reviews/design`, or in place of a phase file, is therefore refused today by the clean-tree check, if the run gets that far.
   - **Why it matters**: the existing test "a symlinked review directory stops the write" commits such a link and expects a non-zero exit. If the row is implemented as written, the clean-tree check no longer stops that tree. The directory walk in `write_one` should still refuse to write through the link, but only after the `writing` record is on disk. A clean refusal could become a stopped run. I read this from the code and did not run it.
   - **Smaller case of the same kind**: a clean submodule under a review directory is also refused today, although that row says "accepted when clean". The planned result is a refusal anyway, so only the "Today" cell is off.
   - **Conflicts with**: `~/analysis/requirements-best-practice/best-practice-analysis/domain-properties.md` ("Check Each Domain Property Against the World Before Relying on It").
   - **Do**: limit the accepted symlink row to links outside the phase and review files, and add that a link in place of a phase file or anywhere under a review directory is refused, as today. Qualify the submodule row's "Today" cell the same way.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the dirty-tree table claims to be the whole rule but would forbid resuming a stopped --write, which existing tests require; it also says a committed symlink matching HEAD is accepted today, though one under a review directory or in place of a phase file is refused, so a clean refusal could become a part-way stop
```