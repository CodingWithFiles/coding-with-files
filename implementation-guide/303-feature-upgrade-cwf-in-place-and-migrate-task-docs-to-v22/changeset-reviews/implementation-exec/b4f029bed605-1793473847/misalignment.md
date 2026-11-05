<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303
     Window start: b4f029bed6055b57888cec2939006e2390739828   Run key: b4f029bed605-1793473847
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed the changeset against the 14-entry alignment set. The set's header shows `dropped: 0` and `defects: 1`, the defect being a truncated `applies-when` on `central-template-pool`. That costs nothing here: the change touches no template and no phase set. I read the previous round's misalignment report (its marker names the misalignment lens) and checked each of its findings against the files as they stand now.

**Previous-round findings**
- **Record path built in several places**: mostly fixed. `record_rel` now builds the path in all the places that read it: the stopped-write message, the report line, `owner_confirms` and `record_state`. One place remains (finding 2 below).
- **Prose lines past wrap width**: the f- file paragraph is fixed. `docs/conventions/perl.md` still has the problem, now on the newly added sentence (finding 1).
- **Stale note in `g-testing-exec.md`**: still open, carried over (finding 3).

**Conventions checked**
- **Hash refresh** (`.cwf/docs/conventions/hash-updates.md`): passes. Both hashed files edited this round, `CWF::Validate::PerlConventions` and `migrate-v2.1-to-v2.2`, have refreshed sha256 entries. `t/` files are not in the manifest.
- **Perl reuse and I/O** (`docs/conventions/perl.md`): passes.
  - `List::Util` is a core module. `List::Util::all` replaces the double-negated `grep`, which is the idiom last round's best-practice review asked for.
  - The new `open2`/`open3` branch sends a literal-program list through the existing `_runner_ok` rather than adding a parallel check.
  - The timed test uses raw `IPC::Open3`. That is justified because `run_cmd` writes all of stdin before the child starts. The raw calls are registered in `CWFTest::IOExempt` with the same per-sub, per-call regex shape as the existing entries, and the polling loop mirrors `_spawn` in `CWFTest::Fixtures`.
  - New test cases go into the existing `@fail`/`@pass` tables.
- **Doc placement** (`CLAUDE.md` § Conventions; `docs/conventions/design-alignment.md`): passes. The scanner rule is documented in `docs/conventions/perl.md`, the maintainer-facing home, beside the existing `script(1)` text.
- **Terminology** (`.cwf/docs/glossary.md`): the f- file uses "migration record", "tree" and "phase files" consistently with the glossary. No new terms.

**Findings (advisory, all low)**

1. **The new sentence in `docs/conventions/perl.md` runs past the wrap width.** In `/home/matt/repo/coding-with-files/docs/conventions/perl.md`, lines 227–228 (the sentence ending "…take the same rule. A program in a whole variable, or an element" and the following line) run well past the paragraph's width of about 80 columns. This is the same kind of defect last round flagged at line 226, now on the newly added text. Cosmetic.

2. **The record path still has a second home.** In `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, `write_record` at line 518 still passes `"$base_rel/.migrations/v2.2"` and `"$tree.md"` to `write_one` as separate strings. The f- file's claim (line 70) that "the record path has one home, `record_rel`" is therefore not quite true: a change to the location would have to be made in two places. Either derive the directory from the same source, or soften the f- note. R2/R3, optional.

3. **Carried over: `g-testing-exec.md` still describes the old fix.** In `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/g-testing-exec.md`, line 44 still says "the owner runs `--write` outside auto mode". The f- file now records a terminal confirmation with post-answer re-checks. The g- file is not in this changeset, so this can be left to the g- step.

```cwf-review
state: findings
summary: the open2/open3 scanner branch reuses the existing runner rule, the timed test's raw I/O follows the IOExempt pattern, and record_rel covers every read of the migration record path; minor leftovers: the record writer still builds the record path separately, the new conventions-doc sentence runs past the wrap width, and the testing-exec notes still describe the old outside-auto-mode fix
```