<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 284
     Review anchor: 334d66dbcbc331f463fcd8e81c7b77de19770027   Run key: 334d66dbcbc3-1790361172
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 (project_config re-implements read_json_file): applied — CWF::ArtefactHelpers::read_json_file, with the prefix stripped before die_err; existence via lstat/ENOENT.

**Degradation.** The alignment set header shows `defects: 1`: the `applies-when` for `central-template-pool` (`.cwf/docs/abstractions/central-template-pool.md`) was truncated. From the visible part (templates, per-type file sets, phase_set handling), this change doesn't touch it. But I judged that entry on a truncated condition, so this review cannot rule it out completely. `dropped: 0`.

**Conventions that apply, and what I found**

- **`.cwf/docs/conventions/hash-updates.md`**: followed. The entries for `CWF::Versioning` and `task-workflow.d/delete` in `script-hashes.json` were refreshed in the same change. Delete stays at the recorded 0500. `Versioning.pm` is a lib module and has no `permissions` key. The exec log says the old recorded hashes matched HEAD before the refresh.
- **`docs/conventions/perl.md`**: followed.
  - Every new git call goes through `capture_git` as a list, with no backticks. The one unchecked backtick in Check 7 was removed.
  - `Encode` and `JSON::PP` are core modules, and `use utf8;` is already in place.
  - `git_failed` is a per-file formatter with no fork, exec or `$?` handling. That is the "thin delegating adapter" the convention allows, and it matches how `cwf-manage` and `plan-mechanical-check` report failures locally.
  - Decoding with `Encode::decode('UTF-8', …)` matches `CWF::SecurityReview`, `CWF::ReviewCapture` and `cwf-check-tree-symlinks`.
- **`docs/conventions/git-path-output.md`**: followed. Check 9's `git log` keeps `-z`. The new calls (`rev-parse` for one path, `cat-file -t`, `rev-list`) print commit names or a single path, not path lists.
- **`docs/conventions/cross-doc-references.md`**: followed. New references in `f-implementation-exec.md` and `e-testing-plan.md` use backticked sibling file names and link-form anchors (`c-design-plan.md#pathspec-and-ref`), not the retired `§` form.
- **`.cwf/docs/conventions/worktree-process.md`**: doesn't apply here. `t/task-workflow-delete-merged.t` TC-15 runs raw `git worktree add` in a throwaway repo, which ten other `t/*.t` files already do. The convention governs agent use of worktrees on the real repo.
- **`.cwf/docs/glossary.md`**: the "archaeological main" citation is kept. The diff also introduces the words "trunk" and "task tree", which the glossary does not define. Other docs already use "trunk" (`.cwf/docs/skills/security-review.md`, `.cwf/docs/workflow/versioning-standard.md`), so I'm not raising this.
- **Reuse I checked**:
  - The trunk name now has one accessor, `CWF::Versioning::main_branch`, used by both `tag_at` and delete.
  - The config path comes from `CWF::Versioning::config_path`.
  - The clash between the two config keys that name the trunk is recorded in BACKLOG.
  - The checked copy of `CWF::Common::find_git_root`'s logic (parent of a `.git` common dir, else `--show-toplevel`) was raised and declined in round 3 (only one caller, Rule of Three). I'm not raising it again.

**Findings**

1. **`project_config` in `.cwf/scripts/command-helpers/task-workflow.d/delete` re-implements `CWF::ArtefactHelpers::read_json_file`** (`.cwf/lib/CWF/ArtefactHelpers.pm:34`).
   - That helper already opens the file `:raw`, reads it whole, decodes it with JSON::PP, and dies with the path and the parser's message on an open or parse failure. It has three callers.
   - The "file absent means no config" case already has a pattern: `cwf-claude-settings-merge:750-756` guards with `-f`, then calls `read_json_file`.
   - The comment in `project_config` explains why `read_config` (demands `versioning.major_minor`) and `load_config` (falls back to other candidates) were rejected. Neither reason applies to `read_json_file`, which refuses on failure.
   - What reuse would look like:
     - `return {} unless -f $path;`
     - wrap `read_json_file($path)` in an `eval` and send any failure to `die_err`;
     - keep the existing `ref $cfg eq 'HASH'` check.

     The helper prefixes its error with `[CWF] ERROR:`, so the caller should strip that before `die_err` to avoid a doubled prefix.
   - Doing this also brings the file-exists test in line with `read_config` and settings-merge (`-f`; delete currently uses `-e`).
   - Advisory, under R3 (Simple).

```cwf-review
state: findings
summary: delete's new project_config reads cwf-project.json with its own open/decode code instead of the existing CWF::ArtefactHelpers::read_json_file, which already refuses on an unreadable or bad file; otherwise the change reuses the project's helpers and conventions
```