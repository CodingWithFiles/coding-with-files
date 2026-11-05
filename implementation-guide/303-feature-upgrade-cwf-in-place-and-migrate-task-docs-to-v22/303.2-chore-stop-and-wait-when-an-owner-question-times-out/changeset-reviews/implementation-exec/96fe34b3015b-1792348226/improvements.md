<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 303.2
     Window start: 96fe34b3015b497b06f82a468173777f28fccf5a   Run key: 96fe34b3015b-1792348226
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: implementation-exec, Task 303.2**

I read the whole changeset. I then checked it against the existing hooks in `.cwf/scripts/hooks/`, the `CWF::IO` exports, the existing settings warning `warn_on_worktree_allowlist` in `cwf-claude-settings-merge`, the drift-test precedent `t/template-copier-standing-requirements.t`, `CWFTest::Fixtures`, and the hook-trap convention in `CWF::Validate::PerlConventions`.

**What reuses existing code correctly:**
- **Hook `posttooluse-owner-question-stop`:** it follows the existing hook shape: the `TRAP_BROKEN_TREE` line that `PerlConventions::$HOOK_TRAP_LINE` requires, `CWF::IO::read_stdin_bytes`/`decode_text`/`init_script`, and the same matcher-loss tool-name guard as `pretooluse-planning-write-guard` (L133–139). It writes a hand-built stop JSON instead of using `JSON::PP`. That is justified, because a failure to load the module must still stop the session. No existing helper builds a `{"continue":false,…}` result, so nothing is duplicated.
- **Settings warning:** it reuses `read_bytes` and the raw-scan, never-fail approach of `warn_on_worktree_allowlist`.
- **Drift test `t/owner-question-rule.t`:** it uses the repo's `cwf-markdown-reader` and `CWFTest::Fixtures` (`read_file`, `write_file`, `run_cmd`). It reads the short form from the rule file rather than keeping its own copy, as the standing-requirements test does.
- **Update test:** the single named assertion became a `readdir` loop over the rule files. This is less code per future rule, not more.
- **The 17 short-form lines in skills and docs:** these are the deliverable the requirements ask for, not avoidable duplication.

**Findings:**

1. **Loop over one path** (`cwf-claude-settings-merge`, new `warn_on_missing_question_timeout`). `for my $path ("$ENV{HOME}/.claude/settings.json") { … return if … }` loops over a single path and returns from inside the loop. It copies the two-path loop of `warn_on_worktree_allowlist`, but here it reads as if several sources are scanned, while the comment says only one is. A plain `my $path = …;` with `return if …` says the same with less structure (R3). Minor.

**Considered, not raised:**
- `short_form` in `t/owner-question-rule.t` runs the same reader command (`section --exact --level 2 -n N --no-line-numbers`) as `section_of` in `t/template-copier-standing-requirements.t` (L105–114). This is the second copy, so the Rule of Three does not yet justify moving it into `CWFTest::Fixtures`. A third markdown-section test should move it there.

**Outside this lens, unverified (for the robustness and misalignment lenses):**
- The `cwf-rules-bundle` entry in `/home/matt/repo/coding-with-files/.cwf/install-manifest.json` lists rule files by name and sha256 (only `cwf-workflow-files.md`).
- `apply_tree_replace` in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-apply-artefacts` (L637–685) copies only the files in that list.
- The changeset does not add `cwf-owner-questions.md` to the manifest.
- The f- step notes say the update end-to-end test passes, so the update path seems to place rules some other way. I did not confirm whether a fresh install or the tree-replace path ships the new rule.

```cwf-review
state: findings
summary: changeset reuses the existing hook, IO, settings-scan and test-fixture code; one nit — the new settings warning loops over a single path where a plain assignment would do
```