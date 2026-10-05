<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 297
     Review anchor: ceca9002d645c67226bc404126dc3065a687daa1   Run key: ceca9002d645-1791187737
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Degradation:** the alignment set header shows `defects: 1`. The `central-template-pool` entry's applies-when text is truncated. Its visible condition covers templates, task-type sets and phase sets, and this change touches none of them, so the gap probably doesn't matter here. Still, the set is knowingly incomplete. `dropped: 0`. The `wf-phase` entry was filtered out.

**What I checked, entry by entry, where the applies-when condition holds:**

- `.cwf/docs/conventions/hash-updates.md`: the four hashed files edited (`glossary.md`, `tool-check-rules.md`, `AgentScope.pm`, `tool-check-seed`) each have their `script-hashes.json` entry refreshed in the same change. No permissions changed, and the lib `.pm` entry correctly has no `permissions` key. I did not recompute the digests; that is `cwf-manage validate`'s job at g-.
- `docs/conventions/perl.md`: the edited regex in `AgentScope.pm` keeps the existing `/a` and `\A…\z` idiom. The test file is outside `.cwf/`, so this entry does not apply to it.
- `docs/conventions/cross-doc-references.md`: the new `[Safety posture](#safety-posture)` follows the intra-file link form, and the `t/agent-scope-lint.t` mention uses the intra-repo backtick form. Both comply.
- `.cwf/docs/glossary.md`: the "bounded subagent" entry now matches the narrowed scope. The seed notice text changes "CWF reviewers" to the "CwF" prose form.
- **Reuse:** the new `@SHIPPED_AGENTS` takes its walk from `CWF::Validate::Security::verified_paths`, which resolves the implementation-plan misalignment finding. Its frontmatter and `tools:` regexes match the existing ones in `t/exec-changeset-reviewers.t` exactly. That makes two copies, below the rule of three, so leaving it inline is correct. No existing `subagent_type` extractor exists in `t/` or `.cwf/lib`. The comment explaining why a prefix is used instead of a `CWF::Common` reviewer lookup holds up. The lookup-not-pattern rule in `CWF::Common` exists because a captured name feeds a filesystem path. Here nothing is captured and no path is built, and a forged `cwf-` name only puts its caller *inside* the bound.
- `.cwf/docs/conventions/subagent-tool-selection.md` does not apply: no agent definition or tool grant is changed, only pinned by a test.

**Findings:**

1. **A stale reference to the renamed function is left in an open backlog entry** (`docs/conventions/design-alignment.md` §3, rename audit step 1). `BACKLOG.md:5977` still names `is_subagent_call` as one hypothesis for the observe-record drop. That entry is open, forward-looking work, so whoever picks it up will grep for a function that no longer exists. `CHANGELOG.md` hits are history and fine. The task already edits `BACKLOG.md`, so this is a one-word fix.
2. **One scope-describing comment was not narrowed with the rest** (`docs/conventions/design-alignment.md`, references follow the moved meaning). `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:613` still says a disarmed allowlist would "leave every subagent call unjudged". Under the new gate only `cwf-*` subagent calls are ever judged. The diff fixed every sibling comment and doc line of this kind (lines 57–60 and 680–707, the `tool-check-rules.md` lead sentence), so this one is an oversight of the same kind. It is minor and advisory.

```cwf-review
state: findings
summary: the function rename leaves an open backlog entry citing the old name is_subagent_call, and one AgentScope comment still says a disarmed allowlist leaves every subagent call unjudged although only cwf- subagents are now in scope
```