<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 310
     Window start: 708f1e39488b25d3eb957aa999860b6bea61e5fc   Run key: 708f1e39488b-1794948386
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — FR3 says the helper's own stderr line is checked; the next step is the skill's appended abort line; NFR2 folded into FR3.
- best-practice-2: applied — the `CWF::IO` `$why` parenthetical moved from FR3 to the c- Open Decisions.
- best-practice-3: applied — FR2's AC adds missing-file and FIFO cases.

Best-practice review, round 2: `/home/matt/repo/coding-with-files/implementation-guide/310-bugfix-cwf-init-fails-on-symlinked-rules-and-base-path/b-requirements-plan.md` (requirements)

**Scope.** I could read and enumerate all six source directories listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-310/best-practice-context-plan.out`. I reviewed against the requirements set and read `quality-criteria.md`, `requirements-versus-design.md`, `domain-properties.md`, `precision.md` and `software.md` in full. The golang and postgres sources do not apply. The claude-code sources cover skills, hooks and CLAUDE.md, none of which this plan changes. The perl sources are implementation-level, and the plan already carries their relevant constraints (core modules only, `use utf8;`). The changeset contains only this plan file, plus files excluded as review reports or template stubs, so there is no code to check.

**Round-1 findings, checked against the current file.** All three were applied.
- NFR1 now says that no performance requirement applies. NFR2 has an AC.
- The link bound is now an observable FR2 case (a link pointing outside the repo is refused). The exemption rule is now under Constraints.
- The Domain Facts section records the clone-layout check and lists each laydown source. I spot-checked `scripts/install.bash`: line 202 is `ln -s "../../$source_dir/$name"`, and lines 268 and 353 lay `.cwf-rules` as regular files with the rules as links. Both match FR6 and the Domain Facts.

The FR4 table is a good fit for "one case per row". It also closes the fail-open path for a config that is malformed or unreadable.

## Findings

1. **NFR2's "next step" can be read two ways.** NFR2 says every new or changed error line must name a next step "in the shape of" the cwf-init abort line. But that abort line (`.claude/skills/cwf-init/SKILL.md:108`) is added by the skill after it relays the helper's stderr; the helper does not print it. Reader A: the line the skill already appends supplies the next step, so the helper's own messages need none. Reader B: every helper error line must carry its own remedy. The AC ("asserted on the FR2 cases' messages") does not say which, so a test author must choose.
   - Source: `quality-criteria.md` § "Check Each Requirement Against Five Criteria" (Unambiguous).
   - Action: say which text is checked: the helper's stderr line alone, or the stderr the user sees once the skill appends its line.

2. **FR3 names the mechanism inside the requirement.** FR3 says the cause is "taken from the read's own failure reason (`CWF::IO`'s `$why`)". That is a code structure. The observable requirement is already there: the message names the manifest path and a specific cause, and never an empty digest. Reusing `CWF::IO`'s reasons is a sound design choice, and the misalignment lens asked for it, but writing it into the FR fixes it before c- weighs it. The FR would then need rewriting if c- chooses the "verify in place" option, which might not go through that read at all.
   - Sources: `software.md` § "Name No Technology Unless It Is the Requirement"; `requirements-versus-design.md` § "State the Problem, Never the Solution"; `precision.md` § "Constrain to the Cusp".
   - Action: drop the parenthetical from FR3 and record "reuse `CWF::IO` failure reasons" as a c- constraint under Open Decisions.

3. **FR2's AC does not cover every class FR2 refuses.** FR2's third bullet refuses a source that is "missing", "a dangling link", "not a regular file (directory, FIFO)" or "not readable". The AC lists six cases, but none is a plain missing file (no entry at all, which is different from a dangling link) and none is a FIFO. A refusal class with no case cannot be shown to work, and this bullet replaces today's warn-and-skip, which is exactly where a missed path would quietly exit 0.
   - Source: `quality-criteria.md` § "Check Each Requirement Against Five Criteria" (Verifiable).
   - Action: add a "missing file" case to FR2's AC. Either add a FIFO case or drop "FIFO" from the bullet, so the rule and its AC list the same classes.

```cwf-review
state: findings
findings: 3
summary: the next-step wording in the error-message requirement can mean the helper's line or the skill's appended abort line; one requirement names an internal module's failure variable; missing-file and FIFO refusals have no test case
```