<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 316
     Window start: 7db5608eb0884e0f09ee86107b0689dab3ecc1ed   Run key: 7db5608eb088-1796081191
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- best-practice-1: applied — the test is renamed "a rewrite that does not settle dies" (Correct)

## Assessment

I read the changeset and the source list. All nine source directories could be listed. The changeset is Perl only: a library error-path change in `ReportPreserve.pm`, its test, a hash update, and the wf phase file text. So the sources that apply are under `~/analysis/perl-best-practices/best-practice-analysis/`, mainly `error-handling.md` and `testing-debugging.md`. The golang, postgres and agentic-saas (Go/Postgres) sources do not apply to this code.

What I checked:

- **`die` instead of `croak` when the rewrite does not settle** (`.cwf/lib/CWF/ReportPreserve.pm:169-170`). This follows `error-handling.md` §176, which says to use plain `die` "when the error is your module's own internal invariant, not the caller's misuse". The new comment cites exactly that. The trailing `\n` drops Perl's location suffix, which is why the hand-rolled location-strip regex in `preserve_lens` could go. The `croak` for an empty location list (line 143) is still correct, because that one is caller misuse.
- **Removing the catch in `preserve_lens`** (lines 489-490). This follows §171/§175: the failure now propagates instead of being turned into a misleading refusal tuple. The comment's claim that the hook reports it as internal-error holds. `.cwf/lib/CWF/ReviewCapture.pm:509-513` catches with `eval {…; 1} or do { my $e = $@; … 'internal-error' }`. That is the safe raw-`eval` form, and it copies `$@` into a lexical as §184 asks.
- **The test** (`t/report-preserve.t:386-391`). It checks the error path as `testing-debugging.md` §232 asks: it uses the `ok(!eval {…; 1})` idiom, which avoids the falsy-`$@` trap, matches the cause, and confirms nothing was written.
- **`g-testing-exec.md`**. Its non-functional notes describe the two failure kinds correctly: an empty location list croaks, and a rewrite that does not settle dies.

## Findings

1. **A test name still says "croaks" after the change to `die`.** At `t/report-preserve.t:382`, the assertion just above the changed hunk is still called `'a rewrite that does not settle croaks'`. This changeset turns the croak/die choice into a documented distinction (§176; the comment at `ReportPreserve.pm:169`). The test, which `testing-debugging.md` §229 treats as the executable specification, now names the wrong one. The fix is to rename it to "dies". Source: `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md` (§176), `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (§229).
Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the switch to plain die for an unsettled path rewrite follows the Perl rule for a module's own invariant, but the test asserting it is still named as a croak
```