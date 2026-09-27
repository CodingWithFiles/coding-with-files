<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 287
     Review anchor: 3278189ff28bfa5e422cb73eb2e2b78a48113537   Run key: 3278189ff28b-1790465016
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Degradation.** The alignment set header shows `defects: 1`: the `central-template-pool` entry's applies-when was truncated. I read the full condition from `.cwf/docs/abstractions/central-template-pool.md` instead, so that entry was judged on its complete text. Nothing was dropped. Four entries were filtered by glob. The empty root dotfiles in the diff (`.bashrc`, `.idea` and the rest) are sandbox bind mounts, not part of the change, so I did not review them.

**What conforms (checked, no action needed)**
- `.cwf/docs/conventions/hash-updates.md`: all six edited files that are hash-recorded have refreshed sha256 entries. The three new modules are registered as `path` + `sha256` with no `permissions`, the same shape as `CWF::PhaseSetHistory`. The new paragraph under "What NOT to build" squares the command with the ban on silencing `validate`, and does not weaken the ban.
- `docs/conventions/perl.md`: the new modules have `use strict`, `use warnings` and `use utf8`, and use core modules only (`JSON::PP`, `File::Basename`). All git calls go through `capture_git` via the new `pinned_git`, with no backticks.
- `docs/conventions/git-path-output.md`: `ls-tree` is called with `-z`.
- Reuse:
  - The git wrapper moved from PhaseSetHistory's private `_git` to `CWF::Common::pinned_git`, next to `capture_git`.
  - The committed-at-HEAD loader was extracted into `CWF::CommittedStore`, and both approvals and the baseline use it. The worktree read in `write_approval` was folded into `load_worktree`.
  - Store writes use the existing `atomic_write_json(..., mode => 'preserve')`, and the call-site count check in `t/artefacthelpers.t` was deliberately raised from 6 to 7.
  - Task and file names are clamped with the existing `CWF::TaskLayout::clamp_task_path` and `clamp_name`.
  - The command copies `approve-phase-set`'s pattern: owner-only, a terminal check, and applied only once committed.
- `central-template-pool.md`: `off_set_scan` marks a task directory `unchecked` whenever `compare` returns `determined => 0`. That keeps "could not tell" separate from "nothing here", which is the fix this abstraction records under Task 264.
- `.cwf/docs/glossary.md` and `docs/conventions/design-alignment.md`: the new term has a glossary entry that separates it from Baseline Commit. The new subcommand is named consistently in help, dispatch and the deny rules. `approve-phase-set` is not listed in `COMMANDS.md` either, so leaving `update-phase-baseline` out of it matches existing practice.
- `docs/conventions/cross-doc-references.md`: the new link from `hash-updates.md` to the glossary uses the markdown-link form that is now preferred.
- Tests use the existing `CWFTest::Fixtures` helpers. The local `sub git { system('git', '-C', ...) }` helper is common across `t/`.

**Findings (advisory)**

1. **The error-line cleanup code now exists three times.** `CWF::PhaseBaseline::update` (`.cwf/lib/CWF/PhaseBaseline.pm`, around line 148) does inline what two existing functions already do: take the first line of the error and replace control bytes with `?`. The existing copies are:
   - `_error_line` in `.cwf/scripts/cwf-manage` (line 924);
   - `_first_line` in `.cwf/lib/CWF/PhaseSetHistory.pm` (line 574).

   That is a third copy of the same logic, which meets the Rule of Three. It could become one exported helper in `CWF::Common`, and `update` would keep only its own `[CWF] ERROR:` prefix strip. Governing standards: R2 and R3 in `.cwf/docs/conventions/standing-requirements.md`.

2. **The two owner-only commands split their code differently.** `approve-phase-set` keeps its testable body (`_approve_phase_set`) and all its output text in `cwf-manage`, and reports refusals through a `$refuse` closure. `update-phase-baseline` puts its body, its `adding:`/`dropping:` output and its refusal handling (die, then catch and re-print) in `CWF::PhaseBaseline::update`. The module's header says it "renders no validate line". That is literally true, but the command's own output now lives in the library, unlike its sibling. The design chose this layout (the code cites c- D8), so this is a consistency note for the owner, not a defect. Either layout is defensible, but a reader should not find two different ones.

```cwf-review
state: findings
summary: the new baseline command inlines a third copy of the first-line, control-byte error scrub already in cwf-manage and PhaseSetHistory, and puts its body and output in the library where the sibling approve-phase-set keeps them in cwf-manage
```