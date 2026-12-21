<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 332
     Window start: 0eceb2838af39e5298bd1e52325e5750c4b1c1e9   Run key: 0eceb2838af3-1797869947
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor (two lenses: important); same as security-2, with the missing-path case named; the shared-parse note is for the design (Correct)
- misalignment-2: applied — minor (security lens: important); same as security-3 (Correct)
- misalignment-3: applied — minor; the bullet now binds the history scan only, and says one process per batch of blobs (Simple)

I judged the requirements plan against the alignment set, `cwf-privgrep`, `cwf-privacy-check`, `CWF::Privacy`, `cwf-history-scrub`, and a listing of the subtests in `t/cwf-privgrep.t` and `t/history-scrub.t`. I ran nothing; every finding comes from reading the code.

**Alignment set:** 18 entries, 0 dropped, 1 defect. The `applies-when` of `central-template-pool` is truncated. This task changes no template or phase set, so the defect does not affect this review.

**Aligned with what exists**
- The work extends the existing scanner and adds no second path check.
- `cwf-history-scrub verify` already gets its result from the history scan (`history_scan` calls `CWF::Privacy::scan` in `history` mode), so FR5 needs a test and probably no new code there.
- FR4's cause is real. `scan_staged` runs `cat-file blob ":$p"` for every listed path, and a submodule has no blob.
- Leaving out the working-tree `files` scan is sound. `privacy_step` keeps only regular files, so a submodule never reaches that scan.
- The hash constraint matches `.cwf/docs/conventions/hash-updates.md`, and the core-modules constraint matches `docs/conventions/perl.md`.
- The trade-offs name the standing requirements and give a weight, as `.cwf/docs/conventions/standing-requirements.md` asks.

I did not read the supplied history of `phases.md`; the plan cites that file only for status values.

## Findings

1. **NFR4 says "stays a fault", but two of the parsers this task changes skip silently today**
   - Where: NFR4, second bullet.
   - What is wrong: only the `log --raw` record parser in `scan_history` dies on a malformed record.
     - `tree_entries` (both its `ls-files -s` and `ls-tree` branches) and the `ls-tree` loop in `scan_ref_objects` end their match with `or next`, so an unparsed record is dropped.
     - `scan_history` also skips a raw record whose path is missing (`next if !defined $p`).
     - An implementer who trusts "stays" will leave these as they are, and the requirement will not hold.
   - What to do: say that this becomes a fault in the tree listings and for a missing path, or limit the bullet to the parser that already does it. If it is kept in full, give it an acceptance criterion, as AC7 covers only the term-leak half of NFR4.
   - For the design: the `scan_ref_objects` loop repeats the `ls-tree` parse in `tree_entries`. FR3 needs the same submodule change in both, so one shared parse is the natural fix. `tree_entries` also feeds `committed_files`, which reads the rules and the acceptance record. Submodule entries must not reach that caller.

   Grade: Correct, minor

2. **A blob that a ref names directly goes through the same skip, but no requirement covers it**
   - Where: Terms ("Entry"), FR1 and FR2.
   - What is wrong: `scan_ref_objects` treats a ref to a blob as a file whose path is the ref name, behind the same `%seen` check. If any path already holds that content, neither the ref name nor the content under that name is judged. "Entry" covers only paths in a commit, the index or a tree, so this third use of the skip is out of scope by definition, not by a decision. `cwf-history-scrub verify` checks ref names itself (`check_values`), but a plain `history` scan does not.
   - What to do: add "a blob a ref names directly, under the ref's name" to FR1 and FR2 with a test case, or state that it is excluded and why. Including it should cost almost nothing, because the same change of the skip key covers it.

   Grade: Correct, minor

3. **NFR1's process-count bullet is not limited to the history scan, and the staged scan does not meet it**
   - Where: NFR1, second bullet.
   - What is wrong: "still does not grow with the number of commits, files or paths" is true of the history scan, whose header comment promises it. `scan_staged` starts one `git cat-file` per staged file today, and the tree scan starts one `cat-file --batch` per chunk of blobs. This task changes all three scans, so the bullet can be read as requiring a rewrite of the staged scan. The plan's a- file limits its version to the history's size.
   - What to do: begin the bullet with "The history scan's number of git processes". Its batches also grow with the number of blobs (`BATCH_BLOBS` per process), so say "one per batch of blobs, never one per commit, file or path".

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: the plan extends the existing scanner soundly, but it claims malformed git output already stops every scan when the tree and index listings skip it, leaves out blobs a ref names directly, which the same skip hides, and words the history scan's process bound so it seems to bind the staged scan too
```