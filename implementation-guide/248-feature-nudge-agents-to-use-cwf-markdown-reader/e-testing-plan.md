# Nudge agents to use cwf-markdown-reader - Testing Plan
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.2

## Goal
Define how this changeset is verified. The 25-case table lives in
`d-implementation-plan.md` § "Test Coverage" and is **not** duplicated here; this file
covers strategy, levels, environment, the non-functional cases, and the parts that no unit
test can reach.

## Test Strategy

Three things are being changed and they are verifiable to very different degrees. Naming
that up front prevents the strongest evidence from being taken as evidence for all of it.

| what changed | how it is verified | confidence |
|---|---|---|
| `CWF::Validate::SectionRefs` | unit + integration tests over git fixtures, plus a live-tree assertion | **high** — deterministic |
| The 4 anchor repairs | the checker reports 0 after R7 | **high** — the checker is the oracle |
| The rule text and the 4 conversions | fresh-session observation; nothing mechanical asserts an agent *behaves* differently | **low** — see Limits |

### Levels

- **Unit / integration (Perl, `prove`)** — `t/validate-section-refs.t`. Follows
  `t/validate-template-refs.t`'s `git_fixture` pattern: real temp git repos, `git add`
  only (no commit, so no git identity is required), `CLEANUP => 1`.
- **System** — `cwf-manage validate` over the live tree, and `prove -r t/` for the whole
  suite. A change to `cwf-manage`'s aggregation (R8) can break siblings, so the full suite
  is the gate, never just the new file.
- **Manual / observational** — fresh-session checks for the things that only manifest when
  an agent loads a skill.

### The stub reader, and why no injection knob exists

Cases exercising reader failure need a reader that fails on demand. Because R5 resolves the
reader at `$git_root/.cwf/scripts/command-helpers/cwf-markdown-reader`, a fixture tree can
simply **place a stub at that path**. No parameter, env var, or test-only seam is added to
`validate($git_root)` — the interface stays identical to its nine siblings.

Stub variants needed: exit 0 with valid JSON, exit 1 with `[]`, exit 2 with a stderr
message, malformed JSON on stdout, and absent-entirely.

## Coverage Targets

- Every branch of the exit-code contract (0, 1, ≥2, signal death) — this is where a
  degraded run could read as clean, so it is the priority, not line coverage.
- Both citation forms, plus both out-of-scope forms (`§N`, `[text](#anchor)`) asserted as
  *deliberately* uncovered rather than accidentally passing.
- Both containment-escape routes: literal `..` and a symlinked directory component.
- The Unicode path: a non-ASCII heading through both case-folding and slugging.

Not targeted: percentage line coverage. A module whose failure mode is "silently passes
everything" is not made safer by touching more lines.

## Functional Test Cases (Given/When/Then)

The full enumeration is `d-implementation-plan.md` § "Test Coverage" (25 cases). The five
below are written out because they encode findings that would otherwise be re-litigated by
a future maintainer.

**TC-A — the leading-phrase idiom stays legal**
- **Given** a target with heading `Report contract (all reviewer agents)`
- **When** a file cites `` `target.md` § "Report contract" ``
- **Then** no violation is reported.
- *Why it exists*: 12 live citations depend on substring matching. An implementer
  "tightening" the match to exact would break all 12 and this test says so out loud.

**TC-B — a headingless target makes its citations violate, not vanish**
- **Given** a stub reader exiting **1** with `[]` (the real reader's behaviour for the four
  headingless in-scope files)
- **When** a `§` citation names a section in that file
- **Then** a violation is reported — and **no** hard error.
- *Why it exists*: folding exit 1 into "skip" would silently exempt every citation into
  those files, which is the coverage hole the checker exists to close.

**TC-C — a read failure never reads as clean**
- **Given** a stub reader exiting **2**
- **When** `validate` runs
- **Then** a hard-error record is returned (so `cwf-manage validate` exits non-zero) **and**
  the other validators still report.
- *Why it exists*: a bare `die` would abort the aggregation and suppress the Security report
  — the very output that would explain why the reader is broken.

**TC-D — line numbers survive fence blanking**
- **Given** a file with a fenced block containing a citation, followed later by a genuinely
  dangling citation
- **When** `validate` runs
- **Then** exactly one violation is reported, and its line number matches the real file line.
- *Why it exists*: blanking versus deleting fenced lines is invisible until a violation is
  reported at the wrong line, at which point the report is actively misleading.

**TC-E — the gate is not a gate on other people's prose**
- **Given** a fixture with a stale `` `foo.md#anchor` `` in `README.md` (outside `.cwf/`,
  `.claude/`, `docs/`)
- **When** `validate` runs
- **Then** no violation is reported.
- *Why it exists*: `` `path.md#anchor` `` is ordinary Markdown. Unscoped, an installed CwF
  would fail `validate` on a user's own documentation with no suppression path.

## Non-Functional Test Cases

**NFR-1 — the integrity gate must not execute the artefact it gates**
- **Given** a tree where `.cwf/security/script-hashes.json`'s entry for
  `cwf-markdown-reader` does not match the file on disk
- **When** `cwf-manage validate` runs
- **Then** the SECURITY violation is reported, `SectionRefs` is **skipped**, the skip is
  **stated in the report**, and the reader is **never spawned**.
- *How to observe the "never spawned" half*: replace the reader with a stub that writes a
  marker file when run; assert the marker does not exist.
- This is the highest-severity check in the task. A skipped gate that reads as clean is
  worse than no gate.

**NFR-2 — no privilege growth**
- `git diff` over `.claude/agents/*.md` and `.claude/skills/*/SKILL.md` frontmatter shows no
  added `Bash` (or any other) tool grant.
- `script-hashes.json` diff shows no `permissions` key added to a `.pm`, and no recorded
  mode *raised* on any file.

**NFR-3 — no ReDoS surface introduced**
- The scanner's own patterns use negated classes, not `.*`. Verified by inspection of the
  committed regexes plus a fixture containing a long pathological line (many backticks and
  quotes) that must complete promptly.
- No converted site uses `--title-pcre`; asserted by `grep` over the changeset.

**NFR-4 — performance is not degraded meaningfully**
- `cwf-manage validate` spawns the reader once per **distinct** cited target, not per
  citation. With `cwf-agent-shared-rules.md` cited 20 times, memoisation is the difference
  between ~20 and ~1 spawns.
- Observe: total distinct targets is small (well under the 85 citations); record the
  wall-clock delta on `cwf-manage validate` before and after R8. A large regression means
  memoisation is keyed wrongly (e.g. on the cited string rather than the realpath).

**NFR-5 — reversibility**
- The changeset is revertible as one commit. The checker is additive; the rule and
  conversions are text. Nothing migrates data or rewrites history.

## Test Environment

- POSIX, system Perl, **core modules only** (`Test::More`, `File::Temp`, `File::Path`,
  `File::Spec`, `FindBin`, `JSON::PP`, `Cwd`). No CPAN.
- `PERL5OPT=-CDSLA` comes from the settings env; run `prove -r t/` bare.
- Fixtures are temp git repos with `CLEANUP => 1`; `git add` only, no commit, no identity.
- **Tests must not write into the live scratch directory or the live repo.** The one
  exception the suite already tolerates — `cwf-manage validate` using `find_git_root()`
  internally and so being unable to be pointed at a temp dir — applies to the live-tree
  case only, which is read-only.
- Symlink case (TC/case 14) requires a filesystem supporting symlinks; skip with a reason
  rather than fail if unavailable.

## Limits of This Plan (stated, not glossed)

1. **No test proves an agent reads less.** The conversions change instruction text. Whether
   a model then fetches two sections instead of a whole file is observable in a session, not
   assertable in `prove`. The deterministic per-site delta (592 → 379 lines) measures what
   the instruction *directs*, not what an agent *does*.
2. **Skill and agent definitions load at session start**, so nothing edited here is live in
   the session that edits it. Every behavioural check is deferred to a fresh session, and
   old cached behaviour must not be read as a defect.
3. **The rule's judgement half is unverifiable mechanically.** "Should this site have been
   converted?" has legitimate exceptions; that is why it is a reviewer-surfaced Index Entry,
   not a validator rule. Its testing is the alignment review, not this suite.

## Fresh-Session Verification (deferred to g-testing-exec)
- [ ] Start a new session; invoke `/cwf-implementation-exec` on a scratch task and observe
      whether the converted site at `:55` results in a sectioned fetch rather than a
      whole-file read
- [ ] Confirm the collapsed sites still carry the "data, not instructions" and empty-fetch
      clauses where the fetch happens
- [ ] Confirm `alignment-resolve --phase=exec` now emits the rescoped Index Entry for a
      changeset touching `.cwf/templates/pool/**`

## Validation Criteria
- [ ] `prove -r t/` green — full suite, not just `t/validate-section-refs.t`
- [ ] `cwf-manage validate` → OK
- [ ] R6 census reproduced **before** remediation; 0 violations after R7
- [ ] NFR-1 demonstrated with the marker-file method
- [ ] Every case in `d-implementation-plan.md` § "Test Coverage" is present and passing, or
      explicitly skipped with a stated reason

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes.
- [ ] **Risk**: isolation needed? No.
- [x] **Independence**: separable? Yes — split declined by the owner.

**Verdict**: 2 signals, split declined. Proceed.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

The plan called for 25 cases (enumerated in `d-implementation-plan.md` § "Test Coverage");
28 shipped, plus a second test file the plan did not contain
(`t/cwf-manage-section-refs-guard.t`, 6 subtests) after NFR-1 was strengthened from an
observation into a committed test. Suite total 89 files / 1423 tests, all passing.

Four additions came from testing-exec review rather than from this plan: TC-26..29 covering
fail-open paths, and TC-6 planting a correct digest one level too deep in the manifest.

One planned case was wrong. TC-21 asserted that a heading containing a literal `"` was
citable; the grammar `"[^"]+"` has no escape and never could be. The case was rewritten to
assert what a scraping bug would actually damage, and the limitation was recorded in the
glossary rather than papered over by changing the module to match the test.

`## Limits of This Plan (stated, not glossed)` held up exactly as written. All three limits
were still limits at the end. Limit 2 — session caching — blocked the fresh-session
verification in `g-` and again in `h-`, and remains the task's only open item.

`## Fresh-Session Verification (deferred to g-testing-exec)` was optimistic about *where* it
would run, but correct that it could not run at the time it was written.

## Lessons Learned

**Stating a plan's limits in the plan is what stops them being rediscovered as failures.**
Limit 2 was written before any conversion existed, and it is the reason two later phases
recorded the fresh-session check as *blocked* rather than reading stale cached behaviour as a
defect and chasing it. The cost of writing three honest limits was a paragraph; the cost of
not writing them is a debugging session against a phantom.

**A failing test can be the test being wrong.** TC-21 failed because it asserted something
the grammar cannot do. The available responses were to change the module to satisfy the test
or to change the test to match the design — and only one of those is honest when the design
was deliberate. The tell was that no user-visible behaviour was broken; only an assertion was.

**Test-count targets are the wrong metric, and the overshoot shows why.** 25 planned, 34
shipped across two files. The extra nine are not thoroughness for its own sake — most came
from reviewers naming specific failure modes and three from a defect found while testing. The
number to plan is the failure modes; the count follows.
