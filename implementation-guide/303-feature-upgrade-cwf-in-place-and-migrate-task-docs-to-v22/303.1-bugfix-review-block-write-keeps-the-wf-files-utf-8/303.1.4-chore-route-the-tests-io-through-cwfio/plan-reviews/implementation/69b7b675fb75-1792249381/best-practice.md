<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 303.1.4
     Window start: 69b7b675fb758a186db73f8d24a5c59e3fb1522b   Run key: 69b7b675fb75-1792249381
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed the plan against the Perl sources: `io.md`, `testing-debugging.md` and `modern-perl-preamble.md` under `/home/matt/analysis/perl-best-practices/best-practice-analysis/`. I listed the golang, postgres and claude-code source directories, but they don't apply to a change to Perl test IO.

Most of the text-by-default revision follows the sources:
- **Encoding at the edges:** text is decoded at the edges and checked, invalid UTF-8 makes the call die rather than read as empty, and the byte variants are kept for byte-exact work. This matches `io.md`'s note on declaring an encoding for text IO (validating, with raw handling for binary).
- **Checked results:** `read_file` now dies on any failure except an absent file, `run_cmd` checks `waitpid`, and `must_read_json` dies with the path. This matches `io.md` guideline 129 (check every IO result).
- **`use utf8;`:** the plan adds it to all 34 files, including the 4 that are ASCII-only. `modern-perl-preamble.md` says to add it only when the source has non-ASCII. That is not a finding: `docs/conventions/perl.md` deliberately requires it on every file, and the project rule takes precedence.

**Finding 1 — the tests for Step 1b are not written first, and they don't cover the main valid-input path.** Sources: `testing-debugging.md` guidelines 229 (write the tests first), 232 (tests that fail) and 233 (test wide characters).

- **What the plan does:** Step 1b lists the `t/cwftest-fixtures.t` checks after the helper changes, in the same commit, and never records them failing against the current helpers. Step 2 does seed its tests first and records the fail seed failing in f-. The checks cover the write/read round trip, the deaths on invalid UTF-8, `run_cmd_bytes` passing bytes through, and `read_file` returning undef for an absent file.
- **What is missing:** nothing tests valid non-ASCII text going through a spawn. Nothing shows `run_cmd` encoding non-ASCII `stdin` and returning equal decoded stdout and stderr. Nothing shows `capture_text` decoding valid non-ASCII stdout, in both list and scalar context. Nothing shows `write_file_bytes` writing its bytes unchanged. The plan itself says a double encode is silent and ASCII fixtures hide it, and 21 `stdin =>` sites depend on exactly this path.
- **What to do:**
  - Write `t/cwftest-fixtures.t` first in Step 1b. Run it on the unchanged helpers and record in f- which checks fail; the deaths on invalid UTF-8 and `read_file`'s death should both fail.
  - Add the positive non-ASCII cases: a `run_cmd` stdin echo, `capture_text` in both contexts, and `write_file_bytes` reading back unchanged through `must_read_bytes`.

```cwf-review
state: findings
summary: the new text-helper tests are written after the helper change, never shown failing first, and lack a non-ASCII round trip through a spawned command's stdin and output, which is where a silent double encode would hide
```