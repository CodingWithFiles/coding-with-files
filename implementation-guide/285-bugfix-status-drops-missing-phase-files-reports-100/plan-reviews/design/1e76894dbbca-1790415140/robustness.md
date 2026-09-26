<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 285
     Plan revision: 1e76894dbbca78d3f5103e1c20923bdea0638539   Run key: 1e76894dbbca-1790415140
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 overwrite of a semantically bad record: applied — skip on reader state ≠ absent (D7); test in e-.
- 2 reader malformed ⊇ writer loose: applied — one loose regex shared by reader and writer (D1).
- 3 unreadable plan file: applied — reader never throws; unreadable → malformed (D1); mode-000 test in e-.
- 4 symlinked a-task-plan.md falling through: applied — plan file chosen by directory entry (D2).
- 5 lstat-then-open race: applied — O_NOFOLLOW open + fstat regular (D1).
- 6 missing task number in carp: applied — the `task <num>: ` part is left out (D2).

Robustness review of the Task 285 design plan (round 2): `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/c-design-plan.md`

**What I checked.** I read the design against:
- `.cwf/lib/CWF/TaskLayout.pm`: `resolve`, `compare`, `_carp_once`
- `CWF::TaskState::_task_reference_set` and the anchor regexes it is called with
- `CWF::WorkflowFiles::template_version`
- `template-copier-v2.1`: `copy_templates` and its refusal path
- the tree's 289 plan files. All 27 `a-plan.md` and 262 `a-task-plan.md` files have a `## Task Reference` section and a matching `**Template Version**`, so the D7 read-back will not stop on a missing header. No directory holds both plan files, and there is no migration tool.

**Prior reviews.** Both markers name robustness.
- Prior design round: findings 1, 2 and 5 are moot now that the cutover is gone. Findings 3 and 4 are applied (D6's condition, and the `no parseable status` reason). Finding 6 is applied (the FR9 consumers table).
- Requirements review: its five findings are carried into D2's well-formed rule and D7's skips, report and git cross-check. Downstream projects and dropped phases are covered by b- FR13 and FR11's accepted consequence, so I do not raise them.

**Findings**

1. **D7 can overwrite an existing record, which FR12 forbids.**
   - The "already has one" skip depends on `resolve` answering `source => 'recorded'`.
   - A record can have the right line shape but fail D2's well-formed rule, for example out of order, or naming a phase outside the set. `resolve` then answers `source => 'template'`, and the tool treats the task as unrecorded.
   - `_task_reference_set` finds the existing strict-shape line and replaces it. The read-back then passes, so nothing stops.
   - Fix: base the skip on `recorded_phase_set`'s `state`. Anything other than `absent` is skipped and reported, and `resolve`'s `source` is not the test. Add a test: a shape-valid, semantically malformed record survives a `--write` run unchanged.

2. **D1: the reader's "malformed" test has to match at least everything the writer's loose pattern matches.**
   - `_task_reference_set` also replaces an in-section line that matches its loose regex (`$loc->{in_idx}`).
   - Suppose the reader counts a near-miss as `absent`, for example `- **Phase set**:` or a trailing-junk variant. The backfill then writes, and the writer silently replaces the user's line.
   - Fix: specify one loose pattern for `Phase Set`. Use it both as the reader's malformed detector and as the `$loose_re` passed to the writer, so "absent to the reader" implies "no in-section line for the writer to replace".

3. **D1/D2 do not say what happens when the plan file cannot be read.**
   - `recorded_phase_set` has three states: `recorded`, `absent` and `malformed`.
   - An `open` failure, or a decode failure, after a successful `lstat` is not assigned to any of them.
   - `template_version` already folds "unreadable" into undef. Folded the same way, a readable-but-flaky file would silently switch between the record and the default.
   - `resolve` also has a contract that it never throws. A `die` inside the new read would break that contract for the gate and for eleven consumers.
   - Fix: say that the read never throws, and state the answer for an unreadable file, for example `malformed` with the D2 `carp`, and never `recorded`. Add a test with a mode-000 plan file.

4. **D2: the plan-file precedence is ambiguous when `a-task-plan.md` exists but is not a regular file.**
   - The text says "a regular `a-task-plan.md`, else a regular `a-plan.md`". Read literally, a symlinked `a-task-plan.md` makes `resolve` fall through to a regular `a-plan.md` and use its v2.0 record.
   - That contradicts the next bullet, which says such a directory "gets D3's default".
   - Fix: choose the plan file by whether a directory entry exists. Any entry at all for `a-task-plan.md` means it is the only candidate; if it is not regular, use D3. `a-plan.md` is consulted only when `a-task-plan.md` has no entry.

5. **D2 (minor): `lstat` followed by `open` does not guarantee that "a symlinked plan file's target is never read".** The entry can be swapped between the two calls. Either open first and compare `stat $fh` dev/ino with the `lstat` result, or scope the claim to "not a symlink at the time of `lstat`".

6. **D2 (minor): the `carp` text needs `<num>`, but the task number can be missing.** `resolve` accepts a caller-supplied type, so it can reach the record path for a directory that `parse_dirname` rejects. State the wording for that case, for example leaving the number out. It must not interpolate anything else, which keeps `_carp_once`'s rule that its message text contains nothing taken from the filesystem.

Otherwise the design holds up on robustness:
- FR2 precedence comes from statement order.
- The D6 warning is gated on exactly the cases where zeros were appended.
- `lstat` is used for membership and `-f` only for discriminating.
- A partial copier failure leaves a record that names the unwritten files, which counts them missing (visible, not hidden).
- The backfill is dry-run first, idempotent, and stops on a read-back mismatch.

I did not read the supplied source histories; none of these findings depends on history.

```cwf-review
state: findings
summary: the backfill decides "already recorded" from the resolver's answer, so a shape-valid but semantically bad record is silently overwritten; the record reader's malformed test must cover the writer's loose match; unreadable plan files, a symlinked v2.1 plan file falling through to a v2.0 one, and an lstat-then-open race are unspecified
```