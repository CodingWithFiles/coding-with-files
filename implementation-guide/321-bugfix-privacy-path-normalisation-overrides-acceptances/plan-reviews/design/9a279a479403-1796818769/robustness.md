<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 321
     Window start: 9a279a4794038f58dc2b1fe28970c7f68f86b2a2   Run key: 9a279a479403-1796818769
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; real under `set -e`; D2 now uses the line-401 `|| rc=$?` pattern and falls back on a non-zero exit, empty output or more than one line (Correct)
- robustness-2: applied — minor; D2/D3 state the encoding contract: the writer works on bytes and writes them raw, the reader decodes `user_home()` before joining; AC1/AC2 gain a non-ASCII case in e- (Correct)
- robustness-3: applied — minor; the reader refuses a value containing any placeholder or `-~` anywhere, not only at the start; a `~` elsewhere in a URL still passes (Correct)

## Robustness review: design plan, Task 321

**What I checked**
- **Last phase's findings.** The requirements-phase marker names robustness. Both of its findings carried into this design. D2 falls back to the source as given, with a note, when the writer is missing or fails, and never aborts. D4 makes the installer refuse a `~` source before it clones.
- **The code the design touches:**
  - `private_locations` and `normalise_paths` in `.cwf/lib/CWF/ReportPreserve.pm` (lines 104–195). `t/report-preserve.t:488` already tests a home of `/`, so the D1 extraction has a regression test for that branch.
  - In `.cwf/scripts/cwf-manage`: `resolve_source` (169–176), `read_version_file` (135–143), `init_script` (38), the dispatcher (2108–2131, where an unknown command exits 1 and writes to stderr), and the version write that keeps the loaded `cwf_source` (934–948).
  - In `scripts/install.bash`: `set -euo pipefail` (21), the version write (461–469) and the clone (492).
- **The changeset.** It holds no code, only `.privgrep-allow`, `BACKLOG.md` and plan files.

The rest of the design is sound for robustness: resolving after the precedence choice, the FR5 stop, refusing a `~` source in the installer, and the fallback for an older release. Three gaps remain.

## Findings

1. **The installer call D2 specifies aborts the install instead of falling back**
   `install.bash` runs under `set -euo pipefail`. In that mode, a failing command inside a plain `recorded=$(…)` assignment exits the script. That is exactly the older-release case D2 says "never aborts": an older `cwf-manage` exits 1 on an unknown command. D2 also accepts any non-empty output. A writer that prints a stray line would put extra lines into `.cwf/version`, which is parsed as key=value lines.
   Fix: in D2, use the line-401 pattern (`… || rc=$?`), the same guard the fix-security call already uses. Fall back to `$CWF_SOURCE` when the exit code is non-zero, the output is empty, or the output is more than one line. AC1's older-release test should check that the install completes.
   Grade: Correct, important

2. **Mixing bytes and characters corrupts a source or home path with non-ASCII characters**
   - `cwf-manage` calls `init_script`, which puts a UTF-8 encoding layer on STDOUT. Arguments arrive as raw bytes, and `getpwuid` returns bytes. The writer would print a source such as `/home/u/café/cwf` double-encoded into the record.
   - On the read side, `read_version_file` decodes the record to characters, but `user_home()` returns bytes. Joining them double-encodes a non-ASCII home before it is passed to git.

   Fix: state the encoding contract in D2/D3. The writer normalises bytes and writes them raw. The reader decodes `user_home()` before joining. Add one non-ASCII case to AC1 and AC2.
   Grade: Correct, minor

3. **Some forms the writer can produce pass the reader and still end in a raw `git clone` failure**
   The writer uses all of `home_locations()`, which includes the `dashed-home` spellings. A source path containing the dashed home, such as one under a `-home-u-…` directory, is recorded with `-~` in the middle. D3's unresolvable-form test only looks at the start of the value, so such a record reaches `git clone` and fails with git's own error. That is the outcome FR5 exists to prevent. D2's known limit covers `{homedir}` only at the start, and only because that one is caught at the start.
   Fix: either (a) have the reader refuse a value that contains `-~` or any placeholder (`{homedir}`, `<repo>`, `<scratch>`, `/tmp/claude-{uid}`) anywhere, not only at the start, or (b) list these spellings under D2's known limit as unsupported. A `~` elsewhere in a URL still passes either way, as FR4 requires.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the installer's writer call as specified aborts under errexit instead of falling back and accepts multi-line output; non-ASCII source or home paths get double-encoded; a dashed-home or mid-path placeholder still reaches a raw git clone failure
```