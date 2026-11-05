<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 303.1.4
     Window start: 24d008fb61b1bfd5368ec43c06e3f22be309d9ef   Run key: 24d008fb61b1-1792320899
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

One advisory finding. The changeset is the third fix round and is mostly small. The new code is the `$WHOLE_VARIABLE` / `$SUBSCRIPTS` regexes, a renamed shell table, a skip for a runner's glob or reference, one variable extraction in a test file, a `have_git` test, test seeds, a perl.md line and the hash bump.

What I checked:
- `$WHOLE_VARIABLE` (PerlConventions.pm:1523-1527): the only other variable regex in the module is the lexer's token rule at :1066-1068. That one matches tokens from a stream and has no subscripts or anchors, so it can't serve as a whole-argument test. Not a duplicate.
- `%SHELL_OR_WRAPPER`: a rename only. The previous round's split into shells and wrappers is still in place, and `_program_base` is the single program-name helper.
- `t/cwftest-fixtures.t`: the new `have_git` test calls the existing helper (t/lib/CWFTest/Fixtures.pm:699). The `use CWF::IO ();` line in `t/report-preserve.t` and the one-line variable extraction in `t/task-workflow-delete-containment.t` are as small as those changes can be.

Finding:

1. **The new glob/reference skip repeats `_is_call_word`'s sigil check, and the two now give different answers** (PerlConventions.pm:1609-1610, R2, R3).
   - `_is_call_word` (:1390) already decides that a name preceded by `[\$\@%&*]` is not a call. It misses only the qualified case, because the character before `run_quiet` in `*CWF::IO::run_quiet` is `:`.
   - The new line restates that decision for runners only, widened to allow a `(?:\w+::)*` qualifier, and adds "`\&name(...)` is a call".
   - Result: a qualified `\&CWFTest::Fixtures::run_cmd({}, 'sh', '-c', $s)` is checked, but the unqualified `\&run_cmd({}, 'sh', '-c', $s)` is still dropped by `_is_call_word` and never checked. One question, "is a sigil-prefixed name a call?", now lives in two places that disagree.
   - Suggested change: put the qualifier allowance in `_is_call_word` itself, e.g. `(?:[\$\@%&*](?:\w+::)*|->\s*|\bsub\s+)\z`. That covers every name, including `*CORE::GLOBAL::system = ...`. Then keep only the runner-specific "`&name(` / `\&name(` is a call" exception, either inside `_is_call_word` behind a runner flag or as one line at the call site.
   - That leaves one home for the sigil rule. The existing seeds at t/validate-perl-conventions.t:1057-1075 would cover the change.

```cwf-review
state: findings
summary: the scanner's new skip for a runner's glob or reference repeats the sigil check in the existing call-word helper for qualified names only, so a qualified backslash-ampersand runner call is checked but the unqualified one is not; fold the qualifier into that helper
```