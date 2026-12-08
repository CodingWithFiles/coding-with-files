<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 318
     Window start: 0b0276c41da4a08685b0a9a7cbbb0d3912098958   Run key: 0b0276c41da4-1796653210
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: backlog — the refresh and record paths never share a process, so this is clarity rather than a defect; entry 6tPBCg3cpFl9xDUX_AzczA (Simple)
- best-practice-2: applied — ReportPreserve exports held_name, aside_name, is_aside_name and resolve_task_dir; callers use them (Simple)
- best-practice-3: applied — with_flock returns unlockable on a lock error other than EWOULDBLOCK/EAGAIN (Correct)
- best-practice-4: applied — the phase file is read through review_wf_file, an unreadable one is phase-unreadable, and a listing failure is printed (Correct)
- best-practice-5: applied — the constants are written as 72 * 60 * 60 and 256 * 1024 (Simple)
- best-practice-6: applied — held_by_child checks its read (Correct)

## Best-practice review: Task 318, implementation-exec changeset

**What I read.** I read the whole changeset. The best-practice sources I read and applied in full are these Perl chapters: `error-handling.md`, `subroutines.md`, `variables.md`, `io.md`, `code-layout.md`, `values-expressions.md` and `modules.md`, all in `~/analysis/perl-best-practices/best-practice-analysis/`. I also read in full `simplicity.md` and the relevant part of `decomposition.md` (software-design), plus `hooks-implementation.md` and `explainers/skill-smells.md` (claude-code). For the rest of the software-design and claude-code sets I only searched for terms that could apply.

For the golang, postgres, agentic-saas, requirements and product-development sets I listed each directory and read no files. I judged them out of scope from file names alone, because this phase has no Go, no SQL, no web code and writes no requirements. If any of those sets should bind this changeset, this review does not cover it.

**What passes.**
- The changeset follows the main Perl idioms in these sources: lexical handles, three-argument `sysopen`, named captures (`$+{key}`), `use constant`, and `local` on package variables.
- The new lock primitive replaces three hand-rolled copies, which is the Rule-of-Three extraction that `modules.md` 220 describes.
- The two SKILL.md edits point to `security-review.md` rather than repeating its detail, which avoids the "Undelegated Detail" smell in `skill-smells.md`.
- The hooks still exit 0 on every failure path. `hooks-implementation.md` has nothing that conflicts with this.

What diverges is listed below.

## Findings

1. **The `--refresh` path and the record step pass state through script-wide variables that `--refresh` never sets up**
   In `.cwf/scripts/command-helpers/review-report-preserve`:
   - `exit refresh_main() if $opt{refresh};` sits at line 154.
   - `refresh_run` then assigns to `$root`, `$run`, `$phase`, `$key`, `$wf_file` and `$format_version`, and writes `%preserved_rel`. All of these are `my` variables declared at file scope on lines 195–254, so on the refresh path their declaring statements never run.
   - The shared subs (`lens_detail`, `refresh_block`, `preserve_lens`'s header) read those variables back.
   - This only works because a named sub sees file-scope variables declared below it, and the code comment admits it ("--refresh exits before file-scope code below its call runs").
   - `sub record_step {` also wraps about 280 lines of file-scope code without indenting them, closed by `}   # record_step`.

   `security-review-classify` uses the same trick: `my $OUTPUT_OK; BEGIN { $OUTPUT_OK = 1 }` is declared below the `emit`/`finish` calls that use it.

   Sources: `software-design-best-practice/best-practice-analysis/simplicity.md` ("Make Data Flow and Dependencies Explicit": avoid global state; "Design for the Reader": crucial information hidden in far-away code); `perl-best-practices/best-practice-analysis/variables.md` 51/52; `code-layout.md` 10.

   Suggested fix: pass the round context (`run`, `phase`, `key`, `wf_file`, `format_version`, the preserved paths) to the shared subs as arguments or as one hash, and indent `record_step`.

   Grade: Simple, important

2. **Code reaches into another module's private routines, and the untrusted-file name is built in two places**
   - `review-report-preserve:628` calls the private `CWF::ReportPreserve::_task_tree_name`. A comment in `cwf-apply-artefacts:72` already says that routine is not meant for reuse.
   - `CWF::ReviewCapture::_held_target` works out the held report's file name itself, with `review_report_path('.', …) =~ s{\A\./}{}r`. That repeats the job of `ReportPreserve::_held_name` and has no check for an undefined result.
   - The `"<name>.untrusted-" . time . "-$$"` name is built separately in `ReviewCapture.pm:515` (`_slot_target`) and `ReportPreserve.pm:681` (`held_move_aside`). That name is a security-relevant pattern: two readers (classify_dir and held_reports) rely on rejecting it, so two copies can drift apart.
   - `_slot_target` also declares `my $a`, which hides the variable `sort` uses.

   Sources: `perl-best-practices/best-practice-analysis/modules.md` 220 ("When not": centralise security- or correctness-critical code on the second use) and 219 (the interface is the contract); `software-design-best-practice/best-practice-analysis/decomposition.md` ("Untangle Concerns": modules share no hidden knowledge).

   Suggested fix: export one name builder and one aside-name builder from `CWF::ReportPreserve`, and make `_task_tree_name` public or add a public wrapper.

   Grade: Simple, minor

3. **`with_flock`'s time-limited retry loop treats every lock error as "someone else holds it"**
   In `CWF::IO::with_flock`, the retry loop is `until (flock($fh, $op | LOCK_NB)) { … sleep … }`. It never checks `$!{EWOULDBLOCK}`. So a real lock failure (`ENOLCK`, for example on a network-mounted tmp) spins for the whole time limit and then returns `timeout`. Callers then report `capture-busy` ("a reviewer's report is being captured … re-run") when nothing is being captured, and the capture path decides without the lock and holds the report.

   The branch with no time limit already reports `('unlockable', "lock-failed: $!")`, so the two branches report the same failure differently.

   Sources: `software-design-best-practice/best-practice-analysis/simplicity.md` (errors with context, not `error: failed`); `perl-best-practices/best-practice-analysis/error-handling.md` 171/177 (signal the real failure, in terms the reader can act on).

   Suggested fix: inside the loop, return `('unlockable', "lock-failed: $!")` unless `$!{EWOULDBLOCK}`.

   Grade: Correct, minor

4. **Failures in the held-report notice are thrown away silently, and one of them fails the permissive way**
   - In `cwf-checkpoint-commit`, `closure_notices` wraps both `review_states_of_lines` and `held_reports` in a bare `eval { }`. It ignores `$@` and the `(undef, $why)` failure return, so a listing failure prints nothing.
   - `review-report-preserve` (`my ($held) = held_reports(…)`) also ignores `$why`.
   - These `held:` lines are the only thing that shows a late report to anyone (FR4). When the listing fails without a word, the "held, never seen" loss this task exists to close comes back.
   - `ReportPreserve::_phase_finished` turns a die from `status_get` into "not Finished". If the status cannot be read, a held report can then be classed `takeable` and refreshed into a Finished phase. The design says that case should be refused (`refresh-finished`).

   Sources: `perl-best-practices/best-practice-analysis/error-handling.md` 171/175 (a failure must not be silently ignorable) and "The catching idiom has modernized" (inspect what was caught, and re-raise what you don't recognise); `software-design-best-practice/best-practice-analysis/simplicity.md` (errors without context).

   Suggested fix: print one warning naming the cause when listing or classification fails, and treat an unreadable phase status as not refreshable.

   Grade: Correct, minor

5. **Two new constants are bare literals whose meaning is only in the comments**
   `use constant REVIEW_RETENTION => 259200;` (commented "72 hours") and `our $RECORD_MAX_BYTES = 262144;` (commented "256 KiB") in `CWF::Common`. Written as `72 * 60 * 60` and `256 * 1024`, or at least as `259_200` and `262_144`, the code itself would show the value the comment and the tests (`'retention is 72 hours'`) state.

   Source: `perl-best-practices/best-practice-analysis/values-expressions.md` 39 (group digits) and 37's durable half (make the value say what it is).

   Grade: Simple, minor

6. **`held_by_child` does not check the result of its signal read**
   In `t/lib/CWFTest/Fixtures.pm`, `held_by_child` does `sysread $r, my $b, 1;` and never checks the result. If the child dies before it calls `$held`, for example because its `with_flock` returned `unlockable`, the read gets end-of-file. The parent then carries on as if the lock were held, and the lock-contention tests fail or pass for a reason they do not name. `my $b` also hides the variable `sort` uses.

   Source: `perl-best-practices/best-practice-analysis/io.md` 129 (never read or write without checking the result).

   Suggested fix: `sysread(...) == 1 or die "lock holder exited before holding the lock"`.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
summary: the refresh path passes round state through script-wide variables it never sets; lock errors misread as busy; failures in the late-report notice are silent
```