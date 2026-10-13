<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.6
     Plan revision: 630b778d277730398529b616efa1e394a93116a6   Run key: 630b778d2777-1791887178
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied (FR6, NFR2) — both classes join the refusal constants and closure_refusal_explain; control selects the owner_question callback and its count-failed wording by version.
- misalignment-2: applied (FR11) — Step 9 reuses record-phase-sets: enumerate_tasks, find_base_dir, resolve_task_root, DirWalk::in_dir, --base-dir, exit classes; --exclude takes its selector grammar, the parser moved to CWF::TaskPath.
- misalignment-3: applied (FR3) — Step 4 states the signature: family and task dir passed in, unknown_predecessor moved with it, state source by version.

I found three things under the misalignment lens. In each, the plan builds something new without saying it will wire into, or carry over, a mechanism the codebase already has. Everything else is well aligned: the plan reuses `wf_step_setting`, `round_family`, `phase_round_records`, `template_version` and `compose_header`, and `detect_format` delegates to `format_version_of_task` rather than running a second header reader beside it.

**Inputs**
- **Alignment set:** the header shows `defects: 1`, because `central-template-pool`'s `applies-when` is cut off. I applied it on the visible part (Step 11's pool header switch). I also applied perl, hash-updates, glossary and design-alignment. The plan honours them: core-only library writers, hashes refreshed per commit, and new names going into the glossary list.
- **Design-phase misalignment report:** its marker names misalignment. Both of its findings are carried into this plan. `_replay` keeps the add commits of `migrated`, `blank` and the migration record (Files to Modify, `PhaseSetHistory.pm`), and the record is renamed to `migrated`.
- **Source histories:** none were needed. I read the cited sources at HEAD. The 40 cited paths that were not supplied did not limit any finding.
- **Dead-code heuristics:** the `%RUN_MARKER`/`%ROUND_LETTER` pair is held in step by a contract test, not derived from one table. That is the design's accepted choice, forced by the `Common` → `TaskState` import cycle, so I have not raised it.

**Findings**

1. **The new round-limit refusal classes skip the existing refusal registry and the owner-question hook.** (Step 2 `round_limit_refusal`; Files to Modify, `control` `:99`/`:120`; Step 7.)
   - A refusal class today is a constant in `TaskState.pm:155` (`REFUSAL_THIRD_ROUND_NEEDS_OWNER => 'third-round-needs-owner'`). Its remedy text lives in `closure_refusal_explain` (`:3228`), the one place the producer, `plan-mechanical-check` and the closure gate get it from, so it cannot drift between them.
   - `control:101` also passes `third_round_refusal` into `owner_question` as its `$third` callback, and `owner_question` (`:3005`) hard-codes the text `third-round count failed`.
   - The plan names `round-limit-reached` and `round-limit-invalid` but says nothing about registering them as constants or as `closure_refusal_explain` entries. It also never says the v2.2 callback in `control` becomes `round_limit_refusal`.
   - **Action:** in Step 2, add both classes to the constant table and to `closure_refusal_explain`. In Step 7, state that `control`'s `owner_question` callback dispatches on the format version, and make the `count failed` wording version-neutral or version-selected.

2. **The migration script does not name the scaffolding its sibling already uses, and its selector does not match the sibling's.** (Step 9: "Write the script beside `record-phase-sets`, through the library writers; `--exclude`.")
   - `.cwf/scripts/migrations/record-phase-sets` already settles the setup a tree-wide migration needs:
     - `enumerate_tasks`, `find_base_dir` and `resolve_task_root` to find and walk the tree;
     - `CWF::DirWalk::in_dir` writes from a fixed anchor;
     - `--base-dir` is how its tests run on fixtures;
     - `EX_OK`/`EX_USAGE`/`EX_WRITE`/`EX_UNREADABLE` exit classes;
     - a selector grammar: task numbers or directory names, comma-separated, matched exactly (`:58–71`).
   - "Through the library writers" covers only the writes. Step 9's fixture tests imply `--base-dir` without naming it.
   - **Action:** list these as reused in Step 9. Make `--exclude` take the same grammar as `--include`. That parser is private to the script, so either move it to `CWF::TaskPath` or copy it and say so.

3. **The `classify_report` move is described as a pure relocation, but the function as written cannot be reused that way.** (Step 4: "moved to `CWF::ReportPreserve` (`plan-round-resolve` imports it; its v2.1 output unchanged)".)
   - At `plan-round-resolve:577–600` it hard-codes the `plan` family in `preserved_report_path`. It also reads the script-global `$task_dir` and calls the script-private `unknown_predecessor()` (`:565`).
   - It takes lens states from wf-file blocks. The design (`c-` D4) says the moved function takes each lens's state from the round record's `lens` lines. The plan drops that.
   - In v2.2 the producer calls it for both families, so as written it would mis-resolve exec-family paths.
   - **Action:** in Step 4, state the new signature: family and task dir passed in, `unknown_predecessor` moved with it, and a state source of wf blocks for v2.1 and record `lens` lines for v2.2. Then the "v2.1 output unchanged" test proves the move preserved behaviour.

```cwf-review
state: findings
summary: new round-limit refusal classes bypass the existing refusal-constant table, closure_refusal_explain and control's owner_question third-round callback; the v2.2 migration script ignores record-phase-sets' base-dir/DirWalk/exit-class/selector scaffolding; the classify_report move omits that it hard-codes the plan family and script globals and must switch state source for v2.2
```