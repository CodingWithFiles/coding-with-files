<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 343
     Window start: 397492be3c2b983e1d3bb3c66c734c9d3860bd22   Run key: 397492be3c2b-1798210778
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; as robustness-4 (Correct)
- misalignment-2: applied — minor; the rule covers only commands to diagnose a refusal, and the commit, restore and revert steps stay (Correct)
- misalignment-3: applied — minor; as robustness-1 (Correct)
- misalignment-4: applied — minor; the random name goes, so nothing reads random bytes (Simple)

I checked the design as it stands now against these sources:
- the alignment set and the requirements plan
- the migration script and its test file
- `CWF::Common`, `cwf-history-scrub`, `cwf-privgrep`, `docs/conventions/perl.md` and `INSTALL.md`

I read the code and tests but ran neither. The design's claims about git's own behaviour are taken as stated; I did not re-probe them.

**Alignment set:** 18 entries, 0 dropped, 1 defect (a truncated `applies-when` on `central-template-pool`). The plan touches no template, so the defect does not affect the result.

**Previous round:** both of my findings are applied. `record_state` no longer has its own `ls-tree`. The pinned git call has a form that keeps stderr, for the listings and the scrub's `fsck`.

**What aligns:**
- `paths_differing_from_head` is reused, not rewritten.
- D2's second function has three planned callers besides `pinned_git`, so it is not a single-callsite abstraction. The transport helper has two (the migration and the scrub).
- The listings carry `-z`, as `docs/conventions/git-path-output.md` asks.
- `status_records` keeps live callers.
- The hash-refresh constraint matches `.cwf/docs/conventions/hash-updates.md`.

Findings 1 and 2 are D6 meeting text that already exists. Finding 3 is a path D4 does not reach. Finding 4 is a missing pointer to an existing idiom.

## Findings

1. **The new index-flag wording breaks an existing test that the plan says must pass unchanged**
   - Where: D6 and Interface Design ("an index flag hides the change: a statement of that, and no longer a command to run"), against Constraints ("The existing dirty-tree and clean-tree tests must pass unchanged (AC5)").
   - What is wrong: `t/migrate-v21-to-v22.t` lines 263-264 match the literal text `d-implementation-plan.md (git status shows it unchanged: an index flag`. This is in the subtest "a dirty tree is refused, ...", which is one of the tests AC5 covers. Under D6, a note that no longer mentions `git status` fails it. The design cannot meet both.
   - A second effect: line 284 asserts that a staged rename's output does not contain `git status shows it unchanged`. Once the wording goes, that assertion passes whatever the code does, so it stops testing anything.
   - What to do: choose one and write it down. Either keep the opening words `(git status shows it unchanged: an index flag` as a description and drop only the `git ls-files -v` and `git check-attr -a` suggestions; that passes both tests and keeps line 284 meaningful. Or change the wording, and record that AC5 needs an amendment for these two assertions.

   Grade: Correct, important

2. **D6's rule is wider than the migration can follow**
   - Where: D6, title and decision ("or another git command to run in the target").
   - What is wrong: several messages the design keeps can only be followed by running git in the target. Examples are "commit or restore these first", "restore the tree's files to HEAD", "revert the commit that added it" and "commit it, then run --write". `INSTALL.md`'s two-commit procedure is the same. Existing tests pin some of this text (lines 315, 434 and 449). Taken literally, D6 would remove remedies the operator needs, and an implementer has no stated line to stop at.
   - What to do: narrow D6 to what it means. No message suggests a git command to diagnose a refusal (`git status`, `git ls-files`, `git check-attr`), and the existing commit, restore and revert steps stay. If the exposure from those steps matters, one sentence in the help can say that running git in the target yourself can start its programs.

   Grade: Correct, minor

3. **Trees with a stopped run leave the loop before `plan_tree`, so D4's refusal does not reach them**
   - Where: D4, "its failure is already noted when `plan_tree` runs, and refuses the tree in both modes".
   - What is wrong: two branches in the main loop come before `plan_tree`:
     - A run stopped at another commit goes to `stopped_elsewhere`. For `git-failed` it prints "git could not read the committed record" and advises committing a valid record or removing the committed one. That is wrong advice when the object is only missing from a partial clone, and it is not FR5's message.
     - A report on a run stopped at the same commit prints "re-run with --write to finish it" and moves on with a success status, even when the committed record is already noted as unreadable. FR5 asks for a refusal and a failure status.
   - What to do: in `stopped_elsewhere`, give the `git-failed` cause D4's message (object missing or damaged, use a full clone) and keep the undo steps. In the second branch, check the note before printing the "re-run" line. Correct D4's sentence to match.

   Grade: Correct, minor

4. **D3 does not name the existing way to read `/dev/urandom`**
   - Where: D3, "A helper in `CWF::Common` does it, from 16 bytes of `/dev/urandom`".
   - What is wrong: `docs/conventions/perl.md` sends all file I/O through `CWF::IO` and bans a raw `open` elsewhere, and `CWF::IO`'s readers refuse devices by design. An implementer who follows D3 as written will hit one or the other. `cwf-privgrep`'s `init` already solves this: `capture_cmd` running `head -c 32 /dev/urandom`, a check on the exit code and the length, then `unpack('H*', ...)`.
   - What to do: say that the helper uses that idiom, with the bytes in hex, so that the name cannot contain the list's `:` separator. With only two uses, a shared random-bytes function is not needed.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: Rewording the index-flag note breaks an existing dirty-tree test that the plan says must pass unchanged; also, the ban on suggesting git commands conflicts with the commit and restore remedies that stay, trees with a stopped run miss the unreadable-object refusal, and the random name should reuse the existing urandom idiom.
```