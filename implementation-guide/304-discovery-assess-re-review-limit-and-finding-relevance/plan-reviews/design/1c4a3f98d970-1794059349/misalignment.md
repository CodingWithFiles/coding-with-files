<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 304
     Window start: 1c4a3f98d9704e7ad4fcaef59d22d8bfa5367746   Run key: 1c4a3f98d970-1794059349
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: misalignment-1 old-code (D6 rule 4 predates the revision) plus new-code (the D8 mapping); misalignment-2 new-code.

- misalignment-1: applied — D6 rule 4 and D8 apply only owner-choice records (a Waived with a `round`) to findings; Halted, Deferred and round-less code-review waivers are round attributes only; glossary term "code-review waiver" used.
- misalignment-2: applied — grader replies are saved as returned to `judged/raw/`; `make-packets --merge` is a script that joins and validates them.

**Misalignment review: Task 304 design plan, revision for the two-pass judgement**

What I checked:
- The plan as it stands now.
- The alignment set: 18 entries, 0 dropped, 1 defect. The defect is a truncated `applies-when` on `central-template-pool`, which does not bear on this plan.
- `.cwf/docs/dead-code-audit.md` § Plan-time heuristics.
- The task-local libraries in the changeset (`analysis/lib/Analysis.pm`, `Corpus.pm`, `Report.pm`).
- `code_review_disposition_get` in `.cwf/lib/CWF/TaskState.pm` (lines 4131–4148 and 4433–4478), and the glossary.

The entries that apply are the glossary, `standing-requirements.md`, `tmp-paths.md` and `git-path-output.md`. I did not need the supplied source histories. The changeset code reuses `CWF::Common`, `CWF::IO`, `CWF::MarkdownParser` and `CWF::SecurityReview` rather than re-implementing them.

Predecessors:
- **Last design round:** all three findings are applied. D7 uses `$WINDOW_PREFIX_RE`'s `window` capture and `from`, D5 cross-checks `cap`, and D2 names `run_key_epoch` and `$RUN_KEY_RE`.
- **Requirements round:** both findings carry through. D8 judges `major` against R1–R4 and security, and D13 ranks by "valid", not "secure".

**Findings**

1. **D6 rule 4 and D8's outcome mapping treat code-review dispositions as owner decisions on findings, which goes against the glossary.**
   - *What the reader returns:* `code_review_disposition_get` reads three heading families. An owner choice, written after a round, is only `Waived` or `Re-review`, and it carries a `round`. `Deferred`, and a `Waived` that has a `window` but no `round`, come from the changeset family.
   - *What the glossary says those mean:* the review did **not** happen (glossary § code-review waiver, § over-cap halt, § halt discharge).
   - *What the plan does:* D8 maps "owner Deferred" to the `deferred` class, and rule 4 fills `waived`/`deferred` for every finding in a phase "covering the round". A record saying the code was not reviewed would then turn earlier findings into owner-deferred or not-applied outcomes. Those findings were never decided, so the counts would be wrong (R1).
   - *Terminology:* the plan's "over-cap waiver" is the glossary's "code-review waiver" (R2).
   - *Fix:* in D6 rule 4 and D8, apply only owner-choice records (`round` defined) to findings. Record changeset-family records (`Halted`, `Deferred`, round-less `Waived`) only as round attributes in `rounds.tsv`, as the "Owner records are round attributes" bullet already does. Use the glossary terms.
   - *History:* rule 4 is from an earlier round; the D8 mapping is new in this revision.

2. **D14's merge of grader output is deterministic work given to the model, against D1 and the preserved-report pattern.**
   - "The model running the session merges rows by id and does not edit grades" is a promise, not a mechanism.
   - The subsystem keeps a subagent's output as a file rather than trusting an agent to copy it, because copying is the step where a value can change (shared rules § summary byte layer).
   - *Fix:* save each grader's returned rows to a file under `judged/` exactly as returned. Make the merge a script step (a `make-packets --merge` mode, or part of `derive-and-replay`) that joins on `packet-ids.tsv` and checks the fixed sets, as D12 does. Then the committed grades can be re-derived from the graders' own output.

```cwf-review
state: findings
summary: changeset-family Deferred and round-less Waived records, which mean the code was not reviewed, are mapped onto findings as owner deferred or not-applied outcomes; the blind graders' rows are merged by the model by hand rather than by a script over their output saved as returned
```