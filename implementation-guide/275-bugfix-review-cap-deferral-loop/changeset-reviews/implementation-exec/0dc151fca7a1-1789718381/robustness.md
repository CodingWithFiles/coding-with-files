<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 275
     Review anchor: 0dc151fca7a16f22e7753d782209b82c1ec131df   Run key: 0dc151fca7a1-1789718381
     Over cap: yes
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

## What I checked

I read the changeset at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-275/manual-round-pass2.diff` in full, then checked each production hunk against the live code rather than against the diff alone:

- `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm` — the `%args` unknown-argument guard, the `$WINDOW_RE` capture and the `$1` lifetime, and the placement of the new phase reconciliation relative to `_disposition_read` / `_disposition_require_identity`. `basename` (via `use File::Basename;`) and `phase_letter_of` are both in scope at `:1608`; `$1` is read only after a successful match with no intervening match; the reconciliation's stated ordering rationale (after the io-class checks) is what the code actually does. Sound.
- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-record-code-review-disposition` — the retired `--phase`, the new `--from-changeset` flag interactions, and `breach_window_of`. `$derived` is still live (`:244`, `:248`) so its guard is not dead, and a stray `--phase` now fails `GetOptions` and exits 1, which is the fail-closed direction.
- The producer side: `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset:1350-1463` (how the context block is emitted) and `:654-684` (where `$breach->{phase}` comes from). The breach phase is `phase_letter_of(basename($wf_step_file))` — the same function on the same file the new library reconciliation applies it to, so that check can only fire on a genuine agent error and its remedy succeeds.
- The sibling parser of the same block, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/review-report-preserve:768-808`, and `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/alignment-resolve:567-578`.
- Every remaining caller of the removed `--phase` flag and of `code_review_disposition_set(… phase => …)` across the tree.

The diff is correctness-first throughout; no place prefers maintainability or performance over correctness. Findings in severity order.

## Findings

**1. The diff deletes `--phase` but leaves the library printing it as a remedy — `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:1279-1280`.** The `REFUSAL_DISPOSITION_UNVERIFIED` message still tells the reader to run `cwf-record-code-review-disposition --file=… --phase=… --halt`. That flag was removed by this same changeset (helper hunks `@@ -80,9 +80,6 @@` and `@@ -55,7 +55,7 @@`), so the prescribed command now exits 1 on an unknown option and records nothing. It sits in the file the diff edits, three lines below a comment stating the exact standard it breaks — `:1260-1264`: *"THE REMEDY IS PER CLASS… 'A refusal whose advice cannot be followed teaches the reader to ignore refusals'"*. It breaks the unverified-record path, where the prescribed re-halt is the only route that keeps the old record as history; with finding 3's new SKILL branch, following the advice fails and the phase stops with an unverified record and no fresh halt. No test pins this string, which is why the removal missed it. Fix: drop ` --phase=…` from `:1280`.

**2. `breach_window_of` re-implements an existing parser of the same block and drops four of its defences — helper `:294-317` (diff hunk `@@ -250,6 +279,43 @@`).** `review-report-preserve:768-808` (`_over_cap_of`) already reads this artefact's context block and already scans it for `# breach `. The new function differs four ways, each the weaker choice:

- **No artefact-identity assertion.** The sibling requires the first line to match `/\A\# changeset-context: v\d+ /a`. `breach_window_of` accepts any file whose first line begins `# `, so any comment-headed file the caller names is parsed as an artefact, and if its leading comment run carries `# breach <window>` the cross-check *passes*. The check is meant to bind the window to the real artefact; without the header assertion it binds it to whatever path was typed.
- **No terminator, and no malformed check.** The producer emits `# changeset-context: end` (`security-review-changeset:1463`); the sibling stops on it and refuses when it was never seen (`return 'unknown (malformed)' unless $ended`). `breach_window_of` has no notion of it, so a truncated artefact parses as complete and its "no `# breach ` record" is indistinguishable from a genuine no-breach run.
- **Stricter prefix than the block it parses.** `\A\# ` versus the sibling's `\A\#`. The `# breach` record is third-from-last in the block (`security-review-changeset:1447`), so any comment line lacking the trailing space truncates the scan before the record and reports `no \`# breach \` record in the context block` — a diagnosis asserting the opposite of the truth. The hand-built artefact under review has exactly that shape: its line 3 is a bare `#`.
- **stat-then-open instead of `O_NOFOLLOW`.** `:297-302` does `-e` → `-l` → `-f _` → `open`, the check-then-open window the sibling avoids with `Fcntl::O_NOFOLLOW()` and a comment explaining why it skips `-e` — *"`-e` follows symlinks, so a planted dangling symlink would fail it and fall through"*. Here that produces the exact mislabel: a dangling symlink fails `-e` and reports `--from-changeset is not a file`, never `may not be a symlink`.

The in-diff comment at helper `:177-181` names "the leading run of `# ` lines" as *the security property*; the sibling's comment calls that bound incidental and relies on the terminator. Two readers of one format now disagree about the same bytes.

**3. The new SKILL branch converts a failed *optional cross-check* into an unrecorded halt** — `/home/matt/repo/coding-with-files/.claude/skills/cwf-implementation-exec/SKILL.md` and `/home/matt/repo/coding-with-files/.claude/skills/cwf-testing-exec/SKILL.md`, the added *"If the halt command itself fails, do not proceed… STOP there."* Right for a failed write. But `--from-changeset` is now passed "whenever you have the path" (i.e. always) and can refuse for reasons outside the caller's control: a swept artefact, an unreadable one, a block truncated per finding 2, or zero records found. Re-running without the flag would land the bar; stopping instead leaves no disposition record at all — the state the paragraph's own rationale names as the fail-open it exists to prevent. Sharpest for one condition: "there is no `# breach` line" has a documented recordable fallback (omit `--window` and `--from-changeset`), but when the *helper* discovers that same condition it exits 1 and the SKILL routes it to STOP. One condition, two names, opposite dispositions. A clause splitting "the cross-check refused" from "the halt write failed" closes it.

**4. `code_review_disposition_clear` did not get the unknown-argument guard its sibling just gained** — `TaskState.pm:1719-1726` against the new guard at `:1546-1547`. The guard's own rationale applies unchanged to `clear`, which takes `%args` and reads only `reason`: `clear($path, resaon => '…')` silently records no reason, and an old-contract `clear($path, phase => 'f')` is silently accepted while the identical call to `set` is refused. The pattern is already established three times in this file (`_disposition_digest` and `_disposition_render` both croak on unknown keys, pinned by `t/task-state.t:1434-1441`), leaving `clear` the only member of the family without it.

**5. Advisory — the new refusal paths are unevenly tested.** The new subtest in `/home/matt/repo/coding-with-files/t/cwf-record-code-review-disposition.t` covers the happy path, a mistyped window, a body-planted `# breach`, zero records, and `--from-changeset` without `--window`. Not covered: the symlink refusal (helper `:298`), an unreadable path (`:302`), and two records *inside the block* (`:314`) — the branch the security comment at `:180-181` leans on hardest.

Not findings, checked and sound: the `$1` capture at `TaskState.pm:1571-1577`; the reconciliation's placement after the io-class checks; the removed `--phase` failing closed at `GetOptions`; `$derived` remaining live; and the `t/task-state.t` `edit_file` fix (`@@ -1209,7 +1213,14 @@`), which removes a genuine silent dependency on a stale `$1`.

```cwf-review
state: findings
summary: removing the --phase flag left the library still printing it as the remedy for an unverified record, so the re-halt it prescribes now exits 1; and the new changeset-artefact parser drops the header, terminator and O_NOFOLLOW defences its existing sibling parser of the same block already has
```