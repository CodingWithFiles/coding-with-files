<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 331
     Window start: af1c10e5e1e86c80c041f273ceab8717afdba1fd   Run key: af1c10e5e1e8-1797852309
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the same fix as security-1, covering every ref name.
- robustness-2: applied — minor; a symbolic HEAD is read from ORIGIN and set in the clone, as a detached one is.

Robustness review of the Task 331 implementation-exec changeset, round 2 (`cwf-history-scrub`, its manifest hash, `t/history-scrub.t`). I read the changeset, the surrounding helper code, `cwf-privgrep`, `CWF::Privacy::scan`, `pinned_git` and the prior robustness report (its marker names this lens). This is code reading only; I ran nothing.

The three prior findings are fixed. I found two new issues, both in the new HEAD handling. One lets a listed term through while `verify` reports success; the other fails closed.

**What holds up**
- **Detached HEAD.** Whether HEAD is detached is now read from ORIGIN, and the clone's HEAD is detached again with `update-ref --no-deref`. An id missing from the clone (ORIGIN moved during the run) stops at `cat-file`. TC-2 and TC-11 cover the branch-tip case.
- **SHA-1 check.** It now runs before any HEAD read or prune.
- **Findings with no line.** Line 0 and an out-of-range line both give `unknown`.
- **`lines_of`.** Unlike `split /\n/`, it keeps trailing blank lines, so a report or map with extra blank lines at the end now fails as malformed. An empty file still gives no lines.
- **`is_text`.** Every caller uses it in scalar context, so a failed `eval` reads as false.
- **`candidates($_)` in the reachable-old check.** It returns a count in scalar context, over the sorted list `verify` has just built. The behaviour matches the hash it replaces.
- **Moving a symbolic HEAD.** It runs after the ref transaction and before the prune and `reset`. The new name comes from the same memoised transform the refs use, so the two agree. A failure stops with a fixed message.
- **Tests.** The skip count of 3 matches `verify_fails`. TC-5 now states the real outcome (`git fsck` refuses the name) rather than only checking that the run did not stop.

## Findings

1. **`check_head` passes a HEAD branch name that holds a term inside a longer token.**
   - **Where:** `check_head`, the `CWF::Privacy::scan($dest, $state, 'redact', input => $name)` call and the `$r->{output} eq $name` test.
   - **What happens:** `redact` replaces whole-token matches only and leaves an in-token match in place "to be reported" (`cwf-privgrep`, `sub redact`). For `refs/heads/x<TERM>x`, the output equals the input, so `check_head` returns no failure.
   - **Nothing else catches it:**
     - `transform_ref` also uses `redact`, so the rewrite keeps the name.
     - `scan_history` never scans a ref's name for terms, so neither the pre-scan nor `verify`'s history scan sees it.
     - The run therefore prints `verified:` with the term still in DEST's HEAD.
   - **Why it matters:** everywhere else an in-token term is a finding for the owner. It stops the pre-scan for blobs and messages, and `check_identities` reports it. The comment above `check_head` ("holds no term") promises more than the check does. The new tests use only `$TERM-main`, `$TERM-none` and `$TERM-back`, all whole-token.
   - **Scope:** ordinary ref names have the same gap, and that is older than this diff. Fixing HEAD alone would leave a born branch's own ref unchecked. I found no record of this as an accepted limit.
   - **Direction:** have `verify` scan names with a mode that reports in-token matches, as `check_identities` does (`message` over a private file), covering HEAD's target and every `for-each-ref` name in one scan. Name each failure by object id or "HEAD", never by the ref. Add an `x${TERM}x` case. If the ref half is judged out of scope, record it in the backlog and correct the comment.

   Grade: Correct, important

2. **A symbolic HEAD's name still comes from the clone, not ORIGIN.**
   - **Where:** `detached_head`. The first `pinned_git($origin, 'symbolic-ref', '-q', 'HEAD')` discards its output, then `git_read('symbolic-ref', 'HEAD')` reads the clone's HEAD.
   - **What happens:** the detached half of the prior finding was fixed; the symbolic half still trusts what the clone chose. Two rare cases differ. Both are from my knowledge of git, not tested here:
     - ORIGIN's HEAD is symbolic but outside `refs/heads/`. The clone detaches HEAD, so `git_read` stops with the opaque "git symbolic-ref failed". Before this diff such a run was treated as detached and went on.
     - ORIGIN's HEAD is unborn and git is an older version that does not carry an unborn HEAD across when other branches exist. The clone's HEAD then names the local default branch. If that branch exists and is unlisted, `--refs-from` stops with "HEAD names a branch --refs-from does not list", though FR2 says an unborn HEAD is not a stop.
   - **Direction:** keep the name already read from ORIGIN as `$R{head_ref}` and set the clone's HEAD to it with `git_quiet(..., 'symbolic-ref', 'HEAD', $name)`. That mirrors the detached branch and drops the dependence on the clone's choice, for about the same amount of code.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
security: 1
summary: verify's new check on the branch name HEAD holds uses redaction, which skips a private term inside a longer word, so such a name stays and the run still reports verified; a symbolic HEAD's name is also read from the clone, not the origin
```