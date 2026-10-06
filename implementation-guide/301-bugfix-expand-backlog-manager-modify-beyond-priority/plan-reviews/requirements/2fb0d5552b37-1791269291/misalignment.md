<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 301
     Plan revision: 2fb0d5552b37f6ff4769a6f5dbe73d6ff9b30697   Run key: 2fb0d5552b37-1791269291
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 run-key precedent miscited: applied — citation removed; FR11 justifies the suffix on fixed order + recorded inputs.
- 2 NFR2/NFR4 conflict: applied — NFR4 reworded to mirror add (inline or file; skill directs to file).
- 3 hash-updates citation on rename mismatch: applied — bullet dropped; "never repair" stays in FR8/FR13; citation kept only for hash-recorded files.
- minor glossary: applied — FR13a.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/b-requirements-plan.md` (requirements). I checked it against the alignment set and the current `backlog-manager`, `CWF::Backlog` and `CWF::Common` code. The plan mostly builds on what already exists:
- NFR3 names `entry_from_text` and the existing tree mutators as the parts to reuse. Both exist: `backlog-manager:421`, plus `set_metadata_field`, `add_entry` and `write_tree` in `CWF/Backlog.pm`.
- NFR3's "one CHANGELOG entry-creation path" correctly ties FR14 to the existing `bootstrap_changelog_entry` (`Backlog.pm:959`).
- NFR4 names the real `read_free_text_file`.
- The standing requirements match the convention file word for word.

Three findings.

1. **FR11 cites a rejected design as its precedent (wrong citation).** FR11 says later duplicate titles take an ordinal suffix (`-2`, `-3`, …), "following the run-key precedent (`.cwf/docs/glossary.md#run-key`)". That glossary entry (lines 518–523) says the opposite: an earlier design advanced an ordinal suffix on collision, and it was dropped because the name had nothing to tell the cases apart. Run keys avoid suffixes by building the name from an epoch. FR9 and AC6 inherit the bad citation.
   - Fix: remove the citation, and either cite a real ordinal-suffix precedent or justify the rule on its own terms. Document order plus idempotence is the distinguishing fact that run keys lacked, and the plan should say so.

2. **NFR2 and NFR4 conflict, and NFR4 does not match how `add` takes free text.**
   - NFR2 says the new options must match `add`'s.
   - NFR4 says free text "arrives only by file … never travels as argv".
   - In practice, `add` accepts free text both inline and by file: `--title=TITLE | --title-file`, `--status=TEXT | --status-file`, `--identified-in=TEXT | …` (`backlog-manager:209-213`, and `parse_args` at 117-142). `%FREE_TEXT_KEYS` says a value "may arrive as" a file. It does not require one.
   - Fix: decide which rule applies. Either the new `modify` options mirror `add`, inline or file (then reword NFR4), or free text becomes file-only (then say this is a deliberate departure from `add`, and whether `add` changes too).

3. **NFR4 applies the hash-updates "What NOT to build" rule to something that is not an integrity signal.**
   - That section (`.cwf/docs/conventions/hash-updates.md:73-75`) forbids tooling that silences tampering signals from `cwf-manage validate`.
   - FR8 says a UID that no longer matches the title after a rename "is correct, not drift". FR13 makes a rename report optional.
   - NFR4 says the mismatch "is a signal: it is reported, never smoothed". That makes the report mandatory, which contradicts FR13. Every rename would then produce a permanent validate notice.
   - Fix: drop the hash-updates citation from that bullet. The "never rewrite or repair a UID" rule already stands on FR8's own reasoning. Keep the citation only for the separate bullet on hash-recorded files, where it does apply.

Minor (terminology): the plan introduces "UID", a new identifier for backlog entries. It sits alongside `--id=SLUG` and the glossary's existing `slug`, `task-id` and `task-path` terms, and the glossary is the canonical terminology source. Add a requirement for a glossary entry that defines the UID and separates it from a backlog slug and from task identifiers.

Notes:
- The alignment set reports one defect: the `applies-when` for `central-template-pool` is truncated. It does not bear on this plan.
- Two `plan_source_history` keys (`BACKLOG-008/009`, `CHANGELOG-006/007`) are validation rule IDs, not paths. Nothing needed was missing.
- I did not read the supplied source-history files. No finding depended on history.
- The Grep tool was unavailable, so searches used Bash `grep`.

```cwf-review
state: findings
summary: duplicate-title suffix cites run keys as precedent though the glossary records that design as rejected; file-only free text contradicts matching add, which accepts inline text; UID-title mismatch after rename wrongly treated as a hash-style integrity signal
```