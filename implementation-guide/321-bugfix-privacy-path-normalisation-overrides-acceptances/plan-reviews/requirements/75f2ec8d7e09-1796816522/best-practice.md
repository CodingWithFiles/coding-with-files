<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 321
     Window start: 75f2ec8d7e09341b04ab8e06f49ea81d64492823   Run key: 75f2ec8d7e09-1796816522
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; same as robustness-3; forms are defined by spelling and `./…` passes through (Correct)
- best-practice-2: applied — minor; FR1 keeps only what a fresh install records; the home and no-shell rules live once in NFR4 and "existing records are not rewritten" moves to Constraints (Simple)

I checked the plan against the requirements best-practice set (`quality-criteria.md`, `requirements-versus-design.md`, `domain-properties.md`, `software.md`, `precision.md`). All of them were readable. The `software-design` and `perl` sources apply to design and implementation, not to a requirements plan. The `golang`, `postgres`, `agentic-saas` and `claude-code` sources don't apply to this task, which is Perl and Bash with no database. I cite the sources by file name inside the requirements set, so their absolute locations, which sit under a home directory, stay out of this committed report.

**Last round's four findings were all applied, and I checked each against the current file.** There is now a Terms section. A source inside the consumer's repo or the scratch parent is stated as unsupported and falls under FR5. NFR3 is gone, and NFR4 now states the need. NFR1 is gone.

**The changeset's only non-plan path is `.privgrep-allow`.** It adds glob acceptances over this round's report files. Nothing in the best-practice set covers it, so it is left to the privacy and security lenses.

**What is sound:**
- Every FR traces to an AC.
- FR3 and FR7 state their premises as facts about the world. I confirmed the FR7 premise in code: `.cwf/scripts/cwf-manage` (lines 171–175) uses `cwf_source` exactly as stored, with no expansion.

## Findings

1. **The "unresolvable form" term is defined by what the privacy step did, not by what the stored value looks like, so a leading `.` can be read as FR4 or as FR5.**
   - The term covers "a value whose leading location the normalisation replaced", and one of the listed placeholders is `.` in place of the repo root.
   - Whoever reads the record later sees only the stored text. They cannot tell whether a leading `.` came from that replacement or was a relative path the user gave.
   - The installer records `CWF_SOURCE` exactly as given (`scripts/install.bash:468`), so a relative local source such as `./cwf` can be stored today. FR4 says to use it unchanged; the term says to fail it under FR5.
   - The other placeholders (`{homedir}`, `<repo>`, `<scratch>`, `/tmp/claude-{uid}`) are told apart by their spelling, so this is the one ambiguous case.
   - This fails "Unambiguous" (`quality-criteria.md` § "Check Each Requirement Against Five Criteria"). It also conflicts with "a designation refers to the world, not to a record of it" (`domain-properties.md` § "Write Down What Each Term Means in the World").
   - Fix: define each unresolvable form by its spelling, and say which requirement a leading `.` or `./` falls under. Alternatively, state as a fact that relative sources are unsupported.
   Grade: Correct, minor

2. **FR1 combines four concerns, and two of them repeat NFR4.**
   - FR1 covers four things:
     - what a fresh install records;
     - which home is used (the user database's, never the environment);
     - that the value is never evaluated by a shell;
     - that existing records are not rewritten.
   - NFR4's first bullet already says that the home must agree with the privacy step's and that no shell expansion happens, on either side.
   - Saying it in two places means the two can drift apart. It also makes FR1 fail "Singular" (`quality-criteria.md` § "Split Compound Requirements").
   - Fix: keep the home rule and the no-shell rule only in NFR4, and leave FR1 as the recorded-value requirement. Make "existing records are not rewritten" a requirement of its own, or move it to Constraints next to the existing "keeps the recorded `cwf_source`" line.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: a leading "." in the recorded source can mean either the rewritten repo root (fail) or a user's relative path (pass through), because the term is defined by provenance not spelling; FR1 bundles four concerns and repeats NFR4's home and no-shell rules
```