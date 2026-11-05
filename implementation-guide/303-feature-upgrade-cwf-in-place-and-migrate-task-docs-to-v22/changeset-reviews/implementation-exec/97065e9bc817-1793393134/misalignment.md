<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303
     Window start: 97065e9bc81796523b1619b7039e3c063fa8c945   Run key: 97065e9bc817-1793393134
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review: Task 303, implementation-exec (round 2)

**Prior round.** I read `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/changeset-reviews/implementation-exec/60195163f581-1793392597/misalignment.md`. Its marker names my lens. It raised one finding: `record_state` reads the committed record by hand instead of through `CWF::CommittedStore::load`. The owner chose to send this to the backlog, and the new BACKLOG entry describes it accurately (read order, missing regular-file check, local "uncommitted" test). It is settled as a decision, so I do not raise it again.

**Degradation.** The alignment set reports `defects: 1`: the `applies-when` for `central-template-pool` is truncated. The visible part does not apply here, but I cannot rule out the truncated remainder.

**Entries checked where their condition is met:**
- `.cwf/docs/conventions/hash-updates.md`: the script's sha256 is refreshed in the same change and its permissions are unchanged. I checked that the entry was refreshed, not the digest value; `cwf-manage validate` checks the value.
- `docs/conventions/perl.md`: still `split /^/`, and no new process spawns. The `found:` regex now trims white space the same way the `reason:` regex beside it does, so the two parsers are consistent.
- `docs/conventions/cross-doc-references.md`: INSTALL's new `[closure waiver](.cwf/docs/glossary.md#closure-waiver-migration)` uses the preferred link form, and the anchor resolves to glossary line 779. The script header's "see DESCRIPTION" points at a POD section that exists.
- Test: `die "cp config: exit status $?"` follows the suite's existing `die "cp config: $?"` idiom (`t/template-copier-*.t`).
- BACKLOG: the new task entry has the standard UID / Task-Type / Priority shape.

**Findings**

1. **The waiver rule now has two declared homes, and the canonical one lacks this round's new condition.** This round turned the restated rule into pointers, but they point in different directions:
   - The script header points to POD DESCRIPTION.
   - INSTALL.md (step 2) points to the glossary.
   - POD DESCRIPTION (script lines 617–627) still restates the glossary entry in full.

   The new point, that `--write`'s permission prompt is the owner's one check and that auto mode's classifier can approve that prompt, appears only in the POD and INSTALL step 3. The glossary entry (`.cwf/docs/glossary.md:779–790`) is the alignment set's source of truth for terms and the target of INSTALL's link. It still says only "nothing checks who wrote it" and does not name the prompt or auto mode. A reader who follows INSTALL's link does not get the condition. Suggested fix: put the prompt/auto-mode point in the glossary entry and have the POD point to it, so the header, POD and INSTALL all resolve to one home.

2. **INSTALL.md formatting.** INSTALL.md:255 ("reason is present, run it yourself … It refuses a tree with an open item or with") breaks the surrounding paragraph's hard wrap of about 90 columns. Minor.

3. **INSTALL.md notation.** The `` `! <command>` `` notation in INSTALL.md:255 appears nowhere else in shipped docs or INSTALL. It is Claude Code's prompt prefix for running a shell command, and the text does not explain it to an installer who may not know it. Minor. Writing it out (for example "run it yourself in the prompt with `!`") would match INSTALL's plain register.

No other divergences found. These are advisory.

```cwf-review
state: findings
summary: the closure-waiver rule now points two ways (the script header to its own POD, INSTALL.md to the glossary), and the glossary entry INSTALL.md links to omits the new auto-mode/permission-prompt caveat that only the POD and INSTALL.md state; INSTALL.md also has an unwrapped line and an unexplained bang-prefix notation
```