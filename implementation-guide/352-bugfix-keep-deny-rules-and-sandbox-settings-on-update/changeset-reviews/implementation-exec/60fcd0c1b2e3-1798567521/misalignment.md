<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 352
     Window start: 60fcd0c1b2e39466fc388b628cda1d63b05cacaa   Run key: 60fcd0c1b2e3-1798567521
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the same fix as improvements-3

## What I checked

I judged the changeset against the alignment set. I read the changed regions of the merge script in the working tree and searched for existing code it could have reused.

**Degraded set**: the header shows `dropped: 0` and `defects: 1`. The `central-template-pool` entry has a truncated `applies-when`. The visible part concerns templates, the files a task type receives, and phase sets. This change alters none of those mechanisms, so I treated the entry as not applicable. `wf-phase` was filtered out.

**Entries whose condition is met**

- `docs/conventions/perl.md`: followed.
  - The new code does no raw I/O and spawns no shell. JSON decoding goes through `CWF::IO::decode_json_text`, which also replaces the hand-written decode in `read_latin1_json`.
  - Git runs through `CWF::Common::pinned_git`, with `@GIT_LOCATION_VARS` removed by `delete local`. `CWF::Common::head_commit` uses the same form.
  - The commit id is checked with the shared `$REV_RE`, and booleans with the shared `is_json_bool`.
- `docs/conventions/git-path-output.md`: neither new git call returns a list of paths (`rev-list -1` gives a commit id, `cat-file blob` gives content), so `-z` is not owed.
- `.cwf/docs/conventions/hash-updates.md`: both edited files that have a manifest entry, the script and `sandboxing.md`, have their `sha256` refreshed in the same change. Recorded permissions are unchanged and owner-only. I have no tool to compute a digest, so I confirmed that the entries were refreshed, not that the values match. `cwf-manage validate` decides that.
- `docs/conventions/cross-doc-references.md`: the new references in `INSTALL.md` and `sandboxing.md` use the preferred markdown-link form. The anchor `#what-is-yours-and-what-is-cwfs` matches its heading.
- `.cwf/docs/conventions/standing-requirements.md`: the plans name the objectives they trade and by how much.
- `.cwf/docs/conventions/shell-hygiene.md`: the added command lines are short and single-purpose, with no heredoc or inline script.

**Reuse**

- `CWF::CommittedStore` and `CWF::Privacy::committed_blob` read only `HEAD` or the index. The design needs the commit that last changed the settings file, so neither fits.
- The existing helpers that read a blob at a given commit (`CWF::Seal::blob_at`, `CWF::Upstream::_blob`) belong to other modules and carry their own failure policy. Two direct `pinned_git` calls are consistent with how the rest of the tree does it.
- The tests reuse `isolate_git` and `git_must`. `create_git_repo` makes its own `repo` subdirectory, so it does not fit a fixture that `build_fixture` has already laid out.

**Leftovers of the old rule**: I found no remaining reference to `is_cwf_owned_deny` outside the task records. The one remaining "ownership-by-shape" comment in the script describes hook pruning, where it is still true. `/cwf-init` already stages `implementation-guide/` and `.claude/settings.json` together, which fits the new advice to commit both files. The new output lines follow the wording of the existing "removed stale CwF permission" lines, dry-run form included.

## Findings

1. **`add_missing` repeats the loop already in `merge_allow`**

   The new `add_missing` in `.cwf/scripts/command-helpers/cwf-claude-settings-merge` (line 1013) appends to a list the entries it does not already hold. `merge_allow` in the same script (line 364) does the same with its own `%seen` loop, and also returns how many it added. The change folds two other inline copies of this loop, for the sandbox denies and the trust-file denies, into `add_missing`, but leaves this one. The script therefore has two implementations of one operation, and they differ slightly: `add_missing` skips undefined and non-string entries when building its lookup, and `merge_allow` does not.

   `merge_allow` could call `add_missing` and return the change in the list's length. Nothing is lost: order and the count stay the same.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the settings merge script now has two copies of the "append entries not already in the list" loop, a new shared helper and the older allowlist merge, which could call the helper; conventions are otherwise followed
```
