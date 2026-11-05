<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.1.4
     Window start: b731e8777dd8641fd051491e99c05a32d8808f20   Run key: b731e8777dd8-1792238567
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/b-requirements-plan.md` (requirements).

**What I checked**
- The current plan.
- The changeset. The only file in it is the plan, so there was no code to apply the rubric to.
- Last round's robustness report.
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: `_check_file`, `_check_init_script` and the roots.
- The tracked layout of `t/`.

I did not need the two source-history artefacts.

**Last round's six findings are all fixed in the current plan:**
- AC7 now counts passes and skips separately per file, against an environment-matched baseline.
- FR7 has its own check, AC8.
- There is no exclusion list any more (FR1).
- `t/lib` files are checked based on where they are (FR1).
- Untracked files are out of scope (FR1).
- NFR5 has its own check, AC9, and it says when the `t/` checks get switched on.

**Findings**

1. **FR5 does not cover Perl scripts in `t/` that are not TAP tests, and one real file would break.**
   - The `init_script` rule applies to every file with a shebang (`_check_file` sets `is_script`). FR5 replaces that rule with "the TAP helper call" across `t/`.
   - Two tracked scripts are not Test::More tests:
     - `t/lib/reader-inc-probe` (shebang, under `t/lib`, so FR1 checks it by location).
     - `t/test-output-format.pl` (shebang, not run by `prove`, checked by content).
   - The probe exists to pin cwf-markdown-reader's `%INC` for `t/cwf-markdown-reader.t`. Its header says it loads nothing the reader does not. Adding a call to the TAP helper (or `init_script`) would load extra modules and break that test. The probe also prints raw to `STDERR`.
   - Fix: say which rule applies to a non-TAP script in `t/`. Either name these two files as exemptions with reasons under FR3, or narrow FR5's check to files that load Test::More. Then add a case to AC5.

2. **AC1's "no violations" result passes even if the `t/` checks never run.**
   - FR1/FR2 make `t/` coverage depend on recognising the CwF source repository. If that recognition fails in the CwF repo, `t/` is quietly not walked, validate stays green, and AC1's first clause still passes.
   - The seeded-violation tests in AC1 run in temp trees, which may switch coverage on some other way, so they do not show that the real repository is recognised.
   - The failure is in the open direction: coverage disappears with nothing to show it.
   - Fix: add a requirement and an acceptance check that the real repository's run is positively shown to have walked `t/`, e.g. it reports the count of `t/` files checked, or a test fails if the repository is not recognised as the CwF source. This works the same way as `exemption_unused`, which already flags an exemption that matches nothing.

3. **NFR1's 10% budget may be impossible to meet, and the plan says nothing about what happens if it is missed.**
   - Tracked Perl under `t/*.t` and `t/lib` is about 3.3 MB, against about 2.3 MB under `.cwf/scripts` and `.cwf/lib`. Walking `t/` therefore more than doubles the Perl the scanner reads in the CwF repository.
   - a- sets no timing for the scanner's share of validate, so nobody knows whether a 10% total budget can be met.
   - Fix: before d-, measure what share of validate's time the scanner takes at `ab493b08`. Either set the budget from that measurement, or state what happens if it is exceeded. FR1's wording ("the CwF repository's own checks") already lets the `t/` checks run from a separate entry point, so validate's own budget is unaffected.

The rest of the plan is sound for robustness:
- The scanner still fails closed (NFR4, FR6).
- Stale and ambiguous exemptions are reported (FR3).
- TC-16 checks the exit code, the error message and that nothing was installed, without changing the mode of the tracked installer (FR8).
- Checks against hollowed-out conversions are covered by AC7 and AC8.

```cwf-review
state: findings
summary: the test-output encoding rule would force non-TAP scripts in t/ (the reader module-set probe) to load extra modules and break their test; the clean-validate check passes vacuously if repo detection silently leaves t/ unwalked; the 10% validate time budget looks unmeetable since t/ holds more Perl than .cwf/
```