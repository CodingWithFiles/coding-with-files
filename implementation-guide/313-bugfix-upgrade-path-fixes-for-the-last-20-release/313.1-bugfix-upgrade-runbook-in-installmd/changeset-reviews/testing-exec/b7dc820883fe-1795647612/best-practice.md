<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 313.1
     Window start: b7dc820883fe88a6f93c80d7f2f6826406285f3c   Run key: b7dc820883fe-1795647612
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — TC-11 runs the three round-3 paths (non-matching git add line, uncommitted undo with copy-back, committed revert plus Removing it 1, 2, 4) in scratch repos at v2.0.308; all pass (Correct)
- best-practice-2: applied — TC-9's Notes record the revised expectation and why: f- round 3 widened step 3 to the files an upgrade changes (Correct)

## Best-practice review: testing-exec, task 313.1

**What I checked.** The changeset covers the round-3 edits to `INSTALL.md` (which files step 3 stages, the new step-2 pre-commit note, the `.git/config` check before every undo, and the committed undo's `.githooks` removal), the f- record, and the new g- results. I reviewed it against the listed sources. The ones I applied are the testing guidance in `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md`, `/home/matt/analysis/golang-best-practice/best-practice-analysis/testing-requirements.md` and `testing-design.md` (plus the `testing-methodologies.md` index), `/home/matt/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md`, and `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/security-design.md` and `workflow-patterns-implementation.md`. All the sources were readable. I listed every directory. I did not read in full the files whose topics have nothing in this changeset: Postgres, Go concurrency, architecture and API, and the Perl language chapters. The changeset has no Go, Perl or SQL.

**What holds.** I re-ran TC-8's checks against `/home/matt/repo/coding-with-files/INSTALL.md`. The only `\` continuation is at lines 523–524 (Method 2 § Install, outside the runbook), and there is no `/tmp/` match. Testing a markdown runbook by reading it plus one real walk-through fits the sources' advice to choose a method by context (golang `testing-design.md`, "Methodology dogma"). The plan's reason for not forcing a sha256 refusal (it would need a tampered release) is sound. The g- record says openly that zsh was not available.

## Findings

1. **The round-3 failure-path commands were never run, only read**
   The f- record says the round-3 fixes would be "reviewed next in g-". g-'s Non-Functional section backs the undo commands with "tested in scratch repos under `sh` (f-)". Those runs belong to rounds 1 and 2 (f- lines 76 and 92–95), before round 3 rewrote the commands. TC-9 covers only the success path. As a result, nothing ran these:
   - re-running a step-3 `git add` line without a path it reports as not matching (for example a copy install with no `.cwf-skills`);
   - the committed undo's revert followed by the **Removing it** steps 1, 2 and 4 when `HEAD` loses `.githooks`;
   - the uncommitted undo's copy-back of saved hook parts.

   None of these needs a tampered release. Each runs in the same `file://` scratch repo as TC-9: revert the upgrade commit, or rename a directory before staging. The sources say to test the paths that should fail, and that most faults live there (`testing-debugging.md` § 232, § 234). They also put error paths in the high-value coverage band (`testing-requirements.md`, "Meaningful Coverage"). These paths are the recovery after a tamper signal, and the previous review round's robustness and security findings were exactly about them. "Covered by reading" is the least checked state for the code that changed last.
   Grade: Correct, important

2. **TC-9 is marked PASS against a narrowed Expected column**
   The e- plan's TC-9 "Then" requires that the review show only the CwF trees, `CLAUDE.md`, `.gitignore` and `.claude/settings.json`. The g- table's Expected column instead reads "update 0, commit, fix-security 0, validate OK", which drops that criterion. The Actual column reports `.gitattributes` and `.githooks/` as well. Round 3 added those files to step 3 on purpose, so the result is probably right. But the row passes a check that differs from the planned one, and it does not record the change. A planned acceptance criterion is what makes a case verifiable (`quality-criteria.md`, "Verifiable"). Requirements-driven testing checks against the criterion as written (golang `testing-design.md` § "Requirements-Driven Testing"). Record the revised expectation, and why it changed, in the Notes column, as TC-6 already does for c-'s departure.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the INSTALL.md undo and re-staging commands rewritten in the last fix round were only read, never run in a scratch repo, though none needs a tampered release; the walk-through test passes against a narrower expectation than its plan set
```