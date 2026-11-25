<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 312.4
     Window start: 96c1b7a6b54c48d5eb11a6fcdd473ca6cc7373d3   Run key: 96c1b7a6b54c-1795610968
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the committed read uses this worktree's `--show-toplevel`, and the measure runs from the caller's cwd with no `chdir` (Correct)

## What I checked

I read the whole changeset. I then read the code it relies on in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`: `capture_git` and `capture_git_soft`, `resolve_anchor_recorded` with its notes, `count_production_lines`, `doc_pathspec`, `declared_rules`, `derived_stub_rules` and `upstream_rules`. I also read `CWF::Upstream::classify`, `CWF::IO::read_text` and `capture_cmd`, `CWF::TaskState::status_of_lines`, `CWF::MarkdownParser::section_bounds` and `fence_map`, `CWF::TaskLayout::resolve`, `CWF::Common::find_git_root`, and how `plan-round-resolve` reads a committed status as a comparison.

What holds up:

- **Running `--measure` early.** `measure_and_exit` runs before the round stop, the scratch directory and the private index. Every file-scoped value it uses (`$top`, `$wt_top`, `$rel_task_dir`, `$task_info`, `$phase_file`, `@NO_HOOKS`, `$SAFE_RULE`) is assigned before line 474. Nothing on that path writes to stdout, so the one-line contract holds; config and base-path diagnostics go to stderr.
- **Measure outcomes.** Each `resolve_anchor_recorded` note maps to a token. `anchor-unreadable` exits 1 and so becomes `helper error`. An f- file on disk but never committed reaches the empty-end branch, which TC-3 covers. A failed `merge-base`, a malformed `log`, or a failed count (`capture_git` exits 1) all exit 1. Nothing degrades to a silent zero.
- **The end check.** I checked whether `$start eq $end` can ever fire. A start that touches f-'s file is refused as `anchor-too-new`, so the two cannot be equal today. `--is-ancestor X X` returns 0, so without the check an equal pair would print `measured 0`, a false `within`. The check guards against a future change to the freshness rule, so I do not count it as a finding.
- **The refactor.** `assemble_rules` keeps the normal run's order (classify on `write_tree()`, then rules, floor and specs) and passes undef as `$match_end`. `@cap_only_rules` and the floor hashes have no reader outside it. Passing a commit rather than a tree as `end` works for `classify`, whose `diff-tree`, `ls-tree` and `<rev>:path` calls all accept a commit.
- **`cwf-exec-size` parsing and outcome.**
  - The d- parse is strict, whole-string, fence-aware and CRLF-tolerant.
  - The measure parse anchors on `\A…\n\z`, so a valid line followed by an extra line becomes `helper error` (TC-8).
  - `cat-file -e` codes 1 and 128 mean the file is absent, as in `plan-round-resolve`. An unknown status gives `f- not closed`.
  - The outcome uses integer arithmetic (`2m <= 3e`), and expected 0 is handled.
  - Every block outcome exits 0.
- **Accepted, not counted as findings.** A g- commit that touches f-'s file widens the window. This was raised at design, is documented, and the printed sha range shows it. A d- file that is not valid UTF-8 reads as `d- missing`, a mislabelled cause but not a fragile path.

## Findings

1. **`cwf-exec-size` changes into the main checkout, so in a linked worktree both git reads use the wrong HEAD**

   `f_closed` and `measure` (diff, `cwf-exec-size` lines 212 and 225) both pass `chdir => $root`, where `$root` comes from `find_git_root()`. Its own header says that in a linked worktree this is the main tree root, not the worktree. So from a worktree, `git cat-file … HEAD:<rel>` reads the main checkout's HEAD. The `security-review-changeset --measure` child then runs `rev-parse --show-toplevel` from there, so it measures the main checkout's HEAD as well.

   `security-review-changeset` deliberately separates `$wt_top` (git operations, "the tree under review is this one") from `$top` (path stripping). This helper's subprocess calls undo that separation. Git cannot check out one branch in two worktrees, so the likely result is a misleading `no comparison: f- not closed` or `anchor rejected` for a closed f-, rather than a wrong number. That is fail-safe, but wrong.

   Fix: drop `chdir` from both calls. `HEAD:<path>` is always resolved from the repository root, not the cwd, and the child finds its own worktree top. This matches `plan-round-resolve`, which does the same `cat-file -e` / `cat-file blob` read without `chdir`. Nothing is lost.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the size helper runs its committed-status read and the measure subprocess from the main checkout, so in a linked worktree both read the wrong HEAD and report a misleading no-comparison cause
```