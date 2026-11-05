<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 303.1.3
     Window start: e49611ac7a8ebd3ea4010311588b9c09f1419e59   Run key: e49611ac7a8e-1792174798
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Scope.** I reviewed the testing-exec changeset against the sources listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.1.3/best-practice-context-testing-exec.out`. The changeset is:
- the round-5 review fixes in `.cwf/lib/CWF/Validate/PerlConventions.pm`;
- the hash bump for that file;
- three new seeds in `t/validate-perl-conventions.t`;
- `f-implementation-exec.md` and `g-testing-exec.md`.

All five source directories could be listed. Only the Perl sources apply to this diff, so those are the ones I read in full: naming-conventions, values-expressions, variables, regular-expressions, testing-debugging and static-analysis. The claude-code sources cover CLAUDE.md, hooks, prompts and settings, and nothing in the diff touches those. The golang and postgres sources have nothing to match: the diff has no Go and no SQL.

**Consistent with the sources:**
- The 64-character width is now named once (`my $NEAR = 64;`, line 971) and used at all seven call sites. No bare `64` is left in the file (values-expressions #37, "name your magic values"). A file-scoped capitalised lexical matches house practice, e.g. `$CONTEXT_MAX_LINES` and `$ROUND_MAX_BYTES`.
- Each security fix has a regression seed: a do-block followed by a divide, a multi-variable foreach, and a condition whose block comes after a comment and newline. This follows testing-debugging #234 (add a failing test before fixing) and #232 (test the failure path).
- The new look-aheads use `\G…/gc` with an atomic group and reset `pos` afterwards. That is the tokeniser idiom in regular-expressions #163, and #169 (no useless backtracking).
- g- records its one deviation from the plan (TC-13's wording) and why. TC-16's non-executable case was checked with a scratch probe rather than a `t/` test, and the doc says `t/` changes belong to 303.1.4. That is a recorded scope boundary, so I have not counted it as a finding.

**Findings (all minor, advisory):**

1. **`$NEAR` does not say what it measures** (`PerlConventions.pm:971`). It is a bare adjective. naming-conventions #23 wants an adjective plus a noun (`$max_depth`), and the module's other sized constants carry their unit (`$CONTEXT_MAX_LINES`, `$ROUND_MAX_BYTES`, `$RECORD_MAX_BYTES`). Each use site, such as `substr $scan, $at, $NEAR`, only reads as "characters" because of the comment at line 970. A name like `$NEAR_CHARS` would carry that itself.

2. **`_peek`'s 256 is still a bare literal, and the new comment repeats it** (`PerlConventions.pm:1007`, and the comment at 1193–1194). This round named one look-around width but left the other inline. The new "Not _peek: its 256-character window…" comment now holds a second copy of the value. If `_peek`'s width changes, the comment goes stale silently, which is the drift risk last round's finding was about (values-expressions #37). Either name the width alongside `$NEAR`, or have the comment say "its bounded window", which states the real reason without the number.

3. **`$value_block` is a boolean named as a noun** (`PerlConventions.pm:1059`, 1102). naming-conventions #24 says a boolean should be named for the test it answers, e.g. `$awaits_value_block`. It copies the style of the existing `$control`, so fixing it means renaming both or neither.

4. **The same regex prefix is written twice on adjacent lines** (`PerlConventions.pm:1196` and `1198`). Both patterns start with `\G(?>(?:\s+|#[^\n]*)*)` and differ only in the final `\(` or `\{`. One match capturing `([({])` and branching on the captured character would remove the copy and the second regex run. Alternatively, a named `qr//` fragment would do it (regular-expressions #165).

```cwf-review
state: findings
summary: the new 64-character width name $NEAR omits its unit, _peek's 256 stays a bare literal now restated in a comment, the do/eval flag is a noun-named boolean, and two adjacent look-aheads repeat one skip-space-and-comments prefix
```