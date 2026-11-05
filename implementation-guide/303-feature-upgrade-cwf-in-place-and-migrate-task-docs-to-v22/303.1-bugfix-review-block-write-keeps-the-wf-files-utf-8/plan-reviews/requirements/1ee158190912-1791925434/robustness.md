<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.1
     Window start: 1ee158190912a29328cb3158834a6ab9a14de14a   Run key: 1ee158190912-1791925434
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review of the 303.1 requirements plan, round 4.

I read the plan, my round-3 report and the changeset. The changeset touches only the plan file, so there was no code to apply the rubric to. I did not need the plan-source histories.

**Round-3 findings: all three are fixed in the current file.**
1. Copied repository content, such as a changeset's diff body, is now listed as Bytes, and AC5b tests a window that holds a non-UTF-8 file.
2. AC6 now feeds invalid input to each channel a hook reads, one channel at a time.
3. AC5a tests a write that fails part way through a review round.

I took the owner decisions as given. Two gaps remain:

1. **FR7 does not say which migration it means, and nothing tests the migration's half of it.** FR7 binds "the review-round write and the migration". There are three migrations under `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/`: `migrate-v2.1-to-v2.2`, `migrate-v2.1-file-order` and `record-phase-sets`. That leaves it open which of them must check every input before its first write and report a part-way failure. AC5a covers only the review-round write, so the migration's report on a part-way failure has no test. NFR5 relies on it.
   - *Fix:* name the migration or migrations in FR7, and add a migration case to AC5a (or a new AC): inject a write failure on the second file and check the report.

2. **AC5b's pass condition cannot be checked as written.** "An artefact the reviewers can use" has no observable test. A run that writes the file with the bad bytes replaced would arguably pass it, and so would one that silently drops that file's diff. Both break the Bytes rule.
   - *Fix:* say the changeset run exits successfully, and that the non-UTF-8 file's diff appears in the `.out` byte-for-byte as git produced it.

```cwf-review
state: findings
summary: the requirement to check inputs before writing and to report a part-way failure names "the migration" when three exist, and only the review-round write is tested; the test that a changeset with a non-UTF-8 file stays usable has no checkable pass condition (should require its diff copied byte-for-byte)
```