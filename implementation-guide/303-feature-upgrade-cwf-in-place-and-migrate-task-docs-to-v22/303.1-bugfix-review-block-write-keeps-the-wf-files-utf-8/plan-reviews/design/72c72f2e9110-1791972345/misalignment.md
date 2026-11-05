<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 303.1
     Window start: 72c72f2e911013ca3ca145899ea71bcf13105f72   Run key: 72c72f2e9110-1791972345
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Misalignment review: design plan for 303.1, round 8 (amendments A1–A10)**

I checked the alignment set (18 entries, 0 dropped, 1 defect: `central-template-pool`'s `applies-when` is truncated, and that entry does not apply here). The changeset contains only task docs (c-, d-, `site-inventory.md`, and the parent's a- and b-), so there are no code paths to apply the changeset rubric to.

Round 7's finding has been applied. D4 now covers every JSON decode and encode site, and D11's `io_boundary` matches `->utf8`, `decode_json` and `encode_json`.

Amendment citations I checked against the code, all correct:
- **A1:** the three dispatchers' `exec $commands{...}, @ARGV`, and `VersionRouter.pm:74`.
- **A5:** `INSTALL.md:150` says Perl 5.20+.
- **A9:** `TaskState.pm:3035`, `Common.pm:1970`, `cwf-manage:428`, the scalar `capture_git` at `plan-mechanical-check:237`, and six `_read_lines` callers including `:1913`.
- **A3:** `tool-check-seed`'s own `atomic_write` with a `link()`-based exclusive mode, and SecurityReview's self-managed stdin pipe.

A3 folds a second atomic writer and a second fork/pipe into `CWF::IO`. That is reuse, and it is aligned.

**Finding 1: A6 sends `alignment-resolve`'s field values to `display`, which contradicts D2/D5 and the alignment-review defect contract.**
- **What is wrong:** A6 says `alignment-resolve` `:372/:406/:426` "act on filenames", and that the labels shown use `display`. Only `:372` (`sanitise_label`) handles a filename.
  - `:406` (`normalise`) decodes the Index Entry `Summary`/`Applies-when` *content*.
  - `:426` (`split_globs`) decodes the `Applies-to` content.
  - All three outputs are written into the `.out` alignment set (`render()` → `atomic_write_text` at `:318`). That file decides what reviewers check.
  - D2 says `display` output is "never written to a file". D5 says text that reaches a file or decides a gate goes through `decode_text`.
  - The inventory's own row (site-inventory.md, `alignment-resolve:406`, `:426`) frames the choice as strict-plus-defect versus substitution. A6 picks neither.
- **Where:** c-design-plan.md, A6 (lines 277–280).
- **What to do:**
  1. Decode each field strictly with `decode_text` inside an `eval`. On failure, record a per-entry `defects:` reason code (e.g. `invalid-utf8`). This uses the existing channel and degradation rule in `.cwf/docs/skills/alignment-review.md` (the defect table at ~:217–229, the `defects > 0` handling at :160).
  2. Add that row to the alignment-review.md table under D13's doc list.
  3. Filename labels: match on the bytes; an undecodable label is also a defect, not `display` text in the file.

**Finding 2: A10 decomposes the task, but the plan's Decomposition Check still says it doesn't.**
- **What is wrong:** A10 splits f- into subtasks 303.1.1–303.1.3. The Decomposition Check (lines 357–365) still reads "One signal; no decomposition. D16 orders the work so each step is a green commit." A10 says it takes precedence only over D16, so the plan now contradicts itself on whether the task is decomposed. That section is where CwF records this decision, and the reason to decompose here is the Time signal (~110 shipped sites plus ~743 in `t/`), not Risk.
- **What to do:** Update the Decomposition Check: tick Time and say decomposition was chosen (owner decision, A10). Also have d- record the three subtasks in this plan the way 559cbf83 recorded 303.1/303.2 in the parent.

**Finding 3: A3's `temp_dir`/`temp_file` doesn't say how it relates to the scratch-path convention.**
- **What is wrong:** `.cwf/docs/conventions/tmp-paths.md` (applies: the change constructs temporary paths) makes `CWF::Common::scratch_parent`/`scratch_dir` "the one Perl implementation" of scratch derivation. It bases scratch on the EUID, never on `$TMPDIR`. A3 adds a second general-purpose temp-path primitive in `CWF::IO` over `File::Temp`, which defaults to `$TMPDIR`. It states neither where the files go nor how it differs from task scratch.
- **Where:** A3, second bullet (lines 261–263).
- **What to do:** State in A3 that `temp_dir`/`temp_file` are for process-private, self-cleaning temporaries only (the `cwf-manage` clone, the diff pair, tests), that task scratch stays with `scratch_dir`, and where they place files. Then a later caller won't use one where the convention requires the other.

**Minor (optional): A8 adds a second JSON writer.** `cwf-claude-settings-merge`'s `JSON::PP->new->ascii->pretty->indent_length(2)->canonical` plus `encode_text` repeats `write_json`'s encoder (`ArtefactHelpers.pm:59`, same pretty/indent/canonical settings). It would differ only by `ascii`. A `write_json(..., ascii => 1)` option would keep one serialisation shape, and the settings write would get `write_json`'s mode handling with it.

Relevant paths:
- /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/c-design-plan.md
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/alignment-resolve
- /home/matt/repo/coding-with-files/.cwf/docs/skills/alignment-review.md
- /home/matt/repo/coding-with-files/.cwf/docs/conventions/tmp-paths.md
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/ArtefactHelpers.pm

```cwf-review
state: findings
summary: the amendment routes alignment-resolve's field values (index-entry content, not just filenames) through the display escaper, though that output is written into the alignment-set file the design says display never reaches; the existing per-entry defect channel fits; the decomposition check still says no decomposition after the work was split into three subtasks
```