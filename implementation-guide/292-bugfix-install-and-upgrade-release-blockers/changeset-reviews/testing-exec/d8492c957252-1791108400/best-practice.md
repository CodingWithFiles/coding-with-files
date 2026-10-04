<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 292
     Review anchor: d8492c9572525454bef2171cdfdc3206aa6734d3   Run key: d8492c957252-1791108400
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 No fail-first evidence for Pass 3: applied — run on the `9efb6cc8` tree, recorded in g-.
- 2 Coverage record stale: applied — TTY branch and failed `git add` listed; closed Pass 1 gaps noted.

I reviewed the testing-exec changeset at /tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-292/security-review-changeset-testing-exec.out (window d8492c95..worktree). It contains the g- Pass 2 record, the e- Actual Results, and the f- Pass 2/3 code and tests it reports on. I checked it against every source in the bp context file:

- **Perl:** /home/matt/analysis/perl-best-practices/best-practice-analysis/. I read testing-debugging.md, error-handling.md and io.md, the ones that bear on this changeset.
- **Claude Code:** /home/matt/analysis/claude-code-best-practice/best-practice-analysis/security-design.md, plus the listing of explainers/.
- **Go and Postgres:** the golang and postgres directories are listed and readable (one file of each was opened). They don't apply because the changeset has no Go and no SQL.

**Where the changeset follows the sources:**
- **Exit status decoding (error-handling.md 174, Schwartz note).** `run_apply_artefacts` now uses `POSIX::WIFEXITED`/`WEXITSTATUS` and treats `-1` as a failed spawn. TC-20 checks the signal-kill and exit-3 cases.
- **Slurp scoping (io.md 133).** The `local $/` leak found by TC-21/22 is fixed with the scoped `do { local $/; ... }` slurp.
- **Test helpers (io.md 129/136).** `print {$fh}` and `close ... or die` are applied in t/artefacthelpers.t. `read_file(...) // die` replaces unchecked slurps. The TC-16 git helper uses `system(...) == 0 or die`, the correct polarity.
- **Negative cases (testing-debugging.md 232/233).** TC-16c, TC-18, TC-19, TC-20 and TC-23 assert the refusal, the message and that nothing changed: the tree stays byte-identical, there is no clone line and no marker.
- **Claude Code security-design.md** ("Deny Rules Protect What Allow Rules Cannot Enumerate"). sandboxing.md and both code comments now name `.claude/agents`, which matches the runtime's own deny defaults. The refusal text still gives the re-run-outside remedy and never says to disable the sandbox, and the test asserts that.

**Findings (advisory):**

1. **The fail-first evidence was not repeated for the Pass 3 cases** (testing-debugging.md 229/234: "a *new* test should fail before you fix the bug it targets").
   - g- Pass 1 has a "Regression proof" paragraph: the baseline tree with the new `t/` overlaid, where every new case fails.
   - g- "Pass 2 Results" records only PASS for TC-16 – TC-24.
   - f- Pass 3 says TC-16a and TC-24 failed before Step 8. Nothing records that TC-17 failed before Step 9, and TC-17 ("dry run writes nothing") is a bug fix, since the old `--dry-run` did `make_path`/`unlink`. The same goes for TC-18 against the old marker message.
   - The resume and preflight cases (TC-19 – TC-23) are new behaviour, so failing first is trivially true there. The bug-fix cases are the ones the guideline targets.
   - Where: g-testing-exec.md § "Pass 2 Results".

2. **The g- coverage record no longer matches the suite** (testing-debugging.md 232: most faults live on the error path, so the untested ones need naming).
   - **TTY branch understated.** The "Not tested" line names only "the preflight treating `CWF_UPGRADE_RESOLVE=prompt` as unset". But no test has a TTY, so the whole TTY branch of the `cmd_update` preflight is untested. That includes the `keep` override and the "Pre-update check: any conflict is asked about…" log line, not just the `prompt` spelling.
   - **Failed `git add` branch missing.** The failed `git add -f -- .cwf/version` branch, which clears `$update_in_progress` and prints the one remaining command, has no test. f- Pass 2 item 3 says so and f- holds it for the owner, but g-'s "Not tested" line leaves it out.
   - **Stale in the other direction.** The Pass 1 "Coverage Report" gap and the M-4 observation still read as open, but Pass 2 closed them: the bash-twin-on-every-branch subtest in t/install-bash-read-tree.t, and `.claude/agents` in sandboxing.md. The Pass 2 section doesn't say so.
   - Where: g-testing-exec.md § "Coverage Report" and § "Pass 2 Results".

```cwf-review
state: findings
summary: the testing record shows no fail-before-fix evidence for the new dry-run and marker-message tests, and its untested list leaves out the whole TTY preflight branch and the failed git-add branch while still listing a bash-twin gap that is now closed
```