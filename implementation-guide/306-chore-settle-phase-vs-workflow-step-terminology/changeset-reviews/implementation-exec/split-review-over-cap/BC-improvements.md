## Improvements review: Task 306, part B+C (tests and non-production files)

## Findings

1. `make_task` in `t/phase-stems.t` re-implements `CWFTest::Fixtures::create_task_chain` (with `local $CWFTest::Fixtures::CHAIN_VERSION = '2.2'`). (R3)
2. `glob_skills` in `t/phase-stems.t` hand-rolls a listing that `glob("$ROOT/.claude/skills/cwf-*/SKILL.md")` does in one line. Minor. (R3)
3. The old-name rule is restated in five docs (glossary, versioning-standard, CWF-PROJECT-SPEC twice, design-alignment), and the removal backlog entry names none of them. Drop the CWF-PROJECT-SPEC checklist parenthetical; add the doc mentions to the backlog entry. (R2)

Outside this lens:
- `t/security-review-changeset.t` ~1384: `qr{...[^<newline>]*--phase(?!-stem)\\b}` cannot fail (literal `\\b`, a literal newline in the class).
- `t/round-limit.t` TC-9 comment says "old name `phase_config`".
- `t/taskcontextinference.t`: hash-key spacing lost (`phase =>'…'`).
- `t/security-review-changeset.t`: `TC-WFSTEP-ACCEPT` not renamed.
- `phases.md` "Per-step guidance" / `## Steps`; the `task-type-inference.md` "Step" column header.

```cwf-review
state: findings
findings: 3
summary: new test fixture re-implements create_task_chain and a one-line skills glob; old-name alias rule restated in five docs the removal backlog item does not list
```
