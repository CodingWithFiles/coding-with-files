<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 253
     Plan revision: 4a70560f63eea7ff7fadb92955a16a1a211e6130   Run key: 4a70560f63ee
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

<!-- Scope note (author-written): this round reviewed the DD15 delta only. Revision 2 was
     reviewed in full at run key 073b39f9e848 and all findings applied. -->

# Author Response

- **1. "The user must first discover an undocumented path" is false**: **applied**, and the
  reviewer's replacement is stronger than the claim it corrects.
  `.cwf/docs/tool-check-rules.md:54-62` documents all three rungs generically and `:22` names
  `agent-scope/`, so there was no discovery problem. The real obstacle is `:96` — *"do not
  hand-edit the files"* — which means the shipped spec actively forbids the only route DD2
  leaves open, and Component Overview had **already** scheduled that exact line range for
  amendment. DD15 was therefore restating a gap the design had located and describing an
  existing surface wrongly. Rewritten to cite `:54-62` and `:96` and to cross-reference the
  scheduled amendment rather than imply a fifth doc edit. Third false claim this design has
  shipped and had corrected by review; the pattern is asserting the state of a document
  without opening it.
- **2. The `bash/` hardcoding count is wrong, in two places**: **applied.** Converged with
  the robustness lens, which counted the same seven sites. DD2's Build-cost row now carries
  the full `path:line` list (`:122`, `:164`, `:167`, `:169`, `:177`, `:178`, `:210`, header
  `:16-17`) and records that the miscount survived two revisions because no citation was
  given — the `cross-doc-references.md` § "Citation precision" point is well made and is the
  actual root cause. DD15 points at DD2 rather than restating the number.
- **3. The handoff under-scopes its own limit**: **applied.** `tool-check-seed` is not
  user-reachable; `.claude/skills/cwf-config/SKILL.md:58` and
  `.claude/skills/cwf-init/SKILL.md:149` expose it, so the original checkbox would have been
  satisfied by `f-` adding an `agent-scope` branch to `/cwf-config`. Both skills are now named
  in the `f-` prohibition, and the Validation item is rewritten as concrete assertions (also
  on the robustness lens's finding that "no layer file is written" would have forbidden
  `e-`'s own tmp-root fixtures).
- **4. Limit 2 drops DD5's trust restriction**: **applied by removal.** The numbered limits
  section was cut entirely on the improvements lens's finding, since limit 2 duplicated DD5's
  decision text. The concern behind the finding is met: DD5 remains the single statement that
  `exempt-agents` is read from trusted layers only with the checked-in layer not
  participating, and nothing now paraphrases it loosely enough to be misread.

Recorded so it is not re-raised: the reviewer verified DD15's three structural claims —
plugin-generic `layer_paths` (`:104-115`, `plugin_dir:120-123`), the checked-in seed target
(`tool-check-seed:177-180`), and the deny/allow asymmetry across both plugins' load paths —
and all three hold. The robustness lens separately refuted the *reason* DD15 gave for the
third one while confirming its conclusion; both reports should be read together on that point.

Verified DD15's claims against the code. Report follows.

## Verification performed

| DD15 claim | Verdict |
|---|---|
| `layer_paths` is plugin-generic, three rungs resolve for `agent-scope` | **Correct.** `.cwf/scripts/hooks/pretooluse-bash-tool-check:104-115` takes `$plugin_dir` as a parameter; `plugin_dir` (`:120-123`) special-cases only `bash-rules`, so `agent-scope` (`AgentScope.pm:37` `PLUGIN_ID`) maps to `agent-scope/`; `read_layers` (`:151`) calls it generically per plugin. All three paths as stated. |
| `tool-check-seed` seeds the **checked-in** layer | **Correct.** `.cwf/scripts/command-helpers/tool-check-seed:177` `$ci_path`, `:180` "checked-in: preserving RMW, add-missing-by-id". |
| Deny/allow asymmetry makes that unsafe for `AgentScope` | **Correct.** `BashRules::load` merges *all* layers including checked-in into the deny set (`BashRules.pm:71`, `:76`), so a checked-in add is strictly stricter; `AgentScope::load` treats checked-in as an intersection only (`AgentScope.pm:106-113`, `:25`). The conclusion "seed target must be a trusted layer" follows. |
| `.cwf/tool-check/` absent from this repo | **Correct** (directory does not exist). |
| Contradiction/duplication with DD2, DD5 | None found. The rule-id paragraph is a pointer to DD2, not a second statement of it. |

## Findings

**1. "The user must first discover an undocumented path" is false, and the doc it overlooks is one DD2 already schedules for amendment.**
`.cwf/docs/tool-check-rules.md:60-62` documents the three layer paths generically as `~/.cwf/tool-check/<plugin>/settings.json`, `{repo}/.cwf/tool-check/<plugin>/settings.json` and `.../settings.local.json`, and `:22` names `agent-scope/` as this plugin's directory component. The path is documented. What is actually true — and stronger — is that `:96` tells the user the **opposite**: "(`.cwf/scripts/command-helpers/tool-check-seed`); do not hand-edit the files." So the gap is not discovery, it is that the shipped spec actively discourages the only route DD2 leaves open, and the Component Overview already lists `:91-96` for amendment for exactly that reason.
*Do*: reword DD15's second paragraph to "documented at `.cwf/docs/tool-check-rules.md:60-62`, but `:96` instructs the user not to hand-edit, and no tooling authors the file" — and cross-reference the Component Overview amendment rather than restating the gap independently. As written, DD15 mis-describes an existing surface and reads as if a fifth doc amendment were needed.

**2. The `bash/` hardcoding count is wrong, and it is now wrong in two places.**
DD15 limit 1 and DD2's Build-cost row both say "five places", while DD2 enumerates six sites. The actual count in `.cwf/scripts/command-helpers/tool-check-seed` is **seven** path sites across four subs: `ensure_parent` (`:122`), `effective_active` (`:164`, `:167`, `:169`), `cmd_seed` (**two** — `:177` checked-in and `:178` project-local), `cmd_toggle` (`:210`); plus the header comment `:16-17`. Neither mention carries a `path:line` citation, against `docs/conventions/cross-doc-references.md` § "Citation precision", which is how the miscount survived a revision.
*Do*: say "seven hardcoded `bash/` path sites across four subs (`tool-check-seed:122`, `:164`, `:167`, `:169`, `:177`, `:178`, `:210`)" in DD2, and have DD15 point at DD2 rather than restate the number.

**3. The handoff names the helper but not the two shipped surfaces that expose it, so "no second hardcoded plugin path" under-scopes its own limit.**
`tool-check-seed` is not reachable by a user directly: `.claude/skills/cwf-config/SKILL.md:58` documents `tool-check-seed <on|off|seed>` and `.claude/skills/cwf-init/SKILL.md:149` runs `tool-check-seed seed` as the init opt-in. A successor that generalises the helper to take a plugin name has to move all three, and Task 253's own limit is really "no seed surface for `agent-scope` anywhere" — which is what Validation's new checkbox should say. As written the checkbox ("`tool-check-seed` is not modified, no layer file is written") would be satisfied by `f-` adding an `agent-scope` branch to `/cwf-config`.
*Do*: name `.claude/skills/cwf-config/SKILL.md:58` and `.claude/skills/cwf-init/SKILL.md:149` in limit 1 as part of the same surface the successor inherits, and widen the Validation checkbox to "no `agent-scope` seed or toggle surface is added in `f-`, in the helper or in either skill".

**4. Minor — limit 2 drops DD5's trust restriction.**
"`exempt-agents` and the activation key are read from this plugin's own layer files via the generic path resolver" is true of the resolver but loses DD5's binding constraint: `exempt-agents` is read from **trusted layers only** and the checked-in layer does not participate at all (`c-design-plan.md` DD5, Constraints). A reader taking DD15 as the summary would conclude checked-in participates.
*Do*: add "trusted layers only, per DD5" to that sentence.

Recorded so it is not re-raised: DD15 does not duplicate DD2's rule-id contract (it cites it as the successor's enabler, which is a new claim and a correct one), and the trust-asymmetry argument is the load-bearing part of DD15 and it checks out against both plugins' load paths. Alignment set: 17 entries, `dropped: 0`, `defects: 0` — no degradation to declare.

```cwf-review
state: findings
summary: DD15's three verifiable structural claims (plugin-generic `layer_paths`, checked-in seed target, deny/allow asymmetry) all check out against the code, but two factual statements do not: the layer path is documented at `.cwf/docs/tool-check-rules.md:60-62` rather than undocumented — the real obstacle is `:96` telling users not to hand-edit, which DD2 already schedules for amendment — and the `bash/` hardcoding is seven path sites across four subs, not the "five places" DD2 and now DD15 both assert without a `path:line` citation; the forward-handoff also names only the helper and not the two shipped surfaces that expose it (`cwf-config/SKILL.md:58`, `cwf-init/SKILL.md:149`), so the new Validation checkbox under-scopes its own limit; limit 2 drops DD5's trusted-layers-only restriction on `exempt-agents`
```