<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 331
     Window start: 499fd6d82f9f10ecc35c091e5472688497e59604   Run key: 499fd6d82f9f-1797838320
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; Simple: FR1 drops the internal ordering and keeps its three observable bullets; FR3 drops "once per run", which NFR1 carries as a cost bound; NFR3 states one implementation per behaviour without naming the pieces, as misalignment-1.
- best-practice-2: applied — minor; Correct: FR3 states that a commit or tag changed only in its identity gets a new name and existing name remapping applies to it, so AC4 traces to a requirement.
- best-practice-3: applied — minor; Simple: the `identity` report line moves to FR3, FR4 keeps only the stops, and FR7 keeps the command-line and output rule, ORIGIN staying with NFR5.
- best-practice-4: applied — minor; Simple: NFR2 drops "and what to do"; every stop already ends with the tool's discard-and-run-again line, so AC2's "with its cause" is the whole test.

Best-practice review of `./implementation-guide/331-feature-add-refs-and-identity-options-to-history-scrub/b-requirements-plan.md` (requirements).

I could read all nine listed source directories. The requirements set (`quality-criteria.md`, `requirements-versus-design.md`, `precision.md` under `~/analysis/requirements-best-practice/best-practice-analysis/`) is the one that applies. The golang, postgres and agentic-saas sources do not apply to a Perl CLI with no database. The perl, claude-code, software-design and product-development sources give nothing a requirements phase needs here beyond what the requirements set already covers.

Overall the plan is strong. Each FR has an AC, FR6/AC7 sets its threshold against a recorded baseline (the Baseline Commit), the stops are verifiable, and the user stories name a user and a goal. Four findings remain.

## Findings

1. **Design decisions written into FR1, FR3 and NFR3**
   - FR1 fixes the internal order: excluded objects are gone "before the acceptance check, the history pre-scan and the old-object index read it". FR1's three bullets already state what must be observable: an excluded finding is not reported, excluded objects are absent, and a hex name is treated as unknown.
   - FR3's "each distinct value is redacted once per run" is a means of meeting NFR1.
   - NFR3 names which existing pieces to reuse (clone pinning, text redaction, report).

   Source: requirements-versus-design.md § "State the Problem, Never the Solution", and precision.md § "Constrain to the Cusp". Any of these choices could change in c- design and force a rewrite of b-. Fix: drop the ordering clause from FR1 and the once-per-run clause from FR3 (NFR1 already carries the cost). Restate NFR3 as the need, "one implementation of each behaviour", and leave the named pieces to design.
   Grade: Simple, minor

2. **AC4 tests a behaviour no FR states**
   AC4 requires that a document quoting a commit changed only by its identity names the new commit. That is the existing hex-name remapping applied to identity-only rewrites. No FR says so, and FR3 only says object names inside the identity are not remapped. Source: quality-criteria.md § "Check Each Requirement Against Five Criteria" (verifiable: an acceptance criterion belongs to a stated requirement). Fix: add one sentence to FR3: a commit or tag whose only change is its identity gets a new name, and existing name remapping applies to it.
   Grade: Correct, minor

3. **FR7 and FR4 are compound**
   - FR7 bundles three concerns: no private text on the command line, no term in any output, and ORIGIN never changed. ORIGIN is restated in NFR5, and the output rule again in NFR4.
   - FR4 bundles the malformed-identity stop with the report's `identity` listing.

   Source: quality-criteria.md § "Split Compound Requirements". Each concern is tested, and may change, separately: AC3 covers the report listing, AC5 the stop. Fix: move the `identity` report line into FR3 (or its own FR), and let FR7 keep only the command-line and output concerns, leaving ORIGIN to NFR5.
   Grade: Simple, minor

4. **NFR2's "what to do" has no acceptance criterion**
   NFR2 requires every stop message to name its cause and what to do. AC2 checks only "with its cause". Source: quality-criteria.md § "Check Each Requirement Against Five Criteria" (verifiable). Fix: either extend AC2 to check that each stop message names a remedy, or drop "and what to do" from NFR2 if it is not wanted.
   Grade: Useful, minor

```cwf-review
state: findings
findings: 4
summary: requirements fix internal ordering and reuse choices that belong to design; an identity-only commit's new-name behaviour is tested but never required; two requirements bundle separate concerns; the stop-message remedy rule has no test
```