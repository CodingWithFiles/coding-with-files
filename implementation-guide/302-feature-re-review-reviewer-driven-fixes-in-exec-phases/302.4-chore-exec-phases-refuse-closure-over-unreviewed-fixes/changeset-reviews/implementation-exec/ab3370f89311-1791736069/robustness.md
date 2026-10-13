<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.4
     Review anchor: ab3370f8931133f0eff99f6e5be36a597d5db875   Run key: ab3370f89311-1791736069
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — tests for the HEAD and nested-repository branches.
- robustness-2: applied — the number is [1-9][0-9]*, one spelling per finding.

Robustness review of the round-2 fixes (changeset `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.4/security-review-changeset-implementation-exec.out`).

**What I checked**

- **`known_to_git`** (TaskState.pm hunk at changeset lines 162–188). `capture_cmd` returns a decoded exit status, or -1/-2 when git did not run normally (Common.pm:385–391), so `if $code` catches both. The index probe dies on any failure. `rev-parse --verify -q HEAD` exits 1 only when HEAD is unborn. An otherwise broken repository already fails at `ls-files` (128), and HEAD pointing at a missing object gets past `rev-parse` but fails at `ls-tree`. Last round's fail-open (any `ls-tree` failure meaning "nothing committed") is fixed. The run directory always exists when this is called, because the round record was just read from it, so a `chdir` failure (127) also dies. The fix is correct.
- **Helper `known_to_git` call** (lines 269–274). `eval {…} // 1` fails closed and a real 0 is kept. This is right.
- **`--finding` check** (lines 234–237). `$lens` is checked against `is_changeset_reviewer` first and quoted with `\Q…\E`, so another lens's label is now refused. A test covers it.
- **`resolutions_run_rel` / `resolutions_read`** (lines 104–133). `%ROUND_LETTER` (TaskState.pm:1026) gives every letter one family, so the new `round_family($letter) eq $family` test cannot reject a valid call. Because of the `&&`, it never compares undef either. `$res_path` is defined in the helper because `--phase` (d or g) and `--run-key` are validated before it is built.
- **`backlog_uids`** (line 151). `one_line` is imported into TaskState (line 18) and strips control bytes. The parse failure reason is now kept.
- **`closure_refusal_explain`** (lines 191–206) behaves the same as before.
- **`finding_key` without normalisation**: the helper can no longer pass a label containing whitespace, and nothing else turns Author Response text into keys (no lib or script parses that block's wording). Dropping it is safe.
- **Docs**: the scope of `plan-review.md` (only d and g record flags) matches the helper and the gate, which both accept only d/g. `security-review.md` describes the detection limit accurately.

**Findings**

1. **The `known_to_git` fix has no regression test** (changeset lines 181–187; test hunk lines 430–442). Every existing test reaches `known_to_git` through the index-hit path, which returns at `return 1 if length $idx` before any changed line runs: `t/cwf-record-finding-resolution.t:124–129` and `t/closure-gate.t:1414–1420`. The fixture always commits (`t/cwf-record-finding-resolution.t:44–45`), so none of these cases are tested:
   - unborn HEAD returns 0;
   - a `rev-parse` or `ls-tree` failure dies;
   - a record committed to HEAD but removed from both disk and index returns 1 (e.g. `git rm --cached` + unlink after a commit).

   This is the branch that last round's robustness finding was about. Without a test, a refactor could quietly bring back the fail-open path.

2. **A zero-padded label is a second key for the same finding (minor)** (changeset line 237). `[0-9]+` accepts both `security-1` and `security-01`, and `finding_key` hashes them differently. An author who types one by mistake gets an extra flag next to the real one. That is the same class of slip as the cross-lens case this round closed. If either flag is `raised`, the helper cannot replace it, which forces an owner stop; an unmatched `applied` forces a fix round. `\A\Q$lens\E-[1-9][0-9]*\z` would make the label canonical.

No new fragile failure paths otherwise. The gates touched here still fail closed.

```cwf-review
state: findings
summary: the fix making the git-presence check die on any git failure and treat only an unborn HEAD as "never committed" has no test for those paths; and a zero-padded finding label such as security-01 still records a second flag beside security-1
```