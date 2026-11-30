<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 315
     Window start: 1695720691072d9a29c311b558129cb6670ff1af   Run key: 169572069107-1795966451
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — scratch clones are dropped and the corpus is confined to the repo root exactly as `CWF::ActiveHours` does; the undefined term is gone (Simple)

I reviewed the current requirements plan against the alignment set, the changeset (the only path in scope is the plan file, so no code rubric applied), last round's misalignment report, and `.cwf/lib/CWF/ActiveHours.pm`.

**Last round's finding is fixed.** FR6 now requires an audit over every category in `.cwf/docs/dead-code-audit.md` § "Caller categories", runtime dispatch and the advertised surface included. It also says that merging an advertised helper retires its name. I did not need the dead-code-audit source history for this lens.

**Alignment set.** The header shows 0 dropped and 1 defect: the `central-template-pool` applies-when line is truncated, and that entry does not apply here. Checks of the entries that apply:
- `standing-requirements.md`: the block is verbatim and the trade-offs carry weights.
- `tmp-paths.md`: NFR4's "`0700` per-task scratch leaf" matches it.
- `perl.md`: does not apply, because the scripts are scratch-only and nothing goes under `.cwf/`. The Constraints section still asks for core modules only.
- `glossary.md`: the borrowed sense of "unattributed" is now flagged as an analogy. One new term, covered below.

Two cited paths were not supplied because of the path cap. None of my assessments depended on them.

## Findings

1. **FR1 says its scope "matches `CWF::ActiveHours`", but adds sessions run in "task scratch clones", which that module does not include and the glossary does not define.**
   The FR1 confinement bullet counts sessions "whose working directory is inside this repo or its task scratch clones", then says this matches `CWF::ActiveHours`. It does not:
   - The module looks in one transcript directory, the one named after the repo root (`encode_project_dir`).
   - `cwd_confined` (`./.cwf/lib/CWF/ActiveHours.pm` lines 116–121) accepts only the repo root and paths under it.
   - A clone under the `/tmp` scratch parent has its own transcript directory and fails that check.
   - "Task scratch clone" also appears nowhere in `.cwf/docs/glossary.md` or `tmp-paths.md`, so this is a new, undefined term.

   This collides with NFR4's deny-list, which exempts only "this repo's own" path. A scratch-clone path, or its last path component, would land on the deny-list while its runs are being counted.

   Fix: either confine the corpus to the repo root as `CWF::ActiveHours` does, or keep the clones as a stated departure under FR1's "states where and why it departs" clause. If you keep them, say how their transcript directories are found, exempt them from the deny-list, and define the term or point to where it is defined.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the corpus rule claims to match the active-hours module's repo confinement but adds scratch-clone sessions that module excludes, using an undefined term that also collides with the leak deny-list's single-repo exemption
```