## Security review: Task 306, part B+C

No finding. List-form spawns; refusals not echoed; the placeholder rename is consistent; hashes are updated and the phase docs are newly registered at 0400; the config merge fails closed; the guard reads the new key; the compat links are validated by exact target.

Outside the lens: the TC-DOCS `unlike` in `t/security-review-changeset.t` can no longer fail (`\\b`); the round-limit TC-9 comment; spacing in `t/taskcontextinference.t`.

```cwf-review
state: no findings
summary: phase rename keeps list-form spawns, unechoed refusals, fail-closed config merge and exact-target symlink validation; no security concerns
```
