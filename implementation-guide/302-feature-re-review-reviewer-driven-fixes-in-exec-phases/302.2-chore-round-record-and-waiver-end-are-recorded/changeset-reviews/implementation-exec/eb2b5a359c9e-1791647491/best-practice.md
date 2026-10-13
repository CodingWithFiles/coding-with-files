<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.2
     Review anchor: eb2b5a359c9e605c308b684b014b2c11096a98cd   Run key: eb2b5a359c9e-1791647491
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Best-practice review: Task 302.2, implementation-exec

**What I checked.** I read the changeset at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.2/security-review-changeset-implementation-exec.out`. It changes Perl in `.cwf/lib/CWF/{ArtefactHelpers,Common,ReportPreserve,SecurityReview,TaskState}.pm` and in four helper scripts, two exec `SKILL.md` files, `security-review.md`, and the tests. Against it I read these sources:
- Perl best-practice analysis: `subroutines.md`, `regular-expressions.md`, `error-handling.md`, `modules.md`, `variables.md`, `testing-debugging.md` (all in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`).
- Claude Code: `/home/matt/analysis/claude-code-best-practice/explainers/skill-smells.md` and `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/hooks-design.md`.

I listed the golang and postgres source directories with Glob and did not read their contents. The changeset contains no Go or SQL files, so those sources do not apply.

**Where it is consistent:**
- **Captures:** new regexes use named captures read from `%+` (`$WINDOW_PREFIX_RE`, `$WAIVER_WINDOW_RE`, `$REPORT_TAIL_RE`; PBP #162).
- **Anchors:** whole-string matches use `\A`/`\z` and ASCII-only matches use `/a` or `/aa`. `$1` is read only after a guarded match (#149/#150/#161).
- **Composed patterns:** patterns are built from shared `qr//` parts, so the window grammar now has one definition (#164/#165).
- **Named arguments:** the new path functions take named arguments (`preserved_run_path`, `round_file_path`), which addresses the earlier plan-review finding (#116).
- **Caller faults:** these `croak` (`record_digest`, `context_records_of`). `$@` is copied into a lexical straight away (#176/#184). Only core modules are used.
- **Return value:** `return undef` in `record_identity` and similar functions is correct here despite #124. These functions are called inside argument lists (`_disposition_sealed_span(\@lines, record_identity(...))`), where a bare `return;` would shift the remaining arguments.
- **Tests:** they cover many failure cases: diverged, untrusted, field-invalid, digest-unverified, phase-mismatch, lens-mismatch, enumeration-failed, and bytes versus characters (PBP #232/#233).

**Findings (all advisory, all low):**

1. **Module interface exposed through mutable package variables.** `.cwf/lib/CWF/Common.pm` adds `@REVIEW_STATES`, `@ROUND_LENS_STATES`, `$STATE_LINE_RE`, `$SUMMARY_LINE_RE`, `$REPORT_LINE_RE`, `$REPORT_TAIL_RE`, `$MASKED_RE` and `$WINDOW_PREFIX_RE` to `@EXPORT_OK`. `TaskState.pm`, `SecurityReview.pm` and `security-review-changeset` read them by fully qualified name. Sources: `modules.md` #225 and `variables.md` #51/#52 ("never make variables part of a module's interface"; even constant config is better as a sub or constant).
   - The arrays matter most. `SecurityReview` builds `%VALID` from `@REVIEW_STATES` once at load, while `TaskState` rebuilds its accepted set from `@ROUND_LENS_STATES` on every call. A mutation would therefore make the classifier and the round reader disagree, which is the drift this change set out to remove.
   - There is precedent: `$RUN_KEY_RE`, `$REV_RE` and `@REVIEW_FAMILIES` already work this way. Accessor subs or `use constant` lists would close the gap.

2. **Five positional arguments, two of them adjacent integer bounds.** `_the_reader_line($lines, $fence, $from, $to, $re)` and `_disposition_fail($lines, $start, $block, $identity)` in `TaskState.pm`. Source: `subroutines.md` #116 (use named arguments past three). Both are private, and swapping `$from`/`$to` fails safe: nothing is masked, so the hash differs and the gate refuses. That makes this a readability point, not a correctness one.

3. **Failure data carried in a positional fourth return slot.** `_write_once` in `ReportPreserve.pm` now returns `'differs'` or `'untrusted'` as `$r[3]`, and `preserve_round` branches on `$r[3] eq 'differs'`. Source: `error-handling.md` #179/#180 (structured failure data belongs in named fields, not list positions a handler must know). Every current `destination-exists` path sets the slot. A future path that omits it would raise an uninitialized-value warning and fall through to `round-untrusted`.

4. **A deterministic transcription is left to the model, and its instruction is copied three times.** The same paragraph, "Name the round in the same write", appears in `.claude/skills/cwf-implementation-exec/SKILL.md` and `.claude/skills/cwf-testing-exec/SKILL.md`. `.cwf/docs/skills/security-review.md` restates it ("The exec wf file names its round").
   - The step asks the model to copy `<run-key>` from the helper's stdout into the wf file ("never compose it"). That is deterministic work, which `skill-smells.md` calls Missing Utility Script and `hooks-design.md` says to automate ("Automate what is deterministic and cheap to verify").
   - Repeating the text in each skill body rather than pointing to the reference doc is Undelegated Detail in `skill-smells.md`.
   - Mitigating: `round_record_of_wf` checks that each `Report:` pointer's run-key segment equals the line, so a wrong copy is caught later rather than accepted. Having the helper write the line would remove the step and the duplication together.

```cwf-review
state: findings
summary: shared regexes and lens-state lists are exported as mutable package variables; two private helpers take swappable positional bounds; the run-key line is a model transcription repeated verbatim across two skills and a doc
```