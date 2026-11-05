<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303.4
     Window start: a25217dd697acae5e380f4c992500752e94854ae   Run key: a25217dd697a-1793382566
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1 applied: the ls-tree call passes -z.

## Misalignment review: implementation-exec, task 303.4 (round 2)

There was no previous-round report for this lens, so I had nothing to compare against. The alignment set has `dropped: 0` and `defects: 1`. The defect is `central-template-pool`, whose `applies-when` was truncated. That doesn't matter here: the change touches no template, task type or phase set, so the entry wouldn't apply even if its condition were whole.

**What I checked**

- **`hash-updates.md`:** applies, because `migrate-v2.1-to-v2.2` is in the hash manifest. Its `script-hashes.json` sha256 is updated in the same changeset, and the recorded mode 0500 is unchanged. Conforms.
- **`perl.md`:** applies. The new git call goes through the existing `$git` closure (`pinned_git`), not a shell spawn. Record bytes are still read through `CWF::IO`. Conforms.
- **Reuse:**
  - The cause lines are now printed through the script's existing `display()`, the same way lines 203–205 print theirs.
  - The new `git-failed` state follows the synthesised `unreadable` state that `record_state` already returns.
  - The test reuses `fill_reason`, `put`, `read_file` and `run_m`.
  
  Nothing is reinvented.
- **`glossary.md`:** the new messages say "reason dropped" or "reason not counted". They don't coin a new term for a waiver.
- **`git-path-output.md`:** applies, because the change invokes `git` with a path. See finding 1.

**Findings**

1. **`git ls-tree` without `-z`.** In `record_state`, the new existence check (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, diff line 442) runs `git ls-tree --name-only HEAD -- <path>` without `-z`.
   - `docs/conventions/git-path-output.md` asks for `-z` on every git subcommand that emits paths. The script's own `head_paths` (line 230) runs the same subcommand with `-z`.
   - It has almost no functional effect. Only `length($listed)` is tested, and a quoted path is still non-empty.
   - `CWF::Validate::PerlConventions` does not check `ls-tree`, so nothing would catch it.
   - Fix: add `-z` to match line 230, or use `git cat-file -e HEAD:<path>`, which prints no path at all.

   This is advisory and low severity.

```cwf-review
state: findings
summary: the migration script's new committed-record existence check runs git ls-tree without -z, unlike its own head_paths helper and the git path-output convention; harmless for the emptiness test, but -z or cat-file -e would conform
```