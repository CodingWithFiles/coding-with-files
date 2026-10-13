<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.2
     Review anchor: eb2b5a359c9e605c308b684b014b2c11096a98cd   Run key: eb2b5a359c9e-1791651586
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Robustness review: Task 302.2 implementation-exec changeset**

**What I checked**
- The new record readers and writers in `.cwf/lib/CWF/TaskState.pm`, `.cwf/lib/CWF/Common.pm` and `.cwf/lib/CWF/ReportPreserve.pm`:
  - round compose/parse, `round_record_read`, `phase_round_records`, `round_record_of_wf`
  - `review_record_masked`, `context_records_of`, `preserve_round` and `_write_once`
- The round path in `review-report-preserve`, the waiver-end path in `cwf-record-code-review-disposition`, and the `masked=` capture in `plan-mechanical-check`.
- How the record writers actually emit lens sections, from `.claude/skills/cwf-implementation-exec/SKILL.md` lines 87-118, `.claude/skills/cwf-testing-exec/SKILL.md` line 87 and `.cwf/docs/skills/plan-review.md` lines 27 and 626-633.

**What is sound**
- Most failure paths fail closed, with named causes:
  - identity is validated before digesting;
  - lstat-before-enter tells ENOENT apart from a symlink or read error;
  - duplicate records are reported before truncation;
  - the round is written only after every lens's staging is verified;
  - an occupant is never overwritten (symlink vs differing bytes are split into two causes);
  - the waiver checks that the artefact is this task's and that its end tree exists.
- `preserve_round`'s `$r[3]` is always set on the `destination-exists` path, because `_write_in_run` passes `_write_once`'s return through unchanged. `reviewers_launched_get` always returns an arrayref, so `@$roster` cannot crash.

**Findings**

1. **The lens-set check rejects a section the skills require for a lens that was never launched** (`TaskState.pm` `round_record_of_wf`, diff lines 1042-1055; `review_record_masked`, lines 1188-1193).
   - The exec and plan skills record a Best-Practice section with no agent launched when best-practice-resolve returns count 0 (`no findings: no applicable best practices`) or exits 1 (`error: …`). The exec Misalignment section works the same way when alignment-resolve exits 1.
   - The skills state "every one of the five sections is always emitted", while the `Reviewers launched` roster (and so the round's lens set) lists only the lenses actually launched.
   - So the check at line 1050 (`grep { !$launched{ lc $_ } } keys %$states`) returns `lens-mismatch` for every such round in f, g and d. In g, where the lens set is just Security plus Best-Practice, this covers every round with no applicable best practices. Test TC-2.5 (`roster => 'security'` → `lens-mismatch`, diff line 4895) pins this exact legitimate shape as a refusal.
   - The mask has the same blind spot: it leaves an unlaunched lens's section in the hash. For a d round with Best-Practice skipped, the `masked=` identity taken at plan-mechanical-check time (before the block exists) cannot equal the post-round mask, because the Best-Practice heading, State and qualifier lines remain.
   - Effect: 302.4's gate will refuse legitimate rounds. The check came from a round-3 security finding, so this is a robustness-vs-security tension for the owner to decide. One option is to accept or mask an unlaunched lens section only when it holds the direct-record form (a qualified `no findings` or `error` with no `Report:` line).

2. **A tampered or edited round record is reported as a diverged verdict, with advice that hides the tampering** (`review-report-preserve` `record_round`, diff lines 2159-2180; `ReportPreserve.pm` `preserve_round`, lines 622-624).
   - When `round_record_read` fails with `digest-unverified` or `phase-mismatch`, the reason is discarded. The helper re-composes, `_write_once` finds a readable file with different bytes, and the result is `round-diverged`.
   - Its advice is "this round already recorded a different verdict; run a new round". An edited or transplanted record is a provenance signal, the same kind as `round-untrusted` ("do not re-run to clear it, report it to the owner"). Here the operator is told to re-run past it.
   - The read's reason is already available at the call site and could pick `round-untrusted` (or a separate cause) for a record that is there but does not verify.

3. **Minor: some refusals name the wrong fault.**
   - `cwf-record-code-review-disposition` (diff lines 1701-1705): when `capture_git` returns undef or 127 (git failed to fork, or the chdir failed), the helper reports "names no tree in this repository" and advises regenerating the artefact. The input is blamed for an environment fault.
   - `_round_parse` (lines 939-941): if `_task_num_of_path` cannot parse the task directory (`$num` undef), the result is `digest-unverified`, not a "no identity" reason.
   - Both still fail closed; only the diagnosis is off.

```cwf-review
state: findings
summary: round lens-set check and review-record mask reject the skill-mandated section for an unlaunched lens (skipped best-practice), so legitimate f/g/d rounds read lens-mismatch and the d masked hash cannot reproduce; an edited round record is reported as a diverged verdict with re-run advice
```