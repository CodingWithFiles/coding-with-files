<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 340
     Window start: 57664efb7ec8d33d2fb8b7979b1ed6599d3b11e7   Run key: 57664efb7ec8-1798119506
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — two of the three findings are leftovers of round 2's fixes, and each fix takes something away; reversal: none
- misalignment-1: applied — minor; the capture hook's warning handler uses display() and its comment goes (Simple)

I reviewed the current design file against the alignment set, both earlier reports and the code it names. The code was `CWF::TaskState`, `CWF::Backlog`, `CWF::IO`, `CWF::Common`, `CWF::ReviewCapture` and `backlog-manager`.

**Degradation:** the alignment set header shows `defects: 1` (`central-template-pool`, truncated `applies-when`). The design touches no template, so it has no effect here. `dropped` is 0.

**Previous round:** both findings are fixed in the text.
- D2 now says a re-run retire needs neither option, that the recorded outcome stands, and that a different one is refused.
- `versioning-standard.md` and the retire step of `retrospective-extras.md` are in the docs list.

**What fits what already exists** (nothing to change):
- **D1, UID required:** `valid_uid` already means "exactly one well-formed UID", and `normalise` already fills in missing ones, so the refusal names the right repair.
- **D2, stray line rule:** this matches how `retired_blocks` and CHANGELOG-009 treat a UID comment outside its place.
- **D4, rounds from git:** `known_to_git` and `record_in_git` already do most of this for one path. They search the commits since the task's start, check the index, and refuse a nested repository. The implementation plan should build on them, not write a second history search. The new search differs only in listing records whose names are not known in advance.
- **D7, widening `display`:** re-exporting the set from `CWF::IO` follows what `$LINE_BREAKING` already does. It also removes the second marking step the last version had.

## Findings

1. **Widening `display` leaves behind a private workaround that exists only because of the gap being closed**
   Where: D7 (the `CWF::IO::display` bullet) and "Existing code".
   - `_preserve_at_capture` in `.cwf/lib/CWF/ReviewCapture.pm` (lines 593-600) escapes warnings with its own handler, `_announce_warning`. Its comment says it does not use `display()` because that set "misses U+061C and the zero-width format characters".
   - The backlog entry D7 cuts down says this handler is there "meanwhile", until `display` is widened. Once D7 lands, the comment is false and the second escaping routine has lost its stated reason. Cutting the entry down would also remove the only note that ties the two together.
   - Fix: in D7, say that the handler uses `display` and the comment goes. What that loses is that visible non-ASCII letters would then stay readable instead of being escaped. The existing test (`t/pretooluse-changeset-review-capture.t`, line 814) uses only characters the widened set covers. If the handler is to stay stricter, correct its comment and keep it.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: widening the shared display routine to mark invisible characters leaves the review-capture warning handler with its own escaping routine, whose comment justifies it only by the gap being closed; switch it to the shared routine or correct the comment
```