<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 317
     Window start: 15ff493e33f6ccbe9f38bf0f6d25b86a8701120d   Run key: 15ff493e33f6-1796195482
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the sealed body (the tail) is checked for locations; an unlocatable region is checked whole; a sealed-body location counts as private text for the discard, scanner or not (Correct)
- robustness-2: applied — the discarded record is read whatever the task version (Correct)
- robustness-3: applied — a re-run on a gone round still finishes the staging before reporting done (Correct)
- robustness-4: applied — a die in the privacy step is caught and exits 6 with its cause (Correct)
- robustness-5: applied — an unknown terminal failure refuses (fails closed) (Correct)
- robustness-6: applied — same fix as misalignment-1 and -2 (Correct)
- step-back: no — round 3 reviewed the round-2 fixes and Part 3; the owner's security-1 decision scopes the acceptance ledger per project and adds revocation, extending the ledger design rather than reversing it; reversal: none

## Robustness review: Task 317, implementation-exec (round-2 fixes and Part 3)

I read the whole changeset and the previous robustness report, then checked the code the new paths depend on:
- `author_response_region` and `body_bound` (ReportPreserve.pm:696-725) and `private_locations`
- `fix_file`, `fix_region` and `fix_clear` (Privacy.pm:356-429)
- the cwf-privgrep `home-path` rules
- `_round_count` and `third_round_refusal` (TaskState.pm:3864-3908)
- `_judge_round`'s lens tally (6076-6114)
- `with_lock`, `push_task` and `checked` in TaskStack
- `fail` and the per-lens loop in review-report-preserve
- `activation_of` in the tool-check hook
- `read_tty_line`
- the exit paths in security-review-changeset and the record-direct paths in both exec SKILLs

**Last round's six findings are all applied:**
- The history scan pins `--no-show-signature`/`--diff-merges=separate` and dies on output it cannot parse.
- The untrusted-ledger refusal names the route that works.
- A `git add` failure goes through `undo_close`.
- A redact fault in the preserve loop is a per-lens refusal, and `fail` does not exit.
- Checkpoint exit 5 is reserved for findings.
- The TrustFiles deny reason points at `--message-file`, which exists.

**Other changes that hold up:**
- Removing `always_on` from `activation_default` is safe, because `activation_of` checks it first.
- `end_guard_undo` under one re-entrant lock is sound.
- The `capture_cmd` block-scoped `local $SIG{ALRM}` is sound.
- Adding Privacy to `%PHASE_LENS_OVERRIDE` reaches only `_judge_round`, through `expected_lenses`, and the masking path, which filters by roster. Earlier tasks do not stall.

The new Part 3 paths have the gaps below.

## Findings

1. **The step's check for a private location in a preserved report's sealed text checks the wrong part of the file, and the discard route it names cannot clear a location**
   In `privacy_step` (diff lines 923-933), the sealed-body test normalises `substr($octets, 0, $from)`. That is the header and stub. The sealed reviewer body is the tail, `substr($octets, $to)`, as `author_response_region` defines it. So:
   - **A location in the sealed body is never checked.** With no scanner, every such location passes with exit 0. With a scanner, a non-home location also passes, because the only location rules are home-path patterns; the scratch parent and a repo root outside `/home` or `/Users` are examples.
   - **A report whose region cannot be found is skipped.** This happens when the body no longer matches its record. The report gets `$body = ''`, is not added to `%why`, and so is neither checked nor stopped.
   - **The stop message is a dead end.** It tells the owner to discard the round, but `discard_plan` (diff lines 1029-1039) refuses when no scanner is configured. It also counts only the scanner's `clear` findings, so a location-only round is "kept". Each re-run of the producer then exits 6 again.

   Fix:
   - check `substr($octets, $to)`;
   - put an unlocatable region into `%why`, so the whole-file check at lines 937-941 covers it;
   - have `discard_plan` count a sealed-body location as private text, scanner or not.

   Grade: Correct, important

2. **Discarding a round in a v2.1 task removes a counted round without counting the discard**
   `_round_count` reads the `discarded` record only under `shared_rounds($version)` (diff lines 1274-1276). v2.1 tasks still keep rounds, with a limit of two (`third_round_refusal`), and `discard_plan` does not refuse them. Discarding a v2.1 round deletes its run directory, so the count drops by one. That breaks the stated rule that "a discard can never buy an extra round". Sibling installs run v2.1.

   Fix: read the `discarded` record whatever the version (only the discard tool writes it), or have `discard_plan` refuse a task that is not v2.2.

   Grade: Correct, minor

3. **Re-running the discard after a staging failure says "already discarded" and stages nothing**
   `discard_apply` removes the run directory, then runs `git add -A` (diff lines 1104-1106). If that `git add` fails, the tool says "run this again to finish it". On the re-run, `discard_plan` returns `gone => 1`, and `cwf-review-round-discard` (diff lines 2045-2048) prints "already discarded" and exits 0 without calling `discard_apply`. The deletion and the `discarded` record stay unstaged. `discard_apply` already handles `gone` (it skips the removal, then deletes the ref and stages), but it is never reached.

   Fix: on `gone`, still call `discard_apply` (no confirmation needed), and only then report it done.

   Grade: Correct, minor

4. **A die inside the privacy step exits with whatever `$!` holds, which the skills can mistake for a known exit**
   security-review-changeset calls `privacy_step` without `eval` (diff lines 2161-2175), and the script has no `__DIE__` handler. Every other exit in the script is an explicit `exit`.
   - The step can die: `normalise_paths` dies when it reaches its pass cap ("Every caller lets it propagate"), and a library `croak` would too.
   - Perl's uncaught `die` exits with `$!`. ENOENT (2) is a likely leftover from the step's own `lstat` calls, and the skill reads exit 2 as the over-cap halt. The new codes 5 and 6 add EIO and ENXIO to that collision.

   Fix: wrap the step in `eval`, and on a die print `privacy-stop: the privacy step failed (<cause>)` and exit 6.

   Grade: Correct, minor

5. **`confirm_typed` turns an unknown terminal failure into a confirmation**
   `return $no{$tty_why} if defined $tty_why;` (diff line 617) returns undef for any reason outside the three it maps. All three callers then go ahead as if the owner had typed the answer:
   - `cwf-review-round-discard`: `refuse(...) if length $no`;
   - `cwf-privacy-accept`: `return '' unless length $no`;
   - `migrate-v2.1-to-v2.2`: `... if length $no`.

   The inline code this replaced built `"$no{$tty_why}: $remedy"`, which is non-empty and so refused. The reason set is closed today, so this is latent, but the shared helper fails open where its copies failed closed.

   Fix: `return $no{$tty_why} // "the terminal could not be read ($tty_why)"`.

   Grade: Correct, minor

6. **The skills' record-it-yourself paths never write `## Privacy Review`, so from Task 318 those phases hold the anchor**
   - `cwf-implementation-exec` line 73 (empty changeset) records Security plus three lenses.
   - Lines 74 and 88 (no confirmation line, helper error) record "those same four sections".
   - Line 111's invariant still says "five sections".
   - `cwf-testing-exec` line 57 (on main) and line 71 (empty changeset) record no Privacy section.

   From Task 318, `expected_lenses` includes Privacy, so `_judge_round`'s tally reads such a round as PARTIAL: the phase closes but the anchor does not advance.

   Fix: add `## Privacy Review` to each direct-record path, and update the invariant to six (three in testing-exec).

   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
security: 1
summary: the privacy step checks the report header instead of the sealed reviewer text for private locations, and the discard route it names cannot clear a location; v2.1 discards are not counted; a discard re-run after a staging failure stages nothing; a die in the step can exit with a misread code; the shared typed-confirmation helper treats an unknown terminal failure as a yes
```