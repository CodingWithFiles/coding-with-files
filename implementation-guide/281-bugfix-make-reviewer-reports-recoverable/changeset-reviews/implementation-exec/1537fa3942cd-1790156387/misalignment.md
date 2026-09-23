<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 281
     Review anchor: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f   Run key: 1537fa3942cd-1790156387
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: Task 281, implementation-exec (round 2)

**The set is degraded.** Its header shows `defects: 1`: `central-template-pool` has a truncated applies-when (`applies-when-truncated`). Its visible trigger is template or phase-set changes, and this changeset touches neither, but the missing tail could not be judged. `wf-phase` was withheld by the Applies-to filter and was not checked.

**Which entries applied:**
- `.cwf/docs/conventions/hash-updates.md` — honoured.
  - All 10 changed `.cwf/` files have refreshed digests.
  - `CWF::ReportPreserve` is registered without a permissions key, like its sibling lib modules.
  - `security-review-classify` is back to its HEAD digest.
- `docs/conventions/perl.md` — honoured.
  - `use utf8;` is present in the new module.
  - All modules used are core (Digest::SHA, Encode, Cwd, File::Path, Fcntl).
  - `split /^/` is used only to classify and discard lines.
- `.cwf/docs/conventions/tmp-paths.md` — honoured. The capture record path comes from `_scratch_levels`/`_family_file`, not built by hand.
- `.cwf/docs/glossary.md` — honoured. The diff uses the existing terms "preserved report", "acknowledgement", "run marker" and "launch ledger", and adds "capture record" rather than coining a second name.
- `docs/conventions/cross-doc-references.md` — one divergence (finding 2).

Nothing else in the set was triggered: no shell command lines, git path listing, worktree, template, commit or subagent-grant changes.

**What round 1 raised, and whether it is fixed:**
- The `State:` line is now in plan-review.md's header block. Fixed.
- The disposition helper now cites `_over_cap_of` at its new home and matches its shape (O_NONBLOCK plus the regular-file test). Fixed.
- classify now reuses `preserved_report_path`/`preserved_run_dir` instead of re-spelling the layout. Fixed.
- `preserved_state` sits beside `compose_header` as the one reader of the line it writes. The ledger and the capture record share one bounded reader (`_read_bounded_text`), and no compactor was copied. Fixed.
- The three leftover `_task_tree_name` copies are backlogged. Acknowledged.

The test isolation in `t/report-preserve.t` (a temp repo per case, so each gets its own scratch parent) is the same pattern `t/review-report-preserve.t` uses.

### Findings

1. **`read_regular` is described as the one reader, but the run marker is not read through it.**
   - Its comment (`.cwf/lib/CWF/Common.pm`, new `sub read_regular`) says it is "the one reader for every file an adversary can plant at a predictable path: reports, preserved copies, and the scratch-parent records". Step 9 of `f-implementation-exec.md` says "Every reader now goes through one function".
   - `read_run_marker`, in the same module (`.cwf/lib/CWF/Common.pm:957`), still has its own `sysopen(O_RDONLY|O_NOFOLLOW)` with no O_NONBLOCK and no regular-file test on the handle.
   - The marker is a scratch-parent file at a predictable name. `capture_report` reads it on every hand-back, in the same unsandboxed hook this task hardened against FIFOs.
   - BACKLOG.md:2768, "Changeset-review capture hardening", item 1 ("A FIFO at the marker path stalls the fail-open hook"), asks for exactly this fix, and the shared function now exists.
   - Options:
     - route `read_run_marker` through `read_regular` and decode, which also closes that backlog item; or
     - narrow the comment and the f-file wording so they stop claiming full coverage.

   Doing the first widens scope slightly, so it is a decision for you.

2. **A reference in plan-review.md mixes the two citation forms.**
   - `.cwf/docs/skills/plan-review.md:726-727` writes `` `security-review.md` § [Preserving the reports](security-review.md#preserving-the-reports) ``, which is the retired `§` form wrapped around a markdown link.
   - `docs/conventions/cross-doc-references.md:23-31,45` says the `§` form is retired and new references should use the link form alone.
   - This is the only such hybrid under `.cwf/docs`. The link by itself is enough.

3. **(Low, optional) `append_diagnostic` now writes a record other code depends on.**
   - The capture record is written through `CWF::Common::append_diagnostic`. That function's name and contract ("FAILURE IS SWALLOWED BY DESIGN… The trace is best-effort") describe a diagnostic log.
   - The new comment admits one caller now checks the return value.
   - Reusing its O_APPEND/O_NOFOLLOW/O_NONBLOCK handling is right. The mismatch is only in the name, so a later caller reading "diagnostic" could treat a failed append as harmless.
   - A small `append_record` alias, or a sentence on the capture-record section pointing at it, would settle it. Leaving it as is is also defensible.

```cwf-review
state: findings
summary: the new shared FIFO-safe reader claims to cover every scratch-parent file but the run marker still has its own non-FIFO-safe open, leaving the backlogged marker-FIFO hook stall unfixed; one new doc reference mixes the retired § form with a link
```