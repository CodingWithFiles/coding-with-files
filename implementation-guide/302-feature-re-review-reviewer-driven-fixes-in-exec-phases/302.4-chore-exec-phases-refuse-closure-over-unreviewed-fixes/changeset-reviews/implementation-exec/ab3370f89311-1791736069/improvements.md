<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.4
     Review anchor: ab3370f8931133f0eff99f6e5be36a597d5db875   Run key: ab3370f89311-1791736069
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — pinned_git.
- improvements-2: applied — ls-tree first, rev-parse only on its failure.
- improvements-3: applied — the redundant half of the guard is gone.

I checked the round-2 fixes against the three items in the round-2 improvements report. All three are applied:
- `finding_key` no longer normalises whitespace.
- `resolutions_run_rel` is now the one place that builds the record's path. `resolutions_path`, `resolutions_read` and the helper all use it, and the helper derives it once as `$res_path`.
- `one_line` is imported rather than called fully qualified.

I then grepped for existing git-presence and unborn-`HEAD` code to compare with the rewritten `known_to_git`. Two small reuse points remain, plus one trivial one:

1. **`known_to_git`'s local `$git` closure duplicates `CWF::Common::pinned_git` (R3).** The closure is in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm`, in `known_to_git`, at the diff's `my $git = sub { CWF::Common::capture_git({ chdir => $dir, stderr => 'discard' }, '--literal-pathspecs', @_) }`. `pinned_git` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm:539`) already does the same: `capture_git` with `chdir` and stderr discarded, plus `--literal-pathspecs`.
   - It also adds `--no-replace-objects` and disables grafts. That is the right setting for a check whose answer depends on what is committed at `HEAD`: as written, a `git replace` could change what `ls-tree HEAD` reports here.
   - `CWF::CommittedStore` and `CWF::PhaseSetHistory` already use `pinned_git` for exactly these reads.
   - Fix: drop the closure and call `CWF::Common::pinned_git($dir, ...)`. Its only argument is the directory to run in, so `$dir` works as it does now.

2. **The unborn-`HEAD` check could follow `CWF::CommittedStore::load` (R4).** `load` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/CommittedStore.pm:44-51`) runs `ls-tree HEAD` first. Only if that fails does it run `rev-parse --verify -q HEAD`, taking exit 1 as "unborn" and anything else as a failure.
   - `known_to_git` runs `rev-parse` before every `ls-tree`. That costs one extra git process each time the index check misses, which is the usual "no record yet" case on the closure path.
   - Doing it in `load`'s order keeps the same fail-closed behaviour with one fewer git call.

3. **Trivial: a redundant condition in the `resolutions_read` guard (R3).** The new check is `defined round_phase($family, $letter) && round_family($letter) eq $family`. A letter belongs to only one family in `%ROUND_LETTER` (`TaskState.pm:1026`), so if the first half is true the second always is. `resolutions_run_rel` then works out both values again.
   - Fix: a single `(round_family($letter) // '') eq $family` check says the same thing.

**Adjacent, outside this diff:** `TaskState.pm:1556` still has `grep { defined round_phase($_, $letter // '') } sort keys %ROUND_LETTER` written inline. The comment on `round_family` (`TaskState.pm:1044-1045`) calls it "the one reader of %ROUND_LETTER by letter", and that line is a fifth copy the round-1 consolidation missed. It is advisory only.

Nothing else in the diff adds code that already exists:
- The `closure_refusal_explain` change only restructures an `unless` into an `if`.
- The `--finding` lens-prefix check reuses `$lens`.
- The "detection, not prevention" limit is written once for users, in `security-review.md`, and once for maintainers, at `known_to_git`. `finding_resolution_refusal` points to it rather than repeating it.

```cwf-review
state: findings
summary: known_to_git builds its own git wrapper instead of using the existing pinned_git, so its HEAD read is not protected against git replace; it also runs the unborn-HEAD probe on every call where CommittedStore's ls-tree-first order saves a git process
```