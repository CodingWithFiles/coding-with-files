<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 328
     Window start: 788ddfac3bc1deb9cd15d40964c3b6f525138163   Run key: 788ddfac3bc1-1797703250
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- misalignment-1: applied — minor; both exec skills and checkpoint-commit.md name one set, "the f- to j- phase files and `BACKLOG.md`", instead of "bookkeeping" (Correct)
- misalignment-2: applied — minor; the glossary plan change input entry is marked `(v2.1 only)` with the v2.2 `{changeset_file}` line (Correct)

## Misalignment review: Task 328 implementation-exec changeset

**What I checked.** I read the full changeset (2375 lines) and the alignment set. The set has one defect: `central-template-pool` (applies-when-truncated). I read that entry's full `Applies-when` in `.cwf/docs/abstractions/central-template-pool.md:5`. This change does not meet it: it edits no template and changes no phase-set consumer. Its one line in that file replaces "checkpoint anchor" with "checkpoint subject", which is the code's own term (`CWF::TaskLayout::checkpoint_subject`, used in `cwf-checkpoint-commit:154,251`). So the defect costs this review nothing.

I checked each entry whose condition the change meets:

- **`.cwf/docs/conventions/hash-updates.md`**: every hash-tracked file edited has a refreshed sha256 in `script-hashes.json`. That covers the 6 plan-reviewer agents; the glossary, abstraction, convention and skill docs; `TaskState.pm`, `Upstream.pm` and `Validate/Config.pm`; and `cwf-checkpoint-commit`, `security-review-changeset`, `cwf-manage` and the migration script. The files without entries are confirmed untracked: the `SKILL.md` files, `versioning-standard.md`, `stop-hooks-framework.md`, INSTALL, COMMANDS and the spec.
- **`docs/conventions/cross-doc-references.md`**: new references use the preferred markdown-link form, and every anchor resolves:
  - `security-review.md#where-a-tasks-chain-starts` (:87)
  - `#seal-signing` (:570)
  - `retrospective-extras.md#privacy-round-step-9a` (:71)
  - the glossary's `#seal`, `#over-cap-halt`, `#owner-route` and `#code-review-waiver`
  - `COMMANDS.md#review-seals-cwf-seal`
- **`docs/conventions/perl.md` and reuse**:
  - No dotted-path helper exists in `.cwf/lib`. The only other `split /\./` is the version comparison in `Common.pm:512`. So `_has_path` in `Validate/Config.pm` reinvents nothing, and it follows the file's existing `ref $x eq 'HASH'` guard idiom.
  - The `@RETIRED_KEYS` extension reuses the existing non-blocking report route rather than adding one.
  - The new tests follow the existing `base_cfg()`/`obsolete_keys()` subtest pattern in `t/validate-config.t`.
- **`.cwf/docs/abstractions/wf-phase.md` and `.cwf/docs/glossary.md` (terminology)**:
  - "derived start", "chain start", "work under review", "seal", "checkpoint subject" and "(v2.1 only)" match the glossary and code. The `(v2.1 only)` marker is the existing one (`plan-review.md` step 0e).
  - The glossary index is not alphabetical, so appending three lines is consistent with it.
  - The `cwf-seal` command forms in `COMMANDS.md` match `cwf-seal`'s `$USAGE`.

Not met, or no deviation: `shell-hygiene`, `tmp-paths`, `worktree-process`, `decimal-hierarchical-numbering`, `structural-map`, `task-nesting`, `design-alignment` (no artefact is renamed, added or removed), `git-path-output`, `commit-messages`, `subagent-tool-selection` (the agent edits change no tool grant or read instruction), `session-hygiene`, `standing-requirements`.

Two terminology divergences remain.

## Findings

1. **"bookkeeping" is used in a narrower sense than the glossary and `CWF::Seal` define, and Step 9 invites staging files closure refuses**
   - **What the code and glossary say.** The glossary's [seal](.cwf/docs/glossary.md#seal) entry ("The retrospective's sign-off") defines bookkeeping as the task's phase files, `CHANGELOG.md`, `BACKLOG.md` and the project config. `.cwf/lib/CWF/Seal.pm:41-61` uses the same list, and the code is authoritative. `CHANGELOG.md` and the config are bookkeeping, but they are also exec-chain work under review: the exec chain excludes only `f-`…`j-` files, round output and `BACKLOG.md`.
   - **Where the changeset diverges.** The new prose in `cwf-implementation-exec/SKILL.md` and `cwf-testing-exec/SKILL.md` uses "bookkeeping" in a narrower sense:
     - Step 7: "The f- to j- files and `BACKLOG.md` are bookkeeping, outside the exec chain."
     - Step 9: "Stage: … and any other bookkeeping only."
   - **Why it matters.** By the defined term, "any other bookkeeping" includes `CHANGELOG.md` and `cwf-project.json`. An agent that stages either at the f-/g- checkpoint has changed work under review after the tip, and closure refuses it.
   - **A third version of the same fact.** `.cwf/docs/skills/checkpoint-commit.md` now says "nothing else is staged here", which agrees with neither skill (both allow `BACKLOG.md`).
   - **Fix.** In both skills, name the set explicitly ("phase files outside the exec chain and `BACKLOG.md`"), or link the seal **Chains** paragraph instead of using "bookkeeping". Make `checkpoint-commit.md` say the same.

   Grade: Correct, minor

2. **The glossary's "plan change input" entry still reads as current while the agents now mark it v2.1 only**
   - **The change.** All six `cwf-plan-reviewer-*.md` agents now label `{plan_change_committed}`/`{plan_change_worktree}` "(v2.1 only)" (E5). This matches `plan-round-resolve:384-387`: in v2.2 the producer hands every reviewer the diff, and the `plan_change_*` inputs are v2.1's.
   - **The divergence.** The glossary is the canonical terminology source, and its `## plan change input` entry (`.cwf/docs/glossary.md:393-421`) still opens "handed to every plan reviewer". It carries no v2.1 marker, and it still contrasts itself with changeset context as "*exec*-phase" only.
   - **Effect.** A reader following the term to its definition gets the pre-seal model the agents were just corrected away from.
   - **Fix.** Add the existing `(v2.1 only)` marker to that entry, with one line saying v2.2 plan reviewers receive a `{changeset_file}` instead.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: exec skills call only phase files and BACKLOG bookkeeping and invite staging other bookkeeping, but the defined term includes CHANGELOG and config, which closure refuses; glossary plan change input not marked v2.1-only
```