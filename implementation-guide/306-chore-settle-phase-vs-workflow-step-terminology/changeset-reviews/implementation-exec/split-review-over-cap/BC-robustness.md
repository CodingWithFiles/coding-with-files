## Robustness review: Task 306, part B+C

## Findings

1. The TC-DOCS stale-flag guard can never fail (`\\b` in `t/security-review-changeset.t` ~1384). Fix: `qr{security-review-changeset[^\n]*--phase(?!-stem)\b}`.
2. The `security-review-changeset --wf-step=<stem>` alias has no positive test (e- TC-5, NFR5). TC-7's four-form comparison checks only stderr and can pass on nothing. Add an old-vs-new positive run (rc, stdout, warning only on the old name); in TC-7 compare rc and stdout too, and assert the refusal class.
3. The TC-11 fixture does not check that it built the old layout (the `unlink` is unchecked). Assert that `workflow-steps` is a real directory before the forced install.

Note: the `t/round-limit.t` TC-9 comment slip.

```cwf-review
state: findings
findings: 3
summary: a stale-flag doc guard regex was mis-escaped and can never fail; the old --wf-step alias path of security-review-changeset has no positive test and one equivalence check can pass vacuously; the old-layout install fixture does not verify it built the old layout
```
