<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 340
     Window start: 4f33fd177c894037fae4a0d0caee369cad6a506a   Run key: 4f33fd177c89-1798119131
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; as security-1 (Correct)
- robustness-2: applied — important; the highest impact seen carries across an unreadable version, so nothing has to be carried forward (Correct)
- robustness-3: applied — minor; as security-2 (Correct)
- robustness-4: applied — minor; a record that is deleted or does not verify refuses in every round read, naming the round (Correct)
- robustness-5: applied — minor; a waiver does not clear it. The way past is to retire the entry as not fixed with a reason, which the release check then shows. Corner case: none left without a way past (Correct)
- robustness-6: applied — minor; the changelog gets the backlog's rule: no such line, not parsed (Correct)

I read the design, the changeset (including the edits to `b-requirements-plan.md`) and the requirements-phase robustness report. I checked the design against `Backlog.pm`, `TaskState.pm`, `Seal.pm`, `IO.pm`, `MarkdownParser.pm` and `TrustFiles.pm`. I did not open the history of `phases.md`, because the plan cites that file only for status values. I ran no experiments; the findings come from reading the code.

**Requirements edits:** sound. All three of my requirements-phase findings are applied: inputs for a run by hand, retiring as not fixed, and the two missing criteria.

**Design claims that hold in the code:**
- `Seal::closure` has exactly two callers that read the past, as D4 says.
- The per-finding route leaves a report that cannot be counted open.
- `confirm_typed` refuses on every terminal failure.
- `Seal::blob_at` tells an absent file from a git failure.

Most failure modes fail closed. The gaps are below.

## Findings

1. **A misplaced code fence makes a backlog with serious issues read as having none**
   D1 counts only *unfenced* lines of the impact shape, and says a backlog with no such line "records none, and is never parsed".
   - `CWF::MarkdownParser::fence_map` marks every line after an unclosed fence as fenced.
   - One stray fence above the first rated entry therefore gives a count of zero, so the file is never parsed. The parser's own errors for this (BACKLOG-009, "fence opened here is never closed" and "entry heading inside a fence") are never raised.
   - FR4 then passes a release that holds High issues.
   - D6 step 4 helps only if an earlier commit had the impact readable. If the fence and the entry arrive in one squashed task commit, nothing is listed at all.

   Fix: decide whether to parse from any line of that shape, fenced or not. Then parse, and treat a structure error as "records an impact and cannot be read". A properly fenced example in a valid file still counts as no impact. Add a test with an unclosed fence above a High entry.
   Grade: Correct, important

2. **An unreadable backlog version hides what was lost across it**
   D6 step 4 lists an unreadable version by its commit and does not compare it. Take three commits: A has a High issue, B cannot be read, and C no longer has the issue. A to B and B to C are both skipped, so the High issue disappears and the owner sees only "commit B cannot be read". FR7 requires every lowered or removed impact to be listed, and the owner would be confirming without knowing what was lost.
   Fix: carry the last readable impacts forward through an unreadable version and compare the next readable one with them. A simpler option is to also compare the last release's backlog directly with the released one whenever any version was unreadable. That option misses an issue both recorded and removed around the gap, so the text should say so. Add the A, B, C case to the tests.
   Grade: Correct, important

3. **Releases on the remote that are not ancestors are treated as a first release**
   D6 step 3 considers only release tags whose commit is an ancestor. After a history rewrite, or for a release from an unrelated branch, the remote can hold releases while none qualifies. The check then says there is nothing to compare, skips steps 4 and 5, and can exit 0 without asking. That is not the same as a remote with no releases.
   Fix: when the remote has release tags but none is an ancestor, say so and make it an item the owner must confirm. Keep the silent pass for a remote with no release tags.
   Grade: Correct, minor

4. **D4 does not say what an untrustworthy flag record in an earlier round does**
   D4 reads the flags of every round of every phase and subtask. Today's gate reads only the latest round. It dies when that round's resolutions record does not verify, or was deleted while still known to git. D4 states no rule for older rounds. If a missing or unverifiable record is read as "no flags", a deferral drops out of the one check meant to catch it.
   Fix: state that D4 applies the same two refusals to every round it reads, naming the round. A round that never had a record stays fine.
   Grade: Correct, minor

5. **D4 does not say whether an owner's waiver clears its refusal**
   Today's finding check runs only when the tip seal is a review seal, so a waiver of `j` clears it. D4 is a new check at `j` and at the squash, and its refusal offers only rate, restore or retire. If it runs regardless of the seal, the owner has no override. If it sits inside the existing condition, a waiver skips it without a word.
   Fix: choose one and state it in D4. If a waiver clears it, the refusal should print the waive line, as the other refusals in `Seal::_closure` do.
   Grade: Correct, minor

6. **An unreadable changelog causes a question even in a project with no security issues**
   D1 leaves a backlog without impact lines unparsed. D6 step 5 has no such rule for the changelog: "If either changelog cannot be read, that is listed". A project whose `CHANGELOG.md` has CRLF line endings, or mixes CwF entries with other level-2 headings, would be asked at every release. An unattended release there would be refused. FR6 says that with nothing to list, nothing is asked.
   Fix: apply the backlog's rule to the changelog. One with no `Security-Impact` comment line, fenced or not, holds no retired security issue and is not parsed. An absent changelog counts the same.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
security: 1
summary: A stray unclosed code fence above rated backlog entries makes the release check read the backlog as having no security issues, so serious ones pass; an unreadable backlog version between two commits hides an impact removed across it; remote releases that are not ancestors pass as a first release; the end-of-task check leaves damaged older flag records and owner waivers undefined; an unparseable changelog triggers a question with no security issues present
```