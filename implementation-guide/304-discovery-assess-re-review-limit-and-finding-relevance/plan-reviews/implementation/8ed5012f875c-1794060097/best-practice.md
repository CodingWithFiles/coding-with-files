<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 304
     Window start: 8ed5012f875c6a4647f6ee1d28a2f85936efb7c5   Run key: 8ed5012f875c-1794060097
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: new-code.

- best-practice-1: applied — each grader launch passes an explicit `model`, the same in every wave and stated in `f-`; `--collect` reads the model from the transcript and writes it with the batch; `--merge` errors on a mismatch.

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/d-implementation-plan.md` (implementation, revised for the two-pass judgement). I found one issue.

**Inputs.** No prior-round lens report was supplied, because the last round on this file recorded no findings for this lens. The design-phase predecessor's marker names best-practice. Its one finding was about grader isolation. The Author Response says it was "applied in part": no tools, with tool use detected afterwards, and the loaded project instructions accepted as a known limit. That part is carried through here. Step 4 tells graders to use no tools and puts packets and codebook inline. `--collect` rejects any batch with a `tool_use` entry. Step 7 reports the known limit. The third part of that finding, pinning the grader's model, was dropped and no reason was given. See finding 1.

**Sources.** I listed all six directories and they can be read. Golang and postgres do not apply: there is no Go code and no database. The ones I applied:
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/workflow-patterns-design.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/workflow-patterns-implementation.md`
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/error-handling.md`
- `io.md` and `modern-perl-preamble.md`, as last phase.

**Consistent with the sources.**
- **Error handling.** The `eval { …; 1 } or do { … }` success-flag form detects failure from the return value, not `$@`. That is the safe form `error-handling.md` asks for. Native `try` and `Try::Tiny` are rightly excluded: the plan targets older system Perl and core modules only.
- **Text and I/O.** Text goes through `read_text`/`decode_text`. Writes use `write_text` with mode 0600. Git is called in list form with `-z`.
- **Code in the changeset.** I read `analysis/lib/Analysis.pm` in full. It matches the plan:
  - `$@` is never read in `guarded`;
  - `--out` is bounded through realpath;
  - sorted TSV with a fixed `sprintf` number format;
  - free-text cells are checked with `record_free_text_ok`.

  It does not conflict with `io.md` or `error-handling.md`.

**Findings**

1. **Grader model is neither pinned nor recorded.**
   - **What the plan does:** Steps 4, 5 and 6 launch graders over several waves: Pass 1, Pass 2, and a possible codebook-v3 re-grade after the owner rating. None of them names a model. `judged/classification.tsv` records `rubric_version` but not which model produced a grade.
   - **Why it matters:** without a model at spawn, a subagent falls through to the session's model. If the session model changes between waves, the waves are graded by different models. The derived rates and the D11 owner comparison would then mix graders, and nothing in the data would show it.
   - **Source:** `workflow-patterns-design.md` § "Model Selection Strategy". Claude Code picks a subagent's model in this order: the model passed at spawn first, then the definition's `model:`. Passing it at spawn needs no agent definition. So the Constraints objection the design-phase response raised does not apply here. `workflow-patterns-implementation.md` § "Agent Syntax" likewise treats the model as part of an agent's declared setup.
   - **Fix:** in Step 4, give every grader launch an explicit model and state it in `f-`. Have `make-packets --collect` read the model from the transcript's assistant entries and write it with the batch's rows (for example a `grader_model` column, or one line per batch in `judged/raw/`). Have `--merge` or `derive-and-replay` treat a mismatch across batches as an error. Steps 5 and 6 then reuse the same model.

```cwf-review
state: findings
summary: blind graders are launched over several waves without a model named at spawn and without recording which model graded, so a session model change would silently mix graders across Pass 1, Pass 2 and the re-grade; pin the model per launch and have the collect step record and check it
```