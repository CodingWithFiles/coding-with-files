<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 304
     Window start: 3d5560fedefb3dbd773cbd05738a0bd984d6b732   Run key: 3d5560fedefb-1794328545
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — the audit fails closed: unreadable lines, assistant entries without a content list, empty or duplicated transcripts and malformed map lines are counted and exit 3 (`t/12-audit.t`); the re-run over all 130 batches found none.
- best-practice-2: applied — the header lists `--out` and names the output as `<out>/judge-tool-audit.tsv`.

## Best-practice review: Task 304, implementation-exec changeset (round 3)

**What I checked.** I read the whole changeset. It contains:
- `analysis/as-run/README.md`;
- `data/judge-tool-audit.tsv`;
- the `in_scope_task` fix in `lib/Corpus.pm`;
- the new `scripts/audit-judge-tools` and `t/12-audit.t`;
- new cases in `t/06-derive.t`, `t/08-shared.t` and `t/10-packets.t`;
- the record and report prose in `f-implementation-exec.md` and `report.md`.

I read the round-2 best-practice report whole. Its marker names this lens and phase, and I used it only as the record of what was asked.

**Sources.** I enumerated every directory in the context file with Glob, and all were readable.
- Perl: I read `io.md`, `command-line.md`, `regular-expressions.md` and `error-handling.md` in full, and `testing-debugging.md` §229–234.
- Claude Code: I searched the best-practice analysis for allow-list and deny-list guidance. Nothing in it bears on an offline transcript audit.
- Golang and postgres do not apply, because the diff has no Go or SQL. Requirements does not apply, because no requirement text changed.

**Round-2 findings, as they stand now:**
- Finding 1 (missing tests) is fixed.
  - `t/06` now checks `est_majors_missed` = `n/a` over an insufficient rate.
  - `t/06` now checks that a judged escape blaming a task other than its candidate is rejected with `field-invalid:attributed_task`.
  - `t/06` now checks that `--labels` exits 1 and names the systematic failure.
  - `t/10` now checks that `--collect` with `--merge` is refused.
  - The f- line that overstated test coverage is corrected.
- Findings 2 and 3 are handled by `as-run/README.md`. It marks the copies archival, unmaintained and not runnable, lists the arguments missing from the usage lines, and describes what the escapes rewrite does.

**Checked and found consistent:**
- `in_scope_task` now anchors with `\A…\z` and uses `[0-9]` rather than `\d` (regular-expressions #149/#150 and the `/a` note). `or return 0` binds correctly after the list assignment. `t/08` covers the boundary inputs `283x`, `abc`, the empty string and undef (testing-debugging #233).
- `audit-judge-tools` uses Getopt::Long (command-line #189).
- It reads `$1` only on a match that succeeded (regular-expressions #161).
- Its `/x` regex is commented (#147).
- It writes through `CWF::IO::write_text` rather than unchecked `close` (io #129/#130).
- I re-summed `data/judge-tool-audit.tsv`. The 1026 Bash commands, 130 flagged and 130 agents quoted in `report.md` and the f- record match it.

### Findings (advisory)

1. **The allow-list audit skips input it cannot parse, so it fails open, not closed.** Sources: `error-handling.md` #171/#175 and `testing-debugging.md` #232.
   - In `scripts/audit-judge-tools`, a batch-map line whose agent or batch fails the shape check is dropped with `return 1`. It is not counted as missing and does not set `$bad`, so a mistyped or over-long agent id falls out of coverage while the run still exits 0.
   - A transcript line that fails UTF-8 or JSON decoding is skipped the same way, so a corrupt or truncated record is never audited.
   - The script's stated contract is to accept only what is listed. Unreadable input is neither listed nor checked, so it should be counted (for example under `parts_other`, or as its own column) and should give exit 3.
   - `t/12-audit.t` checks a missing transcript but neither of these paths.
   - The figures already committed agree with the claimed coverage of 130 agents, so I do not dispute today's result. The gap is in what the tool would report next time.

2. **The usage header of `audit-judge-tools` leaves out `--out`.** Low. Source: `command-line.md` #190.
   - The header's usage line omits `--out`, though `GetOptions` accepts it and the `fatal` usage string lists it as `[--out=<dir>]`.
   - The header also says the script writes `data/judge-tool-audit.tsv`, which is wrong when `--out` is given.
   - This is the same class as round-2 finding 2. This time it is in maintained suite code, not an archived copy.

```cwf-review
state: findings
summary: the new judge tool-use audit silently skips malformed batch-map lines and undecodable transcript lines, so an allow-list check fails open, and these paths are untested; its usage header omits the --out option the script accepts
```