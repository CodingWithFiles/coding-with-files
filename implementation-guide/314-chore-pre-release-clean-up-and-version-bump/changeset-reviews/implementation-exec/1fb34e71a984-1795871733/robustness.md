<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 314
     Window start: 1fb34e71a984bbceb9c90aedc511eb5d4ae965a1   Run key: 1fb34e71a984-1795871733
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the sentence now names "the aliases listed above (not the compatibility links)" (Correct)

## Robustness review: implementation-exec, Task 314

**What I checked**

- **Help strings and messages.** The six short-form help and POD edits and the `cwf-manage` CONFIG message stay one-for-one replacements, so no line structure changes. The runtime alias warning in `.cwf/lib/CWF/Common.pm` (`resolve_renamed_flag`) does not mention a release, so the new "v2.1" wording cannot contradict what users see at runtime.
- **Tests.** No test under `t/` asserts any edited string. The `config-renamed` baseline is keyed on file and key, not on message text, so rewording the `cwf-manage` message cannot break a baseline match.
- **CHANGELOG retitles.** `backlog-manager` matches CHANGELOG entries on the `## Task $task: ` prefix (backlog-manager:1022), so the three retitled headings stay addressable and the TC-5 idempotency re-run is sound.
- **Remaining "next minor" hits.** Outside the excluded paths they are code comments, test comments, the `cwf-version-seed` feature itself and `docs/conventions/design-alignment.md`. That matches the exempt set the plan reviewers accepted.
- **Hash refresh.** It was done by a scratch script, not by hand, which the f- record lists as a deviation. It is bracketed by a validate run before and after, and a per-file `git log` check. Validate fails if any of the nine digests is wrong, so the deviation adds no unguarded path. I cannot run `sha256sum` (no Bash), so g-'s validate run remains the gate for that.
- **Empty new-file entries.** The empty `.bashrc`, `.mcp.json`, `.claude/hooks` and similar entries are sandbox `/dev/null` bind mounts that the changeset tool picked up. They are not part of the change, and I do not flag them.

**Advisory, not findings**

- **Hardcoded last release.** Six sites now say `v2.0.314` is the last 2.0 release before that tag exists, and tagging is done by a person. If any further 2.0 release is cut, all six become false. That is the owner-approved deliverable, so I am not proposing a change. If it happens, `git grep "v2\.0\.314"` finds every site.
- **Line wrapping (outside this lens).** The f- record says glossary.md and security-review.md were rewrapped to paragraph width. They were not: `.cwf/docs/skills/security-review.md:270` is about 108 characters in an 82-column paragraph, and the glossary edit leaves a short ragged line. This is cosmetic and does not affect behaviour.

## Findings

1. **The new BACKLOG sentence's "them" reads as the compatibility links it must not remove.**
   - **Where:** the diff hunk at `BACKLOG.md` @@ -11391 (now `/home/matt/repo/coding-with-files/BACKLOG.md:11394`).
   - **What is wrong:** the FR4a line "v2.1 is the release that removes them; `v2.0.314` is the last release that has them." comes straight after the paragraph saying the `workflow-steps` compatibility links "STAY … do not remove them or their validate check". The nearest thing "them" can refer to is those permanent links. A future agent working from this entry could read it as permission, or an instruction, to remove the links and their validate check in v2.1, which contradicts the guard right above it.
   - **Fix:** name the subject, e.g. "v2.1 is the release that removes the aliases listed above; `v2.0.314` is the last release that has them." Or move the sentence up next to "At the next minor release, remove the aliases:". This is a wording-only change to BACKLOG.md, which is not hash-recorded.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the new backlog sentence saying v2.1 removes "them" sits right after the do-not-remove note on the permanent compatibility links, so it can be read as removing those links; name the aliases instead
```