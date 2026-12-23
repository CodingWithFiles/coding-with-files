<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 335
     Window start: f6e040afe7b3c3c0b21a29d59d114f2ea033a03c   Run key: f6e040afe7b3-1798012525
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; same fix as robustness-1 (Correct)
- misalignment-2: applied — minor; same fix as robustness-3 (Simple)
- misalignment-3: applied — minor; same fix as robustness-2 (Useful)

I checked the current plan against the alignment set, the backlog entry, the a- plan, and the code it affects: `security-review-changeset`, `cwf-seal`, `CWF::Seal` and `CWF::ArtefactHelpers::stage`.

The alignment set is slightly degraded: `defects: 1`, a truncated `applies-when` on `central-template-pool`, and `dropped: 0`. This plan does not touch templates or phase sets, so nothing here depends on it.

**Last round's two findings are fixed in the plan.** NFR3 now names `CWF::Validate::PerlConventions` instead of a new scanner. The constraints now say why Task 332's `--ignore-submodules=none` is not reused.

**What is aligned**
- NFR3's one rule per wrapper fits `_git` in `Seal.pm` and `capture_git` / `capture_git_soft` in `security-review-changeset`. Calls that bypass a wrapper (`run_quiet`, and the `system('git', ...)` calls in `cwf-seal`) are covered by "carries it itself".
- FR3's command list covers the diff and staging calls that my search of `.cwf/lib` and `.cwf/scripts` found.
- "The producer" and "work under review" match how `.cwf/docs/glossary.md` uses them.
- The trade-off section follows `.cwf/docs/conventions/standing-requirements.md`.

All three findings are about FR5 and AC7, which are new this round. They come from reading the code; I ran nothing.

## Findings

1. **FR5 as worded would stop a review over a submodule that an exclusion rule set aside on purpose**

   Where: FR5, "in the list of changed files but not in the tree the reviewers' changeset is made from".

   The changeset is made from `$end`. The producer writes that tree after `git reset -q $anchor` has put every path matched by an active exclusion rule back to its anchor version. The changed-file list (`@changed`) is read before that reset. So a moved submodule under a declared exclude glob, such as a vendored directory, is in the list and not in the tree by design. FR5 would refuse that round, even with no ignore setting, which breaks FR2.

   Fix: say that a path set aside by an exclusion rule is not a mismatch. The producer already writes a tree before exclusions (the `write_tree()` passed to `assemble_rules`), and that is the one to compare. Add the excluded-submodule case to AC7 as one that must not stop.

   Grade: Correct, important

2. **For v2.2 tasks, the producer half of FR5 repeats a refusal that already exists**

   Where: FR5 and AC7, "the producer and `cwf-seal work` stop and name it".

   In a v2.2 round the producer first calls `CWF::Seal::changed_since(…, 'HEAD', …)`. It refuses with `uncommitted: work under review differs from HEAD (<paths>)` if the working tree or the index differs. Once FR1 is applied, that call sees a moved submodule and names it. After it passes, every moved submodule under review is already committed and in the copied index, so whether the later `git add -u` skips it makes no difference. The new check could fire only in a v2.1 round, which has no such refusal.

   As written, AC7 would pass in a v2.2 fixture through the existing refusal, so it would not test the new check.

   Fix: state that v2.2 rounds are covered by the existing `uncommitted` refusal. Then either limit the new producer check to v2.1 rounds, with AC7 using a v2.1 fixture, or drop it with a reason. Dropping it leaves v2.1 rounds on a newer git with a submodule that is listed but absent from the diff. The `cwf-seal work` half is needed either way, because nothing there checks that `git add -u` staged everything.

   Grade: Simple, minor

3. **The new refusal does not have to say how to get past it, and the existing advice would loop**

   Where: FR5 and NFR2, "names its path, as the existing refusals do".

   The existing refusals give the path and the next step. For uncommitted work, both the producer and the closure gate say to commit it with `cwf-seal work`. On a git that skips the submodule, `cwf-seal work` is the command that stops, so the user is sent in a circle. `--add=<path>` may not help either: it goes through `CWF::ArtefactHelpers::stage`, which runs `git add` without `-f`, and the plan's baseline says a newer git needs `-f` and the path.

   Fix: require the `cwf-seal work` refusal to give the step that works, such as staging that path with `git add -f` and running it again. Alternatively, let the design have `cwf-seal work` stage the moved submodule that way itself, so there is nothing to refuse. AC7 should check that the stated step works.

   Grade: Useful, minor

```cwf-review
state: findings
findings: 3
summary: the new check that a moved submodule reached the review tree would wrongly stop on submodules set aside by exclusion rules, repeats the existing uncommitted-work refusal in v2.2 rounds, and gives no way past a git that will not stage the submodule
```