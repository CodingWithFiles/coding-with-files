<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 351
     Window start: af29d5a3ee7b4ac51a166591be39f6e710b7c489   Run key: af29d5a3ee7b-1798561801
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; as improvements-2, and the claim about the guide will be narrowed to this key
- misalignment-2: applied — minor; as improvements-1
- misalignment-3: applied — minor; as security-1
- misalignment-4: applied — minor; the heading is "Method 1: Git read-tree", "Update"

## What I checked

The changeset is empty: 0 files in scope, 60 withheld by the anchor. As asked, I read `./implementation-guide/351-discovery-check-fresh-installs-and-updates-before-release/f-implementation-exec.md` and the five entries in `./BACKLOG.md` (lines 11305-11372) as they stand. No prior-round report was supplied for this lens.

**Alignment set is degraded.** Its header shows `defects: 1` (`central-template-pool`, `applies-when-truncated`) and `dropped: 0`. The truncated condition concerns templates and phase sets, which these files do not change. Eight entries were filtered out. The conditions I judged met:
- `.cwf/docs/conventions/standing-requirements.md`
- `.cwf/docs/conventions/shell-hygiene.md`
- `docs/conventions/cross-doc-references.md` (`BACKLOG.md` is exempt from its form rules)
- `.cwf/docs/glossary.md`

**What matches the project:**
- The entries use the `backlog-manager` metadata fields. Both `Medium` ratings fit the glossary's "security impact" definition (a protection the owner relies on can be passed without anyone noticing).
- "CwF's release check refuses to publish while either is open" matches the glossary's "release check".
- A search of backlog titles and key terms found no existing entry for any of the five. The nearest are "Old script installs fail validate on permissions with no documented fix" and two agent-scope entries (the drift report, and the installer's NOTE/WARNING difference). They cover different faults.
- The entry for the manual-install fault reuses the existing `tool-check-seed seed-agent-scope` instead of proposing something new.
- The `/cwf-init` step 8 entry matches the skill's text: one `git add` that names `.cwf/tool-check/`, and decline is the default.

The findings below are all in the entries' remedies or pointers. They matter because the bugfix tasks will start from that text. None changes the task's answer.

## Findings

1. **The upgrade entry offers `cwf-version-seed` for a case that helper refuses by design**

   `BACKLOG.md:11330` says "the update could write the value itself: `cwf-version-seed` exists". The helper writes only with `--fresh`, which its usage text reserves for "a config /cwf-init created in this run". On an existing config without the block it prints "not seeding" and leaves the choice to the user. `.cwf/docs/workflow/versioning-standard.md:86` and `/cwf-init` step 2 state the same rule. A fixer who follows the entry would have the update override that rule without knowing it exists.

   The same bullet says the guide "does not mention it". `INSTALL.md` step 6 does say "Act on each config, phase-set and backlog line it reports". What is missing is this specific key.

   Suggested: say that the helper leaves existing configs alone on purpose, so having the update write the value is a decision to make, and narrow the claim about the guide.

   Grade: Correct, minor

2. **The deny-rules entry says the `sandbox` knobs account for every rule CwF wrote, which holds only for the current list**

   `BACKLOG.md:11319` says the entries CwF wrote "can be told from the `sandbox` knobs in `cwf-project.json`, which list every path it generates a rule for". The knobs hold the present list only. The comment above `reconcile_sandbox` in `.cwf/scripts/command-helpers/cwf-claude-settings-merge` (lines 896-902) gives this as the reason for clearing the whole region: "so a changed-then-disabled list leaves no orphans". If a path is taken out of `credential-deny-list`, its old `Read(...)` rules would look like the user's own and stay for good. That breaks the "removes everything the sandbox wrote" promise in `.cwf/docs/sandboxing.md`.

   The entry also gives no way to tell a user's `sandbox` block from CwF's.

   Suggested: name the shortened-list case as something the fix must handle, and drop "every".

   Grade: Correct, minor

3. **The manual-install entry says seeding from `/cwf-init` also covers someone who clones the project, but `/cwf-init` is run once per project**

   `BACKLOG.md:11372` prefers the `/cwf-init` route partly because it "also covers a colleague who clones a project that already has CwF". The skill's stated scope is to "Initialise the CWF system for a project", and `.cwf/docs/tool-check-rules.md:236` describes it as "first setup". A colleague who clones an initialised project has no reason to run it. The agent-scope file is per user, as the entry itself says. If the fix is chosen for this reason, clones stay without the limit and the entry gets closed as covering them.

   Suggested: say that neither option covers a clone unless the colleague is told to run the seeder.

   Grade: Correct, minor

4. **The first-day entry cites an `INSTALL.md` heading that does not exist**

   `BACKLOG.md:11357` cites § "Manual Installation" for git read-tree. No such text is in `INSTALL.md`. The headings are "Manual Install" and "Method 1: Git read-tree", and the missing sentence belongs in Method 1's "Update" subsection. Method 2's "Update" already has it ("With no `.cwf/version`, start from …"), so the fix is to repeat that line.

   Suggested: cite "Method 1: Git read-tree", "Update".

   Grade: Useful, minor

```cwf-review
state: findings
findings: 4
summary: new backlog entries point fixers at remedies that clash with existing design: the version seeder deliberately leaves existing configs alone, sandbox knobs do not record removed paths, project init does not reach people who clone, and one install-guide heading cited does not exist
```