<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 274
     Review anchor: d45b47bb56533e52eac50c4d937d0594e2662f63   Run key: d45b47bb5653-1788862135
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

## What I read

Sources listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-274/best-practice-context-testing-exec.out` — all five resolved and were readable:

- `/home/matt/analysis/perl-best-practices/best-practice-analysis/` — enumerated (22 files); read `testing-debugging.md`, `error-handling.md`, `io.md`, `naming-conventions.md` in full or by targeted search. These are the applicable ones: the changeset is two `.t` files plus a one-line wf header.
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/` and `.../explainers/` — enumerated (25 + 2); read `coding-best-practices.md` and `explainers/skill-smells.md`. Not applicable: the changeset contains no `SKILL.md`, agent definition or `.claude/` config; the only non-Perl edit is the `**Review Anchor**` line added to `g-testing-exec.md`.
- `/home/matt/analysis/golang-best-practice/best-practice-analysis/` (65 files) and `/home/matt/analysis/postgres-best-practice/best-practice-analysis/` (7 files) — enumerated; not applicable by subject (no Go, no SQL in the diff).

Preamble hygiene is clean and worth stating: both files carry `use strict; use warnings; use utf8;` (`testing-debugging.md` §235–236), the new assertions use the file's `slurp_raw`/`write_raw` `:raw` helpers rather than a text layer, which is exactly `io.md`'s "byte-exact binary work — use `slurp_raw`, not the UTF-8 variants" and directly answers the earlier requirements-phase best-practice finding about UTF-8 default layers. The new cases are all negative/edge paths (`testing-debugging.md` §232–233), and TC-11's `SKIP` with a stated reason for the root case is the right shape.

## Findings

**1. Two of TC-2's five assertions pass when the thing under test never happened** (`/home/matt/repo/coding-with-files/t/review-report-preserve.t`, new `TC-2` subtest). `slurp_raw` returns `undef` on a failed open, and `(stat $one)[9]` on a missing file yields `undef`. So if round 1 wrote to a path other than `$base/$REV12-$first/security.md`, `$bytes_before` and `$mtime_before` are both `undef`, and:

```perl
is(slurp_raw($one), $bytes_before, "round 1's bytes are unchanged");
is((stat $one)[9], $mtime_before, 'and its mtime is untouched');
```

compare `undef` with `undef` and pass. The preceding `is($rc, 0, 'round 1 preserved')` does not close this — an exit code of 0 does not establish that file. This is `testing-debugging.md` §237 ("a warning-free run is necessary, not sufficient") and §232's requirement that a test articulate what correct failure looks like. The changeset already contains the fix pattern: the new `TC-10` in `checkpoint-anchor.t` asserts `ok(-f "$d/$rel", 'the report is on disk and correctly shaped')` *before* relying on the file. Adding `ok(defined $bytes_before, ...)` (or `ok(-f $one, ...)`) after round 1 would restore the isolation the subtest's own comment claims.

**2. The new subtest identifier `TC-10` collides with a different, pre-existing `TC10` in the same file.** `/home/matt/repo/coding-with-files/t/checkpoint-anchor.t:375` is `'TC9/TC10: disk corroboration is PLAN-SHAPE ONLY'`, and `:617` is `'TC10b: …'`, its follow-on. The new subtest at `:595` — sitting *between* them — is `'TC-10: a tracked-ness check that could not run is not corroboration'`, an unrelated case. Two distinct test-case identities in one file separated only by a hyphen, and adjacent in the source. `naming-conventions.md` §31 ("avoid inherently ambiguous words" — identifiers that carry two meanings) and §23 (agree one identifier template and keep to it). The file's Task-274 additions already use a distinguishable form: `TC9b`, `TC9c`, `TC9d`.

**3. The same identifiers are reused across files for different cases.** `checkpoint-anchor.t:1375` is `'TC-2..TC-11: the round taxonomy'` — a range that spans exactly the two ids the new `review-report-preserve.t` subtests take (`TC-2`, `TC-11`). A failure report naming "TC-11" no longer identifies a case without also naming the file. Same `naming-conventions.md` §31 basis as finding 2.

**4. The two new subtests break `review-report-preserve.t`'s established naming template, and the new prose reference is unresolvable.** All 13 pre-existing subtests in that file are descriptive sentences (`'staging is verified, not assumed'`, `'a report predating the run is not preserved, and does not refuse'`); the two additions lead with `TC-2:` / `TC-11:`. Compounding it, TC-2's comment says "a re-run inside one round reuses the directory (TC-12)" — there is no `TC-12` in the file; the case it means is `'a same-run re-invocation reuses the directory'` at line 374. A reader following the citation finds nothing. `naming-conventions.md` §23 (consistent grammatical templates, a house choice to be kept).

**5. An unchecked `chmod` sits among checked siblings** (`review-report-preserve.t`, `TC-11`):

```perl
mkdir $reviews or die "mkdir $reviews: $!";
chmod 0500, $reviews or die "chmod: $!";
...
chmod 0700, $reviews;    # restore before File::Temp's cleanup
```

`io.md` §129 / `error-handling.md` §171–173: check every outcome, and make the failure fatal rather than silent. The restore is the one call whose failure has a consequence outside the subtest — a failed restore surfaces later as a `File::Temp` `rmtree` error at END time, far from its cause, which is the exact diagnostic distance §129 exists to prevent. `or die "chmod restore: $!"` costs nothing here.

**6. Minor — TC-2 hand-rolls the run-marker format that `new_repo` already encapsulates.** `new_repo` builds `task=/phase=/run=/rev=` at lines 95–100; TC-2 writes a second literal copy to advance the epoch. A future field added to the marker updates one spelling and not the other, and the divergence shows up as a test that either fails obscurely or exercises a lenient parse path. No cited source mandates this specifically; it is the maintainability side of `testing-debugging.md`'s "test suites grow; balance coverage against maintenance" (§233). A `marker` re-write helper, or a `new_repo` option to rewrite an existing repo's marker, would keep one spelling.

Findings 1 and 5 are the two I would act on; 2–4 are naming/readability and cheap to fix while the diff is warm.

```cwf-review
state: findings
summary: two new assertions compare undef with undef when the round-1 file is absent, so they pass whether or not it was written; a new test-case id differs from an existing unrelated one by a single hyphen; and a permission restore is the one unchecked call among checked siblings
```