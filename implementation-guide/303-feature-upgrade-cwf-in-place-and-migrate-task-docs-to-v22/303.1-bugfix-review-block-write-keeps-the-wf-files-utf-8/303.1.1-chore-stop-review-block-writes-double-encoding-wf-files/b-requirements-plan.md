# Stop review-block writes double-encoding wf files - Requirements
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
State what 303.1.1 must deliver: 303.1's FR1 and the parts of AC1, AC4b, AC8 and AC9 that
the review-block write path needs (303.1 d- Step 1). 303.1's requirements are cited, not
restated; everything else in 303.1 belongs to 303.1.2 and 303.1.3.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
- **FR1**: A v2.2 review-block write leaves every byte of the phase file outside the
  block unchanged, except: CR and CRLF line ends become LF, and a final newline is added
  when the file has no `## Status` section and lacks one (303.1 FR1, d- Step 1).
- **FR2**: The block's `Summary:` line carries the reviewer's summary as the same
  characters, encoded once as UTF-8.
- **FR3**: A report that is not valid UTF-8 gets no `Summary:` line (303.1 AC4b's
  transcription half; its `error` classification is 303.1.2's); the block is still
  written and the round's other lenses are recorded as usual.
- **FR4**: A summary holding a character that is invisible, reorders text or has no
  meaning is not transcribed, and the lens keeps its `State` and `Report:` lines. The
  set is `\p{Cf}` (bidi overrides and isolates, U+200E/200F, zero-width, U+FEFF, tag
  characters), `\p{Default_Ignorable_Code_Point}` (Hangul fillers, the combining
  grapheme joiner, and every variation selector), `\p{Co}` and `\p{Cn}` (private use,
  unassigned and noncharacters). Which code points are unassigned depends on the running
  Perl's Unicode version; that is accepted, since it fails closed. Today
  `$LINE_BREAKING` drops almost every non-ASCII summary, because it matches the raw bytes
  0x80–0x9F; FR2 is what lets non-ASCII through, so it must not let these through with it.
- **FR5**: A review-block write is refused, naming the file and writing nothing, when the
  phase file is empty (as today), is not valid UTF-8, or is a symlink. The
  `block-unwritable` recovery text in `review-report-preserve`'s POD names these three
  causes and their hand fix (restore content, decode the file, replace the link) before
  the re-run.
- **FR6**: No phase file in 303, 303.1 or 303.1.1 holds multiply-encoded UTF-8 of any
  character (303.1 AC9). The repair changes no byte a seal or digest binds and never
  recomputes or re-signs a digest or seal; if bound bytes would need to change, the owner
  re-answers through the existing route (303.1 AC8).

**Out of scope (owner decision, b- round 2):** applying the summary refusal where a later
changeset reads `Summary:` lines back (`scrub_summary`). That gap exists today and is not
the defect; it goes to 303.1.2 (see Constraints).

### User Stories
- **As the** owner **I want** review rounds to leave the phase file as it was written
  **so that** no round needs a manual repair afterwards.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change in a review round's run time.

### Usability (NFR2)
- A refused summary is silent in the block, as a line-breaking one is today; an FR5
  refusal names the file and why.

### Maintainability (NFR3)
- The fix reuses the strict reader the module already has; no new I/O helper (that is
  303.1.2).

### Security (NFR4)
- FR4, FR6; hashes refreshed per `.cwf/docs/conventions/hash-updates.md`.

### Reliability (NFR5)
- FR3: one bad report never stops the block being written. FR5: a bad phase file stops
  it before any write.

## Constraints
- Core Perl only.
- This subtask's own a–e rounds run on the unfixed code; each is followed by the scratch
  repair until the fix lands (303.1 d- rules).
- The inventory row for `review-report-preserve:396` records the decode and the FR4 set
  so 303.1.2 keeps both. A new row for `security-review-changeset`'s `scrub_summary`
  records that 303.1.2 applies the whole write-time refusal there (`$LINE_BREAKING`
  plus the FR4 set, so ESC and other controls too) and names it in the summary
  contract's byte-layer table (`.cwf/docs/skills/cwf-agent-shared-rules.md`).

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

No signals; no decomposition.

## Acceptance Criteria
- [ ] AC1: A v2.2 round over a phase file holding `—`, `–`, `§` and `→`, with a report
      whose summary holds `—`, leaves the file's existing bytes unchanged and writes the
      `Summary:` line as the summary's UTF-8 bytes; the test fails on the unfixed code
      (FR1, FR2)
- [ ] AC2: In one round, a report holding invalid UTF-8, and reports whose summaries hold
      U+202E, U+2066, U+200E, U+200B, U+FEFF, U+E0041 (tag), U+3164, U+034F, U+FE0F,
      U+E000 and U+FDD0 (noncharacter), each get `**State**` and `Report:` with no
      `Summary:`, and a clean lens's summary is present (FR3, FR4)
- [ ] AC3: A review-block write to an empty phase file, to one holding an invalid UTF-8
      byte, and to a symlink is refused naming the file, and the target is byte-identical
      afterwards (FR5)
- [ ] AC4: `LC_ALL=C grep -P '\xC3[\x80-\xBF]\xC2[\x80-\xBF]'` over 303, 303.1 and
      303.1.1's phase files finds no match; `cwf-manage validate`
      passes; `git diff` shows no change to a digest, seal or recorded hash other than
      the code files this task edits (FR6)
- [ ] AC5: `prove -rQ t/` passes

## Review: requirements

Run key: `3195d4c59ad6-1792040591`

### Improvements Review

**State**: no findings

Summary: round 3's redundant variation-selector term is removed, and the two edits since (recovery text naming the new refusal causes, a cleanup check with no exemption) are small and needed; the requirements remain the smallest option

### Misalignment Review

**State**: no findings

Summary: round-4 edits stay aligned: the recovery text extends the existing block-unwritable failure cause, the strict UTF-8 reader is reused, and the new hidden-character set duplicates no existing class

### Robustness Review

**State**: no findings

Summary: both earlier robustness gaps are closed: the double-encoding check now needs zero matches with the locale pinned, and the documented recovery for an unwritable review block must name the empty, non-UTF-8 and symlink causes with their hand fixes; the criteria are testable

### Security Review

**State**: no findings

Summary: requirements stay sound: decoded summaries are refused for control, invisible, reordering, private-use and unassigned characters, and phase files that are empty, not UTF-8 or symlinks are refused before any write, all with tests

### Best-Practice Review

**State**: no findings

Summary: requirements follow Perl best practice: the phase file is read strictly as UTF-8 and encoded once, refused summary characters are named by Unicode property (variation selectors are already default-ignorable), and the double-encoding check runs byte-wise under the C locale with no subjective exemption

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 9bf400c96e1f-1792014885 digest-of-round 73685bf6a540
superseded re-review
digest 0623d6c35ea9
```
