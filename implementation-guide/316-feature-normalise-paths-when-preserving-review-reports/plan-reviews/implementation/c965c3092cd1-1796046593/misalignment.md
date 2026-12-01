<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 316
     Window start: c965c3092cd11db5019e2023557497ed713febf9   Run key: c965c3092cd1-1796046593
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- misalignment-1: applied — `$REALPATH` dropped; realpath failures are driven by `$CWF::Common::SCRATCH_BASE` and `$HOME_OF` under a missing parent (a missing last component alone resolves, as the improvements reviewer observed, so the parent is what is made missing) (Simple)

Misalignment review of the d- plan for Task 316 (implementation)

What I checked:
- The plan against c-'s D1–D9.
- Against the current code: `scratch_parent($root)` at `Common.pm:135`, `encode_project_dir` at `ActiveHours.pm:54` with its importer at line 374, `preserve_lens` and the `(undef, $cause, $detail)` refusal tuples in `ReportPreserve.pm`, and the helper's root, summary, divergence and `preserve_lens` call sites.
- Against the alignment entries that apply: `hash-updates.md`, `perl.md`, `tmp-paths.md`, `glossary.md`, `cross-doc-references.md` and `standing-requirements.md`.

Mostly it lines up with what already exists:
- The encoder moves to `CWF::Common` with no re-export.
- The rewrite sits in the one writer.
- The locations come from the existing `scratch_parent` and `find_git_root`.
- `<scratch>` is already the placeholder CwF's helpers use, e.g. `plan-mechanical-check:35` and `alignment-resolve:71`.
- The four hashes are refreshed in the same commit.
- Only core Perl is used (`Cwd`, `getpwuid`).
- The refusal tuple matches the module's existing convention.

The helper line references are slightly off (summary read is 244, the divergence refusal is around 307), but each is named by its role, so this does not affect alignment.

The changeset window holds only plan files: c- and d-, with the review records and phase stubs excluded. There is no code to apply a changeset rubric to.

The alignment set reports `defects: 1`, a truncated `applies-when` on `central-template-pool`. That entry does not apply to this change, so nothing is lost.

## Findings

1. **The `$REALPATH` code-ref seam is not needed; the existing `$SCRATCH_BASE` seam and the planned `$HOME_OF` already reach every realpath case**
   Where: d- Step 3, the last `private_locations` bullet; Test Coverage, Unit (`private_locations`), the failing-`realpath` case.
   What is wrong: the plan adds two code-ref test seams, `our $HOME_OF` and `our $REALPATH = \&Cwd::realpath`. The codebase's existing test seams are package scalars holding data, which tests `local`-ise: `$CWF::Common::SCRATCH_BASE` (`t/common-read-free-text-file.t:29,107,172`) and `$CWF::Common::MARKDOWN_READER` (`t/common.t:427`). Nothing under `.cwf/lib` or `.cwf/scripts` declares a code-ref seam. The realpath cases can already be reached without a new one:
   - L1 realpath failure: `local $CWF::Common::SCRATCH_BASE` set to a missing directory.
   - L3 realpath failure: `$HOME_OF` returning a missing path.
   - The "realpath differs" spelling: a symlinked base, which `t/common-read-free-text-file.t:107` already builds.

   Only the user-database failure (`getpwuid` returning nothing) needs a code-ref seam.
   What to do: drop `$REALPATH`, call `Cwd::realpath` directly, and drive the realpath-failure and symlink tests through `$SCRATCH_BASE` and `$HOME_OF`. Keep `$HOME_OF`. What is lost: nothing, because every listed case stays testable.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: plan adds a code-ref seam over Cwd::realpath that no test needs — the existing localisable scratch-base variable and the planned home-lookup seam already reach every realpath failure and symlink case
```