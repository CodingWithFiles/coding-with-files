<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.6
     Review anchor: ce45e8a33d6401d0a7193babe801ddbb3a6760c5   Run key: ce45e8a33d64-1791911054
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

No `{prior_round_lens_review}` input was supplied, so I reviewed the changeset as it stands. The diff is small: the batch constant moves in `CWF::Common`, two fixes land in `migrate-v2.1-to-v2.2`, two hashes are refreshed, there's one new test and one round of dispositions.

I checked the batching helpers (`CWF::Common::paths_differing_from_head` and `argv_batches` in security-review-changeset). I also checked the status-record parsers (`status_records` and `status_record_fields` in Common.pm and their callers) and how the migration checks for a regular file. The named `$HIDDEN_CHANGE` string and the new test add nothing avoidable.

Findings:

1. **The rename source is re-parsed outside the helper that owns the record format** (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2:466-468`). `CWF::Common::status_records` (Common.pm:483-497) defines the rename/copy record shape. `status_record_fields` (Common.pm:505-508) already matches the optional `\0source` field and deliberately throws it away. The migration now parses the same record a second time with its own regex, `/\0([^\0\n]+)\z/`. That means two parsers of one format, in two files. The reuse is to have `status_record_fields` capture and return the source as a third element. Its only other caller (`PhaseSetHistory.pm:513`) and the migration both use list assignment, so a third element breaks neither. Common.pm is already in this changeset, so no new hashed file is touched. (R2, R3)

2. **The reason given for declining one shared batch size now argues against itself** (Common.pm:509-512 against security-review-changeset:1155-1164). The new comment says macOS's 1 MiB ARG_MAX is "the smallest we run on" and sets 200. `argv_batches` still uses 256 and still cites Linux's ARG_MAX. By the codebase's own new reasoning, 256 × 4 KiB already uses the whole 1 MiB before the environment is counted. So the stated reason does not explain why the two sizes differ: it is a reason for `argv_batches` to change too. The disposition text ("differ for a stated reason") is inaccurate. Either have security-review-changeset batch through one exported Common constant/helper, or record the decline as accepting the inconsistency. Real paths are much shorter than PATH_MAX, so the practical risk is low. This finding is advisory. (R1, R2)

3. Minor: the new regular-file test (`-f "$real_top/$path" && !-l "$real_top/$path"`, migrate:477) stats the path twice. `lstat($p) && -f _` expresses the same thing in one call. Alternatively, `$differs` already calls `CWF::Common::read_regular` on the same path and could return whether the file was regular. This is cosmetic.

```cwf-review
state: findings
summary: the migration re-parses rename sources with its own regex though the shared status-record helper already matches and discards that field; the reason given for keeping two batch sizes (macOS limit) argues the 256-path batcher is also too large
```