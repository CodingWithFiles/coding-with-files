<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 331
     Window start: cecc90f36bfe6f14df4abddca08d2a5fd4ecb979   Run key: cecc90f36bfe-1797843282
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; Correct: as misalignment-2, and Data Flow step 1 gains "read and syntax-check FILE". Made after the checkpoint (round limit).

I reviewed the design plan for robustness: `./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/c-design-plan.md`. This is round 3 on this file.

**Prior report.** The marker names robustness, design phase. Four of its five findings were applied and are in the current file:
- the memo is keyed per part;
- a `\n` stops D2 and fails D5, and each value is written with an `i:` prefix;
- the scan file is removed through an `eval`;
- FILE is checked before the clone.

The fifth (an early identity stop) was declined. The reason given holds: the bare mirror has no index for `message` mode's acceptance record, and the run fails closed.

**What I checked against the source.** In `./.cwf/scripts/command-helpers/cwf-history-scrub` I read option parsing (lines 126–136), `rewrite`, `rewrite_clone`, `transform_text`, `transform_name`, `verify`, `verify_acceptances` and `verify_roots`. In `./.cwf/lib/CWF/Privacy.pm` I read `fix_clear`.

**What is sound.**
- D3's reference to "line 291" matches the ref transaction's stderr pass-through.
- D5's reuse of `verify_roots` is safe. That walk swallows a `rev-list --all` failure, but `verify`'s own `rev-list --objects --all` (line 1069) fails on it first, so an empty walk cannot pass.
- D1's pre-clone check fits the existing exit-2 path (`fail2`, usage errors).

## Findings

1. **The plan disagrees with itself on the exit code and timing of a bad FILE.**
   - The change: D1 step 1 now reads and checks FILE in option handling, before the clone, and exits 2.
   - The conflict: the Interface Design section still says "Every new stop is exit 1, after the clone, and leaves DEST to be discarded". Data Flow step 1 does not mention FILE at all, and step 2 says "on any stop, exit 1".
   - Why it matters: e- tests and the usage text (NFR2) are written from these sections, so a test could assert exit 1 for an unreadable FILE, or expect a DEST to exist when none was created.
   - Fix: in Interface Design, say an unreadable or malformed FILE is exit 2 before the clone, and that every other new stop is exit 1 after it. Add "read and syntax-check FILE" to Data Flow step 1.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the ref-selection file check now exits 2 before the clone, but the interface and data-flow sections still say every new stop is exit 1 after the clone, so tests could assert the wrong exit code
```