## Best-practice review: Task 306, part B+C (tests and non-production files)

## Findings

1. A TC-DOCS `unlike` in `t/security-review-changeset.t` ~1384 can no longer fail: `\\b` matches a literal backslash-b, and `\n` became a literal newline (testing-debugging.md 232; regular-expressions.md 151).
2. `t/validate-compat-links.t` uses `our $wf` + `local` as working storage (variables.md 51–53).
3. The `t/round-limit.t` TC-9 comment says "old name `phase_config`" (documentation.md 96).
4. `t/taskcontextinference.t`: the renamed keys lost their `=>` spacing and alignment (code-layout.md 6, 15).

```cwf-review
state: findings
findings: 4
summary: a TC-DOCS unlike in security-review-changeset.t was rewritten to match a literal backslash-b and can no longer fail; plus a package-var/local test idiom, a wrong old-key comment, and broken => alignment
```
