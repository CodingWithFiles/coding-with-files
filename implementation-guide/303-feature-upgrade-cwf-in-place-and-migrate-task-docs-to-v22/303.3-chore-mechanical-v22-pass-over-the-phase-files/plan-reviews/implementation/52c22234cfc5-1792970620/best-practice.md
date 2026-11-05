<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 303.3
     Window start: 52c22234cfc5c5242e0a66ad9dd191c5670f7d90   Run key: 52c22234cfc5-1792970620
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied. Step 1.2 has a failing mech-gate.pl --clone fixture with an edited blank record, beside the edited migrated record.

**Last round's finding is applied.** Step 1.2 now has a failing fixture for `format-lines-check.pl`: a migration commit whose `round` record differs by one line from `migrate_round_record`'s output (d- lines 115–116).

**Sources.** All five listed directories were readable. I applied these two:
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (guideline 232, "Write test cases that fail")
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/security-design.md` (the vetting gate: review and execution must refer to the same bytes)

Golang and postgres don't apply: the plan has no Go code and no database. I did not open the two source-history artefacts. They cover tmp-paths and git `-z` path output, which the plan cites correctly, and this lens's assessment does not depend on them.

**What matches.** These were added this round, and all fit the sources:
- The census now restricts what it copies to checked class names and all-digit line numbers, and has failing fixtures for both.
- The gate refuses a changed f-, with a fixture.
- `format-lines-check.pl` refuses unexpected staged paths, with a fixture.
- Each stopped run's output is kept under its own name.
- Step 4.2 calls the migration by its validated path.

The hash check still runs before every scratch-script run after Step 1, in the same Bash call, and a failed check stops everything after it.

**Finding 1: the blank-record refusal has no failing fixture.**
- **What the plan does:** d- lines 72–74 have `format-lines-check.pl` refuse a `migrated` record that differs from `compose_migrated_record`, or a `blank` record that differs from `compose_blank_record`. These are two separate composers; the migration calls them at lines 381 and 391 of `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/migrate-v2.1-to-v2.2`. Step 1.2 (d- line 116) only has a fixture for an edited `migrated` record. Nothing exercises a hand-edited `blank` record. This goes against the plan's own rule of "one fixture per refusal cause" (d- line 97). A check that never compares blank records would still pass Step 1, and the mechanical commit (b- AC3) relies on that check.
- **What it conflicts with:** guideline 232 in `testing-debugging.md`: exercise each error path and assert that it fails, not just the passing path.
- **What to do:** add one failing fixture to Step 1.2: a migration commit whose staged `blank` record is edited. The run must exit non-zero and name that file.

```cwf-review
state: findings
summary: the mechanical-commit format check refuses an edited blank review record, but no failing test run covers that case (only edited migrated records are tested), so a check that skips blank records would pass the script tests
```