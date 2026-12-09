<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 321
     Window start: 7c35f7a8d6c8cb0c1e47f050debc8bdf57bb047a   Run key: 7c35f7a8d6c8-1796820049
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `COMMANDS.md`'s `cwf-manage` table gains a `source-record` row marked installer-internal (Useful)
- misalignment-2: applied — minor; same fix as security-1 (Correct)

## Misalignment review: Task 321 implementation plan (round 1)

**Prior input.** The design-phase misalignment report is marked for the misalignment lens. Its one finding was that the classifier's inputs needed `$AGENT_BASE_FORM`. That is applied: Step 2 lists it alongside the four other named constants, quoted with `\Q…\E`.

**What I checked against the code:**
- **`ReportPreserve.pm`.**
  - `$AGENT_BASE_FORM` is at :70 and `$HOME_OF` at :76–77.
  - The home block in `private_locations` (:111–141) and the literals in `_normalise_once` (:203–208) match the plan's line references.
  - The extraction reuses the existing home and realpath logic rather than adding a second copy.
- **`cwf-manage`.**
  - `display` is already imported from `CWF::IO` (:29). `decode_text` and `print_bytes` exist (`IO.pm:58`, `:108`) and will need adding to that import.
  - The usage-error exit 2 (:1699), the dispatch table (:2112) and the line numbers :624/:626/:767/:768 all match.
  - The existing test `t/cwf-manage-resolve-source.t` overrides `die_msg` (:31), as the plan says.
- **`install.bash`.**
  - `die` and `log` are at :40–41, and the version heredoc is at :461–469.
  - The `|| rc=$?` pattern with a separate `local` follows :432–446.
  - The clone is at :492.
- **Alignment set** (0 dropped, 1 defect: `central-template-pool` has a truncated `applies-when`; that entry does not apply here). The plan matches each entry that applies:
  - `hash-updates`: both hashed files are re-recorded in the same commit.
  - `perl.md`: I/O goes through `CWF::IO`, and git is called with no shell.
  - `design-alignment`: the new subcommand is additive, so there is no alias obligation.
  - `standing-requirements` and `glossary`.
- **Entries that do not apply:** `shell-hygiene`, `tmp-paths`, `worktree-process` and `git-path-output`.
- **Dead-code heuristics.**
  - `user_home` and `home_locations` each have two callers.
  - `resolve_home_form` has one function as caller (two call sites); the design settled this.
  - The installer's Bash `case` repeats the home spelling, but it runs before the clone, which the design accepts.
- **Changeset.** It contains only the c- and d- phase files and no code, so it has nothing to check for alignment.

One test note (not a finding): `t/lib/CWFTest/PrivacyHome.pm` already pins the home for a child process, which a test running the `source-record` subcommand in its own process will need. Within one process, `local $CWF::ReportPreserve::HOME_OF` does the same job. e- should name these rather than invent a new mechanism.

## Findings

1. **The new `source-record` subcommand is added to `cmd_help` but not to `COMMANDS.md`'s `cwf-manage` table.**
   - **Where:** Step 4, "one help line marked for the installer's use"; Files to Modify does not list `COMMANDS.md`.
   - **What is wrong:** `COMMANDS.md` § "Installation Management (`cwf-manage`)" (:95–111) lists every subcommand, and the project `CLAUDE.md` calls it the curated reference. After this change the help text and the reference disagree.
   - **What to do:** Add a row marked installer-internal under Supporting Changes, or state in d- that it is left out on purpose.

   Grade: Useful, minor

2. **Only two of the resolved source's messages go through `display`; the failure messages that use the same value do not.**
   - **Where:** Step 3, "Wrap `$source` in `display()` at :624 and :767".
   - **What is wrong:** These messages also print `$source` raw:
     - `cwf-manage` :627 (`Failed to query remote tags from $source`)
     - :633 (`No version tags found at $source`)
     - :769 (`Failed to clone $source`)
     - :891 (`$source at $ref`)

     They are the messages most likely to show a bad source, and after this task `$source` can hold a substituted home and decoded characters. Elsewhere in the file every path in a `die_msg` goes through `display` (for example :141, :163, :304), so wrapping two of six uses is inconsistent. c- D6 limited the change to the two log lines, so this widens the design slightly. The owner can waive it.
   - **What to do:** Wrap `$source` in `display()` at :627, :633, :769 and :891 as well, in the same edit as Step 3.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the plan reuses the existing privacy-module home rule and CWF::IO helpers, but the new source-record subcommand is missing from the COMMANDS.md cwf-manage table, and the escaping helper is applied to only two of the six messages that print the resolved source
```