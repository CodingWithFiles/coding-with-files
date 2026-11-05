<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303.1.3
     Window start: c5321c94b27300ada4f1cd71ca857616e8b70d00   Run key: c5321c94b273-1792169890
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: changeset, implementation-exec, Task 303.1.3 (round 4)

**Alignment set:** 14 entries, `dropped: 0`, `defects: 1`. The defect is a truncated applies-when on `central-template-pool`. This changeset touches no template and no phase set, so the truncation doesn't weaken this review.

**Entries that applied:**
- `docs/conventions/perl.md`
- `.cwf/docs/conventions/hash-updates.md`
- `.cwf/docs/conventions/standing-requirements.md`

None of the other entries' conditions are met.

**Last round's finding, checked against the code as it stands:** fixed. The code accepts `use`, `require` and `no`. The `_find_shell_spawns` comment and `perl.md` now both name all three. `perl.md` also covers the new `FileHandle`, `->open` and `POSIX::system` behaviour, so the single statement of the rule matches the code.

**Other checks:**
- **`_before`:** I grepped for the old windows (`$off > N ? …`). All five hand-written look-behind windows now call `_before`, and none remain.
- **Helper reuse:**
  - The trap-line check reuses `_sub_at`.
  - The control-word guard keeps the existing `_peek`.
  - The `IO::File` arm and the `->open` arm share the new `_io_file_open_ok`. It is one helper for two callers, not a parallel copy.
  - Arguments still come from `_call_args`.
- **Hash:** the `script-hashes.json` entry for `PerlConventions.pm` is refreshed in the same change, as `hash-updates.md` requires.
- **Tests:** they reuse the existing `seed`, `lines_of`, `write_fixture` and `@SHELL_FAIL` / `@pass` structures.

### Findings

1. **Minor: a doc comment is now attached to the wrong sub** (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm:1342-1351`).
   - `_before` was inserted between `_is_call_word`'s two-line doc comment ("True when the word at $off is a call or a keyword, not a name…") and the sub itself.
   - So `_before` now carries a three-line comment, two lines of which describe a different function, and `_is_call_word` has none.
   - Everywhere else in the module, each comment sits directly above the sub it describes.
   - Fix: move `_before` (and its "Up to $n characters…" line) above the `_is_call_word` comment.
   - Cites `docs/conventions/perl.md` (the module's own layout), and R2.

```cwf-review
state: findings
summary: last round's use/require/no mismatch is fixed and the new lookback helper replaces every hand-written window; minor: the lookback helper was inserted between the call-word test's doc comment and its sub, so that comment now heads the wrong function
```