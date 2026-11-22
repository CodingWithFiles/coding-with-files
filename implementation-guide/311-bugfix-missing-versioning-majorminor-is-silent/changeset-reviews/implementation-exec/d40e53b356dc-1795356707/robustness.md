<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 311
     Window start: d40e53b356dc3a2c5572a8d406c4e4cb95af04d3   Run key: d40e53b356dc-1795356707
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — a present versioning block with no valid major_minor now prints that it must be set by hand (exit 0, no write); TC-5a covers main_branch-only, null and malformed blocks.
- robustness-2: applied — the write failure message carries write_json's error, which names the escaped path, never config bytes.

I read the whole changeset. I checked the code hunks against the real `CWF::IO` (`read_json`, `is_not_object`, `write_bytes`), `CWF::Common` (`find_git_root`, `printable`, `version_cmp`, `git_failed`), `CWF::ReviewCapture` (`warn_nonwrite`, `diag`) and the sibling `cwf-version-bump`.

**What holds up:**
- **`project_config_at`** covers every `read_json` outcome. `not-container` maps to `not-object` through `is_not_object`, and `$why` is always defined when `$data` is undef.
- **`project_config`'s warning** fires only on `!$cfg`. The absent and no-repo cases return `{}`, which is truthy, so they stay silent as intended. The warning fires once per process.
- **`base_path_checked` and `base_path_status`** handle an undef config. Capping before `printable` keeps the shown value ASCII-only.
- **The `$SIG{__WARN__}` handler in `_preserve_at_capture`** is scoped to the `eval`, and cannot recurse: `warn_nonwrite` writes with `print STDERR`, not `warn`. Anything that dies inside it still falls into the existing `internal-error` path.
- **`_validate_versioning_block`** and `read_config` share `major_minor_problem`, so validate and the version helpers cannot disagree. A null, non-object or absent `versioning` block each produce exactly one violation.
- **`derive_base_path`** keeps its old tokens, including absent meaning no token.
- **The seed's tag parsing is bounded.** Each version part is capped at 9 digits so `version_cmp` compares exact integers. A git failure falls back to `v0.1` and says so. A read-only config is refused before writing, and the atomic rename means a failed write leaves the file untouched.
- **The `/cwf-init` step** aborts on a seed failure. A re-run against the config that run already wrote gets the "Run cwf-version-seed --fresh" recovery line, which closes the earlier design-round robustness finding.

## Findings

1. **The seed says "kept existing" for a `versioning` block that is present but has no valid `major_minor`.** In `cwf-version-seed` (changeset lines 419–422), `exists $cfg->{versioning}` is the only test before printing `versioning: kept existing` and exiting 0. A config with `{"versioning":{"main_branch":"trunk"}}` is realistic, since `main_branch` lives under `versioning` (CWF-PROJECT-SPEC hunk, line 626). So are `"versioning": null`, `{}` and a malformed `major_minor`. For all of these `/cwf-init` relays a success line, while every version helper will still die. That is the silence this task exists to remove, moved to init. TC-5a (test lines 1207–1214) pins the `main_branch`-only case as "kept existing", so the test locks the behaviour in. `cwf-manage validate` does still report it, which limits the harm. Fix: still never write over an existing block, but when `major_minor_problem($cfg)` is true, print a line saying `versioning.major_minor` is missing or malformed and must be set by hand. Exit 0 is fine.

2. **A failed seed write drops its cause.** At changeset lines 456–457, `eval { write_json(...); 1 } or fail "...cannot write ...; nothing seeded\n"` throws away `$@`. The `-w` check beforehand only covers the file's own mode. The failures left are a read-only directory (the temp file or rename fails), a full disk, and the `preserve`-mode croaks. For those, the owner gets no reason. `write_bytes` messages carry only the escaped path and the error, never config bytes, and `cwf-version-bump` already passes `$@` through (`warn "$PROG: $@"`). Fix: append `$@` to the message.

Outside this lens: the seed's `fail` messages have no space after the colon (`"$PROG:not inside a git repository"`, lines 415–417, 454, 457), unlike every other `$PROG: ...` line in the codebase. This is cosmetic.

```cwf-review
state: findings
findings: 2
summary: the init seed prints "kept existing" for a versioning block with no valid major_minor (e.g. only main_branch set) so init reports success on a still-broken install, and a failed seed write drops the write error's cause
```