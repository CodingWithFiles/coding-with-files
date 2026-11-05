<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 303.1.4
     Window start: 171122bc703d09905f4fa4c3b8a7ff3f931b3c97   Run key: 171122bc703d-1792240531
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/d-implementation-plan.md` (implementation).

**Sources.** All five listed directories could be read. Only the Perl set applies here. I read `io.md`, `testing-debugging.md`, `static-analysis.md`, and the relevant parts of `naming-conventions.md` and `modules.md`. The golang, postgres and claude-code sets (hooks, CLAUDE.md, prompt engineering) have nothing to say about a Perl test-suite refactor, so I judged them from their file names and did not apply them.

**Consistent with the sources:**
- `tap_utf8()` sets `:encoding(UTF-8)` on Test::Builder's existing handles. That is the validating layer `io.md` asks for (not `:utf8`), applied with `binmode` because the handles are already open.
- Slurp and spew go through checked helpers, commands run as argument lists, and `_shell_quote` is removed. This follows `io.md` 128/129 and the `security` theme in `static-analysis.md`.
- Raw IO that must stay raw is exempted per call, with a reason and a count, and a `exemption_unused` tally keeps the exemptions honest. `static-analysis.md` asks for the same with `## no critic`: name each exemption, give its reason, and treat it as debt.
- The product's scanner tables are overridden with `local`, which follows the existing `t/validate-perl-conventions.t` pattern. `tap_utf8` joins Fixtures' existing `@EXPORT_OK`, which matches `modules.md` 223 (export only on request).
- Seeded failure cases are in place: raw open, a missing shebang or package line, an unreadable file, a `tap_utf8` call only in a comment, and an unused exemption. This meets `testing-debugging.md` 232. The FR1 suite check comes last because it cannot pass, and so cannot be committed, until every file is converted. Running it locally after each batch (Step 4) is a reasonable way to honour test-first under the rule that every commit is green.

**Findings:**

1. **Step 2 puts the scanner change before its seeds, and never shows the fail seed failing beforehand.** The plan's own Workflow line says "Test → Minimal impl". `testing-debugging.md` 229/232/234 adds that a new test should fail before the fix it targets, or it is testing the wrong thing. A shebang-less `package Foo::Bar;` file is skipped by the current check, so the fail seed should report nothing before the widening. Fix: add the seeds first, run them on the unchanged scanner, record that the fail seed fails (in f-), then widen `_check_file`.

2. **Step 6 makes `t/test-suite-io.t` call `CWF::Validate::PerlConventions::_mask_literals` and depend on its `->{scan}` key.** `naming-conventions.md` 32 says a leading underscore means internal, not for outside callers, with no compatibility promise. FR2 bars changes to the product module, so making it public is not an option. If the sub or its return shape changes, the suite test breaks. Most likely it fails loudly on every file, but that is still a coupling the plan does not admit to. Fix: name it in the plan, and in the test's comment, as a deliberate white-box dependency on scanner internals, the same kind as the `local` table overrides, so whoever later changes `_mask_literals` knows the test relies on it.

```cwf-review
state: findings
summary: the scanner-widening seeds are written after the change and never shown failing first, against test-first practice; the suite check calls the scanner's private literal-masking helper without recording that dependency
```