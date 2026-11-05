<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 303.1.3
     Window start: 621d6f11d07894a5fe1ab29a026d7603eb495f56   Run key: 621d6f11d078-1792167060
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: changeset for 303.1.3 at implementation-exec, round 3**

**What I checked.** I read the whole changeset and last round's improvements report, which is marked for this lens. I also read the current `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm` at lines 818–917 (`_check_calls`, `_call_exempt`, `_exemption_tally`) and 1334–1599 (`_is_call_word`, `_find_shell_spawns`, `_qualified_ok`, `_find_raw_io`). I grepped the module for existing look-behind and statement-context helpers.

**Last round's finding is fixed.** The `IO::File` branch now finds the call with a match in `$scan` and takes its arguments from `_call_args`, the same way the `open` and `open[23]` branches do. The hand-written `split` is gone.

**New code that reuses what exists:**
- The control-word guard uses the existing `_peek`.
- `_call_exempt` taking `$f` plus named pairs removes the threaded `$rel`/`$seen` positional arguments rather than adding code.
- The `unparsed` flag is set at the two places that already push `_unparsed_violation`. It is limited to `io_boundary` because `git_z` matches on `$code`, not on the masked text, and that is correct. A shared helper for two lines is not worth it.
- The `<<~` check moved rather than being duplicated.
- The tests reuse `seed`, `lines_of` and `%FIXTURE_IO`.

**Findings**

1. **This adds a fourth hand-written copy of the clamped look-behind window** (`PerlConventions.pm` :1532–1533; changeset lines 227–228).
   - `substr($scan, $off > 16 ? $off - 16 : 0, $off > 16 ? 16 : $off)` repeats an idiom that already appears in three places:
     - `_is_call_word` (:1338–1339, 64 chars)
     - `_qualified_ok` (:1556–1557, 24 chars)
     - the `utf8` branch of `_find_raw_io` (:1571, 8 chars)
   - The new copy is also the hardest of the four to read: the clamp is written out twice inside one `substr`.
   - Fix: add a `_before($scan, $off, $n)` that returns the up-to-`$n` characters before `$off`, and call it from all four sites. The new branch then reads `$ok = _before($scan, $off, 16) =~ /\b(?:use|require|no)\s+\z/;`.
   - Gain: the clamp arithmetic is written once and the call sites read as intent (R2, R3). This is advisory and small. The fourth copy puts it past the Rule of Three.

Outside this lens, noted for the misalignment and clarity reviewers: the new comment at :1521–1522 says "Any other use but `use` or `require`", and perl.md says "unless it is a `use`". The regex also accepts `no`. The comment and the doc should name all three forms, or the regex should drop `no`.

```cwf-review
state: findings
summary: the IO::File use/require check hand-writes a clamped look-behind substr for the fourth time in the scanner; a small shared helper would replace all four copies; last round's argument-splitter duplication is fixed
```