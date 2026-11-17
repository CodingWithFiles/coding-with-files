<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 309
     Window start: 11bf7b943e5309f57b7b3f1b1e1f4c23a384af7e   Run key: 11bf7b943e53-1794859181
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: dropped — minor and advisory, at the round limit. The three statements serve three readers: the module header for someone reading the code, security-review.md for reviewers, INSTALL.md for an adopter who may never open the skill docs. Each is two lines, and the round showed they can be corrected together. Cutting two of them back to a pointer would make INSTALL.md's account of what the review trusts depend on a doc an adopter is unlikely to read.

## What I checked

This fix round makes four changes:
- It rewrites the wording of the orphan-commit residual in `.cwf/docs/skills/security-review.md`, `INSTALL.md` and both comments in `.cwf/lib/CWF/Upstream.pm` (the module header and the `classify` inline comment).
- It rewrites the `release-in-history` remedy text.
- `classify` now sets `$partial = 1` when the config probe fails.
- It removes a blank line, and refreshes the hashes and the wf record.

**Code change.** `classify` (Upstream.pm:160–163) reuses the `$partial` argument that `_gate` already takes, so a failed config probe takes the existing no-fetch path. It adds no new helper, cause or branch. The diff is minimal and I have nothing to raise on it.

**Remedy text.** The `release-in-history` change replaces one remedy with another in the single place that documents causes. It adds no copy.

**Residual wording.** A Grep for `orphan commit|commit-tree|checkout --orphan` outside `implementation-guide/` finds the explanation of how a local orphan gets made in three files:
- `.cwf/lib/CWF/Upstream.pm:13-15`
- `.cwf/docs/skills/security-review.md:300-302`
- `INSTALL.md:101-102`

A fourth comment at `Upstream.pm:184-187` restates it in shorter form. This round had to edit all four to fix one factual error, which is the cost of keeping the copies.

## Findings

1. **The explanation of how an orphan commit gets made is kept in three files, so one correction needed four edits.** The doc that owns the mechanism is `.cwf/docs/skills/security-review.md` § "The changeset context block". `INSTALL.md` already links to that section two lines below its own copy (line 105–106 area), and the module header could name the doc instead of restating the method. Each place could then just state the residual ("a locally made orphan commit named by the record is trusted"). The how-to-forge detail (`git checkout --orphan`, `git commit-tree`) would live in one place. The `classify` comment at 184–187 can stay: it explains why the `merge-base` check exists, which is a local reason. Its last sentence just points back to the header. R2/R3; advisory.

```cwf-review
state: findings
findings: 1
summary: the fix reuses the existing partial-clone gate argument; the only extra copying is that how a local orphan release commit gets made is spelled out in the upstream module header, the security-review doc and INSTALL.md, so one wording fix needed four edits
```