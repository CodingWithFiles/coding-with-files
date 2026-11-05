# Make permission ceiling semantics consistent - Testing Execution
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.2
- **Review Anchor**: a80ffa6b210bee03c9a0ee0b52f6f567ed86e0ee
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## The headline result

This task's completion criterion is a green suite that does not depend on the developer's
umask. Two fresh clones, one made **under** each reference umask:

| | `umask 0077` | `umask 0022` |
|---|---|---|
| `ArtefactHelpers.pm` at checkout | `600` | `644` |
| `glossary.md` at checkout | `600` | `644` |
| `cwf-manage` at checkout | `700` | `755` |
| bare-clone `validate` | violations | violations |
| `fix-security` | repaired 81 | repaired 89 |
| **post-clamp modes** | **`400` / `400` / `700`** | **`400` / `400` / `700`** |
| `validate` after clamp | **OK** | **OK** |
| `prove -r t/` | **PASS**, 102 files, 1847 tests | **PASS**, 102 files, 1847 tests |

**How to reproduce it.** The arms ran twice: first against the `f` checkpoint `a80ffa6b`
(1840 tests), and again against this phase's own tree after the review fixes below (1847
tests). Both runs gave the table above; the second is what is recorded. Each arm is:

```bash
umask <0077|0022>                       # BEFORE the clone — this is the whole point
git clone --no-hardlinks --branch <ref> /home/matt/repo/coding-with-files "$DEST"
cd "$DEST"
stat -c '%a %n' .cwf/lib/CWF/ArtefactHelpers.pm .cwf/docs/glossary.md .cwf/scripts/cwf-manage
./.cwf/scripts/cwf-manage validate        # expected: violations, on a BARE clone
chmod u+x ./.cwf/scripts/cwf-manage       # bootstrap, per /cwf-init step 1a
./.cwf/scripts/cwf-manage fix-security    # "repaired N file(s)"
./.cwf/scripts/cwf-manage validate        # expected: OK
stat -c '%a %n' <the same three files>    # expected: identical in both arms
prove -r t/
```

Setting `umask` *before* the clone is the load-bearing step: setting it before `prove`
would not change the modes of files already on disk, so a single-worktree double run
records a green that proves nothing. The second run used a throwaway branch created with
`git stash create` so the arms saw the uncommitted working tree without a commit being
manufactured for them; the branch was deleted afterwards.

The two arms start from different modes and **converge on the identical recorded values**.
That is the whole task in one table: because every recorded mode now carries owner bits
only, `0666 & ~umask` clamped against it lands exactly on it, whatever the umask was. The
suite's verdict is no longer a property of the developer's environment.

The differing repair counts (81 vs 89) are the *arms*, not a discrepancy: the `0022` clone
lands more files above their ceiling, so more need clamping. Both end at the same place.

The bare-clone `validate` failing in **both** arms is the confirmation of
`b-requirements-plan.md` § "A correction to the source backlog entry": a clone is never
`validate`-clean under either umask, so AC2 is clamp-then-validate, and the source entry's
"validate clean on a fresh clone" criterion was unachievable as written.

## Test Results

### Functional Tests

**TC numbers below are `e-testing-plan.md`'s**, and are *not* the TC numbers inside
`t/cwf-manage-fix-security.t`, which has its own long-standing TC-1…TC-10 scheme, nor
`t/validate-security.t`'s TC-A*. Where a row or a note means one of those, it says so with
the file name. Three collisions to be aware of when reading: this table's **TC-7** (owner-only
recorded modes) is not the suite's TC-7 (idempotency); this table's **TC-10** (numeric-looking
string refused) is not the suite's TC-10 (under-permissive left untouched); this table's
**TC-8** (`mode` is required) is not the suite's TC-8 (the fixture-provisioning drift pin
this task inverted).

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1  | TC-8 asserts the ceiling | passes under both umasks | passes in both arms | PASS | `assert_ceiling` via `ceiling_excess` |
| TC-2  | the ceiling assertion bites | standing negative fires | fires; and demonstrated *catching* the precedence trap | PASS | see § "TC-2: the bite, demonstrated" |
| TC-3  | clamp manufactures drift | `0600 & $recorded` from the manifest | as expected | PASS | `t/cwf-manage-fix-security.t` FR4 subtest |
| TC-4  | drift is reported | one aggregated line, exit unchanged, distinct wording | as expected | PASS | asserted end-to-end via `run_validate` |
| TC-5  | silent on a converged tree | empty accessor | empty | PASS | `t/validate-security.t` TC-A8 |
| TC-6  | missing file reported once | one existence violation, no drift entry | as expected | PASS | the `next` precedes the drift branch |
| TC-7  | every recorded mode owner-only | `(oct($v) & 077) == 0` | all 89 entries | PASS | moved to `t/validate-security-coverage.t` in review |
| TC-8  | `mode` is required | croaks, caller's line | croaks; nothing written | PASS | |
| TC-9  | `mode => 0` is legal | accepted | accepted | PASS | `exists`, not truth |
| TC-10 | numeric-looking string refused | croaks | croaks | PASS | see the note below on `'384'` |
| TC-11 | unsafe numeric mode refused | croaks for setuid and for `>07777` | both croak | PASS | |
| TC-12 | `'preserve'` preserves exactly | `0640` stays `0640`; `0666` stays `0666` | as expected | PASS | the `0666` case is what stops `~022` returning |
| TC-13 | `'preserve'` creates owner-only | `0600`, both umasks | `0600` | PASS | the create branch is a flat constant, so umask cannot reach it |
| TC-14 | `'preserve'` refuses unreadable modes | croaks on symlink and on directory | both croak | PASS | |
| TC-15 | numeric caller still replaces a symlink | succeeds, regular file at `0600` | as expected | PASS | the guard against an over-broad TC-14 |
| TC-16 | suite green under `umask 0077` | green | 102 files, 1840 tests, PASS | PASS | fresh clone |
| TC-17 | suite green under `umask 0022` | green, no assertion changes verdict | 102 files, 1840 tests, PASS | PASS | second clone; identical counts |
| TC-18 | clamp-then-validate clean | clean on both clones | `validate: OK` on both | PASS | |
| TC-19 | `exact` has exactly one caller | one, across `.cwf/scripts` + `.cwf/lib` | one, in `cwf-manage` | PASS | walker converted to `File::Find` in review |
| TC-20 | workflow-file writer round-trips | mode unchanged | unchanged | PASS | existing `0600`/`0640` fixtures reused |

**Added during the exec review rounds, not in `e-testing-plan.md`**:

- A call-site pin for `mode => 'preserve'` — exactly five sites, scanned across
  `.cwf/scripts` and `.cwf/lib`, matching **both quote styles**, plus a separate assertion
  that **no caller passes the mode through a variable**. It is the mirror of TC-19 —
  `exact` may raise, `'preserve'` may not narrow, and both are safe only because of who
  calls them. The quote-style and variable bypasses were closed in this phase's own review
  round; the single-quote-only first version would have counted five while a sixth site
  landed.
- Adversarial `mode` inputs beyond the plan's four: `undef`, empty string, a negative mode,
  the string `"0 but true"`, a reference, and the near-miss typo `'preserv'`. `undef` is the
  one the design invites — the required-ness check is `exists`, not truth, precisely so
  `mode => 0` survives, and that is what lets `mode => undef` reach the resolver. It croaks.

**One nuance on TC-10, stated because the test's own comment was corrected in review.**
The guard catches a *leading-zero* string: `'0600'` does not round-trip through numification
and is refused. `'600'` and `'384'` do round-trip and Perl cannot distinguish them from the
corresponding numbers without `B`. The guard is therefore a leading-zero guard — which is
the mistake an octal literal actually invites — and the comment now says so instead of
claiming more.

### Non-Functional Tests

- **Security (NFR4)** — TC-11, TC-14, TC-15, TC-19 all pass, plus the new `'preserve'`
  call-site pin. The standing guard that no repair path ever *raises* a bit
  (`t/cwf-manage-fix-security.t` TC-10, "file left at `0400`, not raised to recorded") is
  preserved unchanged and passes. Confirmed by inspection that the only `exact`-mode raise
  remains behind its single post-laydown call site.
- **Reliability (NFR5)** — idempotency (existing TC-7) passes unchanged. The primary
  reliability property, umask-independence of the suite's verdict, is the table above:
  **identical** file and test counts in both arms, and no permission assertion changing
  verdict between them.
- **Usability (NFR2)** — TC-4 asserts the drift line's wording, its distinctness from the
  violation text, and the unchanged exit status. TC-8 asserts the caller-location croak.
- **Performance (NFR1)** — no benchmark, as planned. `validate` gains no full-tree scan:
  the drift accumulator is populated inside the existing per-entry loop, so the walk is
  unchanged and still allowlist-driven. Verified by reading the change.

## TC-2: the bite, demonstrated

`e-testing-plan.md` asked that TC-2 be "observed **failing** against a compliant fixture
before being inverted to its standing negative form — i.e. the assertion is known to be
capable of firing." The standing form was written directly, so the demonstration was done
the stronger way instead: by breaking the assertion and watching the pin catch it.

In the disposable `umask 0077` clone, `ceiling_excess` was rewritten into the exact
precedence trap the backlog cluster names —

```perl
# DELIBERATELY BROKEN — the precedence trap, injected into a disposable clone.
# The real definition is t/cwf-manage-fix-security.t, and it is NOT this.
sub ceiling_excess { return $_[0] & ~$_[1] == 0 }
```

— and the suite reported:

```
#   Failed test 'a 0666 file has excess over an 0400 ceiling — the assertion bites'
#   Failed test 'the ceiling assertion discriminates (bite pin)'
t/cwf-manage-fix-security.t (Wstat: 256 (exited 1) Tests: 15 Failed: 1)
```

That is the property the pin exists for, and it is only true because the exec review round
caught that the first version of the pin **re-typed** the expression instead of calling it.
As originally written the pin would have stayed green through exactly this edit. The clone
was discarded; the repository copy was never modified.

### The other three whole-tree pins, likewise shown to fail

This phase produced two live demonstrations that scanner-style pins in this codebase fail
*silently* — the bite pin above, and the `'preserve'` pin that counted 3 sites instead of 5
because its per-line regex could not see a wrapped argument list. A green whole-tree scan is
otherwise indistinguishable from a scan that matched nothing, so each remaining pin was
mutated in the disposable clone and watched to fail.

**TC-19 — `exact` has exactly one caller.** A second call site appended to `cwf-manage`:

```
#   Failed test 'exactly one call site'
#   Failed test 'apply_exact_perms_or_die has one call site'
```

**TC-7 — every recorded mode is owner-only.** One manifest entry put back to `0444`:

```
#   Failed test '.claude/agents/cwf-best-practice-reviewer-changeset.md: recorded 0444 carries owner bits only'
#   Failed test 'every recorded permissions value is owner-only'
```

**The `'preserve'` pin — both bypasses.** A sixth site written with **double** quotes:

```
#   Failed test 'exactly 5 'preserve' call sites'
```

and separately a site passing the value through a **variable**:

```
#   Failed test 'no caller passes mode through a variable'
```

Both bypasses were open until this phase's review round named them; the quote-style one
would have let a widening land on `.cwf-rules/*.md`, which has no recorded `permissions`
anywhere and is therefore invisible to the ceiling check, the clamp and the drift report
alike. Each pin additionally now asserts that its scan *reached* a file known to contain a
match, so a mis-rooted or empty walk fails rather than passing quietly.

All mutations were made in a throwaway clone and discarded; nothing in the repository was
modified to produce this evidence.

## Requirement traceability

Every AC and NFR, with where its evidence is — including the ones whose evidence is a table
row rather than a section, which the first draft of this record left implicit.

| | Covered by | Verdict |
|---|---|---|
| **AC1** — suite green under both umasks | TC-16, TC-17 — § "The headline result", both arms | MET |
| **AC2** — clamp-then-validate clean; no unreachable recorded mode | TC-7, TC-18 — same table, plus the manifest invariant | MET |
| **AC3** — the ceiling assertion is a ceiling, and bites | TC-1, TC-2 — § "TC-2: the bite, demonstrated" | MET |
| **AC4** — restrictive drift visible, not blocking | TC-3, TC-4, TC-5, TC-6 | MET |
| **AC5** — one stated permission intent per write; no write widens | TC-8 – TC-15, TC-20, plus the `'preserve'` call-site pin | MET |
| **AC6** — the cluster ends at one entry or zero | § "AC6 — the backlog cluster" | MET (one) |
| **AC7** — one authoritative statement of the model | § "AC7 — the documentation sites" | MET |
| **NFR1** — performance | no benchmark, by decision; the structural claim is verified by reading | N/A, stated |
| **NFR2** — usability of the diagnostics | TC-4's wording/exit-status assertions; TC-8's caller-location croak | MET |
| **NFR3** — reuse the established shapes rather than inventing | the `SectionRefs` accumulator shape, `cmd_validate`'s reported-not-blocking idiom, and `File::Find` were each adopted rather than re-invented; **one recorded variance** — `assert_ceiling` is defined locally rather than in `t/lib/CWFTest/Fixtures.pm`, adjudicated at the design phase because the premise (four consumers) was wrong | MET, with a named variance |
| **NFR4** — security | TC-11, TC-14, TC-15, TC-19, the `'preserve'` pin; no repair path raises a bit | MET |
| **NFR5** — reliability | idempotency (the suite's own TC-7); umask-independence of the verdict | MET |

## AC6 — the backlog cluster (verified by hand)

Eight entries retired to `CHANGELOG.md` under Task 268:

```
#### fix-security TC-8 asserts a 0444 floor that contradicts the recorded-perms ceiling model
#### Permission model contradiction: TC-8 asserts a floor, validate enforces a ceiling
#### cwf-manage-fix-security.t TC-8 asserts a permissions floor against ceiling semantics
#### Recorded permissions: validate says ceiling, cwf-manage-fix-security TC-8 says floor
#### Permission floor-vs-ceiling: five duplicate entries, and TC-8 is green for environmental reasons
#### validate cannot see under-permissive drift (ceiling model has no floor)
#### Make `.claude/agents/cwf-plan-reviewer-misalignment.md` enforced-permission survive git checkout
#### Install-time chmod 0444 on data/agents files (avoid post-install fix-security)
```

`grep '^## Task: ' BACKLOG.md` for the cluster's vocabulary now returns four entries, of
which **one** is the cluster: this task's own, which retires at retrospective. The other
three are not this defect and were kept deliberately:

- *Decide whether fresh `install.bash` should clamp perms to the recorded ceiling* — an open
  **decision** about installer policy. The two-arm run above is in fact new evidence for it:
  a bare clone is not `validate`-clean under either umask, and one `fix-security` fixes it.
- *A manifest entry is a blanket permission grant, unstated* — `permissions.allow` in
  `.claude/settings.json`, a different sense of the word.
- *`cwf-manage fix-security` cannot clamp permissions on a file whose content also drifted* —
  a different behaviour (the sha gate preceding the chmod), untouched by this task.

AC6 asked for "one entry or zero". It is one.

## AC7 — the documentation sites (verified by hand)

| site | states the owner-only invariant | retired claim removed |
|---|---|---|
| `.cwf/docs/conventions/hash-updates.md` | yes (canonical, with *why*) | "working perms therefore match"; the `0444` "legitimately keep group/other read" exemplar |
| `CLAUDE.md` | yes + pointer | the `0700`/`0500`/`0444` enumeration |
| `DESIGN.md` | yes + pointer | the same enumeration; the restated mechanism was trimmed in review so it points rather than duplicates |
| `.cwf/docs/glossary.md` | yes, in **recorded permissions**, with **ceiling** and **clamp** beside it | n/a (new entries) |
| `.cwf/docs/skills/security-review.md` | **audited, not edited** | n/a — it points at `cwf-manage validate` and restates nothing |

A grep for the three retired formulations across `hash-updates.md`, `CLAUDE.md` and
`DESIGN.md` returns nothing.

## Test Failures

**None outstanding.** Two failures occurred during the phase and were fixed:

1. `t/cwf-manage-fix-security.t` FR4 — the drift assertion matched `below their recorded
   permissions` where the message says `BELOW`. Case, not substance.
   Reproduce: `prove -v t/cwf-manage-fix-security.t` before the fix; the diagnostic prints
   the full captured output, which contains `BELOW`, against a lower-case pattern. Fixed by
   correcting the regex.
2. `t/artefacthelpers.t` — the new `'preserve'` call-site pin found 3 sites, not 5.
   Reproduce: `prove -v t/artefacthelpers.t`; the subtest's `diag` lists the sites it did
   find, and `CWF/Backlog.pm` and `CWF/TaskState.pm` are absent because both wrap their
   argument list across lines and the detector matched per line. Fixed by stripping comment
   lines and matching across the statement with `[^;]*?`, which cannot cross a statement
   boundary.

Both were defects in *this task's own new tests*, caught by running them, and neither
reached a commit.

## Coverage Report

No line-coverage tool in this suite. The reason is the project's core-modules-only
constraint (`docs/conventions/perl.md`): `Devel::Cover` is the natural companion here and is
not core, so introducing it is a dependency decision outside this task's scope. Stated so
its absence reads as a decision rather than an omission. The `e-testing-plan.md` targets are
expressed as named cases instead, and every one appears in the table above.

Counts: **102 test files, 1847 assertions**, green in both umask arms. The pre-task baseline
was 1832; the net +15 is this task's new cases minus the assertions it inverted or relocated.
(The `f` checkpoint stood at 1840; the review round for *this* phase added 7 more — the
adversarial `mode` inputs, the variable-mode assertion, and the two scan-reached assertions.)

## Changeset Review — testing-exec

Both reviewers launched, both captured, both `findings`. `changeset-context: present`.
Two lenses is the correct denominator for this phase, not a shortfall.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/testing-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/changeset-reviews/testing-exec/best-practice.md`

## Adjudication

**All eight findings applied.** None was rejected; every one identified something this
record or its tests actually got wrong.

1. **The `'preserve'` pin only matched the single-quoted literal** (security). `_resolve_mode`
   compares with `eq`, so `"preserve"` is the same request at runtime and was *not* the same
   request to the detector — a sixth site in double quotes, or via a variable, would have
   kept the count at five while a widening landed on `.cwf-rules/*.md`, the one path with no
   recorded mode for any other check to catch. The reviewer also named the asymmetry
   correctly: the `exact` pin matches a *function name*, which no quoting style can vary, so
   it never had this gap. Fixed both bypasses and demonstrated both failing.
2. **This record stated the invariant as `oct($v) & 077 == 0`** (security) — which, read as
   Perl, *is* the precedence trap this task exists to close. Corrected here. The reviewer
   believed the same shorthand in `hash-updates.md:27` was pre-existing; it was not — I wrote
   it in the `f` phase — so it is corrected too, with the reason spelled out in the doc so a
   future copy cannot be made wrong.
3. **The deliberately broken `ceiling_excess` was committed with no in-band marker**
   (security). After the commit a repo-wide grep would return two definitions, and a reader
   arriving via grep, or a model lifting the fence without its paragraph, would get the trap.
   The fence now carries the warning inside it.
4. **Traceability was partial and the gaps were silent** (best-practice) — AC1, AC3, AC4,
   AC5 named nowhere, and NFR3 skipped inside an otherwise contiguous run. Added the full
   § "Requirement traceability", which is also where NFR3's one recorded variance
   (`assert_ceiling` local rather than shared) now appears rather than only in `c-`.
5. **Only one of four whole-tree pins was shown capable of failing** (best-practice) — in a
   phase that produced *two* live examples of scanner pins failing silently. The sharpest
   finding of the round. All three remaining pins were mutated and watched to fail; see
   § "The other three whole-tree pins". Each also gained a "the scan reached a file known to
   contain a match" assertion, so an empty or mis-rooted walk fails rather than passing.
6. **The adversarial `mode` set was narrower than the cited checklist** (best-practice), and
   `undef` is exactly the gap the design invites: the required-ness check is `exists`, not
   truth — the choice that lets `mode => 0` through — which is also what lets `mode => undef`
   reach the resolver. Added `undef`, empty string, negative, `"0 but true"`, a reference and
   the near-miss typo `'preserv'`. All croak; none reaches `chmod`.
7. **TC numbers denoted different things inside one document** (best-practice). Three schemes
   were in play — this plan's, `t/cwf-manage-fix-security.t`'s, and `t/validate-security.t`'s
   TC-A* — with the parenthetical "existing" doing all the disambiguating in one place and
   none in another. A note above the table now states the scheme and names the three
   collisions.
8. **The headline result was not reproducible from the record reporting it** (best-practice).
   The numbers are the evidence, and the procedure behind them was not written down. Added
   the commands, the ordering, and why `umask` must precede the *clone*. The two in-phase
   test failures gained reproduction steps, and the coverage note gained its reason
   (core-modules-only rules out `Devel::Cover`) rather than only its decision.

**Re-verified after the fixes**: `cwf-manage validate` → OK; `prove -r t/` → 102 files,
**1847** tests, all successful; and both umask arms re-run against this phase's tree, with
the same convergence and the same counts in each arm.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **Convergence is the evidence, not a passing run.** Two clones made under different
  umasks landing on identical modes, identical `validate` verdicts and identical test counts
  proves umask-independence directly. A single tree run twice would not have.
- **Every whole-tree pin was mutation-tested, and two needed it.** The `'preserve'` pin had
  two live bypasses (a double-quoted literal, and a mode passed through a variable), either
  of which would have let a widening land on `.cwf-rules/*.md` — the one path with no
  recorded mode for any other check to catch. Both are closed and both were shown failing.
- **The document warning about the trap contained the trap.** `hash-updates.md`'s
  `oct($v) & 077 == 0` shorthand — written in this task's own `f-` phase — is the precedence
  bug it exists to warn about. Corrected here. Writing the trap into the warning is an easy
  mistake precisely because the shorthand reads correctly in English.
- **Two-lens rounds are the correct denominator for this phase**, not a shortfall; 8 findings
  applied, 0 rejected.
