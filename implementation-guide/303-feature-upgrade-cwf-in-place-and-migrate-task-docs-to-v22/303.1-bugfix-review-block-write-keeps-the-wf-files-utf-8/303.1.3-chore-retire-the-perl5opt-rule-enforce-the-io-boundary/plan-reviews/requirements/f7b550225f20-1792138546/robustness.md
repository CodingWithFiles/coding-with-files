<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.1.3
     Window start: f7b550225f200d91a58fe527bf860e068d9fdda1   Run key: f7b550225f20-1792138546
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review, round 3 (fix round): `b-requirements-plan.md` for 303.1.3 (requirements).

**What I checked.** All five round-2 findings are fixed in the current file:
- The JSON::PP object-method route is a pass seed, and FR4 names the flagged encode/decode forms.
- Paren-less seeds are added (`system $x`, `exec "$d/prog", @ARGV`, `open my $fh, '<', $f`).
- FR5 excludes strings, `qw()` and `no warnings 'exec'`, with pass seeds for each.
- "Both rules" uses the `_check_file` Perl test, and `hook-stub` passes.
- AC9 records 303.1.4 and the D11 reordering.

The changeset touches only the plan file, so no code rubric applies.

I checked the revised scope against `.cwf/lib/CWF/Validate/PerlConventions.pm`: `validate`, the `@SCAN_ROOTS` and `@HOOK_ROOTS` walks, `_check_file` and `_strip_pod_and_comments`. I also checked every in-tree `open`/`system`/`exec` word in the FR4/FR5 roots.

**Findings**

1. **FR4 does not have the exclusions FR5 now has, and the tree already has I/O words that a regex would flag.** `_strip_pod_and_comments` keeps string literals and code-only identifiers. Sites outside `CWF::IO`:
   - `'open'` string literals: `ActiveHours.pm:426`, `ToolCheck.pm:430`, `ToolCheck/Plugin/BashRules.pm:30`.
   - `open` inside quoted messages: `TaskLayout.pm:481` (`"open:$task_dir:$!"`), `SecurityReview.pm:385`, `TaskStack.pm:221`.
   - `@open`: `TaskState.pm:3148`.

   FR4 says nothing about strings, sigilled variables or heredoc bodies, and AC4's pass list has no such seed. "Validate passes the tree" then needs one per-call exemption for each harmless word, or a loosening nobody asked for.
   - Fix: give FR4 the same "not inside a string, `qw()`, heredoc body, or a `$`/`@`/`%` name" clause as FR5.
   - Add AC4 pass seeds: `'open'` as a value, `die "cannot open $f"`, and `@open`.

2. **FR5's pass seeds cover only double-quoted strings and single-quoted `git`, but the tree uses the other quote forms too.**
   - Single-quoted spawn words already in the tree: `TaskState.pm:6026` (`$shape = 'exec'`), `PhaseSetHistory.pm:63` and `TaskState.pm:1068` (`'…-exec'`), `tool-check-seed:126` (`'no-find-exec'`).
   - `checkpoints-branch-manager:51/61/85` use `system("git", …)`: a double-quoted literal with nothing to interpolate. "Non-interpolating literal" can be read as single-quoted only, and that reading fails three in-tree sites.
   - Fix: add pass seeds for a single-quoted spawn word (e.g. `$shape = 'exec'`) and for `system("git", @a)`.
   - Say in FR5 that a double-quoted literal with no `$`/`@` counts as non-interpolating.

3. **FR4's roots overlap.** `.cwf/scripts` contains `.cwf/scripts/hooks`, which is also in `@HOOK_ROOTS`. Walking each root set independently, as `validate` does today, reports each hook violation twice, and NFR5's shared walker would report an unreadable or symlinked hook twice as well.
   - Fix: state in FR4 and NFR5 that each file is checked once per rule, with roots deduplicated.
   - Make AC4's git-hook seed and AC7's hook-root cases assert exactly one violation.

```cwf-review
state: findings
summary: the raw-IO check has no string/variable exclusion, so in-tree 'open' literals, open-in-error-messages and @open would fail validate; single-quoted 'exec' and system("git") need pass seeds; overlapping scripts/hooks roots double-report
```