<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 320
     Window start: 6ba26b2f5bd6b8ec8cc2f9ec52107f438be7c49d   Run key: 6ba26b2f5bd6-1796810479
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- step-back: yes — two rounds read skips from what the formatter chose to print; the count now comes from every file's raw TAP (PERL_TEST_HARNESS_DUMP_TAP), which no formatter filters; reversal: none
- best-practice-1: applied — minor; the probe took the serial path, so "printed none" under -j16 proved nothing, for one dumped run and one line (Correct)

## What I checked

The changeset in scope is `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/g-testing-exec.md`. It makes two changes:
- The Regression line is rewritten to address last round's best-practice-1. It now reads `prove -r -j16 --directives t/` and says 0 skipped, on the grounds that `--directives` prints every `# skip` line (checked on a one-file probe) and the full run printed none.
- The review record is updated to the round-2 run key and summaries.

The prior report's marker names the best-practice lens, so I used it as context. The author's response says the count is now measured rather than inferred.

I enumerated all nine source directories and every one was readable. Go, Postgres, requirements, product and design sources do not apply to a Markdown test record. I assessed the changeset against these:
- `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/testing-conventions.md` § "Report Database Tests That Did Not Run as Skipped, Never as `ok`", items 3–4: report from per-test output, not the summary, and record the skipped count.
- `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/process-conventions.md` § "Verify Before Asserting".
- `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md`, the `prove` toolchain rows.

I checked the new claim against the harness source:
- **Serial path.** In `/usr/share/perl/5.38.2/TAP/Formatter/Console/Session.pm`, `result` prints a line when `$directives && $result->has_directive`. So in a serial run, `--directives` does show each skip and TODO. The probe was right for that path.
- **Parallel path.** `/usr/share/perl/5.38.2/TAP/Formatter/Console.pm` picks `TAP::Formatter::Console::ParallelSession` whenever `jobs > 1`. `TAP/Harness.pm` line 466 passes `jobs` to the formatter. In `/usr/share/perl/5.38.2/TAP/Formatter/Console/ParallelSession.pm`, `result` hands a test line to the serial printer only when exactly one test file is active (`if ( @$active == 1 )`). Otherwise it redraws the progress ruler and prints nothing for the line. `--verbose` and `--directives` both live in that serial printer, so both are suppressed while two or more files run at once.
- **Probe.** A one-file probe always has one active file, so it takes the serial path. It cannot show how the `-j16` run behaves.

## Findings

1. **`--directives` under `-j16` hides most skip lines, so "printed none" still does not establish 0 skipped**

   The Regression line in `g-testing-exec.md` claims "0 skipped" because `prove -r -j16 --directives t/` printed no `# skip` line. Under `-j16` the parallel formatter drops `--directives` output for any file that runs alongside another, which is nearly the whole run. Only a whole-file skip (`skipped: <reason>` in `close_test`) or a skip in the last file still running would appear. The one-file probe took the serial path, so it did not test this.

   The evidence is therefore no stronger than round 1's: in effect, no test file was skipped entirely. This is the same gap as testing-conventions.md items 3–4: the count must come from per-test output, not from silence. It is also a count claim stronger than the check behind it (process-conventions § "Verify Before Asserting").

   Any one of these fixes it:
   - re-run serially (`prove -r --directives t/`, no `-j`) and count the `# skip` lines;
   - use `TAP::Harness`'s core `PERL_TEST_HARNESS_DUMP_TAP` spool, which writes every file's raw output under `-j`, and search it for `# skip`;
   - narrow the wording to "no test file skipped entirely; per-test skips not counted".

   The probe sentence should also say it ran on the serial path, or be dropped. The task's key test has no skip path, so the risk stays confined to the regression claim.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the testing record's zero-skipped claim rests on prove --directives printing no skip lines, but under -j16 the parallel formatter suppresses directive output whenever more than one test file is running, so the zero is still unproven
```