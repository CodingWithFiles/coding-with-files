<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 325
     Window start: 405c802edfbc9aa85f45eea4e9909eb999d0f4a6   Run key: 405c802edfbc-1797428851
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; as best-practice-1 (Correct)
I reviewed the changeset to `.cwf/lib/CWF/Seal.pm`, `.cwf/security/script-hashes.json` and `t/retrospective-round.t` against the alignment set, and found one issue.

**Alignment set degradation.** The set's header shows `defects: 1`: the applies-when condition for `central-template-pool` was cut off (`.cwf/docs/abstractions/central-template-pool.md`). The visible part concerns workflow templates and phase sets, and this change touches neither. The cut-off tail could not be judged, so a clean result for that entry is not guaranteed.

**Entries whose conditions apply:**
- `.cwf/docs/conventions/hash-updates.md`: met. The `CWF::Seal` sha256 is updated in the same change, and no file permissions change.
- `docs/conventions/perl.md`: met. `use utf8;` is present, and the new `List::Util ()` import is core. It is used fully qualified, which matches the existing pattern in `CWF::TaskState`. Git calls go through the module's existing `_git` adapter, and `die "...\n"` matches the other error sites in the file.
- `docs/conventions/git-path-output.md`: met. `diff --raw -z` and `--name-only -z` are split on NUL.
- `.cwf/docs/glossary.md`: "bookkeeping" and "sign off" are used as the glossary's sign-off entry defines them (around line 1758).
- The other entries' conditions are not met.

**Reuse:**
- `List::Util::first` replaces a `grep` that built a whole list just to take its first element. That is the right core routine.
- The change from `[chain_specs(..., 'all')]` to `'all'` uses the name form that `changed_since` already accepts.
- The new phase-file regex in `bookkeeping_offenders` mirrors the module's own `[a-j]-*.md` glob pathspec. No shared exported phase-file regex exists (each of about ten sites has its own), so this does not duplicate an existing helper.

## Findings

1. **closure's j- check works out "bookkeeping" a second way, without the exact-name rule this change adds**

   `bookkeeping_offenders` (Seal.pm:297-308) now holds that the bookkeeping pathspecs over-match: a literal pathspec also matches files below a directory of the same name, such as `CHANGELOG.md/x.pm`. It filters with `%name` plus the phase-file regex to correct for that. The new check in `closure` (Seal.pm:419-424) builds `%book` from the raw `chain_specs(..., 'bookkeeping')` pathspecs and skips that filter. So the module now has two definitions of "bookkeeping", and the newer one keeps the gap the other was just fixed to close.

   Effect: uncommitted `CHANGELOG.md/x.pm` at j- counts as bookkeeping. It is sent to the privacy round rather than "revert it". The seal later fails through `bookkeeping_offenders`, so nothing is signed off wrongly, but the first route is the wrong one.

   The same line also has two smaller costs:
   - It wraps the specs in an arrayref when `changed_since` takes the chain name. That is the opposite of the simplification line 408 makes in the same change.
   - It runs a second `changed_since`, three git calls including an untracked `ls-files` whose result is thrown away, only to classify paths already in `@$changed`.

   Fix: move the exact-name test into one small predicate (path is CHANGELOG.md, BACKLOG.md, the config, or matches `$rel/[a-j]-[^/]*\.md`). Use it in `bookkeeping_offenders`, and filter `@$changed` with it in `closure` instead of calling git again.

Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: closure's new j- revert check classifies bookkeeping by raw pathspecs, missing the exact-name rule the same change adds in bookkeeping_offenders, and spends an extra git diff and ls-files to do it
```