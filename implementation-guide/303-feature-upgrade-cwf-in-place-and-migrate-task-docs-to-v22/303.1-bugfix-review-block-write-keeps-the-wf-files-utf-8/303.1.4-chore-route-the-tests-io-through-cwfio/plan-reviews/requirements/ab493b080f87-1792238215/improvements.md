<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 303.1.4
     Window start: ab493b080f87d193790947cfc9b5bd61075aebef   Run key: ab493b080f87-1792238215
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Inputs.** I read the plan file in full, and a-task-plan.md (the one written prior file) in full. The three parent files were supplied as structural context, outside `prior_plan_files`, and I did not read them. I read the changeset in part: its file list holds only the a- and b- plan files and the parent's f-implementation-exec.md, so there was no code for a rubric to apply to. I did not read the three supplied source histories. My findings rest on the current source, which I read directly: `.cwf/lib/CWF/Validate/PerlConventions.pm`, `.cwf/lib/CWF/IO.pm`, `t/lib/CWFTest/Fixtures.pm`, `t/fixtures`, `t/data` and `t/cwf-set-status.t`. Two source-history entries came back as "refused: path shape" (`#1`, `#3`) and one as "refused: directory" (`t/lib`). None of my findings depended on them.

**Overall.** The goal is owner-stated and I am not proposing to cut it: walk `t/`, convert the tests' IO, add TC-16. Several requirements, though, build more than the code needs.

1. **FR2 builds an exclusion mechanism for a set that is empty. The status quo already covers it.** FR2 asks for excluded data paths "named in one place" and a report on stale exclusions.
   - No committed file under `t/fixtures` or `t/data` is Perl. They are `.md` and `.json` files with no perl shebang and no `package` line.
   - `_check_file` (PerlConventions.pm:671) already skips any file that is neither a script nor a module, judged by content.
   - The "seeded bad sources" for `validate-perl-conventions.t` are not committed files. The test writes them into `tempdir` at run time (lines 47 and 52), so the walk never sees them.
   - So FR2 would add a table, a stale-path check, AC2's "excluded path carries a reason" clause, and part of FR9's documentation, all to guard nothing.
   - Fix: replace FR2 with one sentence: "a file under `t/` that is not a Perl script or module is not checked; this is already true, by content." Drop the exclusion list and its stale reporting.
   - Trade-off: if a Perl-shaped data file is committed later, it gets checked and fails. That is loud, and it can be fixed then with an FR3 per-site exemption. This is fail-closed, which is the safer default.

2. **NFR3's first bullet implies new plumbing that already exists. Name the reuse instead.** `CWFTest::Fixtures` already has:
   - `run_cmd` (no shell; separate stdout and stderr; stdin fed as bytes)
   - `write_file`, `read_file`, `must_read_text` and `must_read_bytes`

   `CWF::IO::capture_cmd` cannot capture stderr separately (it offers only `inherit`, `discard` or `merge`), so `run_cmd` is the existing helper for that case.
   - Fix: reword NFR3 as "test plumbing goes through the existing `CWFTest::Fixtures` helpers; add to that module only what is missing."
   - This also answers a-'s open question about `capture_cmd`/`run_quiet` versus `run_cmd` without new code. Under FR1, `run_cmd`'s own fork, pipe and `open STDIN` sites become named FR3 exemptions in one module, not in 158 call sites.

3. **FR6 is largely covered by FR4. Prefer the rewrite over a scanner fix.** The only `unparsed` site (`t/cwf-set-status.t:47`) is `print $fh <<EOF` on a raw `open`, which FR4 converts anyway. Converting it to `write_text($wf, <<"EOF")` or similar rewrites the line.
   - A scanner fix brings a `.cwf/` change, a hash refresh and a new seed test, for a construct `.cwf/` does not use today.
   - Fix: FR6 should require the rewrite by default, and allow a scanner fix only if the construct turns up elsewhere during f-. This is R3: the rewrite is the simpler option and costs nothing extra.

4. **FR5 makes the requirement depend on a verification it does not need.** The "`t/` is not installed" premise is enough on its own to scope `init_script` away from `t/`; the code change is one path condition in `_check_file`. Tying the decision to d- confirming the `Test::More` handle-duplication claim, with "add the call to 169 scripts" as the fallback, forks the plan over an argument that only supports the conclusion.
   - Fix: rest FR5 on the installation scope alone, and keep the `Test::More` point as background.
   - The owner-confirmation flag stays as written.

5. **NFR1's `prove` wall-time budget answers a problem no prior phase states.** a- asks only for a `cwf-manage validate` budget. Three baseline runs plus three post-change runs of the full suite (3504 tests) is real cost, guarding against a slowdown nothing predicts. The conversions swap one IO call for another.
   - Fix: drop the `prove` bullet and AC9's suite half.
   - Trade-off: you lose detection of a slow helper, but such a slowdown would show in normal runs anyway. That is a weak loss against a measurement repeated at every review.

6. **Requirements that restate each other.**
   - NFR2's "same message shape and fix text" already follows from FR1's "same rules, messages".
   - NFR3's second bullet ("exemptions listed where `.cwf/` exemptions are") restates FR3's "as `.cwf/` sites are".
   - Fix: delete NFR2's first clause and NFR3's second bullet. This is R2 and R3: fewer places to keep in step.

The rest is sound for this lens:
- FR1's widening to any package name under `t/lib` is needed, since the modules there are `CWFTest::` and `CWFTestShim::`.
- Per-site exemptions are cheap where it matters: `t/io.t` has about 2 raw sites.
- FR7, FR8 and FR9 each trace to a- or to `perl.md`'s current "not scanned" text.

```cwf-review
state: findings
summary: the planned exclusion list for test data guards nothing, since no committed fixture under t/ is Perl and the scanner already skips non-Perl files; test plumbing should reuse the existing CWFTest::Fixtures helpers; the one unparsed site disappears when its test is converted; the test-suite timing budget and two duplicated requirements can go
```