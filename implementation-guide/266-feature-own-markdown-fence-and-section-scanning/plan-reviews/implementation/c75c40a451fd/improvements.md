<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 266
     Plan revision: c75c40a451fd85259965b8e41182633762f73ef9   Run key: c75c40a451fd
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- fence_unclosed could be inlined as _read_lines + fence_map in list context: rejected, with the justification the finding correctly said was missing. _read_lines returns () for an EMPTY file as well as an unopenable one, so the inline form reintroduces a conflation at the site built to remove one; and it inherits the unchecked-read defect robustness found independently. Recorded in Step 3 as the considered alternative.
- the plan rewrites the 656-line regression suite of the script it deliberately leaves unconverged: applied — the rewrite is dropped, t/cwf-markdown-reader.t is untouched, and the two-corpora duplication is accepted on the reviewer's own stronger ground: Step 2 asserts agreement by EXECUTING the reader over this corpus, which beats sharing string literals

## What I read

- Plan under review: `/home/matt/repo/coding-with-files/implementation-guide/266-feature-own-markdown-fence-and-section-scanning/d-implementation-plan.md` — in full.
- Prior plans declared **written**: `b-requirements-plan.md` — in full. `c-design-plan.md` (734 lines) — in part: `:1-60` plus a `fence_unclosed` grep sweep (`:236`, `:259`, `:440`, `:479`, `:541`, `:665`) and the review summaries at `:687-719`; I read it with `Read`/`grep`, not `cwf-markdown-reader`, and say so. `a-task-plan.md` — declared written, **not opened**; the b-plan and the preserved reviews carry its content for this lens.
- Prior lens review `plan-reviews/design/adcf4af75ac1/improvements.md` — in full; marker names `improvements`/`design`/task 266, so it is mine. Findings 1 (`:crlf` layer → pattern form) and 2 (`O_NOFOLLOW` → plain `open`) are applied and visible in this plan's Step 2 and Step 3; finding 3 (`wantarray`) was rejected with a stated reason and an in-tree precedent, which is a defensible answer and I do not re-raise it. I also read my implementation-lens report at `plan-reviews/implementation/3e7fdb003bdb/improvements.md`: all four findings are applied (Fixtures.pm generator, heading-set oracle assertion, NFR1 "before" at Step 1, `review_complete` arity + pinned `$repo_root`). None re-raised.
- Codebase, confirmed directly: `.cwf/lib/CWF/MarkdownParser.pm` (whole), `SectionRefs.pm:195-249`, `Backlog.pm:126-147` and its fence call sites, `TaskState.pm:294-332`, `:723-729`, and the six `in_code` loops, `t/cwf-markdown-reader.t:1-50,110-219`, `t/lib/CWFTest/Fixtures.pm` (sub roster), `security-review-classify`/`-changeset` fence sites.

## Premise

Sound and right-sized in the core: one moved function plus thirteen substitutions, and the `scalar fence_map(\@lines)` diagnosis at `Backlog.pm:543` is correct against the tree (`:413`, `:465` both destructure two scalars). Step 8's size is owner-mandated by FR6/AC4 and I do not propose narrowing it again. My two findings are both mechanism the plan adds around the core.

## Findings

**1. `fence_unclosed` is a new exported public function, a whole implementation step, POD, three tests and a roster row, serving exactly one caller on one `die`-message branch — `TaskState` already holds the two pieces that produce the same three messages inline.** Step 3 builds `fence_unclosed($file_path)` with a three-valued contract (`1`/`0`/bare `return`), a TOCTOU paragraph, an open-posture decision, an `@EXPORT_OK` entry that the plan's own top-of-file reversal exists to justify, and a row in the D11 roster. Its sole consumer is `status_set`'s failure path (Step 7), where the only observable effect is which of three sentences the `die` prints.

**Named alternative, both parts already in the tree**: `CWF::TaskState::_read_lines` (`TaskState.pm:723-729` — plain `open`, returns `()` on unopenable) plus `fence_map` in list context, which the design already defines and Step 2 already builds and tests:

```perl
my @l = _read_lines($file_path);                 # () = unopenable
my (undef, $unclosed) = fence_map(\@l);
```

That yields the same three classes at the same site, with no third exported symbol, no third read posture to argue, no `1|0|undef` contract, no Step 3, no POD entry for it, and no reversal note at the head of the plan. The design's own security reviewer reached the adjacent conclusion at `c-design-plan.md:687` ("only needed because it re-reads by path instead of using the lines the caller already holds"); it survived the design phase, so I raise it here as cost in the implementation plan rather than as a new objection to the rule.

**Trade-off, and it is not one-sided.** (a) `_read_lines` returns `()` for an empty file as well as an unopenable one, so a zero-byte wf file would get "cannot read" instead of "no such field" — a wrong word in a `die` that fires either way, but a real regression against `fence_unclosed`'s cleaner split; if that matters, one `-e` test restores it. (b) The plan records a plausible near-term second caller: widening `status_get`/`StatusAggregator::Core:54`'s `Unknown` → 0% path, which is explicitly out of scope but named twice. That caller *would* want a path-taking `fence_unclosed`, because on its failure path it has no lines either. **If the owner intends to close that gap next, keep `fence_unclosed` and this finding loses.** If it stays out of scope indefinitely, the inline form is three lines that promote to a function the day a second caller appears, and the plan carries less public surface, less POD and one fewer step in the meantime.

**Action**: either delete Step 3 and fold the three-way message into Step 7 as above, or record the `status_get` widening as the reason the function is built ahead of its second caller — currently the plan justifies the *export* (best-practice finding) but never the *existence*.

**2. Rewriting `t/cwf-markdown-reader.t` to consume the new fixture builder is churn in the one file the task must not disturb, and the property it buys is already bought elsewhere.** "Supporting Changes" says the builder is "**Factored out of `t/cwf-markdown-reader.t`, not written beside it**" and that the file "is rewritten to call the builder". Measured against the file: it is 656 lines; its fence fixtures are heredocs inlined in the subtest that asserts on them (`:117`, `:134`, `:148`, `:160`, `:172`, `:185`, `:192`, `:211`), each with a bespoke `is_deeply(titles_of($out), [...])` tied to that exact content, and each carrying a per-case comment explaining why the fork exists. They use level-1 `#` headings; the builder's fixtures must carry a `##` **inside** the fence and another **outside** (Step 1) so the Step 2 oracle assertion can answer them. So the rewrite is not a substitution — it changes the content of ten fixtures and therefore the expected-title list of ten assertions in the regression suite of the hashed script this task deliberately leaves unconverged (D8), in a task that changes none of that script's behaviour.

**Named alternative**: add `write_fence_fixtures($dir)` to `t/lib/CWFTest/Fixtures.pm` with two consumers — `t/markdownparser.t` (which already does `use lib "$FindBin::Bin/lib"`) and the Step 8 scratch driver — and leave `t/cwf-markdown-reader.t` untouched.

**Trade-off**: two fence corpora then exist, so the identity the plan wants ("the corpus `fence_map` must match *is* the corpus the oracle is tested on") is lost. Against that: Step 2's conformance assertion runs the actual `cwf-markdown-reader` executable over the builder's corpus, which is a *stronger* check of agreement than sharing string literals with that script's unit test — sharing literals proves the two suites use the same input, not that the two implementations agree. Meanwhile the oracle's suite keeps its case-by-case comments, its `#`-heading expectations and its CRLF/NBSP raw-byte cases, and the diff of this task stops including a rewritten 656-line test of an unchanged script.

**Action**: strike "It is rewritten to call the builder" and the "factored out of" framing from "Supporting Changes"; state instead that the builder is a new corpus in `CWFTest::Fixtures` with two consumers, and that duplication with the oracle's own fixtures is accepted because agreement is asserted by execution in Step 2, not by shared literals.

## Considered and rejected

- Narrowing Step 8's five axes. Loses: axes 3 and 5 are the only measurements of `review_complete` (the anchor) and of the two scanners that drive an in-place rewrite behind a truncating `open '>'`; both were added by prior reviews for reasons that hold.
- Dropping the three comment-only edits to `cwf-markdown-reader`, `security-review-classify` and `security-review-changeset` (three hash refreshes for zero behaviour change). Loses: FR5/AC5 requires the reason "beside the code", and `security-review-changeset` currently has no fence annotation at `read_verdicts` at all — grep confirms.
- Keeping `has_section` streaming. Loses: it would need a second incremental fence implementation, which is the duplication FR1 exists to remove.

## Net

The rule, its callers and the comparison run are right-sized; I found nothing to cut from Steps 2, 4, 5, 6 or 8. Finding 1 removes a public function, a step, a three-valued contract and the plan's only design reversal, at the cost of one `die`-wording edge case and a bet on the `status_get` gap staying out of scope — the owner's call, but the plan should say which. Finding 2 removes a rewrite of a 656-line passing suite for an unchanged script, and replaces a literal-sharing property with an execution-based one that is stronger. Neither touches the goal, a named deliverable, or the open context-inheritance owner decision.

```cwf-review
state: findings
summary: fence_unclosed is a new exported function, step, three-valued contract and POD entry for one die-message branch, when TaskState's existing _read_lines plus fence_map in list context give the same three messages inline; and the plan rewrites the 656-line regression suite of the very script it deliberately leaves unconverged, to share fixture literals with an oracle whose agreement Step 2 already asserts by executing it
```