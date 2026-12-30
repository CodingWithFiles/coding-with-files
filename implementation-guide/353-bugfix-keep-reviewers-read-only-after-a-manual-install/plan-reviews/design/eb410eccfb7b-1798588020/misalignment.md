<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 353
     Window start: eb410eccfb7b34122b23ed622871548abc20fd88   Run key: eb410eccfb7b-1798588020
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; the statement that grants are per script is wrong. The merge gets no grant, as the owner's route of `cwf-seal` has none, and the hook's rule stays as the second control. An existing project's broad entry stays, and the design will say so: the settings merge never takes a grant away from a script that is still there (Correct)
- misalignment-2: applied — minor; as best-practice-1, with the test's stub (Correct)
- misalignment-3: applied — minor; the list of the hook's rules, the glossary's "owner route" entry and the module's header join the words to change (Correct)
- misalignment-4: applied — minor; the existing record parser and ref check are used, and any other form falls back to "the CwF in this project" (Simple)
- misalignment-5: applied — minor; as best-practice-3 (Correct)
- misalignment-6: applied — minor; as best-practice-4 (Correct)

I read:
- the design plan, the b- plan, the changeset window, the alignment set and last phase's report for this lens
- `AgentScope.pm`, `TrustFiles.pm`, `ToolCheck.pm`, `ToolCheck/Layer.pm`, `tool-check-seed`, the hook, and the post-install part of `install.bash`
- the grant code in `cwf-claude-settings-merge`, the record parser in `CWF::Upstream`, and the related parts of `tool-check-rules.md`, `security-review.md` and the glossary

I did not read the two supplied source histories. No finding turned on them.

The alignment set's header shows one defect: the applies-when of central-template-pool is truncated. The plan edits no template, so that entry does not apply.

**What aligns**
- The b- fixes made after its closing commit cover last phase's finding (the glossary's "permit" entry is now in FR4). They conflict with nothing I found.
- D1 reuses `merge_rules` and `load` unchanged. A shipped layer in front needs no new merge rule.
- D3 compares through `load_layer` and `merge_rules`, not through `load`, so it sees the unwrapped pattern. The present drift report needs the same care.
- D4 is right not to use `merge_seed`, which never replaces.
- D2 makes one state out of two that no longer differ.

## Findings

1. **D5 says the grant is made per script, but CwF already has per-subcommand grants for this case**

   Location: D5, "Why there".

   The plan's reason for relying on `TrustFiles` alone is that "that grant is made per script". `cwf-claude-settings-merge` has `%ROUTE_SCOPED_GRANT`, for helpers whose routes are not equally authorised. `cwf-seal` is in it with `work` only, so the owner's `waive` gets no grant, and `.claude/settings.json` holds `cwf-seal work:*`. `waive` therefore has two controls: no grant, and the `TrustFiles` refusal. As designed, the merge has one. When the hook fails open or the word is hidden, the `tool-check-seed:*` grant lets the merge run with no prompt.

   What to do: add `tool-check-seed` to `%ROUTE_SCOPED_GRANT` with the routes an agent may take (`seed`, `on`, `off`, `seed-agent-scope`, `compare-agent-scope`), and keep the `TrustFiles` rule. Correct the rationale. The settings merge only adds entries and prunes those of missing scripts, so an existing project keeps its broad `tool-check-seed:*` entry. The design should say that, or say how the old entry goes. If the owner-only route is left with one control on purpose, give that reason instead.

   Grade: Correct, important

2. **The seeder's own check after writing depends on the two values that D2 removes**

   Location: D2 ("the second state has no use", "`inert` is then always 0") and "Existing code", `tool-check-seed`.

   After its write, `cmd_seed_agent_scope` reads the file back and removes it if `!$st || $st->{inert} || $st->{lint_emptied}`. With `lint_emptied` gone and `inert` always 0, that test passes for a file that loads no permit. The file would stay, every reviewer call would be refused, and create-once would not replace it. The plan says that `seed-agent-scope` stays and lists only its drift report and notice as changing. `t/tool-check-seed.t` also stubs `load` with those two keys.

   What to do: list this caller under D2, and have it test for no loaded rules (`!@{ $st->{rules} }`).

   Grade: Correct, minor

3. **The documents that list what `TrustFiles` refuses are left out**

   Location: "Existing code", the line on words; D5.

   `.cwf/docs/skills/security-review.md` ("The `TrustFiles` rule") lists each rule with the task that added it, and `tool-check-rules.md` links there for the rules. The glossary's "owner route" entry defines an owner route as a command only the owner sets running, and names the ones that `TrustFiles` denies. The merge becomes both, but the design names neither place, and FR4's list does not either. `.cwf/docs/glossary.md` is an alignment source, so later reviews would work from an incomplete list.

   What to do: add both to the design's list of words, with the header comment of `TrustFiles.pm`, which keeps the same per-task list.

   Grade: Correct, minor

4. **The version line should reuse the existing record parser and ref check**

   Location: Interface Design, "The offer".

   The design reads `cwf_version` from `.cwf/version` and accepts only "a plain version", without defining it or naming what reads it. `CWF::Upstream` exports `parse_install_record`, a strict parser of that file, and `ref_ok`, which exists to decide whether a recorded ref may be echoed (`v<major>.<minor>.<patch>` only). `cwf-manage` has a second parser of its own, so a new one would be the third.

   What to do: name `parse_install_record` and `ref_ok` as what is used, with the commit-id case as the one addition. Say what happens to the `v1.1.155-3-gabcdef` form that `cwf-manage update` can record, which `ref_ok` refuses. Falling back to "the CwF in this project" is enough.

   Grade: Simple, minor

5. **`--check` cannot print the shipped layer like any other as D1 defines it**

   Location: D1, Decision and Rationale.

   The layer is given as `provenance`, `state` and `decoded`. The report's layer line also prints `$l->{path}`, so under `use warnings` it would give an "uninitialized" warning and an empty column.

   What to do: give the shipped layer a `path` for display, such as `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`, which the offer already names.

   Grade: Correct, minor

6. **The merge's exit statuses do not match the helpers it reuses**

   Location: D4 and "Exit statuses".

   The design gives 4 for a refusal because of the file with nothing written, and 1 for a failed write. `encode_settings`, which D4 reuses for the size limit, ends with `die_err` and no status, so it exits 1 with "Nothing was written". AC12 asks only for non-zero, so either number would pass, but the stated contract would be wrong.

   What to do: say that over the size limit exits 1, as in the other subcommands, or that the merge passes a status to `encode_settings`. The first needs no code.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
security: 1
summary: the owner-only merge command relies on one hook rule because the plan says permission grants are per script, but the settings merger already supports per-subcommand grants, as used for the owner's waiver command; also the seeder's post-write check relies on two state values the plan removes
```