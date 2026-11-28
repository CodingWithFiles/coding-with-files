<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 313.2
     Window start: 77fa127c8549fb19531e8a598c50cbe49e3d3389   Run key: 77fa127c8549-1795812796
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — tests added for end of input at the prompt, the piped-stdout prompt, the HEAD-holds-a-record remedy and the unreadable-committed-record refusal; the unsafe-name and HEAD-unreadable stopped-run cases stay untested (their fixtures need a waived tree under a hostile name, or a stopped run beside a corrupt commit) (Correct)
- best-practice-2: applied — the commit-advice test now compares the texts already held, with no inline reads (Simple)

## What I checked

I reviewed the implementation-exec changeset against the Perl sources in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`, reading `io.md`, `error-handling.md`, `subroutines.md` and `testing-debugging.md` in full and the relevant part of `code-layout.md`. The changeset is `.cwf/lib/CWF/IO.pm`, `.cwf/lib/CWF/TaskState.pm`, `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, `t/io.t`, `t/migrate-v21-to-v22.t` and the task's phase files.

The other sources don't apply here:
- **golang and postgres:** no Go or SQL in the change.
- **requirements:** no requirements text changed.
- **claude-code:** no CLAUDE.md, hook, skill or settings change. I listed its directories and checked the headings of `coding-best-practices.md`.

**What follows practice:**
- **`read_tty_line`:**
  - It uses a three-argument lexical `open` and a braced `print {$tty}` (io.md 125/128/136).
  - It checks both the write and the flush (io.md 129).
  - It reads raw and decodes explicitly, which covers the encoding note at the end of io.md.
  - It croaks in scalar context (subroutines 120, error-handling 176).
- **`_read_line`:** it takes a handle argument, and `t/io.t` drives it with an in-memory handle (io.md 135). `read_stdin_line` names STDIN only where it means the real stdin.
- **Unchecked `close $tty`:** acceptable. The write was already flushed and checked (io.md 130 "When not").
- **Reason-tuple returns instead of exceptions:** these match the existing `CWF::IO` read shape, which error-handling 171 "When not" and Schwartz's 175 dissent both allow.
- **Dropping `-t STDOUT`:** this departs from io.md 138, but the departure is a recorded owner decision.
- **Tests:**
  - The `setsid` child leaves by `POSIX::_exit` and `POSIX` is loaded.
  - `run_cmd` decodes output, so the escaped-name test's character-class `unlike` really tests what it claims.
  - The test shell command passes values through environment variables rather than interpolating them.
  - The `$strip` closure's `$_[0]` is a one-line anonymous sub, which subroutines 123 "When not" exempts. Its `reason:` / `- state: ` patterns match `record_text` and the parser at line 600.

## Findings

1. **Several new refusal branches have no failing-path test**
   `testing-debugging.md` 232 and 234 call for a test of each rejected input and error path. f- reports every planned step done, but `t/migrate-v21-to-v22.t` has no case for:
   - `owner_confirms`' "does not print safely" refusal (TC-1);
   - the end-of-input answer and the no-controlling-terminal case at the script level (TC-1). Only the unit-level `no-terminal` case exists, in `t/io.t`;
   - `stopped_elsewhere`'s HEAD-holds-a-record branch and its HEAD-unreadable branch (TC-3). Only the no-record-at-HEAD branch is asserted;
   - `record_disposition`'s committed-record-unreadable refusal text and its "record not written" summary (TC-5). The existing undecodable-HEAD case at lines 320–324 still asserts only the not-counted line.

   These are the cases e-testing-plan TC-1, TC-3 and TC-5 list.
   Grade: Correct, minor

2. **A long nested condition re-reads both record copies inline**
   In the migration script's report branch, the `elsif ($committed->{present} && ((CWF::IO::read_bytes("$real_top/" . record_rel($tree)))[0] // '') ne (at_head(record_rel($tree)) // ''))` test buries two reads, a list slice and a repeated `record_rel` inside the condition. `code-layout.md` (17) says to factor long sub-expressions into named intermediate variables, which also documents them. For example, bind `$rel`, then the working bytes and the HEAD bytes, before the `if`. The extra git read per tree is also avoidable when `$act` is `unchanged`, because `$rec` is still current then.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: several new refusals (unsafe tree name, end of input at the prompt, the stopped-run remedies when HEAD holds a record or cannot read it, an unreadable committed record) have no test; one report-branch condition nests two file reads and should name them first
```