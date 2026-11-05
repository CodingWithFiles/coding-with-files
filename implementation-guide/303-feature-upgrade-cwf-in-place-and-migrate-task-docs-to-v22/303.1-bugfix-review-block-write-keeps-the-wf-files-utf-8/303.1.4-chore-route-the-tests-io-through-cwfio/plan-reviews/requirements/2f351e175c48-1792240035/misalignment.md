<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 303.1.4
     Window start: 2f351e175c4833fccfe2f4091c3a88da19c244ff   Run key: 2f351e175c48-1792240035
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review of the 303.1.4 requirements plan, round 4. One minor finding.

**Last round's findings are fixed in the current file.**
- Finding 1 (the scanner skips the `CWFTest::`/`CWFTestShim::` modules): owner decision 3 and FR2 now allow a general widening of the "is this Perl" check to any `package` line, with a pass seed and a fail seed (AC2). This matches `_check_file` (`.cwf/lib/CWF/Validate/PerlConventions.pm:671`).
- Finding 2 (name the existing override mechanism): FR1 now says the test adds `t` to the walked roots and merges the `t/lib` exemptions using the `local` override that `t/validate-perl-conventions.t:26–33` already uses. FR3 says the merge adds to the product's entries rather than replacing them, so `_exemption_tally` still counts both.

**Alignment set.** It reports `defects: 1` (central-template-pool's `applies-when` is truncated); that entry does not apply here. The entries that apply are all followed:
- standing-requirements.md: copied verbatim.
- hash-updates.md: the Constraints section refreshes the hash entry in the same commit.
- shell-hygiene.md: NFR4 uses list spawns and positional parameters.
- docs/conventions/perl.md: FR6 follows its fix-the-scanner-with-a-seed-test rule, and FR9 updates it.

**Changeset.** It holds only the plan file, so there was no code to check.

**Other plan claims I checked against the tree, all accurate:**
- `CWFTest::Fixtures` already has `run_cmd`, `write_file`, `read_file`, `must_read_text` and `must_read_bytes`.
- `CWF::IO` has `capture_cmd`, which feeds stdin but does not capture stderr separately. That supports keeping `run_cmd` (FR3).
- The two `_shell_quote` copies are at `t/backlog-manager.t:61` and `t/backlog-bootstrap-changelog.t:72`.
- The four inline copies of the TAP output setting are the files FR5 names.
- `perl.md:242` says "`t/` is not scanned".
- `t/lib` holds six modules and `reader-inc-probe`.

**Sources.** 3 of 22 cited sources were supplied (the path cap was 8). None of the claims I checked depended on the 14 that were not supplied.

### Findings

1. **FR3 wants a message the scanner does not produce, and FR1 says to use the scanner's messages** (FR1, FR3, AC3).
   - `_exemption_tally` (`PerlConventions.pm:900–919`) hard-codes the fix text "… in PerlConventions.pm" for `exemption_unused` and `exemption_ambiguous`.
   - FR3 requires the message for a `t/lib` entry to point at the `t/lib` table, not at `PerlConventions.pm`. FR1 says the test fails "with the scanner's messages". FR2 rules out a `t/`-specific `.cwf/` change.
   - So the FR3 message can only come from the test rewriting the scanner's text for violations on `t/` keys. Neither FR1 nor FR3 says this, and the test would be quietly coupled to the scanner's wording.
   - Fix: pick one and write it into FR3.
     - (a) The FR1 test rewrites the fix text for exemption violations on keys under `t/`.
     - (b) A general scanner change, with a seed test: name the source table in the message instead of the file. This is allowed only if FR2's list of permitted `.cwf/` changes is extended.
     - (c) Drop FR3's message clause and accept the scanner's text.

```cwf-review
state: findings
summary: the test-exemption requirement wants unused-entry messages to point at the t/lib table, but the scanner hard-codes PerlConventions.pm in that text and product changes are barred, so the plan must say whether the test rewrites the message or the requirement is dropped
```