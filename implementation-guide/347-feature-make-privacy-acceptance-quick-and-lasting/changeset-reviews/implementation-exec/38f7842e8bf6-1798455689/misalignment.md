<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 347
     Window start: 38f7842e8bf6ba1ca37100b79ee554d3d311857e   Run key: 38f7842e8bf6-1798455689
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; as best-practice-3 and improvements-1, and the reader's comment names its users (Correct)
- misalignment-2: applied — minor; as best-practice-2 (Correct)

# Misalignment review: Task 347, implementation-exec (second round)

I read the whole changeset, the alignment set, the previous round's misalignment report (its marker names this lens), and the changed code and docs as they now stand.

**State of the alignment set.** 17 entries, `dropped: 0`, `defects: 1`, `filtered: 1` (`wf-phase`). The defect is a cut-short `applies-when` on `central-template-pool`. The part that survives covers templates, per-type file selection and phase sets. This change touches none of these, so I judge the result unaffected.

## The previous round's findings

- **Cross-reference in the wrong direction**: fixed. `.cwf/docs/skills/security-review.md:621` is now an in-file link to an existing heading, as `docs/conventions/cross-doc-references.md` asks.
- **Stale ledger descriptions**: mostly fixed. Finding 1 below is the remainder.
- **Second parser of the acceptance record in `CWF::Seal`**: fixed. `_unheld_accepts` now calls `CWF::Privacy::acceptance_lines`, and a record that does not parse is an error. `_added_accepts` keeps its stricter form on purpose.
- **`OwnerTap` finding the repository through `FindBin`**: declined by the author, with a reason. The code is unchanged and I do not raise it again.

## What was checked and found aligned

- **`docs/conventions/perl.md`**: there is no new raw I/O, shell spawn or non-core module.
- **`docs/conventions/git-path-output.md`**: the change adds no git call under `.cwf/`.
- **`.cwf/docs/conventions/hash-updates.md`**: all seven changed files that the manifest records have a new digest in the same changeset. I did not recompute the digests; `cwf-manage validate` does that.
- **Reuse**
  - The reason check in `OwnerTap` uses `record_free_text_ok`, the rule `cwf-privacy-accept` already applies, so the question and the recording step agree.
  - Naming the limit as `$CWF::Common::MASKED_FREE_TEXT_MAX` in a message follows `template-copier-v2.1:161`.
  - `-t STDIN && -t STDOUT` is the form that `cwf-manage` and `cwf-apply-artefacts` already use.
  - `verify_squash` still uses `_only_accepts` with its existing `ledger` option. The glossary's seal entry already says that the ledger must hold the whole line for the squash comparison, so the code now matches it.

## Findings

1. **The change from "glob" to "scope" is half applied in `CWF::Privacy`**

   `.cwf/docs/glossary.md` ("acceptance record") names the second column "scope", since `:message:<hash>` is not a glob. The changeset updates the line-shape comment, two refusals and the header of `acceptance_vouch`. These still say glob:

   - `.cwf/lib/CWF/Privacy.pm:1381-1384`, the header of `acceptance_additions`. It also still explains `whole => 1`, an option that function does not take. The header of `acceptance_vouch`, just below, now explains it, so the rule is stated twice in different words. Cut it here and leave a pointer.
   - `.cwf/lib/CWF/Privacy.pm:1425-1428`, `_id_and_glob` and its comment, and `:1443-1446`, `acceptance_shown`.

   In addition, the header of `acceptance_lines` (`:1316-1317`) lists who uses the shared reader. It does not name `CWF::Seal`, which this changeset makes a user, or `cwf-history-scrub`.

   Grade: Correct, minor

2. **The documented form of a privacy question omits the new limit on the reason**

   `OwnerTap.pm:151` now refuses a reason that is over 500 bytes, or that holds a code fence or a comment opener. The module's header and the refusal text both send the agent to "Putting a privacy finding to the owner" for the form. That section (`.cwf/docs/skills/security-review.md:588`) gives only the 700-character limit for the agent's whole part. A question that follows the documented form can therefore be refused, though the refusal does state the rule. Add the reason's limit to that bullet.

   Grade: Correct, minor

Neither finding proposes removing or weakening a security control.

```cwf-review
state: findings
findings: 2
summary: comments and a helper name in the privacy library still call the acceptance scope a glob and explain the whole-line match twice; the documented form of a privacy question omits the new 500-byte limit on the reason
```