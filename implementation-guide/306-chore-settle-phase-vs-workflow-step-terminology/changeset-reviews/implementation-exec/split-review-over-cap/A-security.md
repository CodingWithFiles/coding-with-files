## Security review: Task 306, part A (production code)

No actionable finding. Traced every filename component:
- changeset helper: template-derived stems, each regex-checked; fails closed.
- resolvers: the group, never raw input; glob pieces quotemeta'd.
- classify: mapped to tokens before the existing charset check.
- control: the new allowlist closes a path-traversal read that existed before.
- compat links: lstat before readlink, escaped, exact match.

Patterns noted, not actionable: `resolve_renamed_flag` exits 1 from library code (documented, CLI callers only); `(?<![\w-])glob`; template-derived allowlist backed by the stem regex.

```cwf-review
state: no findings
summary: phase-flag renames keep every filename component on a template-derived, regex-constrained allowlist or a fixed group set; control's step argument is newly allowlisted against traversal
```
