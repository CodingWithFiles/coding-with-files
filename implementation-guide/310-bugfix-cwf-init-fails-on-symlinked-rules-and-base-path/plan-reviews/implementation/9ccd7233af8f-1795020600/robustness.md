<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 310
     Window start: 9ccd7233af8f77f0c96cc3212edb81d36d1b6bf1   Run key: 9ccd7233af8f-1795020600
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — Step 4 names `$src_dir/<rel>` (source_root) and `$dest_dir/<rel>` (git_root); e- adds the separate-roots case (source symlink, destination absent → `missing`).
- robustness-2: applied — on update the clone file is read first and an absent one is skipped before the destination is touched.

I reviewed the robustness of `/home/matt/repo/coding-with-files/implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/d-implementation-plan.md` (implementation plan, first round). I found two gaps, both at the edges. The rest of the plan holds up.

**What I checked.** I compared the plan with the current code in `/home/matt/repo/coding-with-files/`:
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`: `@INVENTORY`, `%STRATEGY`, `derive_base_path`, `substitute_entry_lines`, `_install_file`, `apply_tree_replace`, `apply_regenerate_symlinks` and `main`.
- `.cwf/lib/CWF/ArtefactHelpers.pm`: `claude_targets_unwritable`.
- `.cwf/lib/CWF/Versioning.pm`: `config_path` and `base_path_checked`.
- `.cwf/lib/CWF/IO.pm`: `read_json`.
- The `cwf-rules-bundle` entry in `.cwf/install-manifest.json`.
- `c-design-plan.md` D1–D7.

**Last phase's review.** The marker names robustness and the design phase. Both of its findings are carried into this plan:
- The wrong-shape config warnings are in Step 2, and they print fixed tokens only.
- Step 4 says every refusal, including the guard's, returns `$EXIT_PATH`. That keeps the later rows running, because `main` stops only on `$EXIT_ABORT` (:1498).
- The assertion that a later row still runs after a refusal belongs to e-, which is still a stub.

**Changeset.** It covers only the c- and d- plan files, so there was no code to apply the changeset rubric to.

**Sources.** Seven of the eight in-scope histories were supplied, and I read the current code directly. The gap did not affect any conclusion.

**What holds up:**
- Pass 1 writes nothing, not even `make_path`. Pass 2 writes the bytes pass 1 hashed, so nothing is read twice between check and write.
- `requires` is recorded only for rows that actually ran. A bundle prompt `abort` still returns `$EXIT_ABORT` and ends the run, as today.
- On the no-manifest branch, a guard refusal in `apply_regenerate_symlinks` now returns `$EXIT_PATH` instead of exit code 2. That is the intended refusal.
- `_install_file` croaking when `bytes` is missing is a programmer-error guard, and every remaining call site passes it.
- `base_path_checked` called with a hash `$cfg` cannot fall back to `read_config`, so the shared message prints once.

## Findings

1. **Step 4 does not say which root `.claude/rules/<rel>` is read from on bootstrap.**
   - Where: Step 4, "On bootstrap, `lstat .claude/rules/<rel>`", and the fallback to "the destination's bytes".
   - What is wrong:
     - The source is `$opts->{source_root}/$entry->{source}`, but the destination is under `$opts->{git_root}`.
     - `--bootstrap-init` allows the two roots to differ (usage text, :187). `/cwf-init` happens to pass the same root twice (`SKILL.md:91`).
     - An implementer could reasonably `lstat` `$git_root/.claude/rules/<rel>`. With separate roots, that checks the wrong tree's kind, so a regular source file could be skipped in favour of the destination's bytes.
   - Fix: say that the `lstat` is of `$src_dir/<rel>` and the fallback read is of `$dest_dir/<rel>`. Add one e- case with `source_root` different from `git_root` in which the source is a symlink and the destination is absent. The expected result is the `missing` refusal, not a silent pass.

2. **On the update path, pass 1 reads the destination before it checks the clone source, so a file that would be skipped can now cause a refusal.**
   - Where: Step 4 Pass 1 ("Read the destination first") and the update bullet ("`absent` stays warn-and-skip").
   - What is wrong:
     - Today a clone file that is missing is skipped before the destination is touched (:662–665).
     - Under the plan, a directory or an unreadable file at `.cwf-rules/<rel>` for that same skipped file is refused with `$EXIT_PATH`, which also skips the link step through D7.
     - That is a new failure on the update path, which NFR5 says must keep today's behaviour. It also adds a read for a file that is never used.
   - Fix: on update, read the clone file first and skip on `absent` before reading the destination. On bootstrap the order stays as written, because the source's kind decides whether the destination's bytes are the ones checked.

```cwf-review
state: findings
findings: 2
summary: the bootstrap rules check does not say whether the rule file's type is read from the source checkout or the target repo, so separate roots can check the wrong tree; on update the target is read before the source, so a missing source file can now fail the run instead of being skipped
```