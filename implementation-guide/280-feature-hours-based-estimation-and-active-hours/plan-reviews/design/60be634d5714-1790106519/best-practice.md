<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 280
     Plan revision: 60be634d571450c0a507055becc02538475f1d8c   Run key: 60be634d5714-1790106519
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Unicode \d in the timestamp regex: applied — `[0-9]` with `/a` (D-E).
- 2 Decoding boundary unstated: applied — `:raw` handle, `JSON::PP->new->utf8` per line, `while`, never slurped (D-D "Reading").
- 3 Catch-all die: applied — the helper catches only the `shape change:` prefix and re-throws the rest; `$@` copied at once.
- 4 GAP_CAP as a scalar: applied — `use constant GAP_CAP => 15 * 60`.

**Inputs**
- `prior_lens_review`: the caller gave a description ("reported no findings on the previous phase") but no path, so I had nothing to read or check the lens marker against. I am treating the predecessor state as unknown.
- `prior_round_lens_review`, `plan_change_committed`, `plan_change_worktree`: none; this is the first round and the plan is untracked.
- `plan_source_history` for `.cwf/docs/workflow/workflow-steps/design.md`: not read. It is the history of a workflow-step doc, not a best-practice source, and it does not bear on this lens. None of my findings depends on the 7 source paths that were not supplied.
- Best-practice sources: all 5 entries in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-280/best-practice-context-plan.out` were readable.
  - Perl sources were read in full where relevant (error-handling, io, command-line, modules) and searched elsewhere (regular-expressions, values-expressions).
  - Claude-code `best-practice-analysis/` and `explainers/` were searched for transcript, layout and config-dir guidance. Nothing there governs this design.
  - The golang and postgres sources don't apply because the design has no Go or SQL.

**Findings**

1. **The ASCII timestamp check uses Unicode `\d`** (D-E). The design checks the `timestamp` string with `\A\d{4}-\d\d-...\z`. JSON::PP returns character strings, and on those `\d` also matches non-ASCII digits (Arabic-Indic, Bengali, and so on). A value that passes this check could then reach `Time::Local` and be misread. Fix: write the pattern with `/a` or with `[0-9]`. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/regular-expressions.md` § "Add the `/a` flag PBP never mentions". The other patterns in the design (`[0-9a-f-]`, `[^A-Za-z0-9]`) already use explicit ASCII classes.

2. **The decoding boundary for transcript reads is not stated** (D-D, `read_entries`). The design says entries are "decoded" but not where. This project runs with `PERL5OPT=-CDSLA`, which already puts a UTF-8 layer on handles by default. If a file is also decoded with `JSON::PP->new->utf8`, non-ASCII content is decoded twice. The design should name one decoding step: either open `:raw` and use `->utf8`, or keep the default layer and use a non-`utf8` decoder. It should also say that JSONL files are read one line at a time with `while`, not slurped, because transcripts are large and NFR1 is about cost. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/io.md` § "always declare an encoding on text I/O" and guideline 131.

3. **The helper does not tell a shape change apart from an internal failure** (Report data model). A shape change is a plain-string `die`, and "the helper catches it and exits 1". Read as written, any `die` in `measure` exits 1 as a refusal, including a bug or an I/O fault. The design should say how the handler recognises a shape change: a fixed message prefix is proportionate, or a small exception class. Anything else should be rethrown. On core-only Perl without `try`, `$@` must be copied into a lexical immediately. The same applies to the per-line JSON::PP decode `eval` that "skipped and counted" relies on. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/error-handling.md` guidelines 180, 182 (rethrow unknowns) and 184.

4. **`$GAP_CAP` is described as "a named constant" but written as a scalar** (D-A). A package scalar can be changed. If it is `our`, it also becomes part of the module's interface. Fix: `use constant GAP_CAP => 15 * 60`, or a lexical `my` if tests don't need to reach it. Sources: `/home/matt/analysis/perl-best-practices/best-practice-analysis/values-expressions.md` #37 and `/home/matt/analysis/perl-best-practices/best-practice-analysis/modules.md` guideline 225. This one is minor.

The rest is consistent with the sources:
- a pure library with a thin wiring script, designed interface-first (modules.md 219)
- core modules only (227)
- `lstat` checks and names taken only from directory listings
- `\A…\z` anchors
- a stable, documented error message

```cwf-review
state: findings
summary: timestamp regex uses Unicode \d (needs /a); decode layer unspecified under -CDSLA risks double-decode; catch-all die conflates shape change with bugs; GAP_CAP should be use constant
```