<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 303.1
     Window start: 72c72f2e911013ca3ca145899ea71bcf13105f72   Run key: 72c72f2e9110-1791972345
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Robustness review: 303.1 design plan, round 8 (amendments A1–A10)

**Last round's two findings are both fixed in the current file.**
- D2 now gives `encode_text` strict handling (`FB_CROAK|LEAVE_SRC`, dies naming its source), and Validation adds a test that a lone surrogate makes the write die.
- The undecodable-config test now uses a config that sets `off`, plus one with no knob. D14 states that such a config switches from `off` to `enforce`.

For the amendments I checked these against the code: `cwf-git-hook-dispatch:92-129` (`run_part`), `SecurityReview.pm:53-91`, `Common.pm:329-334/445-455` (`@GIT_ENV_SCRUB` and the child setup), `tool-check-seed:251-286`, `cwf-apply-artefacts:375-389` and `cwf-claude-settings-merge:991-995`. I also checked the site inventory's §1d, notes N1–N8, and §3, §6 and §8.

**Findings**

1. **A3 points `run_part` at `capture_cmd(stdin => …)`, and that would change what git hook parts do.**
   - `run_part` leaves stdout and stderr connected to the user's terminal. `capture_cmd` captures stdout, so a part's output would stop reaching the user.
   - `capture_cmd` also deletes `GIT_CONFIG_PARAMETERS` and `GIT_CONFIG_COUNT/KEY/VALUE_n` for every child (`Common.pm:445-446`). Those variables are how git passes `git -c` overrides to hooks.
   - `run_part` ignores SIGPIPE only for the duration of its write (`:116-122`), so a part that exits without reading its input is not a failure. A3 does not carry that over.
   - `classify_message` has no SIGPIPE handling today (`SecurityReview.pm:80-82`). If the classifier exits early, the signal kills the whole process.
   - *Fix:* keep `run_part` as a named `%IO_BYTES_EXEMPT` entry, which is the inventory's own alternative in N1. For `stdin =>`, state three things:
     - SIGPIPE is ignored for the duration of the write, and EPIPE means "the child did not read its input", not a failure.
     - All input is written before any output is read. That is safe only because the classifier reads all its input before writing.
     - A test covers a child that exits without reading its input.

2. **A3 `write_bytes(exclusive => 1)` loses the difference between "file exists" and "write failed".**
   - D6 says `write_bytes` dies on failure.
   - `tool-check-seed:266-278` treats EEXIST as `EXIT_ALREADY` (success: the race was lost to an identical write). It treats every other failure as `EXIT_REFUSED`, which must not abort an install (`:253-256`).
   - A die that carries only a message turns the race case into an error, or forces the caller to parse the message text.
   - *Fix:* give the exists case its own outcome, such as an `exists` reason, a return value or an error object. Add a test where the target appears before the link and the result is `EXIT_ALREADY`.

3. **A5's premise has not been verified, and its fix may be wrong on some Perl versions.**
   - A5 says as fact that `Pod::Text` 3.18 "does not honour the output layer". Its source, inventory §8, says the older behaviour is "from memory (not verified)". It also suggests the opposite: 3.x/4.x print characters, and an `:encoding(UTF-8)` handle would encode those correctly.
   - If that is right, setting the handle to raw with `raw_handle` turns non-ASCII POD into mojibake or "Wide character" warnings on those versions. The comment at `cwf-record-reviewers:29-30` says some podlators encode the output themselves, so neither layer is right on every version.
   - f- plans to test only 5.20 and the current Perl. That skips the 4.x range (Perl 5.26–5.36), which is the behaviour the existing `:raw` calls were written for.
   - `pod2usage` also picks STDOUT or STDERR from its exit value, so `raw_handle($fh, …)` has to wrap the handle that call will actually use.
   - *Fix:* settle the behaviour by testing before committing to a fix. Either verify on 3.18, a 4.x and 5.x, or render the POD into a string and send it out through `print_bytes`/`display`, so the result does not depend on the version. Then state which handle each `pod2usage` call site wraps.

4. **A3 `read_stdin_line()` does not say what happens at EOF or on bad input.**
   - Today an EOF at `cwf-apply-artefacts:383` means abort.
   - A `decode_text` die on a non-UTF-8 answer would stop `cwf-manage update` part-way through its conflict prompts.
   - *Fix:* `read_stdin_line` returns undef at EOF, and an answer that does not decode is treated as an unrecognised choice and the prompt is shown again. The menu is ASCII.

5. **A3 `temp_file(%o)` "returning paths" does not say how long the file lives.**
   - A path taken from a `File::Temp->new` object is unlinked when that object goes out of scope, which is immediately in a wrapper that returns only the path.
   - *Fix:* state that the file lasts until the process exits (functional `tempfile(UNLINK => 1)` / `tempdir(CLEANUP => 1)`), or return the object.

6. **A8's "as today" is only half true.**
   - Today the `->latin1` round trip writes non-ASCII the user typed back as the same bytes.
   - `->ascii` rewrites every such character as a `\uXXXX` escape on the first merge. The JSON means the same, but this is an unrequested change to the bytes of user-authored settings.
   - *Fix:* state the change in A8, or choose an encoding that keeps those bytes.

7. **None of the A1–A10 additions has a Validation entry.**
   - Three of the six live shell paths (A1) use the form without parentheses, `exec $commands{$sub}, @ARGV`, and VersionRouter uses `exec($v, @a)`.
   - The seeded `no_shell_spawn` cases cover only parenthesised literal and array forms. If the regex misses these forms, the A1 fixes in 303.1.2 have no regression guard once the rule lands in 303.1.3.
   - *Fix:* add seeded cases for both forms. Add a dispatcher run with no arguments from a checkout path containing a space. Add tests for the new primitives in findings 1–5. Add the A6 test: an undecodable on-disk report is classified as `error`.

```cwf-review
state: findings
summary: routing git hook parts through the capturing subprocess helper would hide their output and strip git -c config; the exclusive write cannot tell a lost race (success) from a real failure; the POD-output fix rests on an unverified Pod::Text claim and may garble help text on some Perls; new prompt, temp-file and settings-encoding behaviour is unspecified or misstated, and the new shell-path fixes have no regression tests
```