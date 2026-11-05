<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303.1.4
     Window start: 69b7b675fb758a186db73f8d24a5c59e3fb1522b   Run key: 69b7b675fb75-1792249381
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review of `d-implementation-plan.md`, round 5, implementation plan. The subject this round is Step 1b and the Step 3 text/bytes rules, checked against b- FR10/AC12.

**Last round's findings.** Finding 1 is applied: Step 3 now sends the two signal-decoding helpers through `run_cmd`, uses `local $ENV{PERL5OPT}`, and limits `capture_text` to merged or stdout-only helpers. Finding 2 no longer applies, because no signal formula remains.

**Changeset.** The window holds no code. Its only files are BACKLOG.md and the task's docs, so the changeset rubric has nothing to apply to. The mechanical findings are harmless: the advisory paths are new files or a brace-glob, and the `_shell_quote` hits are the two subs Step 3 deletes plus historical docs.

**What I checked in the code.** `t/lib/CWFTest/Fixtures.pm` covers `write_file`'s flag sniff (line 93), `read_file` (100), and `run_cmd` (179–207). In `.cwf/lib/CWF/IO.pm` I checked `read_text`/`decode_text` (53, 242) and `capture_cmd` (566–642): its stdin is checked with `utf8::downgrade`, and it returns partial output on `-2`. Step 1b's design itself is sound: `read_file` keeps undef only for an absent file, the decode failures are loud, and the suite runs with `PERL5OPT` both set and unset. The gaps are in how Step 1b *finds* the sites the flip affects. Its sweep starts from `encode_text`/`decode_text` wrappers, `stdin =>` call sites, and negative assertions in the 30 files that gain `use utf8`. Two silent classes fall outside all three.

**Findings**

1. **Invalid-byte fixtures turn into valid text without warning, and some tests then pass without testing anything.** (Step 1b, "a site whose bytes are the subject … moves to the byte variant".)
   - `\xff`-style escapes make code points, not bytes. Once `write_file` and `run_cmd`'s stdin always encode, `"\xff"` is written as the valid UTF-8 for ÿ.
   - The plan gives no way to *find* these sites. Many reach a helper through a test-local wrapper, so neither the `stdin =>` grep nor the encode/decode grep finds them.
   - Live examples:
     - `t/pretooluse-planning-write-guard.t:240`: "an undecodable config with no knob denies". The config becomes valid, the default still denies, and the test passes without testing anything.
     - `t/pretooluse-planning-write-guard.t:246`: an invalid payload goes through `run_guard`, which would become `run_cmd` text stdin. It is encoded into a valid payload.
     - `t/v22-rounds.t:561,578`: `write_file($f, read_file($f) . "\xFF\n")` now writes a valid file. Both tests fail loudly, so the damage is visible there.
     - `t/io.t` and `t/cwf-markdown-reader.t:323` have similar fixtures.
   - Fix: add a mechanical sweep to Step 1b. `git grep` `t/` for byte escapes in the range `\x80`–`\xFF` (braced or not), including multi-byte sequences such as `\xEF\xBB\xBF` and `\xED\xA0\x80`. Trace each hit to the helper it reaches, through any local wrapper, and move it to `write_file_bytes` or `run_cmd_bytes` with its reason comment. f- lists every hit and how it was settled.

2. **The negative-assertion audit is scoped to the wrong files and misses byte-escape patterns.** (Step 1b's last-but-one bullet; Step 3's "Negative assertions … get the same check".)
   - The flip turns `read_file` and `run_cmd` output into text in *every* file, not only the 30 that gain `use utf8`.
   - A pattern written with byte escapes then stops matching what it was written to catch.
   - Example: `t/v22-rounds.t:479,483` reads with `read_file`, then checks `unlike($after, qr/\xC3[\x80-\xBF]\xC2[\x80-\xBF]/, 'nothing is double-encoded')`. The file already has `use utf8`, so it is outside the audit. Once decoded, a double-encoded em-dash reads as U+00E2 U+0080 U+0094, so the pattern can never match. That makes the regression guard for 303.1's own bug class pass without testing anything.
   - Same shape: `t/checkpoints-branch-manager.t:348` (`\xe2\x80\x8b` in an `unlike` on `$err`), `t/fence-convergence.t:298`, and `t/validate-workflow.t:645`.
   - Fix: widen the audit to every file in `t/`. Cover negative assertions whose pattern holds a byte escape from `\x80` to `\xFF`, not only a non-ASCII literal, wherever the subject comes from a helper that now decodes. Rewrite each as the character pattern (e.g. `qr/\x{C3}\x{A2}\x{C2}/` checked against text, or check `must_read_bytes`). f- lists each one.

3. **`capture_text`'s stdin is unspecified, and text stdin can silently become Latin-1.** (Step 1b, "`capture_text` … with the same options".)
   - `capture_cmd` accepts any stdin that `utf8::downgrade` can shrink.
   - Text holding only code points up to U+00FF (é, ü, §) therefore goes to the child as single Latin-1 bytes, which is invalid UTF-8. Text above U+00FF croaks.
   - Fix: state that `capture_text` takes stdin as text and `encode_text`s it before passing it on, as `run_cmd` does. AC12's round-trip check should include it.

4. **Minor: a decode failure can hide the exit status.**
   - `capture_cmd` returns possibly partial stdout on `-2` or a non-zero exit, and a stream cut off mid-character will not decode. So a crashed child shows up as "not valid UTF-8" rather than as a crash.
   - Fix: include the exit status or code in the decode-failure message of both `run_cmd` and `capture_text`.

The rest is sound for robustness. Steps 1 and 1b are ordered correctly: `run_cmd_bytes` inherits Step 1's `must_read_bytes` and `waitpid` hardening. Each spawn whose caller sets a variable `capture_cmd` scrubs stays on `run_cmd`, so the scrub tests still test the product. A joined write is rebuilt as text and encoded once.

```cwf-review
state: findings
summary: the switch to text test helpers silently turns deliberate invalid-byte fixtures into valid text and makes byte-escape double-encode assertions vacuous, and the plan's sweeps find neither; capture_text leaves stdin unspecified, so text can reach the child as Latin-1
```