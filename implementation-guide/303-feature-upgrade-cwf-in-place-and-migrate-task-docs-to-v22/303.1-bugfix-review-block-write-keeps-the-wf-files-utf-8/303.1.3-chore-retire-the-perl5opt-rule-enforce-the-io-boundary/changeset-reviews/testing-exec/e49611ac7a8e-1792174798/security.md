<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: testing-exec   Task: 303.1.3
     Window start: e49611ac7a8ebd3ea4010311588b9c09f1419e59   Run key: e49611ac7a8e-1792174798
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Security review: testing-exec changeset, task 303.1.3**

The changeset has one actionable finding. Its only production change is to the `no_shell_spawn` / `io_boundary` scanner in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm`: the round-5 fixes, which are a `$NEAR` constant, a `$value_block` flag and a look-ahead for the multi-variable `foreach`. The rest of the changeset is the manifest hash, test seeds in `t/validate-perl-conventions.t` and the f-/g- task docs.

**What I checked**

- **(a) Shell spawns and command construction.** The changeset adds no spawns. The concern is whether the scanner changes hide an existing spawn from `no_shell_spawn`.
  - **Multi-variable `foreach` (lines 1195-1202).** When a condition bracket closes and the next character is `(`, the scanner sets `$control=1` and `$prev='op'`, so that next `(` becomes the condition. In valid Perl, a `)` closing a control word's bracket can only be followed by `(` in `for my ($k,$v) (...)`. A modifier form such as `if (...) (` is a syntax error. So this branch cannot be steered into misreading valid code. The look-ahead skips comments and then resets `pos`, so it does not move the scan position. Sound.
  - **`$value_block` (lines 1102 and 1175-1179).** `do` and `eval` are in `%OPERAND_WORD`, so a `{` after them was never a subscript. The flag correctly makes the block close to a term. `sub do {` returns early at line 1067 and `->do` at line 1068, so neither sets the flag. A stale flag only lasts until the next word and only biases towards `term`, which does no harm here.
  - **Gap:** see finding 1.
- **`$NEAR` refactor.** All seven former `64` sites now use `$NEAR = 64`, and no bare `64` remains. `_before(..., 8)` and `_peek`'s 256 are unchanged. No change in behaviour.
- **Manifest.** The new sha256 for `PerlConventions.pm` (`ff20ac57…`) matches the working file.
- **(b), (c), (d).** No git-output parsing, environment-variable handling or prompt-substitution surfaces change. The f-/g- docs and the test seeds are inert data, and nothing in them reads as an instruction to a model.
- **(e) Pattern risk.** Covered in finding 1.

**Finding 1: the `do`/`eval` block fix misses a comment before the block, and a later `system()` stays hidden**

- **Where:** line 1102, `$value_block = ($w eq 'do' || $w eq 'eval') && _peek(qr/\A\s*\{/);`
- **What is wrong:**
  - `_peek` reads raw source, and `\A\s*\{` does not skip comments. The `)` look-ahead added in this same diff does skip them (`(?>(?:\s+|#[^\n]*)*)`), and its comment explains why.
  - So in `my $avg = do # n\n{ sum(@x) } / $n;\nsystem $x;\nmy $r = $q / 3;\n`, the flag stays 0 and the block closes to `stmt`.
  - The `/` then opens a pattern that runs to the next `/`, which blanks `system $x`. That is the same hidden-spawn shape the round-5 security finding reported. This seed is the new "after a do block divided" seed with a comment added, and I traced it by hand. I could not run it, because I may not create files.
- **What to do:**
  - Use the same comment-skipping look-ahead for the `do`/`eval` check, so the two decisions cannot drift apart.
  - Add the commented seed to TC-1.
- **Severity:** low and latent. No instance is in the tree, and `security-review.md` § (a) already notes that the scanner works by heuristics outside the forms it reports as `unparsed`.
- **Same shape, outside this changeset:** the control-word peek at line 1101 (`\A\s*(?:(?:my|our|state)\s+)?…\(`) does not skip a comment either, e.g. `for my # c\n($k, $v) (%h) {`. Worth fixing in the same pass.

```cwf-review
state: findings
summary: the new do/eval block check skips only spaces, not comments, before the brace, so a comment there still makes a following slash open a pattern and hides a later system() call from the shell-spawn check (latent)
```