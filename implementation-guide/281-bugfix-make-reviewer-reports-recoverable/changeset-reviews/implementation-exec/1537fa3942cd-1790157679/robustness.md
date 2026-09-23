<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 281
     Review anchor: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f   Run key: 1537fa3942cd-1790157679
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review of the Task 281 implementation-exec changeset.

**What I checked.** I read the production diff in full: `CWF::Common` (the `_append_line` split, `read_regular`, `read_context_block`, the capture-record subs), `ArtefactHelpers::begin_review_run`, the new `CWF::ReportPreserve`, the `ReviewCapture` provenance, move-aside and preserve-at-hand-back code, `SecurityReview::classify_dir`, and the two helper scripts. I checked them against the existing code: the whole of `atomic_write_text` and `begin_review_run`, `classify_text`'s single-block versus last-wins semantics, `parse_run_marker`, `run_marker_family_for_phase`'s context behaviour, the stale gate in `capture_report`, and every `classify_dir` call site (all now pass `run =>`, and none still passes the old `run_epoch`).

**What holds up.**
- The octet discipline is consistent. `atomic_write_text` writes `:raw`, `read_existing` and `read_regular` return raw bytes, and both the digest and the verify step hash the same octets, so non-ASCII reports are safe.
- Message-mode `findings` implies file-mode `findings`. `_copy_verdict` therefore cannot raise a false tamper warning on a copy made at hand-back.
- The rule "unreadable record means provenance unknown, never a plant" is applied the same way in the hook and in classify.
- `_in_run_dir` restores the working directory on every path. The walk down to the run directory is bound to each directory's identity, and concurrent `mkdir` of the same directory is tolerated.
- The FIFO, symlink and short-read defences are now in one place (`read_regular`).
- Preserving at hand-back cannot block the hand-back: it runs inside an eval and only logs on failure.

**Findings**

1. **The capture record is emptied before the marker is written, and a failed marker write is not undone** (`ArtefactHelpers.pm` step 2a, changeset diff lines 214–228, together with the marker write that follows it).
   - The comment protects only against a *marker-text* failure. If `atomic_write_text($marker, …)` fails after the reset has succeeded, the previous run's marker is still current but its record is now readable and empty.
   - Every genuine report from that run then reads as a plant. At the next capture it is moved aside, classify marks it `untrusted` and records `error`, and the REDUCE (the preserve helper) refuses it as `source-untrusted`.
   - Fix: on a marker-write failure, unlink the record. An absent record means "provenance unknown", which is the safe outcome.

2. **A failed append to the capture record throws the report away** (`ReviewCapture.pm` diff lines 1265–1277).
   - When the record is a readable regular file but cannot be appended to (EACCES, EROFS, a 0400 chmod), or `capture_record_line` refuses, the capture returns *before* the report is written. The report then exists only in the transcript.
   - Classify later sees nothing for that lens, so it is recorded `missing` and then `capture-absent`, which the preserve helper describes as a terminal state the closure gate does not require corroboration for. A `findings` verdict is silently turned into an absence, marked only by a hook warning.
   - Writing the report anyway fails safe: it classifies `untrusted` and records `error` (loud), and its bytes survive in scratch.
   - A same-uid `chmod` on the record is enough to trigger this for every lens.

3. **A preserved `error` copy with no scratch report is recorded as `missing`** (`SecurityReview.pm` diff lines 1558–1571).
   - `_copy_verdict` returns undef for a copy that declares `State: error` ("scratch decides"). With `$copy_only` set, the next line then skips the lens, so it becomes `missing`, and a re-run of the preserve helper records `capture-absent`.
   - This is not the accepted limit ("an `error` lens whose scratch copy is reaped **before** this step"). Here the preserve step has already run and the `error` evidence is on disk, but it is discarded.
   - "Scratch decides" exists to allow an upgrade, and with no scratch report there is nothing to upgrade to. Fix: when `$copy_only` is set and the copy declares `error`, record `error`.

4. **A previous run's report from the same second is moved aside as a plant** (`ReviewCapture.pm` diff lines 1224–1243).
   - The capture stale gate is deliberately strict (`mtime < epoch`). A previous run's report whose mtime equals the new run's epoch is therefore not dated out. It goes on to the provenance check against the just-emptied record and is moved aside with a tamper line.
   - That contradicts the comment claiming a previous round's report "never raises a false tamper line". Classify's `<=` would have dated it out. The window is small, but the log line would be a false tamper signal.

5. **The hook has no size bound on these reads** (advisory; `read_context_block` in `Common.pm`, and `read_existing`, which calls `read_regular` without `max`).
   - The hook now reads the changeset artefact's head block at every `findings` hand-back (through `_over_cap_of`). `<$fh>` has no length bound, so a large file with no newlines planted at that path is read entirely into memory by the unsandboxed hook.
   - `O_NONBLOCK` was added precisely so a planted FIFO cannot stall this hook, and an unbounded read is the same class of stall.
   - The attacker must be same-uid, so this is low severity. A byte cap on the first and head-block lines would make it consistent.

Note, not a finding: in a run that spans the upgrade, preserved copies written by the old helper have no `State:` line, so `_copy_verdict` records them `error`. That fails safe and is loud.

These findings are advisory; you decide what to act on.

```cwf-review
state: findings
summary: a failed marker write after the capture-record reset makes the prior run's genuine reports read as plants; a failed record append drops the report so a findings lens ends capture-absent; a preserved error copy with reaped scratch reads missing
```