<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303
     Window start: 323b0cbeb1eceb39420b67486cdb7e3f74d3ae8c   Run key: 323b0cbeb1ec-1793445785
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I checked the new code for reuse of existing helpers and the docs for consistency. The previous round's main finding is fixed. The changeset now reuses the repo's existing pieces throughout and adds nothing new to `CWF::IO`. Three advisory findings remain, all low weight.

The alignment set has 14 entries with `dropped: 0` and `defects: 1`. The defect is a truncated `applies-when` on `central-template-pool`. That costs nothing here, because this change touches no template and no phase set.

**Conventions met**
- **Hash refresh** (`.cwf/docs/conventions/hash-updates.md`): passes. The four hashed files that were edited have refreshed entries: the glossary, `CWF::IO`, `CWF::Validate::PerlConventions` and `migrate-v2.1-to-v2.2`. `t/` files are not recorded.
- **Perl I/O and reuse** (`docs/conventions/perl.md`): passes.
  - The terminal test is the inline `-t STDIN && -t STDOUT` check, read with `read_stdin_line`. `cwf-manage` uses the same check (lines 1347, 1380), as does `cwf-apply-artefacts` (line 368).
  - The comment in `owner_confirms` uses the same "friction, not a control" wording as `cwf-manage`'s `cmd_approve_phase_set`.
  - The re-check after the answer reuses the script's own `$git`, `$head` and `changed_paths` rather than adding new helpers.
  - The `read_tty_line` and `setsid` code from the previous round is fully removed, along with its export, `%RUN_OPTS` entry and fixture comment.
- **No shell spawns** (`docs/conventions/perl.md`): passes. The test now passes a literal `script -c` command and supplies the values through the environment. The `$HAVE_PTY` probe is also literal. `script` was added to `%SHELLS`, so the existing `_runner_ok` rule (`-c` followed by a literal) now covers it. `t/validate-perl-conventions.t` gains one fail case and one pass case.
- **Glossary terms**: the glossary, the script's docs, `INSTALL.md` and `f-implementation-exec.md` consistently say "a terminal" instead of "the controlling terminal". The script's exit-status docs now list the new refusal.

**Findings**

1. **The reflow in `INSTALL.md` left a fragment line.** Line 259 is just `headers last. An`, and the sentence carries on at line 260. The earlier fix moved the overlong line's overflow onto a new short line instead of reflowing the paragraph. Low; cosmetic.

2. **The shell rule's own description no longer quite fits `script`.**
   - The comment above `_runner_ok` in `.cwf/lib/CWF/Validate/PerlConventions.pm` (lines 1543–1545) explains why a shell with `-c` and a literal script is safe: values then reach it only as positional parameters.
   - `docs/conventions/perl.md` says the same at lines 222–224.
   - `script -c` takes one command string and no positional parameters, so its values can only come through the environment, as the new test does. Its safe form is therefore a different shape from the one these docs describe.
   - The `%SHELLS` comment (lines 1527–1528) also describes its members as "shells, and the wrappers", which does not name `script`'s case.
   - The check itself is correct. Only its documented reasoning was not updated when `script` joined the list. Low.

3. **Carried over: `g-testing-exec.md` still contradicts `f-implementation-exec.md`.** Its NFR4 bullet (lines 43–45) still says "the owner runs `--write` outside auto mode". The f- file now records a terminal confirmation instead. `g-testing-exec.md` is not in this changeset, so this may be left for the g- step. Low.

All findings are advisory.

Relevant files:
- /home/matt/repo/coding-with-files/INSTALL.md
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm
- /home/matt/repo/coding-with-files/docs/conventions/perl.md
- /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/g-testing-exec.md

```cwf-review
state: findings
summary: the terminal confirmation now reuses the repo's existing -t STDIN/STDOUT test and read_stdin_line, and the script(1) test uses the allowed literal form; INSTALL.md's reflow leaves a fragment line, the no-shell rule's docs still say a shell's values arrive only as positional parameters, which script -c cannot take, and the testing-exec notes still describe the old fix
```