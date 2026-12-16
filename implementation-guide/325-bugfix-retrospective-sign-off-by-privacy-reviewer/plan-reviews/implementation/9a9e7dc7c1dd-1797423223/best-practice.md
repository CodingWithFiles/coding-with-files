<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 325
     Window start: 9a9e7dc7c1dd68968ec2f6e3776777364d7e76fa   Run key: 9a9e7dc7c1dd-1797423223
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; resolved by removal with the cutover (Correct)
- best-practice-2: backlog — minor; out of scope once the cutover is dropped; BACKLOG "Dead cutover keys and cache after Task 324" (Simple)
- best-practice-3: applied — minor; resolved by removal: the migration is not edited (Correct)

I reviewed d-implementation-plan.md against the listed best-practice sources. All of the listed directories could be read. The relevant ones were perl-best-practices (subroutines.md, error-handling.md) and software-design-best-practice (simplicity.md, interfaces.md). The golang, postgres, agentic-saas and product-development sources do not apply: the plan only touches Perl and docs. I also compared the plan against the current code in TaskState.pm and c- D7.

Overall the plan is consistent with these sources:
- `keeps_rounds` dies when neither `num` nor `pre_cutover` is given. That is strict and fails closed, as interfaces.md asks ("Be strict at an interface").
- An invalid cutover value falls back to the shipped default, which matches the existing `_configured_cutover` rule (a typo cannot switch a gate off).
- A new `cutover_gates()` table replaces cwf-manage's hand-kept two-key list, so one place lists what is wired together (simplicity.md).

There are three minor gaps.

## Findings

1. **The floor's location is unspecified, so the validate note may not see it**
   The plan says a value below `PRIVACY_LENS_CUTOVER` is invalid and the default applies, and that `cutover_for($key)` returns "the configured value, else the default". It does not say where the floor check goes. Today `_configured_cutover` (TaskState.pm:249–261) is documented as "the one validity rule, shared by the gate and the validate note", and `cutover_unconfigured` (used by cwf-manage:1482) reads it. If the floor goes only in `cutover_for`, then a below-floor value is rejected by the gate but treated as valid by the validate note, so nothing tells the adopter the gate ignored their setting. Sources: interfaces.md § "Be strict at an interface…" (reject loudly), and simplicity.md § "Make data flow and dependencies explicit". Fix: say in Step 1 that the per-key floor goes inside `_configured_cutover`, and add a test that a below-floor value produces the validate note.
   Grade: Correct, minor

2. **The cutover cache is declared but nothing reads it**
   c- D7 says to read the new key "through `_configured_cutover` (… the existing validity rule and cache)". But `%_cutover_cache` (TaskState.pm:247) is declared and never read. The comment above it, "The effective cutover for $key: the project's own, else CwF's", describes a sub that no longer exists. The new `cutover_for` is that sub. The plan does not say whether `cutover_for` will use the cache or whether the cache and its stale comment will be removed. Source: simplicity.md § "The Best Part Is No Part". Fix: put `cutover_for` under that comment, and either have it use the cache or delete the cache. Deleting it loses nothing, since nothing reads it today.
   Grade: Simple, minor

3. **The migration script is missing from Files to Modify, so its hash may not be refreshed**
   Step 1 says to update "the migration with `pre_cutover => 1`". The only migration that calls `keeps_rounds` is `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (line 482). That file is not in Files to Modify, and the script-hashes.json item covers only "every hashed file above". If the file changes but its sha256 is not recorded, `cwf-manage validate` fails. Sources: simplicity.md § "Make data flow and dependencies explicit" and software-design traceability.md (a step should trace to a listed change). Fix: add the migration script to Primary Changes so its hash is refreshed with the rest.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: cutover floor location unstated so validate note may miss a rejected value; cutover cache has no reader; migration script edited but not listed for hash refresh
```