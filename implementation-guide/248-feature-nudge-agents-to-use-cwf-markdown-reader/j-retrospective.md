# Nudge agents to use cwf-markdown-reader - Retrospective

**Task**: 248 (feature)

## Task Reference

- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.1

## Executive Summary

The request was to nudge agents toward `cwf-markdown-reader` wherever CwF instructions tell
an agent to read a Markdown file. What shipped is that nudge plus the three things needed to
make it survive: a citation form defined once, a rule for when a partial read is correct, and
a validator that fails the build when a citation stops resolving.

The conversions themselves were the small half. Four sites changed. The other 1,300 lines
exist because a prose nudge decays, and the task's own plan said so in its risk register
before any of it was written.

## Variance Analysis

### Time and Effort

| | planned | actual |
|---|---|---|
| effort | 1 day | 2 days (2026-08-21 → 2026-08-22) |
| complexity | Medium | Medium — but wider than "instruction edits" implied |
| phases | 10 | 10, none skipped |
| changeset | ~24 files touched | 21 files, +2,581 / −98 (14 production files, +1,343) |

**The estimate priced the visible half.** "One day of instruction edits" was a fair estimate
of four conversions. It did not price the glossary term, the convention section, a new
validator with two test files, or seven reviewer MAPs. The plan's own Milestone 4 named the
drift guard as in scope, so the work was foreseen — it just was not costed.

### Scope Changes

Every change was surfaced and recorded, none absorbed silently.

| change | direction | origin |
|---|---|---|
| `CWF::Validate::SectionRefs` as the drift guard | widened | Open Decision resolved in `c-` — validator over convention entry |
| NFR-1 from one-off observation to committed test | strengthened | security reviewer, `g-` |
| NFR-6 (adopter blast radius) added | widened | security reviewer, `g-` |
| TC-6, TC-26..29 added | widened | testing-exec review |
| heading-with-literal-`"` support | narrowed | grammar cannot escape it; recorded as a limitation in the glossary |
| fresh-session behavioural check | deferred | session caching, twice — still open |

### Quality Metrics

- `prove -r t/`: **89 files, 1,423 tests, 0 failures**
- `cwf-manage validate`: **OK**
- Reviewer findings: **23 across 7 reviewers** — 21 fixed in-phase, 2 backlogged
- Defects found *after* the phase that introduced them: **3** (two fail-open paths, one
  no-op guard) — all caught by review, none by a gate
- Citations now under check: **89**, resolving to 10 distinct targets
- Instruction lines directed by converted sites: **592 → 379**

## What Went Well

**The review found what the gates could not.** Three real defects shipped past `f-`'s own
validation and test run — the `open '-|'` fail-open, the same defect sitting unfixed in
`TemplateRefs.pm`, and an R8 guard comparing repo-relative paths against absolute ones. All
three produce a **green** build. No test would have caught them, because each one's failure
mode is "reports success over work that did not happen".

**Measuring instead of arguing, at every decision point.** The citation census reshaped the
design. Six pathological 20,000-character lines settled the ReDoS question in one run. The
89-citations-to-10-targets count is what proved the memoisation key was right, and gives a
future maintainer a number to watch. None of these were arguments anyone had to win.

**Ordering the implementation so failures landed cheaply.** R6 ran the checker tree-wide
*before* wiring it into `validate`, which turned four dangling anchors into ordinary work
rather than a blocking gate failure during integration — the moment when the temptation to
weaken the checker is strongest.

**Limits were written down before they were hit.** `e-testing-plan.md` § "Limits of This
Plan" named session caching as a limit before any conversion existed. Two later phases
recorded the fresh-session check as *blocked* instead of chasing stale cached behaviour as a
phantom defect.

## What Could Be Improved

**Every phase reasoned about this repository only.** The design decided scope by path list,
the requirements phase asked no adopter question at all, and seven reviewers all read the
development tree. The result is a checker that silently skips the three sites this feature
exists to protect, in every adopter repository. `h-` found it only because rollout is the
first phase whose question is *what does this look like on someone else's disk* — and that
question could have been asked in `b-`.

**I fixed a defect in my own module and left it in the sibling my module's header names.**
The `open '-|'` fail-open was corrected in `SectionRefs` during `f-`, while
`TemplateRefs.pm:130` kept discarding `close`'s status and kept reporting clean over a scan
that never ran — in the same aggregation, in the file the new module cites as its model. A
reviewer found it in `g-`.

**The first reproduction of the `h-` finding used the wrong matcher.** It ran `:(top,glob)`
pathspecs; the module uses plain ones, where `*` crosses `/`. The conclusion survived
re-verification in `i-`, but only because a count discrepancy (30 against `g-`'s 89) was
followed up rather than shrugged off. A backlog item resting on a mismatched reproduction is
the same class of defect as the R8 guard: it looks right and proves nothing.

**The estimate was not revised when the scope was.** Scope widened four times with each
change recorded, and the one-day figure was never restated. The record of *what* changed is
good; the record of what it cost is only visible in retrospect.

## Key Learnings

### Technical Insights

**An empty result and a clean result are the same bytes.** Three of this task's defects are
one bug: `git ls-files` failing returns no files; a reader failing returns no headings; a
manifest walk finding nothing returns no match. Each reads as "nothing wrong". Any check
whose success looks like absence needs its exit status treated as the contract — which is
why `_scoped_files` and `_headings` both return `(result, why)` and why the skip reaches the
**exit code**, not just the log.

**Two components agreeing on a shape by coincidence is a vulnerability.** The `f-` guard
walked `script-hashes.json` to arbitrary depth while `Security` walks two levels. The
disagreement is exploitable in exactly one direction: an entry nested deeper is never
hash-checked, so nothing reports it, while the deeper walk calls it "recorded" and authorises
the spawn. `Security::verified_paths` now owns the traversal, because the fix for two walkers
disagreeing is one walker.

**Checker semantics must equal fetch semantics.** A checker validating a stricter grammar
than the reader accepts is a machine for generating false failures — here, on the 12 live
citations that use the leading-phrase idiom. Stating this as AD2 is what stops a later phase
"tidying" substring matching into exact matching.

**A path list is not a scope.** `.claude/skills/cwf-*` is a directory here and a mode-`120000`
blob downstream. Path-based reasoning that never leaves the development repository will keep
missing this class of thing.

### Process Learnings

**Naming a property as a decision recruits the review to it.** AD4 ("fail loudly on reader
failure") prevented no bug by itself — both fail-open defects were live in the code it
governed. What it did was tell five reviewers which property mattered, and they went looking.

**Deferring the same check twice is a result.** The fresh-session check was parked in `g-`
and could not run in `h-` either. Written as "handled in rollout" it would read as done;
written as blocked with a named cause, it stays visible.

**A negative result is worth recording.** "The installer needed no manifest edit" looks like
nothing happened. It is the answer to the question every new library module raises, and the
next person needs to know it was checked rather than assumed.

**Reconcile discrepant counts; do not round them off.** 30 against 89 looked like a different
denominator and was — and reconciling it exposed a matcher mismatch in a finding already
written into a phase file and a backlog item.

### Risk Mitigation Strategies

Both High risks in `a-task-plan.md` fired, and both mitigations worked as written. Silent
context loss was mitigated by converting only where the instruction already named its
heading, and by criterion 3 of the new rule, which forbids a partial read that strips its own
trust framing — verified live in `h-` at the point of fetch. Drift was mitigated by treating
the guard as in scope rather than optional, which is the difference between a convention and
a red build.

The Medium risk that was *not* mitigated is the in-session one. Its stated mitigation —
"defer behavioural verification to testing-exec in a fresh session" — assumed a fresh session
would arrive. None did. A deferral is not a mitigation when nothing in the process guarantees
the deferred-to moment happens.

## Recommendations

### Process Improvements

**Add an adopter-shape question to the requirements phase.** Not "which paths does CwF own?"
but "what do those paths *look like* in an installed project?" This task produced two
findings from that question and both arrived late — one in `g-`, one in `h-`. It costs one
line in `b-` and it is the only question the entire seven-reviewer surface could not ask,
because every reviewer reads this tree.

**When a defect is found in a module, grep its siblings before closing.** The `TemplateRefs`
fail-open was one `grep` away throughout `f-`. A defect in a family of ten near-identical
validators is a defect in the family until checked.

**Restate the estimate when the scope changes.** Scope changes are already recorded well. The
cost of each is not, so a 2× overrun looks like a bad estimate rather than four accepted
widenings.

### Tool and Technique Recommendations

- **Verify a reproduction with the real invocation, not an equivalent-looking one.**
  `:(top,glob)` and a plain pathspec differ on whether `*` crosses `/`.
- **Prefer a committed test to a one-off observation for any silent failure mode.** NFR-1 as
  planned would have covered one of four cases.
- **Plan failure modes, not test counts.** 25 planned, 34 shipped; the extra nine came from
  reviewers naming specific ways the thing could break.

### Future Work

Filed in `BACKLOG.md`, all with reproductions:

1. **Section-citation checker does not scan skills in an adopter repository** (bugfix, High)
   — the symlink gap from `h-`. Note the fix must not "tidy" the pathspecs into `:(glob)`.
2. **Lift the Markdown heading parser into `CWF::Markdown`** (High) — currently the reader
   parses headings and `SectionRefs` spawns it to ask.
3. **Promote the temp-git-repo fixture builder into `CWFTest::Fixtures`** (Medium) — three
   test files now build one.
4. **Audit reviewer instruction growth for re-statement** (Very High) — raised from High
   this task on measured evidence: the instruction surface is 43% of reviewer context against
   the changeset's 33%, and per-reviewer cost *rose* after Task 244 halved the changeset.
   That contradicts the rationale the parent item was retired against.

Still open, not backlogged because it needs a session rather than a task: **observe a
converted site in a fresh session.** The next `/cwf-implementation-exec` invocation in any
later session discharges it.

## Status

**Status**: Finished
**Next Action**: Merge to main (maintainer — not executed here)
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials

- `inventory-summary.md` — the read-instruction census this task started from.
- Reviewer adjudication tables: `f-implementation-exec.md` § "Adjudication" (14 findings) and
  `g-testing-exec.md` § "Adjudication" (9 findings). These are where a post-incident review
  should start, since between them they record every defect this task shipped and caught.
- Scratch reproductions under the task scratch dir: the adopter-layout symlink checks and the
  citation census.
