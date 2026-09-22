<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 279
     Plan revision: d8f4fa1360a8cb8a7763f4b9632d3311c8fdd52b   Run key: d8f4fa1360a8-1789986060
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

The one lens of five whose report survived capture this round.

- `ack_reason` moved into the module with no caller left after Step 4: **applied** — verified
  `capture_report` (`:309-408`) never calls it and its only call site is `:438`, inside the
  retired branch. Removed from the move list; Step 4 owns its deletion. The same audit is now
  required for `$REEMIT_REASON`, `$BLOCK_FAMILY` and the `$family` return value, which § Code
  Changes was still destructuring in the new hook.
- No test file for either new artefact: **applied**, converging with two other lenses. Both
  added as Primary changes.
- Three live obligations parked inside blocks labelled superseded: **applied** — glossary, the
  shared-rules contract and the rename-audit checklist all promoted into Step 5. The point
  lands: an obligation filed under a heading that tells the reader to disregard it will be
  disregarded, and this round restored two others out of that same block.
- Step 2's permission instruction is hook-shaped and would misfile the module: **applied** —
  the `.pm` takes `path` + `sha256` and no `permissions` key. This is recorded guidance in the
  project already (Task 164), so it should not have needed a reviewer.
- The `:44-45` premise exists in two places and the second one moves: **applied** — the comment
  inside `capture_report` at `:314-317` is exempted from "bodies unchanged" and updated in the
  same commit, or the falsified rationale lands verbatim in the new shared module.
- Both smaller notes applied: Scope Completion's stale branch-point framing is rewritten, and
  the checklist is cited by its real name (§ "Rename audit checklist").

---

I read the plan, the alignment set (18 entries, `dropped: 0`, `defects: 1` — `central-template-pool`'s `applies-when` truncated, and no template change here, so the degradation does not bite), both prior-round lens reports, the worktree diff, and — rather than the three supplied source-history artefacts — the current bytes of the files the plan proposes to move and modify, since every finding below turns on the tree as it stands, not on how it got there.

The Branch-C rewrite lands the two structural alignments the design round asked for: the extraction follows the in-tree thin-hook/policy-lib split (`CWF::ToolCheck`, `CWF::SecurityReview`, `CWF::ArtefactHelpers` are all realised that way), the new hook's name matches the `<event>-<purpose>` kebab pattern of the other ten in `.cwf/scripts/hooks/`, registration goes through the `cwf-hook-event`/`cwf-hook-matcher` directives and `cwf-claude-settings-merge` rather than a hand-edit, and `replaces vs duplicates` is stated. Those are not re-raised. Five things remain.

**1. `ack_reason` is moved into the shared module and has no caller left after Step 4.** § Files to Modify lists `ack_reason` (`:198`) among "the helpers it [`capture_report`] depends on". It is not one: `capture_report` (`:309-408`) never calls it. Its only call site is `:438`, inside the block/re-emit decision that Step 4 explicitly retires, together with `$REEMIT_REASON` (`:179`). As written, `CWF::ReviewCapture` is born exporting a sub with zero in-tree callers — `.cwf/docs/dead-code-audit.md` § Plan-time heuristics, "Public API without internal use", and the same paragraph's single-callsite test. Fix: drop `ack_reason` from the move list and delete it with the branch in Step 4, or name the caller that keeps it alive. The same audit is owed for `$BLOCK_FAMILY` and for `capture_report`'s second return value `$family`, which after Step 4 is consumed only by the retired `return unless $family eq $BLOCK_FAMILY` at `:431` — yet § Code Changes still destructures `my ($target, $family) = …` in the *new* hook.

**2. Neither new artefact has a test file named, against a uniform in-tree pattern.** Every one of the ten hooks in `.cwf/scripts/hooks/` has a matching `t/<hook-name>.t`, and every shared module has its own (`t/artefacthelpers.t`, `t/security-review-module.t`, `t/tool-check.t`). § Supporting Changes names only `t/subagentstop-changeset-review-capture.t`, and Step 3's "**stdout empty unconditionally**, asserted by test" therefore has no home. Comparable prior tasks named the new file in this very section (`179/d-implementation-plan.md:26` for `pretooluse-sandbox-logging`). Add `t/pretooluse-changeset-review-capture.t` and a module test to § Files to Modify, and point Step 3's assertion at the former.

**3. Live obligations are parked inside blocks labelled superseded.** Three things the Branch-C plan still owes appear only inside the `<details>`-wrapped Branch-A material or under the heading "**Superseded list, retained so the error is legible**":
- the `docs/conventions/design-alignment.md` audit checklist for adding an artefact (named only at the end of the dead Branch-A Step 3, along with `t/validate-hooks.t` coverage);
- `.cwf/docs/glossary.md`, whose entry says "**Still needs an edit under Branch C**" — but Step 5 discharges only "every row of `c-` D10's **re-derived** table", and glossary is not in that table;
- `.cwf/docs/skills/cwf-agent-shared-rules.md`, whose entry says the re-emit contract is now "largely **moot**" — a live consequence, sitting under a "superseded" heading.

An obligation filed under a heading that tells the reader to disregard it will be disregarded. Promote all three into § Files to Modify's live list and into Step 5. (Both files do name the hook: they are in the 20-file audit the plan itself ran.)

**4. Step 2's permission instruction is hook-shaped and would misfile the module.** "Refresh `script-hashes.json`; restore working perms to the **recorded** `0500`" covers the hook, but a `.cwf/lib/CWF/*.pm` entry lives under the manifest's `lib` group keyed `CWF::<Name>`, and its recorded mode is `0400` where one is recorded at all (`CWF::ArtefactHelpers`) or absent entirely (`CWF::Backlog`) — never `0500`. Per `.cwf/docs/conventions/hash-updates.md` (recorded permissions are a ceiling), clamping a new module to a hook's mode is the wrong ceiling. State the two entries separately, with the module's group and mode.

**5. The `:44-45` header fix is applied to one copy of a premise that exists in two places, and the second one is the one that moves.** Step 4 updates the header rationale at `:44-45` ("a registration can drift from this file"). The same premise is restated inside `capture_report` at `:314-317` — "the matcher routes other subagents here only if a registration has drifted, and logging every unrelated subagent stop would make the log useless" — justifying a silent `return undef`. Under a `SubagentHandback` **tool-name** matcher that is false by design in the sharper sense: *every* non-reviewer subagent hand-back now reaches this code, and the silent no-diagnostic return becomes the ordinary path rather than the drift path. Step 2 moves that body "**Bodies unchanged**", so the falsified comment lands verbatim in the new shared module. Either exempt this comment from "bodies unchanged" and say so in Step 2, or state in Step 4 that both copies are updated.

Two smaller notes, not numbered findings: § Scope Completion still presents Branch B/C as "an owner decision at Step 1's branch point" and points to a section "Checked and expected unaffected" that no longer carries that name or that position — the branch is chosen and the pointer is stale; and the plan calls `design-alignment.md`'s checklist the "add-an-artefact checklist" when the section is § 3 "Rename audit checklist", which matters only because a reader grepping for the former will not find it.

```cwf-review
state: findings
summary: a helper with no remaining caller is moved into the new shared module while the branch that used it is deleted; the new hook and new module have no test file named against a uniform per-hook/per-module test pattern; and three still-live obligations (the add-an-artefact audit checklist, a glossary edit, a reviewer-contract consequence) sit only inside blocks the plan labels superseded
```