<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 348
     Window start: 750c58d45293e941cd3da4eda2c951f88f1a0017   Run key: 750c58d45293-1798466227
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; both comments will say that a resume writes another line for the same reviewer
- misalignment-2: applied — minor; both new references become links

Misalignment review of the Task 348 changeset, phase implementation-exec, first round. Paths are relative to the repository root, because this report is committed.

**Alignment set.** 18 sources, 18 entries, 0 dropped, 1 defect: the `applies-when` of `.cwf/docs/abstractions/central-template-pool.md` is truncated. The visible part covers templates, per-type file selection and phase sets. The change touches none of these, so I judged the entry not applicable. The missing tail is still a gap in what this review was measured against.

**Entries whose condition is met**

- `.cwf/docs/conventions/hash-updates.md`: every changed file that the manifest records has its `sha256` entry refreshed in the same changeset, and no `permissions` value changes. The two changed `SKILL.md` files have no entry in the manifest. The plan lists the manifest as a supporting change, as the convention asks. I read the entries, not the digests; whether each digest matches its file is what `cwf-manage validate` checks.
- `docs/conventions/perl.md`: the changed code still reads through `read_text`, writes through `write_bytes`, and keeps `split /^/` with terminators preserved and an empty-string join. It adds no raw I/O, shell spawn or non-core module.
- `.cwf/docs/conventions/standing-requirements.md`: the requirements carry the standing block, and the design names what each decision trades.
- `.cwf/docs/conventions/tmp-paths.md`: the ledger's name, place and retention description still hold.
- `.cwf/docs/conventions/shell-hygiene.md`: the one command added to the docs, `ls -ld`, is plain and low-output.
- `.cwf/docs/glossary.md`: the launch-ledger entry is updated, and its new link to the run-attribution section uses the right anchor. See finding 1 for two comments that do not follow it.
- `docs/conventions/cross-doc-references.md`: see finding 2.

**Reuse and abstractions**

- `ledger_state` now passes on the reader's reason as `ledger-<reason>`. This matches `run_attribution`, which already returns `marker-<reason>`, and adds no second vocabulary.
- `_compact_lines` stays the one compaction routine for the ledger and the capture record, and still uses `is_run_id`. No existing helper groups lines by reviewer, so nothing is reinvented.
- `read_ledger` changes one branch and stays the only owner of the ledger grammar.
- No code under `.cwf` compares against the literal old tokens, so the new values break no consumer there.
- Replacing the copied token meanings in the two exec skills, `plan-review.md` and the classifier header with a pointer to one table follows the project's progressive-disclosure pattern.
- The tests extend the existing fixtures and helpers in the files that already cover each area.

## Findings

1. **Two comments still describe the ledger as one line, or one id, per launch**

   The glossary entry now says the ledger has one line each time a reviewer starts, and that a resumed reviewer starts again under the same `agent_id`. Two comments still state the old model:
   - `.cwf/lib/CWF/Common.pm:799-800`, above `$RUN_LEDGER_BASENAME`, says an `agent_id` identifies a single subagent launch. The changeset edits the next sentence of this same comment and leaves that one. The conclusion drawn there (ids do not collide across families) still holds, but because an id belongs to one subagent, not to one launch.
   - `.cwf/scripts/hooks/subagentstart-changeset-review-ledger:42` says one bounded line per launch, and line 5 says the hook records at launch. The hook's code rightly stays as it is, but it is the writer of the second line, so a maintainer reading it will not learn that a resume writes one.

   The task's own AC8 asks that the code comments stating this rule describe the new behaviour. Convention: `.cwf/docs/glossary.md`, the launch-ledger entry. Suggested fix: say "a single subagent" in the first, and "one bounded line per start (a resume starts again)" in the second, with the hook's hash refreshed in the same commit.

   Grade: Correct, minor

2. **New references use the section-sign form that is being retired**

   `docs/conventions/cross-doc-references.md` says to author new references as markdown links and that the section-sign form is no longer preferred for any case. The changeset adds two new ones, both pointing at the run-attribution section of `.cwf/docs/skills/security-review.md`: in `.cwf/lib/CWF/SecurityReview.pm:327-328` and in `.cwf/scripts/command-helpers/security-review-classify:71-72`. The link form is already used in a Perl comment at `.cwf/lib/CWF/TaskState.pm:4217`, and this changeset's own glossary edit uses it for the same target. The citations in the two skills and `plan-review.md` were there before, and the convention says to leave those. The classifier header has an older citation in the old form a few lines above, so matching its neighbour is a fair reason to decline that one.

   Grade: Simple, minor

**Noted, not a finding.** Two open `BACKLOG.md` entries (near lines 7649 and 8979) reason about the old set of run-attribution values. They will need the new values when they are taken up.

```cwf-review
state: findings
findings: 2
summary: code reuses the existing reader, compaction and reason-token patterns; two comments still say an agent id or ledger line means one launch although a resume adds another, and two new code-comment references use the retired section-sign form instead of links
```