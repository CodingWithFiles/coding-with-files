<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 331
     Window start: af1c10e5e1e86c80c041f273ceab8717afdba1fd   Run key: af1c10e5e1e8-1797852309
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; TC-4 and TC-11 use rewrites and verify_fails, which adds the checks they lacked.

I reviewed the changeset (3 files, 72 production lines since the last seal) against `./.cwf/scripts/command-helpers/cwf-history-scrub`, `./t/history-scrub.t`, `./.cwf/lib/CWF/Privacy.pm` and `./.cwf/scripts/command-helpers/cwf-privgrep`. I also read the previous round's report for this lens. Its marker names improvements.

**The three earlier findings are fixed in the code as it stands**
- `is_text` serves all three call sites.
- `candidates()` replaces the second hash of every reachable object.
- `verify_fails` replaces both `$fails` closures, and TC-7 uses `refs_of`.

**The new production code reuses what exists**
- `lines_of` serves three new reads and replaces the inline copy in `reseal`. I looked for a shared helper to call instead. `CWF::Backlog::_lines_of` is private and keeps the newlines. `cwf-privgrep`'s `lines_of` belongs to that script and strips `\r` too. Neither fits.
- The HEAD move goes through `transform_ref`, which memoises each name part, and `git_quiet`.
- `check_head` calls the existing `CWF::Privacy::scan` in its `redact` mode and handles `broken` as the other callers do.

**Looked at and not raised**
- **`detached_head` reads the branch name from the clone after reading ORIGIN's.** This is one extra git process per run. The clone's HEAD is the one being moved, so reading it there is reasonable.
- **`check_head` also scans a born branch name, which the history scan already covers through its ref listing.** This is one scanner call per verify. Skipping it would need an extra condition.
- **TC-5 writes out the run by hand.** It expects exit 1, so `rewrites` does not fit.
- **TC-1 checks for two terms.** `rewrites` checks only one, so its inline body has a reason.

## Findings

1. **The new `rewrites` test helper is not used where its body is still written out, and TC-11 skips some of its checks**
   The changeset adds `rewrites` at `./t/history-scrub.t` line 607 and moves TC-3, TC-6 and TC-8 onto it. Two other places, both added by this task, still do the same work by hand:
   - **TC-4** (lines 705-709 and 724-725) repeats the helper's whole body: snapshot, run, exit 0, `verified:`, no term, origin unchanged. One call, `rewrites('identities', $repo, $cfg, $dest, '--identities')`, replaces those seven lines. The later `$TERM` or `zzq-unnamed` check on DEST's identities stays.
   - **TC-11** (lines 888-889 and 898-899) runs the scrub and checks only exit 0. It omits the no-term and origin-unchanged checks that its own new case at line 904 gets from `rewrites`. Calling the helper in both places removes lines and adds the missing checks. The previous round's finding about TC-10 was the same kind of gap.

   The loop at lines 907-923 assigns to the `$rc` and `$err` declared at line 898, so it would need its own `my`. Nothing is lost by the change.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new shared test helper for a successful scrub run is not used in the identity-redaction test, which repeats its whole body, or in two detached-HEAD runs, which skip its no-private-term and origin-unchanged checks
```