<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303.1.3
     Window start: 3da0781233d766179d6e18f457b6faad9cd081f3   Run key: 3da0781233d7-1792166088
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: changeset, implementation-exec, Task 303.1.3 (round 2)

**Alignment set:** 17 entries, `dropped: 0`, `defects: 1` (`central-template-pool`, applies-when truncated). The only template this change touches is an install-time git hook (`.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`), not a workflow-file template, and no phase set is involved. The truncation therefore does not weaken this review.

**Entries that applied:**
- `docs/conventions/perl.md`
- `.cwf/docs/conventions/hash-updates.md`
- `docs/conventions/design-alignment.md`
- `docs/conventions/cross-doc-references.md`
- `.cwf/docs/conventions/standing-requirements.md`

The rest do not apply.

**Last round's findings, checked against the code as it stands:**
1. **Backlog entries:** resolved. `yJpazRdKYqX1apgGwuLgcA` and `PO-d-qRLSg9qd1hqV1MXFw` are retired into this task's CHANGELOG entry in the helper's `### Retired Backlog Items` format, each with a note naming 303.1.3. The `CWF::Common` POD entry carries an update. Both forms used there exist elsewhere in `BACKLOG.md`: an inline `**Update (Task N)**:` paragraph and a `### Update` subsection, which `CWF::Backlog` parses as a subsection.
2. **Second stripper:** resolved. `_hook_code` is gone, and `_check_hook_trap` now matches against the scanner's comment-blanked text (`$f->{m}{nc}`).
3. **Task-only design IDs in comments:** resolved. They are removed from `%IO_BYTES_EXEMPT` and row 10.
4. **Test override idiom:** resolved. Row 10 now looks up its table when it runs, the same way `%GIT_Z_CALL_EXEMPT` is reached, so the tests are back to `local`.

**Other checks:**
- **`init_script`:** the new rule matches the existing convention. 61 scripts under `.cwf/scripts` already call `init_script(`. The hook's `require CWF::IO` inside its existing `eval` follows the hook's own fail-and-report design.
- **Hashes:** all three hash-tracked files the change edits have refreshed entries in `script-hashes.json`. `cwf-init/SKILL.md`, `.githooks/` and `docs/conventions/perl.md` are not tracked.
- **Wording:** the SKILL.md text about the PERL5OPT warning matches the warning `cwf-claude-settings-merge` actually emits (around lines 691-695).
- **Roots:** the root list in `security-review.md` matches `@IO_ROOTS`.
- **`_closer`:** it now serves both `_island_end` and `_sub_at`, replacing two separate loops.

### Findings

1. **The `IO::File` arm splits its own arguments instead of using `_call_args`** (`.cwf/lib/CWF/Validate/PerlConventions.pm:1505-1507`; R3).
   - Every other arm of `_find_shell_spawns` gets its arguments from `_call_args`, which tracks bracket depth on the literal-blanked `scan` copy and treats `=>` as a separator.
   - The new arm instead runs `split /,(?![^(\[{]*[)\]}])/` on `$inner`, which it pulls from the comment-blanked call text with a second regex.
   - That text still has its string contents, so a comma inside a literal such as `IO::File->new("a, b")` splits the argument. The failure is safe (the call is flagged), but it is a false positive, and `=>` is not handled.
   - Calling `_call_args($m, <offset just after new/open>)` would remove the second splitter and make this arm read its arguments the way the `open` arm does.
   - The `IO::Pipe` arm (line 1524) has the same shape, but that code predates this round.

2. **Minor: the new `init_script` bullet in `perl.md` makes "Both rules" ambiguous** (`docs/conventions/perl.md:223-226`).
   - The bullet sits between the `io_boundary` bullet and "Both rules read the source with comments, POD and the contents of every literal…". "Both" meant `no_shell_spawn` and `io_boundary`, but there are now three rule bullets above it.
   - Moving the bullet below that paragraph, or naming the two rules there, restores the reference.

```cwf-review
state: findings
summary: the new IO::File shell-spawn check splits arguments with its own comma regex on unblanked text (false positives on commas in strings, no => handling) instead of the module's existing bracket-aware argument splitter; minor: a new perl.md bullet makes the following "Both rules" ambiguous
```