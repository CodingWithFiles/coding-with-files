<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 331
     Window start: 499fd6d82f9f10ecc35c091e5472688497e59604   Run key: 499fd6d82f9f-1797851611
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the refs file, report and map are read through one lines_of sub, split as perl.md's line model says.

Misalignment review: Task 331, implementation-exec changeset

What I checked. The changeset adds `--refs-from` and `--identities` to `.cwf/scripts/command-helpers/cwf-history-scrub`, refreshes its hash and adds the matching subtests to `t/history-scrub.t`. The a–e plan files are in the window too, but I judged only the implementation against them.

Degradation. The alignment set's header shows `defects: 1`: `central-template-pool` has an `applies-when-truncated` defect, so part of that condition went unread. The part I could read is about templates and phase sets, and this diff touches neither (the `Phase Set` line in a- comes from a helper). The set is still knowingly incomplete for that one entry.

Entries whose condition the change meets:
- `.cwf/docs/conventions/hash-updates.md`: met. The helper's sha256 is refreshed in the same change, and the recorded mode stays `0500`, owner bits only.
- `docs/conventions/perl.md`: applies. I/O goes through `read_bytes` and `write_bytes`, git through `capture_git` or `pinned_git`, and there is no shell spawn and no non-core module. The one divergence is Finding 1.
- `docs/conventions/git-path-output.md`: borderline. In `check_identities`, `pinned_git($dest, 'ls-files', '--cached', '--', $ALLOW)` has no `-z`. It only tests whether one known path is present, by output length, and parses no list of paths, so `-z` changes nothing. Not a finding. Note that the validator cannot see calls made through `pinned_git` (its subcommand is not the first argument).
- `.cwf/docs/conventions/tmp-paths.md`: not met. The short-lived `identities` file lives inside DEST's `.git/cwf-history-scrub/`, beside the report and map, and is written with `write_bytes` at 0600. It is not a scratch path. It is also needed: `CWF::Privacy::scan` in `message` mode takes only `file =>`, while stdin input is wired only for `redact` and `files`.
- The other entries' conditions are not met (no shell lines, worktrees, subagent or skill changes, task numbering, or renamed artefacts). `standing-requirements.md` applies only to the plan files.

Reuse. The new code reuses what the tool already has:
- `fix_clear`, the same redaction `transform_text` calls.
- The memo pattern of `transform_name`, in `redact_part`.
- The `check-ref-format` call of `transform_ref`.
- `split_headers` in `verify_roots`, so identities are parsed exactly as the rewrite parses them.
- The existing `update-ref --stdin` transaction, the `reflog expire` and `gc` pair, and the `eval`/`$@` capture idiom.

`git_quiet` sits beside `git_ok` as a second thin adapter with its own policy (stderr dropped, a fixed message). `perl.md` allows such an adapter and it does not duplicate the idiom. The `reflog expire` and `gc` pair now appears twice (`select_refs` and `rewrite_clone`), which is under the Rule of Three. The UTF-8 check repeated in `transform_identity` was a recorded c- design trade-off. On the test side, `refs_of`, `rev`, `gone`, `raw_object`, `commit_by` and `stops` have no equivalent in `CWFTest::Fixtures` or the existing test file; they build on `git_output`, `git_must`, `commit_all` and `snapshot`.

## Findings

1. **Splitting newly read files with `split /\n/` while reporting line numbers goes against the `perl.md` line model.**
   - Sites: `read_refs_file` (`for my $line (split /\n/, $octets)`, reports "--refs-from line $n …") and `read_scrub_files` (`split /\n/, $report // ''` and `split /\n/, $map // ''`, report "the report/map is malformed at line $n").
   - Rule: `docs/conventions/perl.md` § "Line model" says to use `split /^/`, and that a split "owes the file's line model when … positions in it are reported (`line N`)". All three sites read file contents and report positions.
   - Why the validator passed it: the whole file is in `LINE_MODEL_EXEMPT` (`.cwf/lib/CWF/Validate/PerlConventions.pm`, around line 155), keyed on the file. Its stated reason is "git command output and git's own object format", and the refs file, report and map are neither. The new sites get through on an exemption whose reason does not cover them.
   - Precedent in the same file: `reseal()` (around line 780) already reads file contents as `map { s/\n\z//r } split /^/, $octets`.
   - Effect: line numbers come out the same for well-formed input, so this is mainly conformance. But `split /\n/` also cannot tell a last line missing its newline from a complete one, and the report and map are always written newline-terminated.
   - Fix: use the in-file `split /^/` idiom at these three sites, or widen the exemption's stated reason to name them.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: new reads of the refs file, report and map split on bare newlines while reporting line numbers, against the Perl line-model rule; a file-wide exemption for git output hides it
```