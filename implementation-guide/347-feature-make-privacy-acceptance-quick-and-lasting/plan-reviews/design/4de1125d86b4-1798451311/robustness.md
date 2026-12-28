<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 347
     Window start: 4de1125d86b4736ad538a8534c76d841bcbc3c3c   Run key: 4de1125d86b4-1798451311
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; as misalignment-1, with its test cases. Corner case: none left to guard, as both sides run the same command (Correct)
- robustness-2: applied — important; confirmed in chain_specs and verify_squash: the acceptance record counts as work under review, so the retried commit is refused in the exec phases, at the retrospective and at the squash. Raised, and the owner chose (author's account): the review check and the squash check ignore lines the owner added to that record by accepting a finding; any other change to it is still reviewed, and the commit check still refuses a line the owner did not confirm. Corner case: keeping the gate as it is would remove the exception, at the price of a review round or a waiver for each acceptance (Useful)
- robustness-3: applied — important; as misalignment-2 (Correct)
- robustness-4: applied — minor; the accept command's success line says that a commit limited to paths must name the record too (Correct)
- robustness-5: applied — minor; the commit is refused whether or not the note is written, a failed write is said in the ask in place of the command, and an absent, malformed or other message's note refuses with "run the commit again, then answer" (Correct)

I read the design and requirements plans whole, the changeset, and my lens's previous report (its marker names robustness). I then traced a waived message through each commit route in the live source: `cwf-checkpoint-commit`, `cwf-seal work`, the review seal, the squash, plain git, and `cwf-history-scrub`. The scanner, the privacy check, the accept command and `CWF::Privacy` were read too. One git behaviour was run (`git stripspace`). The order in which git cleans a message and calls the hook is from my knowledge of git, not from a test commit. The source history for the one cited path was not supplied, and no finding needs it.

What holds up:
- **Previous findings:** all seven are answered in the current text.
- **`cwf-seal work`:** its message is fixed text and it commits the whole index. A waiver therefore goes through and is committed with it.
- **Plan-phase checkpoints (b to e):** the acceptance record is outside that review chain, so the re-run is not blocked.
- **Older installs:** they read the new scope as a path that matches nothing, which is the safe direction.
- **The note:** it lets the owner answer after CwF's helper has deleted the message.

The waiver does not yet go through on every route. Findings 1 to 4 say where it stops.

## Findings

1. **The hash rule misses blank lines inside a message, so one message can have two hashes**

   Where: D2, Decision; Data Flow, step 4.

   - D2 removes blank lines only at either end. Git also joins consecutive blank lines inside a message. I ran `git stripspace --strip-comments` on a message with a comment between blank lines, and it left one blank line. D2's rule would leave several.
   - `cwf-checkpoint-commit` checks its own message file first, and its wrapping keeps double blank lines from the author's text. `git commit -F` then cleans the message before the hook sees it. The owner waives the first hash, and the hook refuses the same commit under a second one.
   - For a message written in an editor, the hook sees the uncleaned text and history holds the cleaned text. The waived commit is raised again by the next history scan, which AC4 forbids.
   - "Comment lines" also does not say which comment character applies (`core.commentChar`), or that the text below the scissors line is cut first.

   Do: define the hash over the text below-scissors cut, then `git stripspace --strip-comments`. `CWF::Seal::_commit_refusal` already does exactly this. Test a double blank line, a comment between blank lines, and a non-default comment character. Run each through the checkpoint commit, plain `git commit -F`, an editor commit, and a later history scan.

   Grade: Correct, important

2. **In phases f, g and j, and at the squash, recording the waiver makes the closure gate refuse the same commit**

   Where: Data Flow, steps 3 and 4; D7; AC4 ("by each commit route CwF has").

   - The accept command stages `.privgrep-allow`. The exec chain covers every path except the f to j phase files, `BACKLOG.md` and review output, so the record counts as work under review.
   - `cwf-checkpoint-commit` runs the closure gate before the privacy check. On the first run the gate passes and the message is refused. On the re-run the gate finds `.privgrep-allow` changed since the seal and refuses with exit 4. The owner then needs another review round or a seal waiver.
   - At j- the record is not a bookkeeping file, so only the owner's seal waiver clears it.
   - At the squash, the commit's tree must equal the checkpoints branch's tree. A staged acceptance makes them differ, and the squash is refused.

   Do: decide this in the design. One option is for the gate and the squash check to ignore a change to `.privgrep-allow` that only adds lines the trusted ledger holds. The commit check already refuses any other added line. That relaxes a review gate, so it is the owner's decision. The other option is to keep the gate and have the ask state the extra step for each of these phases. Either way, add a test of a waived message on an f- checkpoint, a j- checkpoint and a squash.

   Grade: Useful, important

3. **`just this once` can leave a history rewrite unable to finish**

   Where: D7 and "The choices in an ask"; requirements AC4, last sentence, and the known limit on rewrites.

   - The rewrite scans before it changes anything, and a waived message passes there. It then rewrites messages, replacing old commit ids and private text. A waived message that changes gets a new hash.
   - `verify` scans the new history against the same record. It raises the finding and fails, after the whole run.
   - The owner can only accept in ORIGIN, where the message still has its old hash. Each new run fails in the same way.
   - The plan records that the finding is raised again, but not that the rewrite then cannot pass.

   Do: either have the rewrite carry a waiver to the message's new hash, or say in the rewrite's ask that `once` will not hold for a message the rewrite changes, and that `always` or removing the text will. Test with a waived message that names an earlier commit's id.

   Grade: Correct, important

4. **A plain git commit limited to paths does not see the waiver**

   Where: Data Flow, steps 3 and 4; AC4 ("by plain git").

   - The scanner reads acceptances from the index. For `git commit -- <path>` or `--only`, git gives the hooks a temporary index holding HEAD plus the named paths. The staged `.privgrep-allow` is not in it.
   - The same command run again is therefore refused again, with the same ask.
   - The review seal also commits with `--only`. Its message holds only fixed words and commit ids, so it is unlikely to need a waiver.

   Do: have the accept command's success line, or the ask, say that a commit limited to paths must also name `.privgrep-allow`. Add that case to the plain-git test.

   Grade: Correct, minor

5. **Nothing says what happens when the note cannot be written or read**

   Where: D3; "What refuses an answers file".

   - The note is the only source for a message that is not yet committed. If writing it fails, the ask still offers both choices, and every answer is then refused as "not in the note".
   - An older note left in place would give the misleading cause "another message's note". A malformed note is not in the refusal list.

   Do: say that the check still refuses the commit when the note cannot be written, and prints that the finding cannot be answered until that is fixed, with the cause. Add an unreadable or malformed note to the refusal list.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
security: 2
summary: a waived commit message does not go through on every route: its hash ignores git's joining of inner blank lines, so the helper and the hook can disagree; staging the acceptance makes the closure gate refuse exec-phase, retrospective and squash commits; a history rewrite that alters a waived message can never verify; path-limited commits do not see the waiver; and a failed note write is unhandled
```