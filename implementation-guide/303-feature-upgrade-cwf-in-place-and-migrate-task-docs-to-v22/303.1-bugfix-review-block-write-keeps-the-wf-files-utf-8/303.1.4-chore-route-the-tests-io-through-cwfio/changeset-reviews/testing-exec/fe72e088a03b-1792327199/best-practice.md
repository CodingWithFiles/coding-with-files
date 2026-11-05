<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 303.1.4
     Window start: fe72e088a03b06cc624c24c9d3e32d5084b23bc6   Run key: fe72e088a03b-1792327199
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Best-practice review: testing-exec, task 303.1.4

**What I checked.** I read the changeset and listed every source directory. Only the Perl sources apply, because the diff touches a Perl scanner module, two `.t` files, `perl.md`, a hash entry and wf files. The golang and postgres sources have nothing to say about this diff. The Claude-Code sources are about agents and config, which the diff doesn't touch. All of them were readable. In full or by targeted search I read `testing-debugging.md`, `references.md`, `regular-expressions.md` and `subroutines.md`, all under `/home/matt/analysis/perl-best-practices/best-practice-analysis/`.

**Where the changeset is consistent with the sources:**
- `t/status-set-one-read.t`: the change assigns the overrides straight to the globs (`*CORE::GLOBAL::open = …`). The `no strict 'refs'` is now limited to a `do { }` around the one symbolic glob lookup, and a comment above it explains why. Before, the pragma covered the whole BEGIN body. This is what `testing-debugging.md` #238 asks for (turn strictures off for one category, in the smallest scope) and `references.md` #145 ("scoped as tightly as possible … with a comment").
- `PerlConventions.pm` `_is_call_word`: the old single sigil guard is now two lines. A name after `$` or `@` is never a call. A name after `%`, `&` or `*` is a call only when an argument list follows. That is correct Perl: `$` and `@` are never binary operators, while `%`, `&` and `*` can be. The anchors are `\A` and `\z` (`regular-expressions.md` #149). The new regexes match the helper's existing one-line guard style, and the comment states the rule with an example.
- `t/validate-perl-conventions.t` adds passing cases for the loop-variable false positive (`for my $pipe (@p)`, `foreach my $open (@x)`, `foreach my $system (@c)`) in both scanners' lists. That is a regression test for the reported bug, per `testing-debugging.md` #234.

**Finding (advisory):**

1. The g- file's "Test Failures" section records that no converted `decode_text` site has been shown to matter. Dropping `decode_text` on the reader output at `t/cwf-markdown-reader.t:78` survives as an equivalent mutant, because that test's input makes the call a no-op. `testing-debugging.md` #233 names wide characters as a boundary input to cover, and #232 asks for tests that can fail. This task exists to make the tests' text IO handle UTF-8 correctly, so one test feeding non-ASCII text through a converted `decode_text` site would close the gap. At present it is only noted. The gap is disclosed, not hidden. Whether to add the test before j- is the owner's call.

```cwf-review
state: findings
summary: no test shows that any converted decode_text call does anything, because their inputs are ASCII; the testing record notes the gap instead of adding a wide-character input that would catch a dropped decode
```