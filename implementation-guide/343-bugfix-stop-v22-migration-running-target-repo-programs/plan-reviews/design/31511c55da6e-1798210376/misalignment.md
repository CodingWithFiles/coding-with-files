<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 343
     Window start: 31511c55da6ef7b199a8c67194ecccaa0cb39c85   Run key: 31511c55da6e-1798210376
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `record_state` takes its `git-failed` state from what `at_head` noted, and its own `ls-tree` goes, which keeps the undo steps (Simple)
- misalignment-2: applied — minor; `pinned_git` splits so that a caller can keep stderr with the same pins, for the listings and the scrub's `fsck` (Correct)

I checked the design against the alignment set, the migration script, `CWF::Common`, `CWF::IO::capture_cmd`, `CWF::CommittedStore`, `cwf-history-scrub`, and the callers of the shared git helpers. I read the code but ran neither it nor the tests. The design's claims about git's own behaviour are taken as stated; I did not re-probe them.

**Alignment set:** 18 entries, 0 dropped, 1 defect (a truncated `applies-when` on `central-template-pool`). The plan touches no template, so the defect does not affect the result.

**Previous phase:** both of my findings on the requirements plan are applied. FR4 now splits the symlink row and states the stopped-run exception.

**What aligns:**
- `paths_differing_from_head` is reused rather than rewritten. Passing it only the regular files fits its rule that a non-regular path differs.
- Every path-listing call has `-z`, as `docs/conventions/git-path-output.md` asks.
- `-c core.fsmonitor=` is the form `.cwf/docs/skills/security-review.md` already uses.
- `GIT_ALLOW_PROTOCOL` is not in `capture_cmd`'s environment scrub, so setting it in the script's own environment reaches git.
- `status_records` and `status_record_fields` keep other live callers (`PhaseSetHistory`, among others), so nothing shared goes dead.
- The hash-refresh constraint matches `.cwf/docs/conventions/hash-updates.md`.

Both findings are places where the design does not fit the helper it builds on.

## Findings

1. **D4 repeats a check `record_state` already makes, and makes that one unreachable**
   - Where: D4, first and second bullets.
   - What is wrong: `record_state($tree, 1)` calls `at_head`. When that returns undef, it asks `ls-tree` whether HEAD lists the path, and sets `git-failed` if it does or if `ls-tree` fails. D4 puts the same test inside `at_head` and throws. The throw then leaves `record_state` before its own test runs, so the `git-failed` state is never set.
   - Effect: D4's second bullet ("a `--write` also refuses a tree whose committed migration record is `git-failed`") can never fire. The `git-failed` entry in `%CAUSE` also goes dead, along with the remedies built on it in `stopped_elsewhere` and `record_disposition`. The two bullets describe different behaviour for one case.
   - What to do: keep one check. The simpler choice is to let `at_head`'s throw cover the migration record too, which gives FR5's message in both modes. Then drop the second bullet, and remove `record_state`'s `ls-tree` call and the `git-failed` entry. The `unreadable` (not valid UTF-8) cause stays.
   - What the removal loses: the "restore the tree's files" steps that a report prints for a tree that stopped at another commit and whose committed record git cannot read. If those are wanted, have `record_state` catch the error instead, and keep the second bullet.

   Grade: Simple, minor

2. **`pinned_git` discards stderr, so it cannot serve the listings or the `fsck` as designed**
   - Where: D2, D5, and Interface Design ("If a listing fails, or git warns while making it ... the tree is refused with git's message").
   - What is wrong: D2 closes the monitor route by putting the flag in `pinned_git`. But `pinned_git` fixes `stderr => 'discard'` and returns only the output and exit code. The warning for a directory git cannot open exits 0, as the comment on `status_records` records, so through `pinned_git` it would be lost and the tree would read as clean. An implementer who needs that message must call `capture_git` directly, as `status_records` does today. That call would lack D2's flag, on the `ls-files` calls that start the monitor. D5 already meets the same limit: it repeats the flag by hand on the scrub's `fsck`, because that call captures stderr.
   - What to do: say how the listings get both. Either name the call as `capture_git` with the pinned flags and `-c core.fsmonitor=` written out, or give the shared code one form of the pinned call that returns stderr. The second form would serve both the listings and the scrub's `fsck`, so D5 would need no hand-copied flag. Either way, correct D2's claim that one flag in the shared helper covers the migration and the scrub.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: The new unreadable-object check duplicates one the migration-record reader already makes and leaves its git-failed state unreachable; and the shared pinned git helper discards stderr, so file listings that must report git's warnings cannot use it and would miss the file-system monitor flag.
```