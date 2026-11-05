<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303.1.2
     Window start: 1720ad1fa139b06c5791a9facd1fc6916dad23b5   Run key: 1720ad1fa139-1792084957
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: changeset, implementation-exec, Task 303.1.2 (fix round 2)

**The alignment set is degraded.** Its header shows `defects: 1`: the `applies-when` text for `central-template-pool` is truncated. This round touches no templates and no phase sets, so I don't think anything was missed through it. But for that entry the set is known to be incomplete.

**What I checked.** I read the changeset and the prior misalignment report (its marker names this lens). Then I grepped `t/` and `.cwf/` for the remaining read wrappers, callers of `each_line`/`bytes => 1`, `_parse_config_file`, existing dev/ino comparisons, and the `CWF::IO`/`CWFTest::Fixtures` imports.

**Last round's findings:**
- **Test read wrappers: fixed.** `Fixtures::must_read_bytes` and `must_read_text` are now the shared helpers that die on failure. Every wrapper of the form `my ($x, $why, undef, $detail) = CWF::IO::read_*` was converted; the grep finds that form only in `Fixtures.pm`. `f-implementation-exec.md` gives a reason for keeping the wrappers that return `undef` or `''`.
- **Two leftovers from the scripted rewrite: fixed.** `pretooluse-planning-write-guard.t` no longer runs two statements together on one line, and the indentation in `subtask-gate.t` is corrected.

**Production code follows existing patterns:**
- `each_line` lost its `bytes` mode and has no stale callers. Its short-read check matches the one in `read_bytes`.
- The ActiveHours check that the file was not replaced compares dev/ino inline, as `CWF::DirWalk` already does. There is no shared helper it should have used.
- The `config_file_present` change uses `lstat`, which matches `CWF::Versioning`.
- The presence pre-checks became a read followed by a branch on `absent`, using reasons `CWF::IO` already returns.
- `_parse_config_file` is gone and has no remaining callers.
- `compute_install_manifest_sha` relies on `compute_file_sha256` returning `''` when the file cannot be read.
- `.cwf/docs/conventions/hash-updates.md` applies: all seven changed shipped files have their `script-hashes.json` entries updated in the same change.
- `docs/conventions/perl.md` applies: no new backticks, and `use utf8;` is kept.

### Findings (all minor, tests only; R2/R3; `docs/conventions/perl.md`)

1. **More leftovers from this round's rewrite.**
   - **Dead variable:** this round deleted the `system('mkdir', '-p', $dir)` line but left the `(my $dir = $path) =~ s{/[^/]+$}{};` line above it. `$dir` is now unused in:
     - `/home/matt/repo/coding-with-files/t/install-bash-reinstall.t:86`
     - `/home/matt/repo/coding-with-files/t/install-bash-read-tree.t:69`
     - `/home/matt/repo/coding-with-files/t/cwf-manage-update-migrate.t:74`

     `cwf-manage-update-end-to-end.t` and `version-records-commit-sha.t` removed both lines, so the five files now disagree.
   - **Unused import:** these 11 files keep `use CWF::IO ();` although their only use of `CWF::IO` moved to Fixtures: `task-type-inference-rubric.t`, `pretooluse-sandbox-logging.t`, `installmanifest-integrity.t`, `cwf-version-bump.t`, `cwf-set-status.t`, `backlog-roundtrip-live.t`, `backlog-manager-argv-utf8.t`, `versioning.t`, `security-review-changeset-adapters.t`, `phase-set-consumers.t`, `backlog-manager.t`. `task-type-inference-rubric.t` has a comment that may justify its import; the others have none.
2. **One wrapper that dies was missed.** `/home/matt/repo/coding-with-files/t/v22-rounds.t:204` is a one-line `slurp` that dies with a bare "unreadable" and no reason. That is exactly the job of `must_read_text`. Its different `die` form is presumably why the conversion skipped it.
3. **Test import placement differs.** `/home/matt/repo/coding-with-files/t/status-terminality.t:89-90` puts `use lib "$FindBin::Bin/lib"` and `require CWFTest::Fixtures` inside the new subtest body. `use lib` takes effect at compile time wherever it is written, so this placement is misleading. The eight other files this changeset touches add the same two lines at the top of the file.

```cwf-review
state: findings
summary: last round's test-reader consolidation and the two rewrite leftovers are fixed; minor test leftovers remain: a $dir variable left unused in three test writers, CWF::IO imports no longer used in 11 test files, one dying read wrapper not moved to the shared helper, and one test importing Fixtures inside a subtest
```