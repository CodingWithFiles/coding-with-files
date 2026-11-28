<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 313.2
     Window start: 687cfb1755ff15a217c4169069e91fbd32d548b6   Run key: 687cfb1755ff-1795791199
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — NFR3 records the accepted departure from the shared test, requires the stale comment corrected, and puts the terminal read in CWF::IO with read_stdin_line's decoding (Simple)

I checked the plan against the alignment set's applicable entries: standing-requirements, hash-updates, perl and shell-hygiene. I also checked it against the existing code it touches: `migrate-v2.1-to-v2.2`, `CWF::TaskState::migrate_round_record` / `compose_round`, `CWF::IO::read_stdin_line`, and the other owner-terminal sites.

The plan is aligned in these places:
- **Standing Requirements block:** it is verbatim from `.cwf/docs/conventions/standing-requirements.md`.
- **FR4:** it needs no new format. The v2.2 round grammar already carries `findings <n> security <list> body <len> <sha>` (`.cwf/lib/CWF/TaskState.pm:1380`). The loss comes from the conversion at `:5159-5178`, so the requirement correctly asks for the existing fields to be kept rather than reinvented.
- **FR3 and FR2:** they can be met with the script's existing `at_head` / `record_state` HEAD-presence logic (`migrate-v2.1-to-v2.2:264`, `:494`). Nothing here asks for a parallel mechanism.
- **Constraints:** they cite hash-updates and core-Perl correctly.

Alignment-set degradation: `defects: 1` (the `applies-when` of central-template-pool is truncated). That entry does not apply to this plan, so the defect does not affect this review. I did not read the `phases.md` source history: the plan cites it only for status values, so it has no bearing on misalignment.

## Findings

1. **FR1 breaks from the shared owner-terminal test without saying so, and gives no I/O home for the terminal read**

   The owner confirmation today uses the same inline `-t STDIN && -t STDOUT` test as `cwf-manage` (`.cwf/scripts/cwf-manage:797`, `:1696`, `:1739`) and `cwf-apply-artefacts:391`. The migration's own comment at `migrate-v2.1-to-v2.2:229-231` says it is "the same inline test cwf-manage's owner commands use".

   FR1 (the owner's decision) moves the migration to "stdin is a terminal, read through the controlling terminal". NFR3 leaves the other three commands unchanged. The divergence itself is owner-decided and fine. The plan never records it, though, so two problems follow:
   - **(a) A stale comment.** Nothing requires rewriting the code comment that claims the test is shared. Left as is, it would assert an alignment that no longer holds.
   - **(b) No I/O home for the read.** `docs/conventions/perl.md` routes I/O through `CWF::IO`. That module offers only `read_stdin_line`, which carries the UTF-8 and U+FFFD answer handling (`.cwf/lib/CWF/IO.pm:321-332`). A raw `open` of the controlling terminal inside the script would duplicate that handling outside `CWF::IO`.

   **Fix:** In NFR3 or the Constraints:
   - name the divergence from the other owner commands as accepted;
   - require the comment at `:229-231` to be corrected;
   - require the controlling-terminal read to go through `CWF::IO`, with the same decoding as `read_stdin_line`.

   Whether the other three sites should follow later is a scope question for the owner, not something to add here.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the waiver confirmation's move to a controlling-terminal read departs from the stdin/stdout test shared with cwf-manage and cwf-apply-artefacts without recording it, leaves a code comment claiming the test is shared, and names no CWF::IO home for the new read
```