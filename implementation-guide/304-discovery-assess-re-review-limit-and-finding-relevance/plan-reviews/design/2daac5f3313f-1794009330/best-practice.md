<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 304
     Window start: 2daac5f3313fb44583f852c4ddd5568b8d9b4cce   Run key: 2daac5f3313f-1794009330
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: old-code (first round on c-).

- best-practice-1: applied — Technology Stack: `use utf8`, `:encoding(UTF-8)` handles, `JSON::PP->new->utf8`.
- best-practice-2: applied — new Tests subsection: fixture corpus, `analysis/t/`, task-local `prove analysis/t/`, deliberately outside the project gate.

Best-practice review, round 1, of `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/c-design-plan.md` (design).

**Sources.** I enumerated all six directories in the context file, and every one could be read. The Perl and requirements sources apply. I read `perl-best-practices/best-practice-analysis/` io.md, command-line.md, testing-debugging.md and error-handling.md, and `requirements-best-practice/best-practice-analysis/requirements-versus-design.md`. The Go and Postgres sources do not apply because the design has no Go and no database. The claude-code sources say nothing about transcript parsing or question-tool records, so they do not bear on D7.

**Predecessor.** The requirements-phase report is marked best-practice. The plan's own record shows its three findings were applied in `b-` (the AC3 not-found count, AC4 per-version ordering, the AC1/AC6 checks), so none are re-raised. The changeset contains only this task's phase files and preserved reviews, with no code to assess. I read none of the plan-source histories, and none of my findings depends on them.

**Findings.**

1. **No encoding is stated for the scripts' text I/O.** D6 matches Author Response lines by a pattern that contains an em dash. D7 decodes JSON-lines transcripts with `JSON::PP`. D12's scrub matches names and paths. Every script writes TSV. The design never says how any of these handles are decoded or encoded. If the em dash in the pattern is undecoded, it will either never match a line or match only by accident. Any line that fails to match then falls to `author-response-judged`. That quietly moves countable dispositions into the judgement set (FR11), and the census counts change without anyone noticing. The same applies to `JSON::PP`, which must be told whether it is getting octets or characters. Source: io.md § "Modern addition not in PBP: always declare an encoding on text I/O" (a text handle must state its encoding, and `:encoding(UTF-8)` is preferred over `:utf8`). Fix: add one line to the Technology Stack saying corpus, transcript and TSV handles are opened `:encoding(UTF-8)`, transcripts are decoded with `JSON::PP->new->utf8`, and pattern sources carry `use utf8`.

2. **Testability comes first in the priorities, but the design has no test seam.** D1 calls each script "small and testable on its own", and Design Priorities lists Testability first. Yet the design does not say what a test runs against (a fixture corpus or known counts), where the tests live, or how they run. Placement matters here. The project gate is `prove -rQ t/`, and tests under `analysis/` would not be picked up by it. The plan needs to say whether that is intended. For a pipeline whose counts must be re-runnable (FR11/AC8), the most useful negative cases are an unmatched Author Response line, an unreadable record and an empty cell. Source: testing-debugging.md §§ 229 "Write the test cases first" and 232 "Write test cases that fail". Fix: in System Design, name the fixture approach and the test location, and state whether the tests run under the project `prove` or a task-local command. The test cases themselves can wait for `e-`.

Everything else is consistent with the sources:
- The single `--out=` interface stays inside `Getopt::Long` territory, and no input file is also an output (command-line.md 188/189).
- Reading the corpus read-only and calling git in list form matches io.md's three-argument and no-shell guidance.
- Exiting non-zero after writing every readable row, with a named reason, matches error-handling.md.
- Rates, seeds and thresholds are design choices, made here rather than in requirements (requirements-versus-design.md).

```cwf-review
state: findings
summary: the analysis scripts never state a text encoding, so the em-dash Author Response pattern and the transcript JSON decode can silently misclassify countable dispositions as judged; the design ranks testability first but names no test fixtures, test location or how the tests are run
```