<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 303.5
     Window start: a16614483992f4f0f14776a2a4da94e0ba7312d1   Run key: a16614483992-1793495005
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Best-practice review (requirements) of /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/b-requirements-plan.md

**What I checked:** every rule file in /home/matt/analysis/requirements-best-practice/best-practice-analysis/ (quality-criteria, precision, requirements-versus-design, software, domain-properties, flow, elicitation). I treated GLOSSARY and BIBLIOGRAPHY as reference material, not rules. I listed the perl directory. It covers implementation, and the plan's only Perl content is the core-modules / `use utf8;` constraint, which fits it. I left out golang, postgres and claude-code because this is a requirements plan for a Perl gate rule. Every listed source could be read. The changeset contains only this plan file; the other 19 paths were excluded under `plan-reviews/**`, so there is no code to review.

**Last round's findings:** all three were applied, and I checked them against the current file:
- the fork refusal (FR2), the unreadable-epoch refusal (FR4) and today's refusals (FR5) now each have an AC;
- the unreadable-epoch refusal now has its own requirement (FR4);
- the NFR4 fail-closed rule is gone, and FR1 has an AC for a waiver on a round-less side chain.

**Findings**

1. **Four rules still have no acceptance criterion, so AC1 passes them untested.** AC1 is defined only by the per-FR ACs. Sources: `quality-criteria.md` § Check Each Requirement Against Five Criteria (Verifiable) and `software.md` § Derive Tests From the Requirement.
   - **FR8** lost its only AC this round. Nothing tests that a waiver-only phase (`none`) or an all-migrated phase (`migrated`) still gets today's rule.
   - **FR2's revisit-stop rule** has no AC. A revert can make records link in a cycle (tree A, then B, then A again). Without a test, a walk that never terminates would go unnoticed.
   - **FR6's "unprobeable" latest round** has no AC. Only the declined case is tested.
   - Fix: add one AC each. For FR8: a waiver-only phase, and an all-migrated phase, each closes or refuses exactly as it does today. For FR2: records whose linkage forms a cycle, and the walk ends with a defined verdict. For FR6: an unprobeable latest round beside a passing older chain refuses.

2. **FR4's reach is ambiguous against FR1 and FR6.** Source: `quality-criteria.md` (Unambiguous test).
   - FR4 says "a run key whose epoch cannot be read refuses closure", without saying whose. If that means any record in the phase, it conflicts with FR1 ("every other record neither satisfies nor blocks"). It also conflicts with FR6, under which an older aborted declined round is ignored. That round has a run key, and it could be the unreadable one.
   - FR4 names "a waiver" as the owner's way out. But FR3 places a round waiver "where the round it names stands", and a round whose epoch cannot be read cannot be placed, so two readers can disagree on whether the waiver clears the refusal.
   - Fix: say whether FR4 applies to every round in the phase (latest cannot be chosen when any epoch is unreadable) or only to rounds on the latest chain. Say whether FR6's ignored declined rounds are exempt. Say which waiver clears the refusal. Add an AC for each case you decide.

```cwf-review
state: findings
summary: the waiver-only and migrated-phase fallback, the cycle-stop rule and the unprobeable-latest refusal still have no acceptance tests; the unreadable-timestamp refusal does not say whether an off-chain or ignored aborted round triggers it, or which waiver clears it
```