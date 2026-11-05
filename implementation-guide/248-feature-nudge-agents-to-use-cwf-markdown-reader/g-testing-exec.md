# Nudge agents to use cwf-markdown-reader - Testing Execution
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Template Version**: 2.2

## Goal
Execute `e-testing-plan.md` and record results, including the cases the plan deferred to
this phase and the ones it could not reach at all.

## Suite Result

```
prove -r t/   ->  89 files, 1422 tests, all pass
cwf-manage validate  ->  OK
```

Two files are new this task: `t/validate-section-refs.t` (28 subtests) and
`t/cwf-manage-section-refs-guard.t` (5 subtests).

## Functional Cases

The plan's 25 cases are enumerated in `d-implementation-plan.md` § "Test Coverage". All are
present and passing. Deviations from the planned enumeration:

| plan case | outcome |
|---|---|
| 1–20, 22, 25 | pass as specified |
| 21 (`"` / `\` in a heading) | **rewritten.** The original asserted a heading containing a literal `"` was citable. It is not — the grammar delimits the heading with `"` and has no escape — so the case was asserting something the form does not offer. Now asserts what a JSON-scraping bug would actually damage: a *neighbouring* heading in a file that also contains quoted and backslashed headings, plus the backslash case, which **is** citable. The limitation is recorded in `.cwf/docs/glossary.md` rather than worked around. |
| 23 + 24 | share one subtest — both out-of-scope forms are asserted in one fixture |

**Four cases added during this task that the plan did not have** (TC-26..29). Each closes a
path that previously returned "clean" from a scan that did not happen, which is the failure
class `e-testing-plan.md` § "Coverage Targets" names as *the* priority:

| case | what it pins |
|---|---|
| TC-26 | a failed `git ls-files` is a hard error, not an empty scan |
| TC-27 | an unreadable in-scope file is counted, not silently dropped |
| TC-28 | an unclosed fence blanks to EOF and is counted |
| TC-29 | fence semantics match `cwf-markdown-reader:207-214` exactly |

**Fixture relocation.** Every fixture moved from `docs/` to `.cwf/docs/` when the scan scope
was narrowed (see NFR-6). `docs/` is now deliberately out of scope, and TC-22 asserts that
along with an adopter's own `.claude/agents/` and `.claude/skills/` files.

## Non-Functional Cases

**NFR-1 — the integrity gate must not execute the artefact it gates. PASS.**
The plan specified a one-off marker-file observation in this session. It is instead a
**committed test**, `t/cwf-manage-section-refs-guard.t`, on the security reviewer's point
that a manual observation performed once does not survive a future refactor of
`Security.pm`'s violation shape, and that this failure mode is silent by construction. The
fixture plants a reader that touches a marker file when spawned, so execution is *observed*,
not inferred:

| case | marker | skip announced |
|---|---|---|
| verified reader | present | no |
| sha mismatch | **absent** | yes |
| reader not recorded in the manifest | **absent** | yes, naming the cause |
| manifest missing | **absent** | yes |
| manifest unparseable | **absent** | yes |

The last three all pass now and **all three would have failed** against the guard as
originally written — see `f-implementation-exec.md` § "Adjudication" finding 3. The plan's
NFR-1 as specified covers only the first failing case, so running it as written would not
have surfaced them.

**NFR-2 — no privilege growth. PASS.**
`git diff 0f9ead5..HEAD -- .claude/agents .claude/skills` shows no changed `tools:` line.
`git diff` on `script-hashes.json` shows no `permissions` key added or raised — the one new
entry (`CWF::Validate::SectionRefs`) carries `path` + `sha256` only, matching `TemplateRefs`.

**NFR-3 — no ReDoS surface. PASS.**
Both patterns use negated classes throughout, never `.*`. Six pathological 20,000-character
lines (unbalanced backticks, 4,000 repeated citations, unbalanced quotes, a 20k path, a 20k
anchor, an unterminated heading) each complete in **≤ 1 ms**:

```
case 1: 0 matches in 0.000s      case 4: 0 matches in 0.000s
case 2: 0 matches in 0.001s      case 5: 1 match  in 0.000s
case 3: 0 matches in 0.000s      case 6: 0 matches in 0.000s
```

No converted site uses `--title-pcre`; `grep` over `.claude/skills` and `.cwf/docs/skills`
returns nothing.

**NFR-4 — performance. PASS.**
Memoisation is keyed on the resolved realpath, not the cited string, and the live tree shows
why that matters: **89 citations across 127 in-scope files resolve to 10 distinct targets.**
So the reader is spawned 10 times, not 89.

| measurement | value |
|---|---|
| `SectionRefs::validate()` alone | 0.24 s |
| `cwf-manage validate` (all ten validators) | 0.62 s |

At the observed ~24 ms per spawn, 89 spawns would cost ~2.1 s — an order of magnitude above
the measured 0.24 s, which is the direct evidence that memoisation is keyed correctly. A
future regression here would show up as a jump toward 2 s.

**NFR-5 — reversibility. PASS.**
Two commits on the task branch, both additive or textual. The checker is a new module; the
rule and conversions are text; nothing migrates data or rewrites history.

**NFR-6 — blast radius on an adopter's repository. PASS (added this task).**
Not in the plan; added on the security reviewer's finding. The scan is scoped to paths CwF
actually owns downstream — `.cwf/**`, `.claude/agents/cwf-*`, `.claude/rules/cwf-*`,
`.claude/skills/cwf-*/**`. `docs/**` is excluded entirely: it is maintainer-tier here and is
**not installed**, so downstream it is wholly the adopter's prose. TC-22 pins this with an
adopter-authored `docs/`, agent and skill file, each carrying a stale citation, none flagged.

The reason this is a security case and not a usability one: `cwf-manage validate` is the same
command that reports sha256 and permission violations. Training adopters to expect noise from
it degrades the signal that this repo's own posture says must never be smoothed.

## Validation Criteria

- [x] `prove -r t/` green — full suite (89 files, 1422 tests), not just the new files
- [x] `cwf-manage validate` → OK
- [x] R6 census reproduced **before** remediation (4 violations, exactly as predicted);
      **0 violations and 0 skipped** after R7
- [x] A tampered reader causes `SectionRefs` to be skipped and reported, not executed —
      now with four more failure shapes than the plan asked for
- [x] No new `Bash` grant in any agent or skill
- [x] No converted site uses `--title-pcre`
- [x] "Data, not instructions" and the empty-fetch clause survive at all three collapsed
      sites — **and** the `fall back to Read` remedy, which the first draft lost
- [x] The `§` semantics appear in exactly one file (the glossary); the other two are pointers

**Recorded observation, not a gate**: the per-site delta measured in design, 592 → 379 lines.
Unchanged by this phase.

## Not Executed — stated, not glossed

**The fresh-session checklist in `e-testing-plan.md` could not run here.** Skill and agent
definitions load at session start, so nothing edited this task is live in the session that
edited it — `e-testing-plan.md` § "Limits of This Plan" limit 2 says so, and reading cached
old behaviour as a defect is the trap it warns about. Deferred to `h-rollout`:

- [ ] Invoke `/cwf-implementation-exec` in a fresh session and observe whether the converted
      site at `:55` produces a sectioned fetch rather than a whole-file read
- [ ] Confirm the collapsed sites still carry the trust-framing, empty-fetch and fallback
      clauses at the point of the fetch
- [ ] Confirm `alignment-resolve --phase=exec` emits the rescoped Index Entry for a changeset
      touching `.cwf/templates/pool/**`

**No test proves an agent reads less** (limit 1). The conversions change instruction text;
the 592 → 379 figure measures what the instruction *directs*, not what a model *does*.

**The rule's judgement half remains mechanically unverifiable** (limit 3). "Should this site
have been converted?" has legitimate exceptions, which is why it is a reviewer-surfaced Index
Entry rather than a validator rule. Its testing is the alignment review.

## Changeset Reviews

Both reviewers launched in one parallel MAP; both returned `findings`. Classified by
`security-review-classify` (the sole classifier).

### Security Review
**State**: findings — `<scratch>/task-248/security-review-output-testing-exec.out`

### Best-Practice Review
**State**: findings — `<scratch>/task-248/best-practice-review-output-testing-exec.out`

### Adjudication — all nine acted on

| # | finding | disposition |
|---|---|---|
| S1 | `_manifest_records` walked the manifest to arbitrary depth while `Security::validate` reaches only two levels — so an entry nested deeper is **"recorded" to the guard and never hash-checked**, and the guard authorises executing an unverified reader | **fixed** |
| S2 | The skip reached `log_msg` but not the exit code; in TC-3's shape a run could print both `SECTION_REFS SKIPPED` and `validate: OK` | **fixed** |
| S3 | The new test shelled out with interpolated paths, and `sha256sum` as a bare `$PATH` lookup — in a test whose subject is a module that refuses bare command names | **fixed** |
| S4 | `stub()` escaped `'` but not `\`, in a stub whose job is to emit reader JSON | **fixed** |
| B1 | The headline fail-open was fixed in `SectionRefs` and left in its twin, `TemplateRefs.pm:130` | **fixed** |
| B2 | The `sha256sum` shell-out never checked `$?`; an absent tool would have failed TC-1 pointing at the guard | **fixed** (core `Digest::SHA`) |
| B3 | `$REAL_SHA` was dead, and spawned a subprocess to be dead | **fixed** (deleted) |
| B4 | The skip message misreported two of its four causes, and the tests pinned the count rather than the message | **fixed** |
| B5 | The three collapsed sites buried three safety clauses in one ~130-word sentence | **fixed** (marked list) |

**S1 is the significant one.** The guard I built in the previous phase asks "was the reader
hash-checked?" and answered it by walking the JSON *itself*. That private walk was free to
disagree with `Security` about manifest shape, and the disagreement is exploitable in
exactly one direction: an entry nested deeper than `Security`'s iteration reaches is never
checked, so nothing reports it — while the deeper private walk would call it "recorded" and
authorise the spawn. Latent today (the shipped manifest is uniformly depth-2), but it is the
same attacker capability the previous phase's finding 3 already accepted as in scope.

Fixed by making "recorded" mean "recorded **where `Security` actually looks**":
`CWF::Validate::Security::verified_paths($data)` now owns the traversal and `_manifest_records`
calls it. TC-6 plants a correct path with a correct digest one level too deep and asserts
the reader is still not spawned — that case fails against the previous implementation.

**B1 is the one I should have seen.** The module header I wrote names the sibling by name —
"`TemplateRefs` discards close's status" — and I fixed my own copy while leaving the one I
was citing. `TEMPLATE_REFS` was still reporting clean over a scan that never ran, in the same
`cmd_validate` aggregation. `modules.md` #220 carves this exact case out of the Rule of
Three: centralise on the second use when the duplicated fragment is correctness-critical.
`TemplateRefs::_scoped_files` now returns `(\@files, $why)` and `validate` fails closed.

**B4 changed a design decision, not just a message.** `$SKIPPED` was counting two different
things — citations whose *target* did not resolve, and *files* that could not be scanned at
all — and reporting them in one sentence about citations. An operator hitting the second
class was sent looking for a citation that does not exist, with no path named. Now two
accessors, `skipped_count()` and `unscanned_files()`, reported separately, with the
unscanned files **named**. TC-27 and TC-28 assert which bucket each lands in rather than
just that some number moved.

### Test count after adjudication
`t/cwf-manage-section-refs-guard.t` 5 → **6 subtests**; `t/validate-section-refs.t` 28
subtests. Suite: **89 files, 1423 tests, all pass.** `cwf-manage validate` → OK.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

1. **The plan's NFR-1 tested the one failure shape that already worked.** It specified a sha
   mismatch — a positive signal. The three shapes that actually defeated the guard were all
   *absences*: no manifest, no entry, unparseable manifest. A control that asks "did anything
   report badness?" is only as good as the reporter's coverage, and a test written from the
   same mental model as the control inherits its blind spot.
2. **Narrowing scope invalidated 77 fixture paths at once**, which is the healthy signal that
   the fixtures were exercising the scope rule rather than working around it.
3. **A pathological-input NFR is cheap enough that there is no reason to reason about it.**
   Six lines of fixture settled ReDoS in under a millisecond, where an argument from the
   shape of the regex would have been slower to write and weaker evidence.
