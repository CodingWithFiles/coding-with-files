<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 316
     Window start: 1c20c34d98fe054084dc33ea51a1e0b828f245b8   Run key: 1c20c34d98fe-1796079286
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- improvements-1: applied — `normalise_paths` orders the list itself (longest first, ties by kind, duplicates to the higher rank); the test's copy of the sort and rank table is gone, and a reversed list gives the same output (Simple)
- improvements-2: applied — plan-review.md now links to the glossary's preserved report for the forms and the Not covered list, keeping only its own refusals and edge cases (Simple)

## Improvements review: Task 316 implementation-exec changeset

**What I checked.** I read the code hunks in full: `CWF::ReportPreserve`, `CWF::Common`, `CWF::ActiveHours`, `review-report-preserve` and the five test files. I skimmed the doc hunks and the BACKLOG hunk. I left the CHANGELOG and implementation-guide redaction hunks unread line by line, since they are prose substitutions with no code to reuse. I also searched the code for anything that already does this work:
- **Home lookup:** `getpwuid` and home resolution. The only existing home code is `tool-check-seed`'s `resolve_home`, which reads `$HOME` and is local to that script. The design deliberately avoids `$HOME`, so it cannot be reused.
- **Realpath handling:** nothing shared to reuse.
- **Directory-name encoding:** `encode_project_dir` moved from `ActiveHours` to `Common` with no re-export, and both callers were updated. That is reuse, not duplication.
- **Report writing:** the rewrite goes through the existing single writer (`preserve_lens`) and the existing `body_bound`. The hand-back hook (`./.cwf/lib/CWF/ReviewCapture.pm:507`) gets the rewrite through `preserve_lens` with no change of its own.

**Not raised as findings:**
- `@to_preserve` in `review-report-preserve` (line 247) repeats the "findings or error" check from the main loop (line 296). The two are adjacent and in the same file, so this is not worth a finding.
- The test driver that replaces `HOME_OF` appears twice, in `t/review-report-preserve.t` and `t/v22-rounds.t`. Two copies is below the Rule of Three, so moving it into `CWFTest::Fixtures` is not yet justified.
- The non-empty `$locs` guard in `preserve_lens` stops a caller from skipping the rewrite. It is a security control, so I did not propose removing it.

## Findings

1. **`normalise_paths` depends on its caller sorting the list, so the test copies the sort and rank table**
   In `./.cwf/lib/CWF/ReportPreserve.pm`, `normalise_paths` joins the literals into one regex. Perl takes the first alternative that matches, and the home pattern allows a `/` after it. So the output is only correct if the list arrives longest first, with the repository root winning ties. Duplicate literals are also settled by whichever comes first.

   Nothing in `normalise_paths` enforces that order; only `private_locations` produces it. As a result, `t/report-preserve.t` keeps its own copy of `%KIND_RANK` (`%RANK`) and of the sort (the `locs()` helper) just to build test inputs. The new BACKLOG entry "Normalise absolute paths in phase files deterministically" plans to reuse `normalise_paths` elsewhere, and a future caller with an unsorted list would get wrong output with no error.

   Fix: sort inside `normalise_paths`, which already loops over the list and removes duplicates. `private_locations` can then return its list unsorted, and the test's `%RANK` and `locs()` can go. Cost: none in behaviour; the "longest first" test assertion moves to `normalise_paths`.
   Grade: Simple, minor

2. **The "Not covered" list is written out twice in the docs**
   `./.cwf/docs/glossary.md` (the "preserved report" entry) and `./.cwf/docs/skills/plan-review.md` (around line 798) each give the four locations, their placeholders and the same seven-item "Not covered" list. That is two definitions that can drift apart.

   `plan-review.md` already links into the glossary by anchor in four places. It could link to `glossary.md#preserved-report` for the locations and exclusions, and keep only what is specific to it: the `location-undetermined` refusal, the `source-diverged` fix for an Author Response that names a path, and the two edge cases.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: path-normalisation code reuses the existing writer and moves the directory encoder without duplication; the rewrite only works on a pre-sorted list, so its test copies the sort, and two docs repeat the same not-covered list
```