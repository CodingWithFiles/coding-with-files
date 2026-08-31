<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 263
     Plan revision: 3e51de8053fffbca858d449c42c1246e2542aa07   Run key: 3e51de8053ff
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1 central-template-pool.md and the WorkflowFiles.pm scope comment go stale: applied — AC-E added, naming both files, the Task 262 precedent and the hash-updates.md binding.
- F2 bare basenames not repo-relative: applied — every code citation in the file expanded to path:line.
- F3 AC5.2 cites carp where the block says warn: applied — the requirement now says "the environment arm, implemented as carp for the reason given at :154-157" and cites both ranges.
- Minor, AC1.1 grep: applied (see robustness 7).
- Minor, "phase template entry" absent from the glossary: not applied in this phase. Noted for the design if the term survives; a glossary edit is out of proportion to a hotfix.

## Alignment review — requirements plan, task 263

Alignment set: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-263/alignment-set-plan.out` — 18 entries, `dropped 0`, `defects 0`, no degradation to note.

Overall the plan is strongly aligned on the reuse question that matters most: FR1 reuses `CWF::Validate::Templates::classify_entry` and mirrors the exact loop `CWF::Validate::Templates::validate` already runs (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Templates.pm:37-49`), OD-3 puts the new set-level predicate beside `phase_entry_name` in the module that already owns the letter definition, FR6 forbids restating it, and the "correction to the premise" section is verified correct against `template-copier-v2.1:270` and `Templates.pm:108`. Three findings.

### F1 — The documented abstraction and the in-code scope comment both go stale; nothing in the plan requires updating them

`/home/matt/repo/coding-with-files/.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" (lines 39-54) is the recorded state of exactly the divergence this task changes, and `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles.pm:95-102` restates it in the source:

> Two looser readers remain — template-copier-v2.0, which keeps its own pattern deliberately, and `template_phase_entries` below, which derives names without testing that the entry is a symlink at all. Reconciling those two is a recorded backlog item, not a claim made here.

FR1 removes the copier's second pattern and FR5 changes `template_phase_entries`' failure behaviour, so both texts describe a world that no longer exists after this task. Task 262 updated that doc when it changed the same surface, so the precedent is established; leaving it is how the backlog table the plan is correcting became stale in the first place. **Where**: `## Acceptance Criteria`, AC-D — it covers only `BACKLOG.md`. **Do**: extend AC-D (or add AC-E) to require refreshing `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" and the `phase_entry_name` scope comment at `WorkflowFiles.pm:95-102`, and note in Constraints that both are hash-recorded files (`.cwf/security/script-hashes.json` records `.cwf/lib/CWF/WorkflowFiles.pm`, `.cwf/lib/CWF/Validate/Templates.pm` and `template-copier-v2.1`), so `.cwf/docs/conventions/hash-updates.md` binds the same commit.

### F2 — Code citations use bare basenames, not repo-relative paths

`docs/conventions/cross-doc-references.md:19,63` requires the intra-repo citation form `` `path:line` `` — a repo-relative path, so the reference is followable and unambiguous. The plan writes `Templates.pm:108`, `WorkflowFiles.pm:99`, `WorkflowFiles.pm:122-130`, `template-copier-v2.1:270`, `security-review-changeset:775`. `WorkflowFiles.pm` is genuinely ambiguous in this repo (`.cwf/lib/CWF/WorkflowFiles.pm` alongside a `.cwf/lib/CWF/WorkflowFiles/` directory). **Where**: the premise-correction section, FR1, FR5, AC5.2, Constraints. **Do**: expand each to the full repo-relative path, e.g. `` `.cwf/lib/CWF/WorkflowFiles.pm:122-130` ``.

### F3 — AC5.2 cites a contract the source states in different terms

AC5.2 says the split is "`croak` for caller error, `carp` for environment", citing `WorkflowFiles.pm:122-130`. That block says **`warn`** for the environment arm; `carp` appears only in the implementation comment at `:154-157`, which explains why `carp` was chosen over a bare `warn`. The plan's paraphrase is behaviourally right but does not match the text it cites, so an implementer checking the citation finds a mismatch. **Do**: cite `.cwf/lib/CWF/WorkflowFiles.pm:122-130` together with `:154-157`, or restate as "the environment arm, implemented as `carp`".

### Minor

- AC1.1's `grep -n '\.template'` will match the usage banner, the exit-status comments and the invariant note at `template-copier-v2.1:308` regardless of a correct implementation; the qualifier "used to admit or reject a directory entry" makes it a human judgement, not the mechanical check its shape implies. Consider restating as "no regex over a directory entry name appears in `discover_templates`".
- "Phase template entry" is load-bearing throughout the plan and has no `.cwf/docs/glossary.md` entry. Not blocking for a hotfix; worth a glossary line if the term survives into the design.

```cwf-review
lens: misalignment
state: findings
```