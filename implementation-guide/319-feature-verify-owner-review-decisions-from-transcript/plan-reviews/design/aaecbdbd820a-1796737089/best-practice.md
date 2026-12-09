<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 319
     Window start: aaecbdbd820a847bbf90e5d5057ea7bcb0988845   Run key: aaecbdbd820a-1796737089
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — the exemption is dropped (the reviewer's simpler option); auto-memory is written through Edit/Write, which the `*.jsonl` denies leave open (Correct)

I reviewed `./implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/c-design-plan.md` (design) against the sources in the bp context file.

**Sources used:** software-design `interfaces.md` and `decisions.md`; claude-code `security-design.md`. Every source I used was readable. The golang, postgres, agentic-saas, product-development and requirements sources don't apply to a Perl helper design. For the finding below I also checked the current rule code in `./.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm`.

**Previous round.** That report's marker names this lens. Both of its findings are applied in the current file:
- D6 now seeds `**/*.jsonl` only and leaves auto-memory writable.
- D4 step 1 refuses when `HOME` differs from the password-database home. D6 records that check as the assumption its coverage rests on.

The requirements-phase finding (decline vs error) stays resolved in D4 step 7 and D9.

**Changeset.** The only path in scope is the plan file, so there was no code to check against the changeset rubric. `plan_source_history` was refused on path shape, and nothing below depends on it.

The other changes this round are consistent with the sources:
- D3 makes `--question` and `--dialog` refuse route flags, with a test for each combination. That follows `interfaces.md` § "Be Strict at an Interface From the First Release".
- D10 has the recorder stage the owner-route script itself, with every argument single-quoted.
- D12 makes one "answered" rule that the hook and the verifier share.

## Findings

1. **The new auto-memory exemption in D6's Bash rule makes a transcript nameable through `memory/..`**
D6 now denies an agent Bash call that names `~/.claude/projects` "unless the name continues into `<key>/memory/`". TrustFiles matches the command text as written and never normalises the path (see `_home_re` and `verdict` in the file above). A path that enters `memory/` and then climbs back out with `..` lands on the transcript, but as written it continues into `memory/`, so the exemption lets it through. So does a symlink created under `memory/`. That is a new evasion, created by the exemption itself. It is not the "name only as written" limit D6 inherits from Task 317: that limit is about shell expansion, while this one is a literal path the rule reads and then waves through. `security-design.md` § "Deny Rules Protect What Allow Rules Cannot Enumerate" warns that path-based controls fail through exactly this kind of indirection. `interfaces.md` § "Be Strict at an Interface From the First Release" asks for the strict reading at the boundary.
Fix: exempt a match only when the whole path token after `memory/` has no `..` component. Test the rule against each match in the command separately, so one exempt name cannot carry another along. If that is not worth the complexity, drop the exemption: auto-memory writes go through Edit/Write, which the narrowed `*.jsonl` deny already leaves open. Either way, add a test for the `memory/../` case.
Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: the new auto-memory exemption in the transcript Bash deny matches on the written path, so naming a transcript through the memory directory with a parent-directory step passes the rule
```