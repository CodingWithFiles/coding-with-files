# As-run scratch scripts

These are copies of the one-off scratch scripts that built judge packets, collected
replies into `judged/`, and checked the judges. They are kept so the committed judged
data can be audited. They are an archive, not suite code:

- **Unmaintained and not runnable.** Scratch and repo paths are redacted to `<scratch>`
  and `<repo>`. Nothing in the suite calls them. They do not follow the suite's
  conventions (core readers, `capture_git`, checked `close`), and they are not to be
  reused as they stand.
- **Known limits, found at the `f-` review (round 2):**
  - `bash-audit.pl`, `attr-collect.pl` and `v4-compare.pl` check tool use with a
    deny-list. They look at `tool_use` parts only, and the Bash check strips quoted
    text and misses forms such as `perl -pi`, `sed -Ei` and `git -C … commit`.
    `scripts/audit-judge-tools` replaced them with an allow-list audit (see
    `report.md`, Grader limits).
  - `judge-collect.pl` says a later wave never rewrites earlier rows. That holds for
    `judged/dispositions.tsv` only. It rewrites `judged/escapes.tsv` from the current
    wave. Each triage wave covered every candidate (Pass 1, then the v3 re-triage that
    replaced every row on purpose), and the attributions were written after the last
    one, so no row was lost.
  - `v4-compare.pl` does not check a reply's cell count. A re-score with that check
    gives the same output as `judged/v4-test.txt`.
  - The usage lines of `attr-collect.pl`, `attr-packets.pl` and `judge-packets.pl` leave
    out their last argument: the `attr`/`attr7` prefix, `unattributable`, and
    `disp-only`/`esc-only`.
  - `judge-packets.pl` puts its repo argument into a backtick `git ls-files`, and the
    packet makers read that output by line, without `-z`. The owner workbooks put
    packet text in fixed three-backtick fences.
