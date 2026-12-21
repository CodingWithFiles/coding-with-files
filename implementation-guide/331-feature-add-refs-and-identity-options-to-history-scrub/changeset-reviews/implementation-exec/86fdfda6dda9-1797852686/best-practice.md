<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 331
     Window start: 86fdfda6dda97c4ef0cb4f5a46e6a1cca81244fe   Run key: 86fdfda6dda9-1797852686
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the stop names the object the ref points at, or HEAD; fixed after the f- checkpoint commit, reviewed in g-.
- best-practice-2: applied — minor; a test reaches the stop with a term left inside a longer word; fixed after the f- checkpoint commit, reviewed in g-.

# Best-practice review: task 331, implementation-exec changeset

## What I checked

Changeset under review:
- `./.cwf/scripts/command-helpers/cwf-history-scrub`
- `./t/history-scrub.t`
- the manifest entry for the script

I read the surrounding code as well as the diff.

**Sources read:**
- From `~/analysis/perl-best-practices/best-practice-analysis/`: variables, error-handling, io, subroutines, testing-debugging, control-structures, regular-expressions, builtin-functions, command-line, documentation, naming-conventions, values-expressions, miscellanea and code-layout.
- From `~/analysis/software-design-best-practice/best-practice-analysis/`: simplicity, validation, existing-systems, abstraction, interfaces and decomposition.
- From `~/analysis/claude-code-best-practice/best-practice-analysis/`: coding-best-practices.

**Sources not read:** every listed directory could be enumerated, and no read failed.
- I did not open the golang, postgres, agentic-saas, product-development or requirements files, or the claude-code explainers. They govern other languages, a database, product process or requirement writing, and nothing in this diff falls under them.
- I also left the remaining perl files (modules, objects, class-hierarchies, object-systems, references, static-analysis, modern-perl-preamble), software-design files and claude-code files unopened. The diff adds no module, class or preamble.

I did not run the test suite; no conclusion below depends on a run.

**Consistent with the sources:**
- **Environment handling (variables.md 53/54).** `delete @ENV{@CWF::Common::GIT_LOCATION_VARS}` runs once at startup, for the whole process. That is right here, because every git call in the script needs it. It matches `cwf-exec-size`, as existing-systems.md asks. `cat_file_batch` still localises the one variable that is its own concern.
- **Merging `check_head` into `check_values` (abstraction.md, miscellanea.md 255).** This removes a second scan path without adding a mode flag. The caller passes an empty hash when `--identities` was not used. The failure text names an object, never the value.
- **`$@` handling (error-handling.md 184).** The error is copied to a lexical before `unlink`, and rethrown.
- **Documentation (command-line.md 190).** The header comment was updated with the new verify coverage.
- **Tests (testing-debugging.md 232–234).** Both earlier security findings have a regression test that asserts the failure or its absence. `GIT_DIR` is localised and initialised in one statement. Replacing repeated assertions with `rewrites` and `verify_fails` widens what each case checks.

## Findings

1. **The refused-ref-name stop no longer says which ref**

   Location: `transform_ref`, line 1164. The message changed from `a ref name would be rewritten to one git refuses: <name>` to the same text with nothing after it.

   Dropping the name is correct, because it could still hold a term. But nothing replaces it, so the owner knows that some ref, tag object or HEAD branch must be renamed in ORIGIN, not which one. The history scan does not read ref names, so it will not point to it either.

   - **Source:** `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md`, "Make Data Flow and Dependencies Explicit". It contrasts `error: failed` with an error that names the item, and lists "errors without context" as something to avoid.
   - **The script's own contract** allows a safe locator: the header says messages give "line numbers and object ids only". `check_values` in this same diff already uses "the name of a ref to object <id>" and "the name of the branch HEAD names".
   - **Fix:** pass a short description into `transform_ref`. All three callers have one to hand: `$old` in the ref loop, `$id` in the tag rewrite, and a fixed phrase for HEAD.

   Grade: Useful, minor

2. **No test covers the refused-ref-name stop**

   The message was changed so that it cannot show a term left inside a longer word. `t/history-scrub.t` has no case that reaches this stop; a search of `t/` for its text finds nothing. A later edit could restore the name and the suite would still pass. The changeset's other two security-driven changes both have a regression test.

   - **Source:** `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md`, guidelines 232 (test the error paths) and 234 (a failing test for each defect fixed).
   - **Fix:** one case with a term whose label git refuses in a ref (for example one holding `:`) and a branch named with that term. Include the term a second time inside a longer word, so the old message would have shown it. Then assert exit 1, the message, and that the term is absent. It could share a case with finding 1.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the stop for a ref name git would refuse after redaction no longer says which ref or object is at fault, and no test covers that stop or its not showing a private term; both minor
```
