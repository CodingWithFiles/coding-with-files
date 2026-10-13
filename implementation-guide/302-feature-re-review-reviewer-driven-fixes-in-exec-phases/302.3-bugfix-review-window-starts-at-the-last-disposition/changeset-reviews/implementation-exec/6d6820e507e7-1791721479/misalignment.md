<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.3
     Review anchor: 6d6820e507e79b9cd04b38bf6b86c557cd28a240   Run key: 6d6820e507e7-1791721479
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Misalignment review (implementation-exec, Task 302.3)**

**What I checked.** I read the whole changeset (24 files) and the alignment set. I checked these entries because their applies-when conditions hold:
- hash-updates
- perl
- git-path-output
- cross-doc-references
- design-alignment
- session-hygiene
- subagent-tool-selection
- central-template-pool
- the glossary

The conventions that hold:
- **hash-updates:** all nine changed files that `script-hashes.json` records were refreshed in the same change. The three SKILL.md files are not recorded there.
- **perl:** new Perl uses `use utf8;`, core modules only, `split /^/`, `opendir`/`readdir` and `capture_git`.
- **git-path-output:** every new path-emitting git call (`status`, `ls-files`, `diff --numstat`) passes `-z`.
- **cross-doc-references:** the new SKILL.md references use the markdown-link form, which Task 253 made the preferred form.
- **Reuse:** the change acts on earlier plan-round findings. It extracts `status_records` for `delete` to share and splits `_review_run_names` out of `phase_round_records` (taking the `preserved_rel` path). It also reuses `review_wf_file`, `exec_run_key_get` and `plan_review_header_get`, and reads `credited` through `context_records_of`.

**Degradation.** The set's header shows `defects: 1`: central-template-pool's applies-when is truncated. I read the full condition at `.cwf/docs/abstractions/central-template-pool.md:5`. It covers code that reads a task's phase set, so it applies to finding 1, and the truncation did not hide it.

**Findings**

1. **Step 0 builds its own list of "phases at or before this one" instead of using the phase-set owner's accessor.** In `.cwf/scripts/command-helpers/security-review-changeset`, `resolve_anchor_mark` loops over `@{ $layout->{files} }` and filters with `phase_letter_of($name) le $cur`.
   - The same file already answers this through `CWF::TaskLayout::phases_before` / `index_of` (around l.1466 and l.1659). The comment at l.1656 explains why that owner is used.
   - `central-template-pool.md` says every consumer of the phase set goes through `CWF::TaskLayout` (`.cwf/docs/abstractions/central-template-pool.md`).
   - Fix: use `phases_before($layout, basename($wf_step_file))` plus the current file. A wf file outside the set then gets the owner's `unknown` answer rather than a letter comparison. (R2)

2. **A third copy of "read a wf file's exec `Run key:`", and the copies decode differently.**
   - Existing: `round_record_of_wf` (TaskState).
   - New in this change: `_wf_named_keys` (TaskState) and `named_run_key` (security-review-changeset).
   - Each does `read_regular` + `split /^/` + `exec_run_key_get`. `_wf_named_keys` decodes UTF-8 before parsing; the other two parse raw octets.
   - `round_records` also reads the same file twice: `round_record_of_wf` drops the key when it fails, so `named_run_key` re-reads the file to get it back.
   - By the Rule of Three, one TaskState accessor (wf path → `(found, key)`) should serve all three and settle the decoding question once. (R3, R2)

3. **The family directory is derived by passing a dummy phase to `preserved_rel` and stripping it off.** In `review_runs_unaccounted` (`.cwf/lib/CWF/TaskState.pm`): `preserved_rel(family => $family, phase => 'x') =~ s{/x\z}{}r`.
   - `preserved_rel` is the single place the preserved-review layout is spelled (`.cwf/lib/CWF/Common.pm`, its header comment), and it already makes `key` optional.
   - Making `phase` optional the same way would give the family level without a placeholder and a regex depending on how the path happens to be spelled. (R2)

**Checked but not counted:**
- **Glossary staleness.** `.cwf/docs/glossary.md` still says no helper reads a mark, and that the review anchor is the start on every path. Step 0 makes both statements false. The parent plan (FR12) assigns glossary work to 302.5, as earlier rounds recorded. The change does make that deferral more urgent.
- **`probe_end`'s `cat-file -e`/`-t`.** This differs from the `rev-parse --verify --quiet …^{tree}` idiom that 302.2 settled on (and that `tree_of` in the same file uses). `d-` Step 2 chose it on purpose, to tell `tree-absent` apart from `end-not-a-tree`.
- **The CLI's membership check on the reason token.** It repeats `code_review_disposition_set`'s own refusal, but adds the regenerate advice, so it is defensible.
- **`checkpoints-branch-manager` takes the task directory's path relative to the git root by plain string prefix, without `reroot`.** It deliberately relates the *resolved* path to the git root, not to the configured base. A symlinked root therefore still resolves inside the repository, which matches `docs/conventions/perl.md`.

```cwf-review
state: findings
summary: step 0 builds its own "phases at or before this one" list from the layout instead of TaskLayout::phases_before, which the same producer already uses; a third run-key reader with different decoding; family dir derived by dummy-phase strip of preserved_rel
```