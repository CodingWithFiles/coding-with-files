<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 304
     Window start: ee68d99862a4006068dbc5b554feda7d5e1f5e1e   Run key: ee68d99862a4-1794231482
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — List::Util `min`/`max` replace `max0`, `min_n`, the inline ternaries and the sort-for-max.
- best-practice-2: raised — owner decision 2026-11-10: leave the grep-as-boolean style in these one-off scripts. Its one defect, the first-not-last verdict opener in `Report.pm`, is fixed as robustness-5.
- best-practice-3: applied — one `attribution_bad` sub serves judged rows and owner corrections; both now require the candidate task (the owner's per-task blame ruling). No committed row blamed another task, so no data changed.
- best-practice-4: applied — usage text lists `--repo` and `--in`; `--collect` with `--merge` is refused.
- best-practice-5: applied — the bare thresholds and window sizes are named constants; the grader brief states the 120-character `moot_cause` cap.
- best-practice-6: applied — the caches are `state` variables inside their subs.
- best-practice-7: applied — `new_run` takes the final name; `dir` and `error_count` accessors replace field reads.
- best-practice-8: raised — owner decision 2026-11-10: leave the positional test helpers.
- best-practice-9: applied — `$a`/`$b` used as ordinary variables renamed (`$from`/`$to`, `$band`, `$bid`).
- best-practice-10: applied — the transcript JSON decode uses `guarded`.
- best-practice-11: applied — `rubric.md` opens with the versions in force; `judged/escapes.tsv` holds one version (v3.1, all rows re-judged), stated there instead of a column.

## Best-practice review: Task 304, implementation-exec changeset

**What I checked.** The changeset is about 1.3 MB. Most of it is data TSVs, the report and the phase files. The code is the Perl analysis suite under `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/analysis/`:
- the changes to `lib/Analysis.pm`, `lib/Corpus.pm` and `lib/Report.pm`;
- the scripts `derive-and-replay`, `draw-sample`, `extract-*` and `survey-responses`, plus the new `draw-spotcheck`, `make-packets` and `select-pass2`;
- the new tests `t/06`, `t/08`, `t/09`, `t/10` and `t/11`, and the test helper `t/lib/T304.pm`;
- `rubric.md`, `pass2-rule.md` and `scope.md`, and the grader brief inside `make-packets`.

**Sources I used.** I enumerated every directory in the context file with Glob, and all of them were readable.
- **Read in full:** these Perl files under `/home/matt/analysis/perl-best-practices/best-practice-analysis/`: modern-perl-preamble, error-handling, subroutines, testing-debugging, variables, code-layout, control-structures, naming-conventions, builtin-functions, values-expressions and command-line.
- **Read in part:** documentation, regular-expressions and miscellanea; objects I searched with Grep.
- **Claude Code sources:** prompt-engineering-implementation, security-requirements (§ untrusted input), workflow-patterns-implementation (§ agents) and `explainers/skill-smells.md`. I used these for the grader brief.
- **Requirements sources:** `quality-criteria.md` and `precision.md`, used for `rubric.md` only.
- **Not consulted (out of scope):** the golang and postgres sources. The changeset has no Go and no SQL; a Grep for DBI, psql, SELECT and `.go` found nothing.

**Where the changeset matches the sources.**
- Every new file uses the explicit preamble: `use strict; use warnings; use utf8`. That suits a core-only Perl.
- Options are parsed with Getopt::Long, `map` and `grep` take blocks, and anchors are `\A`/`\z` with `[0-9]` rather than `\d`.
- The heredoc terminator is quoted, there is no string eval, and there are no prototypes.
- The tests are written to fail where they should (testing-debugging 229/232):
  - a grader that calls Bash exits 3;
  - a malformed reply is rejected whole;
  - an id from outside the batch is refused;
  - Pass 2 refuses to re-run once its file is committed;
  - the owner files are never overwritten.
- `select-pass2` reads its thresholds from `pass2-rule.md` rather than repeating them. That is the right pattern.

**Two things I looked at and did not raise.**
- The grader's tool limit is checked after the fact, by reading its transcript, rather than enforced up front by a `tools:` line in an agent file (workflow-patterns-implementation § Agent File Structure). This was already decided in the `c-` phase: the rubric's worked example, best-practice-1, records it as minor because the fix sits outside the task directory.
- Many lines run past 120 characters. code-layout #9 says to keep *a* limit, but the repo has no `.perltidyrc`, so that is a project-wide question, not this changeset's.

### Findings (advisory)

1. **Hand-written min/max instead of List::Util.** Source: builtin-functions.md #112.
   - `make-packets` defines its own `max0` and `min_n`, and finds the highest wave number with `sort { $b <=> $a } … ` followed by taking the first element.
   - `draw-spotcheck` (`$draw`) and `select-pass2` (`@take`) both repeat `($n < @o ? $n : scalar @o)`.
   - `min` and `max` are core, and `derive-and-replay` already imports them.

2. **`grep` used as a yes/no test.** Sources: values-expressions.md #50 and control-structures.md #73.
   - `draw-sample` checks tags with `unless grep { $_ eq 'decision' } …`. A set lookup (a hash) fits this better.
   - In `derive-and-replay`'s bore-out, `grep { $_->{grade} eq 'major' } @g` and `grep { !$_->{gradeable} } @g` are used as booleans.
   - In `make-packets`, `path_ok` uses `!grep({ $_ eq '..' } …)` and `collect` uses `if grep { !$in_batch{$_} } …`.
   - `any` and `none` fit these, and the repo already uses `any` (`.cwf/scripts/command-helpers/plan-mechanical-check:64`).
   - In `Report.pm`, `my ($verdict) = grep { … /\A```cwf-review\b/ }` is really a `first`. It takes the **first** verdict-block line, but the verdict is the **last** block. If a report quotes a `cwf-review` block before its real verdict, the last finding's text is cut short at the quote.

3. **The escape-attribution check is written twice, and the two copies already disagree.** Sources: control-structures.md #66 (the milder rule: no `unless` with `&&`/`||`) and #75 (move complex logic into a named sub).
   - In `derive-and-replay`, the check that validates judged escape rows (the `judged_join` validator for `judged/escapes.tsv`) and the owner-corrections loop both test the same things:
     - strip `overruled:`;
     - look up `$phase_findings`;
     - match the `unindexed:` pattern;
     - check `should_have_caught`.
   - Both use deeply nested `unless (A && B && (C || (D && (E || F || G))))` conditions.
   - The two copies differ:
     - judged rows only need `in_scope_task($t)`;
     - owner corrections need `$t eq $cand`.
   - So a judged row can blame a different task than its candidate, but an owner correction cannot. Please confirm whether that is intended.
   - The `unindexed:` pattern also appears a third time, in the escape tally.

4. **Usage messages leave out options the scripts accept.** Source: command-line.md #190; #185 for the consistency point.
   - `derive-and-replay` now accepts `--repo`, but its usage message does not list it.
   - `make-packets` accepts `--in` and `--repo`, but its usage message lists neither.
   - `make-packets` also lets `--collect` and `--merge` be given together, and `--collect` then wins silently. `draw-spotcheck`, by contrast, refuses anything but exactly one mode.

5. **Unnamed threshold numbers next to named ones.** Source: values-expressions.md #37, the "name your magic values" half.
   - `derive-and-replay` names `$MIN_N`, `$Z` and `@THETA`, but leaves bare:
     - `0.5` (the rework-share cut-off);
     - `0.10` (the extractor-defect cut-off);
     - `8` and `0.20` (the spot-check revise rule).
   - `make-packets` names `$PER_BATCH` and `$EXHIBIT_MAX`, but leaves bare:
     - `4000` (the batch's exhibit line budget);
     - `199`, `20`/`21`/`19` and `300`/`299` (window sizes);
     - `120` (the `moot_cause` length cap).
   - The 120 cap matters most. `parse_reply` enforces it, but the grader brief never mentions it, so a grader cannot know that one long cause gets its whole batch reply rejected.

6. **Cache variables declared after the script's top-level `exit`.** Sources: variables.md #51 (smallest scope) and modern-perl-preamble.md (the `state` row of the feature table).
   - In `make-packets`, `%SHOW`, `%FINDING_TEXT` and `%TREE` are file-level variables declared below the top-level `collect(); exit 0` / `pack_batches(); exit 0` lines.
   - The `my` lines never run. This works only because none of them has an initial value. Anything later declared there with one would silently be undefined.
   - A `state %cache` inside each sub keeps the cache with the sub that uses it.

7. **Writing to the run object's internals.** Source: objects.md #196.
   - `make-packets` sets `$run->{name} = "make-packets-$kind"` after creating the run. Any `fatal()` before that line logs its errors under `make-packets` rather than `make-packets-<kind>`.
   - `select-pass2` and `extract-decisions` read `$run->{dir}` directly.
   - Fix: pass the name to `new_run` when creating the run, and add a `dir` accessor.

8. **Long positional argument lists in the test helpers.** Source: subroutines.md #116.
   - In `t/lib/T304.pm`, `finding_row` and `decision_row` each take 9 positional arguments, the last 3–4 of them optional. Call sites read like `decision_row('300', 'd', '001', 'q1', 're-review', 'waive', 1, 'run-key')`.
   - `round_row`, in the same file, already takes its optional values as named arguments (`%o`).

9. **`$a` and `$b` used as ordinary variables.** Low. Source: naming-conventions.md #23/#30.
   - `my ($a, $b)` appears in `derive-and-replay`'s `fix_lines` and in `make-packets`'s `fix_diff`.
   - `my $b` appears in `raw_rows`, and the file-level loops in `derive-and-replay` use `for my $b (@BANDS)`.
   - The names say nothing (they hold commit SHAs or bands), and they hide sort's `$a`/`$b`. A `sort` block added later inside one of these scopes will not compile.

10. **Two ways of catching errors on adjacent lines.** Low. Source: error-handling.md § "The catching idiom has modernized".
    - `make-packets` `collect` uses a raw `eval { $e = $json->decode($chars); 1 }` on the line after a `guarded(sub { … })` call.
    - The `eval { …; 1 }` form is correct for core-only Perl; the point is to use the file's own wrapper consistently.

11. **The rubric's version line is out of date.** Low; this applies the requirements guidance to a grading codebook, which is a stretch. Source: quality-criteria.md, "Unambiguous".
    - `rubric.md` still opens with `**rubric_version**: 2`, but now carries v3, v3.1 and v4 sections.
    - `judged/escapes.tsv` has no version column. So the rubric's own rule, that rows judged under an earlier version are judged again, cannot be checked for triage and attribution rows.

```cwf-review
state: findings
summary: the Perl analysis scripts hand-roll core min/max and yes/no greps, keep two copies of the escape-attribution check that already disagree on which task may be blamed, omit accepted options from usage text, and enforce an unannounced 120-character grader cell limit
```