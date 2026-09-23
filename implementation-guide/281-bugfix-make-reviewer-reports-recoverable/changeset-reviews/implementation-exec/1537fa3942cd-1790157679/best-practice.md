<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 281
     Review anchor: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f   Run key: 1537fa3942cd-1790157679
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Best-practice review: Task 281, implementation-exec

**Sources checked.** I read the changeset in full. It is Perl library, helper, test and doc changes, with no Go or SQL.
- **Perl** (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`): subroutines, error-handling, io, variables, regular-expressions, testing-debugging, modern-perl-preamble and naming-conventions.
- **Claude Code** (`/home/matt/analysis/claude-code-best-practice/best-practice-analysis/`): hooks-requirements, hooks-design, hooks-implementation, security-design and coding-best-practices. The other files there cover CLAUDE.md, prompts, context and config, which this diff doesn't touch, so I didn't read them in full.
- **Go and Postgres**: both directories are readable, and I sampled one file from each. They don't apply to this diff.

Every listed source could be read.

**What matches the sources.**
- **I/O (io.md 129–131, 136):** prints to a handle use braces, `close` is checked on every write path, lines are read with `while`, and there is no `for (<$fh>)`. Octets go through `:raw` and the appended text through `:encoding(UTF-8)`.
- **Regexes:** `capture_record_digests` uses named captures under `/xaa`, and `\A…\z` anchors are used throughout (regular-expressions.md 149/150/162).
- **Error handling:** `_preserve_at_capture` uses `eval {…; 1} or do { my $e = $@ }`, and `$@` is copied into a lexical straight away (error-handling.md 184). Native `try` isn't available on macOS system Perl, so `eval` is the right choice here.
- **Tests:** they cover negative and pathological inputs, such as a FIFO read under an alarm, symlinks, oversize and non-ASCII octets (testing-debugging.md 232/233). `f-implementation-exec.md` defers the fail-first record to g, so I could not check that here.
- **Hooks:** the hook's changes don't destroy anything. A plant is moved aside rather than deleted, and the only `unlink` removes the hook's own write after it fails the length check (hooks-requirements.md anti-patterns). Hooks run outside the Bash sandbox (security-design.md), and the code handles this by anchoring at the git root and binding writes to inode identity.

**Findings**

1. **New `(value, reason)` subs drop the scalar-context branch their own module requires.** The comment at `.cwf/lib/CWF/Common.pm:841-846` and the POD at `:1546-1549` say every sub in the run-marker/ledger section returns the result alone in scalar context. They also name the hazard: without that branch, a scalar-context caller gets `$reason`, "which is true exactly when the call FAILED." The new subs don't follow this:
   - `read_regular` and `read_context_block` sit inside that section and always return the full list.
   - `append_record` returns `(1)` or `(0, $why)`. In scalar context a failure gives `$why`, a true string, so it reads as success.
   - `capture_record_admits` returns `(1|0, undef)` or `(undef, $why)`. In scalar context "admitted" gives undef (false) and "unknown" gives a true string, so the answer is inverted.
   - Their siblings `capture_record_path`, `capture_record_line` and `capture_record_digests` do follow the wantarray shape, so the capture-record section is inconsistent with itself.
   - `t/run-marker-contract.t` asserts neither context for any of the new subs.

   Every current caller assigns to a list, so nothing is broken today. These are exported, though, and one scalar-context call on a provenance decision would pick the wrong branch without any error. Source: `subroutines.md` 120 ("make a list-returning sub return the obvious scalar in scalar context"). R1.

2. **`read_context_block`'s second return slot holds two kinds of value.** On success it is a boolean ("ended"); on failure it is a reason string. Both callers name it `$ended` and then compare it as a string: `_over_cap_of` has `$ended eq 'oversize'` in `CWF/ReportPreserve.pm`, and `breach_window_of` has `$ended eq 'not-regular'` and similar in `cwf-record-code-review-disposition`. The same changeset's `read_regular` comment makes a point of "each slot holds one kind of value whatever the outcome", which was the fix for last round's return-shape finding, and this new reader goes against it. Sources: `naming-conventions.md` 23–24 (a boolean is named for the test it answers) and `subroutines.md` 120. R2.

3. **The cap-record regex has unused positional captures.** In `_over_cap_of` (`CWF/ReportPreserve.pm`), the regex is `m{…production (\d+) cap (\d+) breach (?:(yes)|no)\z}a`. It captures two groups that are never read, then tests `$3` by position. The code was moved verbatim, but it is new text in a new module. A non-capturing group plus a named `(?<breach>yes)` would remove both issues. Sources: `regular-expressions.md` 160 and 162, and `variables.md` 57. Low.

4. **`return undef` in new code** (low; I'd leave it). The exported `CWF::ReportPreserve::preserved_state` and the private `SecurityReview::_copy_verdict` both use it. In `_copy_verdict`, undef is a meaningful third answer ("scratch decides"), not a failure, so an explicit token would read more clearly. Source: `subroutines.md` 124. The codebase has 108 existing `return undef` sites and I found no house rule against them, so consistency argues for leaving these.

```cwf-review
state: findings
summary: new shared readers and capture-record helpers return (value, reason) pairs without the scalar-context branch their own module mandates, so a scalar caller of append_record reads failure as success and capture_record_admits inverts; the context-block reader's second slot is a boolean on success but an error string on failure
```