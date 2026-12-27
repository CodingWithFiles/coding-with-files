<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 346
     Window start: 30680a8c2f88c4de89736922112f49b6173d348f   Run key: 89d40cd0ec75-1798370079
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; same fix as best-practice-1 (Correct)

I read the current design against `t/lib/CWFTest/Fixtures.pm`, `CWF::Common::scratch_parent`, `t/pretooluse-payload-capture.t` and the hook's `state_dir`. I ran no tests, so the repeated prototype result is taken from the plan.

Both findings from the previous round are applied:
- **The write into `/tmp`:** D1's false sentence is corrected, and D5 now covers the one test that does it.
- **The unwritable `/tmp`:** the prototype was repeated with `/tmp` writable, and it found exactly the directory D5 is about. AC1 now requires a writable `/tmp`.

The rest of the change holds up:
- **D2, asking `scratch_parent`:** the function returns scratch base + `cwf` + the path with `/` turned to `-`. Asking it removes a second copy of the naming rule. Asking at load avoids tests that replace the base for a while.
- **D2 guard:** it is not redundant. `scratch_parent` falls back to the current repository's root when given an empty path, so without the guard the sweep could match the live checkout's scratch. Dying before anything is kept for the exit is the right order.
- **Thirteen tests:** the list has thirteen names, and `security-review-classify.t` does remove its scratch on its last line.
- **Killed processes:** clean-up after a signal is ruled out in the requirements, so its absence here is not a gap.

## Findings

1. **D5's removal can miss without anyone noticing**
   Where: D5, "That subtest works out the directory the hook then makes, and removes it".
   - The subtest will hold its own copy of the hook's naming rule (each run of non-alphanumerics becomes `-`, then `-tool-check`). If the hook's rule changes, or the subtest resolves the repository path differently, it removes a path that does not exist and still passes.
   - D3's second look covers the process's own directory and the scratch base, not `/tmp`, so this leak would return unseen. That is the case D3 exists to prevent.
   - The subtest is named for the fallback to `/tmp` but today asserts only that nothing landed in the repository.
   - Fix: have D5 say that, where `/tmp` is writable, the subtest first asserts the capture file is at the worked-out path, then removes the directory and checks it is gone. Where `/tmp` is not writable, skip that assertion, because the hook is silent on a refused write.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: both earlier findings are fixed; one minor gap remains: the payload-capture test will remove a /tmp directory whose name it works out itself without first asserting the hook wrote there, so a naming mismatch would leak again while the test passes
```