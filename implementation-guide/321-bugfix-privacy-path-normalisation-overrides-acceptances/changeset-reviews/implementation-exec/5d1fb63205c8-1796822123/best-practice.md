<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 321
     Window start: 5d1fb63205c89a4d818746c64eb77471dc7c2da6   Run key: 5d1fb63205c8-1796822123
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — both are details of round 2's fallback
- best-practice-1: applied — minor; same fix as misalignment-1; the helper uses `$HOME_FORM`, so the spelling lives in one module (Correct)
- best-practice-2: applied — minor; the old-release case with an empty home asserts the record kept and the NOTE logged (Correct)

## Best-practice review: implementation-exec, Task 321 (round 3)

The prior-round input is a best-practice report for this phase (its marker names this lens), and I used it as context only. The changeset is round 2's fix delta:
- `$DASHED_LEAD` in `.cwf/lib/CWF/ReportPreserve.pm`;
- `keep_source_readable`, which now takes no source argument and expands the recorded `~` inline, and the line-break guard in `write_version_file`, both in `.cwf/scripts/cwf-manage`;
- new cases in `t/cwf-source-home-form.t`;
- hash refreshes and the wf-file review record.

**Sources.** I enumerated all nine listed directories with Glob, and all are readable. This is a Perl change, so I read the Perl and software-design sources that apply:
- `~/analysis/perl-best-practices/best-practice-analysis/regular-expressions.md` (#164/#165)
- `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (#232/#233)
- `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md`
- `~/analysis/software-design-best-practice/best-practice-analysis/design-for-change.md`

The claude-code, golang, postgres, requirements, product-development and agentic-saas sources do not apply.

**Last round's findings, checked against the current code:**
- **1 (hand-copied `-~` boundary):** fixed. `$DASHED_LEAD` is defined once and used by both `source_form` (line 190) and `normalise_paths` (line 223). The dead `\A` branch is gone, and `\G` stays only in the normaliser, where it matters. It is a string rather than a `qr//`, but it is interpolated into string-built alternations, so this is not a finding.
- **2 (undecodable fallback untested):** fixed. The new case uses a `\xff` home and asserts both that the record is kept and that the NOTE is logged.

**Consistent with the sources:**
- The `write_version_file` guard rejects the input before anything is written, and the test asserts both the refusal and that no file appears (#232).
- The `eval { decode_text(...) }` result is judged by `defined`, not by `$@`.
- The test pins `CWF_SOURCE` during the fallback to show the override cannot reach the record.

## Findings

1. **Expanding the home form is now written out twice, and neither copy uses the shared placeholder constant**
   `keep_source_readable` (`.cwf/scripts/cwf-manage:655`) repeats the `s{\A(file://)?~}{($1 // '') . $home}` substitution from `resolve_home_form` (line 203). Both hard-code a literal `~`. `source_form`, which decides that a value is a home form, matches it as `\Q$HOME_FORM\E` (ReportPreserve.pm:191). So three places now encode how a recorded home is spelled, and only one uses the constant. If the spelling changes, `source_form` follows and both expanders silently stop matching. The fallback would then record the unexpanded `~`, which an older release cannot read. This is the same drift that last round's finding 1 removed for `-~`.
   Sources: `design-for-change.md`, "Anticipate Change by Where You Cut" (put a boundary around a decision likely to change); `simplicity.md`, "Design for the Reader" (crucial information hidden in far-away code); `regular-expressions.md` #164/#165 (build a pattern from the named piece it depends on, not a hand transcription).
   Fix: one helper, e.g. `expand_home_form($value, $home)`, built from `$HOME_FORM`, called by both. `resolve_home_form` keeps its stop policy and `keep_source_readable` its NOTE.
   Grade: Correct, minor

2. **The reason given for the inline expansion, an unknown home, is never tested**
   The new comment at `cwf-manage:651-652` says the expansion is done inline because `resolve_home_form` "would stop the update part-way on an unknown home". The `defined $home ? … : undef` branch is that case. The tests cover a known home and an undecodable one, but not a home that `user_home` rejects (`''` or `/`). If someone later "simplifies" this back to `resolve_home_form`, every test still passes, and an update with an unresolvable home dies after the laydown instead of logging the NOTE.
   Source: `testing-debugging.md` #232 (assert the failure path) and #233 (boundary inputs).
   Fix: in the `exit 1` stub subtest, set `HOME_OF` to `sub { '' }`. Assert that `cwf_source` is unchanged and the NOTE is logged.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: last round's best-practice fixes are in; expanding a ~ source is now hand-written twice with a literal ~ rather than the shared constant, so the old-release fallback can drift, and its unknown-home case, the stated reason for that copy, is untested
```