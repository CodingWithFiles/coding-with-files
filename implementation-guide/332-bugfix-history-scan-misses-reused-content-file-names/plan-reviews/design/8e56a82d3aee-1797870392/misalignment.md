<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 332
     Window start: 8e56a82d3aee8a36d8fd8d6bfc8ebca4fb19923f   Run key: 8e56a82d3aee-1797870392
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor (security lens: important); same as security-1, with the existing directory argument of pinned_git (Correct)

I checked the plan against the scanner source, the requirements, the alignment set and other git-listing code in `.cwf/lib` and `.cwf/scripts`. The alignment set has `dropped: 0` and `defects: 1`: the `applies-when` text of `central-template-pool` was truncated. That entry covers templates and phase sets, so the defect does not affect this plan.

**What is aligned**
- **Reuse:** the plan extends `tree_entries`, `scan_blobs`, `scan_batch`, `scan_file` and its masking. It adds no parallel walk, and it says which existing parsers go.
- **Parsers elsewhere:** `CWF::Seal::bookkeeping_offenders` and `CWF::Upstream::_tree_entries` also parse raw or tree listings. They are private, only a few lines long, and return different shapes. Both already fail on an unreadable record, so D3 matches existing practice. Extracting a shared parser is not worth it.
- **Git options:** `--no-relative` already has a precedent in `CWF::PhaseSetHistory`, and `--full-tree` in `CWF::Seal`.
- **Conventions that apply:** `docs/conventions/git-path-output.md` (`-z`), `docs/conventions/perl.md` and `.cwf/docs/conventions/hash-updates.md` (hash in the same commit, set in b-) are respected or not contradicted.
- **Dead-code heuristics:** the entry collector has two callers (the commit walk and the ref trees), and the raw change reader has two (staged and history). Neither is a single-callsite abstraction.

I read only the start of the `t/cwf-privgrep.t` history and none of the other three source histories. No conclusion here depends on them.

## Findings

1. **D4 closes the subdirectory case with per-command options, which cannot cover the index listing; `pinned_git` already takes a directory that would**

   Where: D4 (Decision, "closing them takes one option in each place", and "Trade-offs: none found"); Data Flow items 2 and 4.

   - **The gap:** D4 names options for the raw listings and for tree listings. The tree reader also reads the index, through `git ls-files -s`, for `tree` with no revision, for `baseline`, and for the default acceptance record. `ls-files` has no `--full-tree`; its `--full-name` changes only how paths are printed, not which are listed.
   - **Checked:** in `.cwf/docs/skills`, `git ls-files -s` listed only the 12 files there. Asking for the root `CLAUDE.md` by name returned nothing. A `:/` pathspec does not help either, because `pinned_git` sets `--literal-pathspecs`.
   - **The effect:** after this change, a `tree` scan run by hand in a subdirectory would still skip the rest of the repository without a word. It would also miss `.privgrep-allow`, although repository rules would now be found. Data Flow item 2 says only "revision", which hides the index case.
   - **What to do:** use the existing abstraction. `CWF::Common::pinned_git($git_root, @args)` runs git from the directory it is given, and other callers pass the repository root. The scanner passes `'.'` in `git_ok` and `tree_entries`. Passing the top directory there (`user_locations` and `baseline` already look it up) covers the raw, tree and index listings in one place, and `--no-relative` and `--full-tree` are no longer needed. Fall back to `'.'` when there is no work tree. The `files` and `message` commands must keep reading their paths from the caller's directory. The option that stops git ignoring submodules is still needed.
   - **Otherwise:** if the per-command options stay, D4 should say that the index listing remains limited to the current directory.

   This is minor because CwF itself runs the scanner from the top.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the planned git options cannot stop an index listing being limited to the current directory, so a hand-run tree scan in a subdirectory still skips files silently; running git from the repository top through the existing pinned_git directory argument covers every listing
```
