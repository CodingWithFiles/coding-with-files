<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 333
     Window start: 823fe1dba488729cd70a80ed0a49b6a6a55cff21   Run key: 823fe1dba488-1797943832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the masked-line rule is stated in checkpoint-commit.md and the other two documents point to it; the already-closed clause is reworded (Correct)
- misalignment-2: applied — minor; the helper is in the no-grant list, with a test (Simple)
- misalignment-3: applied — minor; cause and route go through CWF::IO::display (Simple)
- misalignment-4: applied — minor; an unreadable MERGE_HEAD now refuses (Correct)

## Misalignment review: Task 333, implementation-exec, first round

**Inputs.** I read the whole changeset, the alignment set and the current `CWF::Seal`. There is no prior round.

**Degradation.** The alignment set header shows `dropped: 0` and `defects: 1`: the `applies-when` of `central-template-pool` was truncated. I read the full condition in `.cwf/docs/abstractions/central-template-pool.md`. It is not met, because no pool template or phase-set consumer changes. The defect hides nothing here.

**Entries whose condition is met, and how the change stands against them**

- `docs/conventions/perl.md`:
  - The new helper has the right shebang, `use utf8`, `init_script` and `read_bytes`.
  - Git calls go through `capture_git`, via `_git` and `git_with_lock_retry`. There are no shell spawns.
  - Splits that classify and discard use `split /^/`.
- `docs/conventions/git-path-output.md`: every new path-listing git call uses `-z` and splits on NUL.
- `docs/conventions/design-alignment.md`:
  - The helper and hook part names, and their locations, follow the tables in sections 1 and 2.
  - The install manifest covers the `githooks/` directory as a whole, so the new part needs no manifest edit.
  - `_j_masked_same` was renamed with no reference left behind.
  - One registration was missed (finding 2).
- `.cwf/docs/conventions/hash-updates.md`:
  - Every recorded file the diff touches has its entry refreshed in the same change.
  - The two new entries carry owner-only modes.
  - I have no Bash, so I checked that the entries are present, not that the digests are right. `cwf-manage validate` settles the digests.
- `docs/conventions/cross-doc-references.md`: the new references use an accepted form.
- `.cwf/docs/glossary.md`: "hook part", "closure gate" and "seal" are used in their defined senses. The entry's description of the gate is now incomplete (finding 1).

**Reuse.** This is mostly good:

- The commit-time check and the closed reading share one judgement, `commit_closed_refusal`.
- The squash check calls `verify_squash`, and the checkpoints-branch lookup was extracted rather than copied.
- The untracked rule was extracted from `changed_since`.
- `paths_differing_from_head` and `first_v22` gained an optional commit instead of a second copy.
- Self-verification reuses `CWF::Privacy::verify_running`, and subjects are parsed by `checkpoint_stem`.
- The task-root lookup follows `checkpoints-branch-manager`'s `task_in_worktree`.

## Findings

1. **The closure gate's normative text no longer matches the gate**

   `_closure` now lets the closing phase's own file differ from the tip in its masked lines, for `b`, `c` and `d` as well as `j`. The masked lines are a valid Status, a strict Next Action and the record lines. Three documents still state the old rule:
   - `.cwf/docs/skills/checkpoint-commit.md` calls itself the normative statement. Its lines 62-63 give the masked-line allowance to `j-` only, and lines 103-109 say any difference in the `a-` to `e-` phase files refuses.
   - `.cwf/docs/skills/security-review.md:1180-1183` calls `j-` "the exception".
   - `.cwf/docs/glossary.md` § closure gate says any work under review that differs from the tip refuses.

   `checkpoint-commit.md:35-37` is stale in a second way. It says a phase "whose checkpoint commit exists" is refused as already closed. That now holds only when the gate accepts that commit, as the new "Where the gate runs" section says further down the same file.

   Fix: state the masked-line rule once in `checkpoint-commit.md` for the closing phase's own file. Correct the other two documents to match, and reword the already-closed clause. The glossary and `checkpoint-commit.md` hashes need refreshing with the edit, and so does `security-review.md`'s if it is recorded.

   Convention: `.cwf/docs/glossary.md` (source of truth for terms); `docs/conventions/design-alignment.md` sections 1 and 5.

   Grade: Correct, minor

2. **The hook-only helper is not in the no-agent-grant list**

   `.cwf/scripts/command-helpers/cwf-claude-settings-merge:124-140` keeps `%NO_AGENT_GRANT`, headed "Helpers no agent runs, so none gets a grant". The git hook dispatcher is listed there because only git runs it. `cwf-commit-closure-check` is in the same position: its only caller is `commit-msg.d/16-cwf-closure`.

   The helper is recorded under `scripts` in the manifest. The next settings merge will therefore write `Bash(.cwf/scripts/command-helpers/cwf-commit-closure-check:*)` into every install's `.claude/settings.json`. The practical risk is low, since the helper only judges a commit and writes unreferenced objects. It is still a standing grant nobody needs.

   Fix: add the path to the list, and extend the `TC-NO-GRANT` subtest in `t/cwf-claude-settings-merge.t`. If an agent is meant to run it by hand to pre-check a message, say so instead. `cwf-privacy-check` does have a grant.

   Convention: `docs/conventions/design-alignment.md` (a new helper's name is referred to by other artefacts).

   Grade: Simple, minor

3. **The helper hand-rolls control-character stripping that `CWF::IO::display` already does**

   `cwf-commit-closure-check` runs `s/[\x00-\x1f\x7f]+/ /g` over the cause and route before printing. `CWF::IO::display` is the project's function for text shown to a person, and the sibling `cwf-privacy-check` uses it. It also covers what this pattern misses: C1 controls, U+2028/2029 and the bidi controls. It decodes bytes too, so a non-ASCII byte string does not print as mojibake.

   Most causes already pass through `printable`. The exception is the "the check could not run: ..." cause, which carries a raw die message.

   Fix: import `display` and print `display($cause)` and `display($route)`. `ArtefactHelpers::one_line` is not a substitute, because it cuts at 200 characters and the squash route is longer.

   Convention: `docs/conventions/perl.md` (I/O through `CWF::IO`).

   Grade: Simple, minor

4. **`_parents` resolves the `MERGE_HEAD` path by hand and drops a read failure**

   `Seal.pm:1040-1043` calls `rev-parse --git-path MERGE_HEAD`, then prefixes the root when the answer is relative. The other `--git-path` callers pass `--path-format=absolute` (`.cwf/lib/CWF/GitHooks.pm:271`, `security-review-changeset:616`), which removes the need for that line.

   The next line takes only the first value of `read_bytes`. A `MERGE_HEAD` that exists but cannot be read therefore gives no merge parents, with no error. Elsewhere in this module a failed read dies, and this check is meant to refuse on its own failure.

   Fix: pass `--path-format=absolute`, call `read_bytes` without the `-e` test, treat its `absent` reason as "not a merge", and die on any other reason.

   Convention: `docs/conventions/perl.md` (its directory-listing rule that a failed read is never the empty answer; the same principle applies here).

   Grade: Correct, minor

## Considered and not raised

- **`paths_differing_from_head` now takes any commit**, so its name is slightly narrow. Its comment says so, and a rename would touch three other call sites for little gain.
- **`_squash_refusal` repeats the "directory exists in a parent" test** that `_squash_mark` makes. It is needed to decide scope before the would-be commit is built, and it covers merge parents, which `_squash_mark` does not.
- **`j-`'s own commit "is not judged"**, as the new documentation says. This is accurate: the subject the retrospective prescribes is not the exact checkpoint form.

```cwf-review
state: findings
findings: 4
summary: Reuse is good, but three docs still say only the retrospective may change its Status line after review; the hook-only helper will get an agent permission grant; it hand-rolls output escaping; and an unreadable MERGE_HEAD is silently read as no merge.
```