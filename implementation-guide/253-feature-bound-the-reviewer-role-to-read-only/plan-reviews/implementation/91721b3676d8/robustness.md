<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 253
     Plan revision: 91721b3676d8e85a69151281e9705c3c772fd42c   Run key: 91721b3676d8
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- **1. Step 2 closes one of three routes to the session-wide lockout, and Step 4 walks a
  second**: **applied.** Verified independently: `normalise_verdict`
  (`.cwf/lib/CWF/ToolCheck.pm:419-427`) converts any `incomplete` to `deny` under closed
  disposition with no payload in scope, and the `unless ($done)` branch at
  `pretooluse-bash-tool-check:345-358` reaches it for `matcher-raised` and
  `budget-exhausted` — entirely separate from the `$lerr` branch at `:364-366` that Step 2
  fixes. Step 2 now states both uncontained routes plainly and records the general fix as a
  **sixth owner decision**, because scoping the conversion means editing files `c-` declares
  unchanged. Two mitigations recorded honestly: dropping the probe pass removes the per-call
  work this plan was adding inside the alarm, which reduces the budget route without
  eliminating it; and `matcher-raised` remains bounded only by a discipline, which is not a
  bound.
- **2. Step 2's remedy is wider than the failure it contains, and its own precedent argues
  against it**: **applied, and it reverses revision 2's design.** The blanket subagent deny is
  gone. The reasoning is decisive: a dropped trusted layer narrows the rules, reverts
  activation to `enforce`, and bounds *more* agents — every consequence already falls toward
  the bound, and a non-matching command still denies on the ordinary path. The blanket deny
  bought no safety and converted a typo into a whole-session subagent Bash outage on the file
  Step 9 now instructs users to author. The precedent citation was also wrong in the way the
  reviewer says: `AgentScope.pm:86-102` drops the layer and denies nothing extra, so revision
  2 cited it while doing the opposite. That is now recorded.
- **3. The ordering of the new gates is unspecified**: **applied.** Step 2 pins the full order
  with a reason per position, and Steps 4 and 5 cross-reference it. The reviewer's argument
  decided the placement of `exempt-agents`: an exempt agent must keep working *especially*
  when the config is broken, because that is when an operator most needs an unbounded agent
  to repair it.
- **4. `exempt-agents` replace-semantics silently widen when the narrowing layer fails to
  parse**: **applied.** `trusted_layers:189-193` drops a layer whose `decoded` is undef, so an
  unparsed layer is invisible rather than empty and a typo'd project-local `[]` falls back to
  a wider set. That is a failure away from the bound on the highest-value key — the exact
  direction the replace-vs-union bullet exists to prevent. Rule added: if any trusted layer
  failed to load, `exempt-agents` resolves to the empty set.
- **5. Drop-to-empty is still an undecided failure direction**: **applied.** Revision 2 said
  "decide and record", which deferred to `f-` whether the control fails open or closed. Now
  settled in the plan: a set non-empty before the lint and empty after is not the same state
  as a genuinely empty configuration, does not share `:188`'s abstain, and denies with its own
  reason. The reviewer's route to it via Step 8 item 3b's shadowed bodies is recorded, along
  with why the "every DEFAULT_RULES entry survives its own lint" test does not cover it.
- **6. The permit↔instruction-text coupling has no recorded home**: **applied.** Step 9 now
  records it where the invocation form is authored, and Step 10 carries a regression asserting
  the instructed command string matches the shipped permit. The misdiagnosis argument is what
  earned it: the symptom is a fleet of reviewers reporting "check not performed", which reads
  as reviewer behaviour rather than a broken permit.

Read the plan, the prior-lens design report, and the source it cites (`AgentScope.pm` whole, `ToolCheck.pm:100-166,179-357,413-438`, `pretooluse-bash-tool-check:320-368`, `shell-hygiene.md` § "Launch subagents from the project root").

**Prior-lens marker confirmed**: `Reviewer: robustness / Plan type: design` — mine. Its five design-phase findings are all visible in this implementation plan (DD6's `enforce` made conditional on the pressure valve at Step 6; DD2 id-stability at Step 3; DD7 item 3b shadowed-default at Step 8; the `f-` prohibition as concrete assertions at Step 9). None dropped. My own round-1 findings on revision 1 of *this* file are also applied — intersection-not-subtraction (Step 3), drop-to-empty (Step 4), over-cap deny reason (Step 4) — with one residual noted at finding 4 below.

Verified independently: `trusted_layers` (`ToolCheck.pm:189-193`) selects by *name*, so Step 5's claim that it excludes the new `embedded` provenance holds; `resolve_activation` (`:322-357`) likewise keys on named provenances, so Step 3's second interaction check holds.

---

**1. Step 2 closes one of three routes to the session-wide lockout, and Step 4 walks a second one.** `normalise_verdict:419-427` turns **any** `incomplete` into a deny under `failure_disposition => 'closed'` — `config-unreadable`, `config-unparseable`, `matcher-raised` *and* `budget-exhausted` alike — with no payload in scope, so `is_subagent_call`'s abstain never runs for any of them. Step 2 only removes `$err` from `AgentScope::load`, i.e. only the `$lerr` branch at `pretooluse-bash-tool-check:364-366`. The `unless ($done)` branch at `:345-358` is untouched and reaches the identical outcome. Step 4 notices half of this ("a `die` becomes `matcher-raised` and lands on the same session-wide deny Step 2 exists to prevent") and answers it with a *discipline* — "the pass must be total" — not a bound; `budget-exhausted` is not mentioned anywhere in the plan, and Step 4 adds the first per-call work in this plugin that is not a handful of `=~` (a character walk per pattern plus examples × 7 suffix probes, on every Bash call, inside the alarm). Step 2's "Keep the change inside `AgentScope.pm`. The hook's hot path is not modified." is what forecloses the general fix. **Action**: either scope the `incomplete → deny` conversion itself so a fail-closed plugin's incompleteness cannot deny an out-of-scope caller (the containment belongs at `evaluate_plugin`/`normalise_verdict`, where all four kinds pass), or state explicitly in Step 2 that `matcher-raised` and `budget-exhausted` remain uncontained and that arming the plugin ships those two routes knowingly.

**2. Step 2's remedy is wider than the failure it contains, and its own cited precedent argues against it.** Step 2 has `verdict()` deny *every* in-scope subagent call when a trusted layer failed. Work through what a failed trusted layer can actually cost, given `load()`'s structure: a lost `rules` block narrows the allowlist; a lost `activation` reverts to `ACTIVATION_DEFAULT`, which after Step 6 is `enforce`; a lost `exempt-agents` (Step 5) bounds *more* agents. Every consequence of simply dropping the layer already falls toward the bound — the non-matching command denies through `DENY_REASON` on the ordinary path. The blanket deny buys no additional safety and converts "some subagent commands still work" into a whole-session subagent Bash outage, reachable from one hand-edited typo in the file Step 9 now *instructs* users to author. That is the same hazard Step 2 was written against, narrowed from all agents to all subagents rather than removed. Note also that Step 2 says "This is the treatment `load()` **already gives** checked-in layer failures at `:86-102` … Extend the same reasoning; do not invent a second rule" — but `:86-102` drops the layer and denies *nothing* extra. **Action**: record the failure, drop the layer, let the allow-on-match path run, and augment the deny reason to name the unparseable layer when `load_failures` is non-empty. If the blanket deny is kept deliberately, the justification has to be something other than the `:86-102` precedent, which is the opposite treatment.

**3. The ordering of the new load-failure deny against the three existing abstain gates is unspecified.** `verdict()` currently gates in order: `is_subagent_call` (`:181`), empty-allowlist lockout guard (`:188`), no-command (`:194`). Step 5 inserts an `exempt-agents` abstain; Step 2 inserts a load-failure deny. Neither step says where. If the load-failure deny precedes the exemption check, then `general-purpose`/`Explore`/`Plan` — the delegation paths `DEFAULT_EXEMPT` exists to keep working — go dark precisely when the config is broken, which is when the operator most needs an unbounded agent to repair it. If it precedes the lockout guard, an install with an empty effective set denies rather than abstaining, inverting `:185-188`. **Action**: pin the gate order in Step 2 (and cross-reference it from Step 5), with a test per ordering claim.

**4. `exempt-agents` replace-semantics silently *widen* the exemption set when the narrowing layer fails to parse.** Step 5 correctly pins that the highest-precedence trusted layer carrying the key replaces `DEFAULT_EXEMPT` wholesale, and that project-local must be able to narrow user-global. But `trusted_layers:189-193` drops any layer whose `decoded` is undef — an unparsed layer is invisible, not empty. So a project-local `{"exempt-agents": []}` that acquires a typo silently falls back to whatever user-global lists, or to `DEFAULT_EXEMPT`. That is a failure *away* from the bound on the highest-value key, which is the direction Step 5's own replace-vs-union paragraph exists to prevent. **Action**: state the failure direction for `exempt-agents` under a parse failure explicitly — a failed higher-precedence trusted layer must not restore a wider lower-precedence set — and add it to Step 5's test list beside the narrowing case.

**5. Drop-to-empty is still an undecided failure direction, and Step 8 item 3b names a concrete route to it.** Step 4's bullet says "Decide and record whether this is distinguishable from a genuinely empty configuration" — that defers to `f-` the question of whether the control fails open or closed, which is the one thing an implementation plan should settle. It is no longer theoretical: by `merge_rules` id precedence (`ToolCheck.pm:111-126`), a trusted layer carrying bodies under the embedded ids replaces every default (this is exactly Step 8 item 3b's shadowed-default case); if those bodies then fail the Step 4 lint, every entry drops, `rules` is empty, `:188` abstains, and the plugin is silently disarmed under `enforce`. Step 4's "every `DEFAULT_RULES` entry survives its own lint" test does not cover this, because the surviving entries are not the shipped ones. Step 8 flags the shadowing and Step 4 flags the drop-to-empty, but nothing connects them, and `--check` is opt-in. **Action**: decide the disposition in this plan — an all-dropped set that was non-empty before the lint is not the same state as a genuinely empty configuration and should not share `:188`'s abstain.

**6. The permit↔instruction-text coupling has no recorded home, unlike the permit↔CLI coupling.** Step 7 states the working-directory dependency ("a repo-relative helper path matches only because `shell-hygiene.md` § 'Launch subagents from the project root' guarantees the cwd") as a consequence, and Step 9 records the CLI coupling in `cwf-markdown-reader.md` per correction 1. But the permit is equally coupled to the *invocation form* written in the agent-facing instructions — `cwf-agent-shared-rules.md:25-27` and `subagent-tool-selection.md` — and that convention section is advisory ("confirm your cwd is the working-tree root"), not enforced. Rewording those instructions to an absolute path, or one flow fanning out from a subdirectory, denies every reviewer helper call at once; the observable symptom is a fleet of reviewers reporting "check not performed" under Step 9's DD14 clause, which reads as reviewer behaviour rather than as a broken permit. **Action**: Step 9 should record the coupling where the invocation form is authored (same treatment correction 1 gives the CLI), and Step 10 should carry a regression asserting the exact instructed command string matches the shipped permit.

Sound for this lens: Step 3's narrowing-asymmetry comment and the `:188` reachability note; Step 4's `$@` discipline, the do-not-pre-compile reasoning, the recompute-`inert` bullet and the conformance cases (a false positive here is a permanent silent denial, and they are the only thing pinning the boundary); Step 8's refusal to weaken the never-pipe warning; Note 2's refusal to make an empty changeset an error.

```cwf-review
state: findings
summary: the fix that stops one broken config file from denying every command in the session only covers one of the three ways that state is reached, and the new load-time pattern checker walks a second; the fix is also wider than needed, turning a single hand-edited typo into a total outage for every delegated agent; the exemption list silently grows when the file that was meant to shrink it fails to parse; and an all-patterns-rejected outcome still leaves the protection silently switched off with the decision deferred to the implementer
```