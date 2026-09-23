<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 281
     Review anchor: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f   Run key: 1537fa3942cd-1790153363
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I read the whole changeset, 3927 lines. The backlog-manager moves in BACKLOG.md and CHANGELOG.md are tool output, and I did not review them for reuse.

**What the diff already reuses well**
- It extracts `CWF::ReportPreserve` and removes about 300 lines from `review-report-preserve`. `compose_header`, `_over_cap_of` and `_task_tree_name` are moved, not copied.
- `_read_bounded_text` is lifted out of `read_ledger` rather than written a second time.
- It reuses the existing `atomic_write_text`, `append_diagnostic`, `path_contained`, `preserved_report_path`, `is_changeset_reviewer` and in-process `classify_text`.
- The three remaining copies of `_task_tree_name` are backlogged explicitly.

**Findings** (advisory; R3 unless marked)

1. **Three file readers of the same shape, all new or reshaped in this diff.** Each opens with O_NOFOLLOW|O_NONBLOCK, checks for a regular file through the open handle, then reads the whole file:
   - `CWF::Common::_read_bounded_text` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm:1060`)
   - `CWF::ReportPreserve::read_octets` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/ReportPreserve.pm:314`)
   - `CWF::ReviewCapture::read_existing` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/ReviewCapture.pm:230`)

   `classify_dir`'s scratch read (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/SecurityReview.pm:438`) is a fourth copy. `ActiveHours.pm:139` already had a fifth before this diff.

   They differ only in decode vs raw, size cap, mtime, and whether "file absent" is reported separately. `read_existing` cannot reuse `read_octets` for one reason: `read_octets` returns `"$!"` as a string, so "absent" is lost. One raw reader in `CWF::Common` would serve all of them if it returned `($octets, $why, \@fstat)` with `$why` separating `absent` / `unreadable` / `oversize`. Every calling module already imports from Common. `_read_bounded_text` then becomes "cap and decode" over it, and `read_existing` a thin adapter.

2. **The "is this report in the capture record" check is written twice** (R1/R3):
   - `ReviewCapture.pm` (diff ~877): `capture_record_digests` + `sha256_hex` + `grep`
   - `SecurityReview.pm` (diff ~1107-1117): the same sequence

   The code's own comments call "digest over octets, never decoded text" the load-bearing rule. A `capture_record_admits($run, $phase, $lens, $octets)` beside `capture_record_digests`, returning 1, 0, or undef with a reason, would keep the hashing in one place.

3. **`security-review-classify` copies the first half of `run_attribution`.** Diff ~1773 repeats `run_marker_family_for_phase` and the `task-([0-9]+…)` leaf regex from `SecurityReview.pm:237-247` so it can call `preserved_run_dir`. `classify_dir` then calls `run_attribution` itself, so the marker is read twice: once TTL-exempt, once at the default TTL. `run_attribution` already gained a third return value in this diff. If it returned the marker hash instead, and that were passed as `marker =>`, the regex copy and the second read would both go. `marker =>` is the option the hook already uses for exactly this reason.

4. **`capture_record_path` is a copy of `run_marker_path`** (`Common.pm` diff ~1325 vs `:821`). The only change is `{record}` in place of `{basename}`. A private `_family_file($family, $key)` would serve both, saving about 8 lines.

5. **The helper re-derives two things `classify_dir` already had.** In `review-report-preserve`'s preserved branch (diff ~1490-1540):
   - It rebuilds the copy path with `preserved_report_path`, although `classify_dir` held it in `$copy{$who}` and returns only the string `'preserved'`.
   - It re-dates scratch with a path `lstat` mtime > epoch check, although `classify_dir` dated it through fstat.

   Returning the copy path in `$res->{source}{$lens}` removes the path rebuild. Minor.

6. **Test duplication.**
   - TC-1 in `/home/matt/repo/coding-with-files/t/pretooluse-changeset-review-capture.t` (diff ~3211) defines `stop_ack`, then writes the same SubagentStop JSON inline instead of calling `stop_ack($root, 'cwf-plan-reviewer-robustness')`.
   - `/home/matt/repo/coding-with-files/t/review-report-preserve.t` adds two capture-record writers. `write_record` rebuilds the run id with a sprintf that copies `write_marker`'s format; `record_as_captured` reads it from the marker. One writer that reads from the marker would serve both.
   - `make_path_0700` in `/home/matt/repo/coding-with-files/t/common.t` is a wrapper used once.

```cwf-review
state: findings
summary: three new or reshaped O_NOFOLLOW file readers and two copies of the capture-record digest check could each be one shared function; the classify helper copies run_attribution's task parsing and reads the run marker twice
```