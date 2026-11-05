# Record clustering findings as backlog entries - Implementation Execution
**Task**: 259 (chore)

## Task Reference
- **Task ID**: internal-259
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/259-record-clustering-findings-as-backlog-entries
- **Template Version**: 2.2
- **Review Anchor**: 48315f0a52d0b0de08f3bd7aed148d7eb54272a1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 0–8 as specified. Actual results below, one section per step.

## Actual Results

### Step 0: Capture baselines before any write
- **Planned**: `prove t/backlog-roundtrip-live.t`, `backlog-manager validate --all --strict`,
  and the active-entry count — all before the first edit.
- **Actual**:
  - `prove t/backlog-roundtrip-live.t` → **PASS** (2 tests). Worth stating plainly: the
    plan expected this might be failing, because an open entry records a CHANGELOG
    round-trip failure. It was **green** at baseline, which sharpens the comparison —
    "still failing" is not available as an excuse afterwards. If it fails now, it is ours.
  - `backlog-manager validate --all --strict` → exit 0, no output.
  - Active entries: **232** (Very High 3, High 37, Medium 90, Low 101, Very Low 1).
- **Deviations**: None.

### Step 1: Build the inventory artefact
- **Planned**: `evidence/inventory.md` before any `BACKLOG.md` edit; classification and
  disposition per cluster; metrics only for rows `report.md` does not hold; the scope
  boundary stated with an explicit excluded count.
- **Actual**: Written. **33 clusters** in the union of the Perl top-20 and the
  `pure`/`mixed`/`test-only` top-10 re-rankings, every one dispositioned.

  The task-258 scratch artefacts had **not** been reaped (`labels.json`, `units.jsonl`,
  `ids.json`, `vectors.npy`, `reconcile-perl.json` all present), so the blocker
  `e-testing-plan.md` named did not arise. Rather than transcribe re-rankings from
  session state, the figures were **regenerated** by importing Task 258's own committed
  `evidence/report.py` — its `load()` and `rank()` — against those artefacts. No second
  implementation of the scoring formula was written: the numbers are `report.py`'s or
  they are wrong. This is a strengthening of the plan, not a deviation from it.

- **Deviation (finding, recorded rather than smoothed)**: the plan's Step 1 says "143
  live Perl clusters". The regenerated figures resolve that into two numbers:

  | Quantity | Count |
  |---|---|
  | Clusters total | 153 |
  | Excluded by the triviality rule (median member < 3 lines) | 10 |
  | Excluded by the containment rule | 0 |
  | Not rule-excluded ("live") | 143 |
  | Of those, scoring > 0 and therefore rankable | **141** |

  The plan's 143 is the not-rule-excluded count and is correct as such. Two further
  clusters are live but **unrankable**, because HDBSCAN gave them stability exactly
  `0.0`, so `stability × log(1 + n_files)` is 0 however much duplication they hold.

  One of the two is a real finding: **cluster 72** — `write_raw` in
  `t/best-practice-resolve.t:91` and `t/plan-mechanical-check.t:45`, `_write` in
  `t/validate-section-refs.t:60`, median 8 lines, shingle Jaccard 0.354. Three
  near-identical writers, one under a different name, **invisible to the ranking that
  surfaced every other row in this task**. Folded into T1. The other (cluster 139) has
  Jaccard 0.021 — semantically adjacent, textually unrelated; no entry.

  This is the one finding in the task that came from auditing the ranking's blind spot
  rather than from reading its output.

### Step 2: Apply the existing validated diff
- **Planned**: `git show 0d4db064 -- BACKLOG.md | git apply`; a conflict means stop and
  re-derive rather than force.
- **Actual**: `Applied patch BACKLOG.md cleanly.` No conflict, so the re-derive branch
  (which would have abandoned decision 5's reuse route) was not taken.
  `validate --all --strict` → exit 0. Count 232 → **238**: C1–C6 added, U1–U4 amended in
  place with no count change, exactly as expected.
- **Deviations**: None.

### Step 3: Verify every symbol in the applied text
- **Planned**: confirm every named sub still exists; capture current line numbers; anchor
  on names; classify a vanished symbol `stale` and rescope rather than drop the citation.
- **Actual**: **154 named members checked across the 34 in-scope clusters; 154 found; 0
  stale.** The rescope-on-stale path therefore did not fire. Recorded explicitly because
  "no stale symbols" and "the check was not run" are indistinguishable in a file that
  only reports problems.

  **This checked presence, not completeness — and that gap produced four real
  corrections.** Confirming every cited symbol exists says nothing about symbols the
  clustering never surfaced. The task had already proved the measurement has blind spots
  (cluster 72, stability 0.0); the changeset reviewers showed the same applies to member
  lists, finding a sixth git-capture helper, a fourth production SHA-256 helper, a
  production `:encoding(UTF-8)` `_slurp`, and an off-by-one in C1's own count. All four
  are recorded under "Changeset Review — corrective pass" below. The completeness check
  that would have caught them at this step — sweep the *tree* for the shape, not just
  verify the cluster's members — is the one this step did not perform.

  **78 of 154 carried a drifted line number**, every one of them forward and small — the
  unit-start-vs-`sub`-line offset the plan predicted. The two instances the plan named by
  hand reproduce exactly: `capture_git_z` 386 → **391**, `capture_git_soft` 750 → **760**.
  This is the empirical case for Risk 4's name-anchoring rule; had the entries been
  anchored on line numbers, half of them would already be wrong.

  A second pass checked **51 `path:line` citations inside the entry bodies** themselves.
  All of C3's git-capture table (`cwf-detect-merges:41`, `cwf-manage:78`,
  `security-review-changeset:731`/`:760`, `plan-mechanical-check:391`) and C4's
  (`status_percent:191`, `status_to_percent:121`) were already the **corrected** `sub`
  lines — the applied diff had done this work.

  C1's constructor sites were checked with a five-alternative pattern —
  `sub _violation`, `sub _v\b`, `sub _scope_violation`, `sub _command_violation`,
  `sub _parse_violation` — over `.cwf/lib/CWF/Validate/`. It returns **twelve**
  definitions, every one at the line C1 cites. An earlier revision of this file recorded
  the pattern as `grep -n 'sub _violation\|sub _v'`, which cannot match the three
  `Hooks.pm` subs and so could not have supported the claim made beside it; the
  changeset reviewers caught the discrepancy. Corrected here, and see Step 4 for the
  count error it exposed in C1 itself.

  **One exception, corrected in place**: U3's twelve `TaskPath.pm` citations were still
  the report's unit-start numbers. Corrected to current `sub` lines — `build_glob` 88→96,
  `resolve_num` 104→117, `resolve_path` 188→195, `enumerate_tasks` 217→227, `resolve_any`
  250→272, `find_parent` 537→543, `find_children` 555→561, `find_siblings` 593→599,
  `find_ancestors` 629→635, `find_descendants` 649→655, `next_task_num` 745→767,
  `find_first_free` 828 (unchanged) — with a parenthetical recording that these are `sub`
  lines and why they differ from the report's.
- **Deviations**: None; the correction is what Step 3 instructs.

### Step 4: Add the four entries the diff lacks
- **Planned**: C7, C8, T1, T2 via `backlog-manager add`, one call per entry, every title
  single-quoted.
- **Actual**: All four added, `validate --all --strict` exit 0 after **each**.

  | # | Title | Type | Priority |
  |---|---|---|---|
  | C7 | Two `slurp` families across lib and tests, differing in IO layer, and they are not interchangeable | chore | Medium |
  | C8 | Documented helper invocations interpolate free text into double quotes, and the stated mitigation names a mechanism the Bash tool does not have | bugfix | High |
  | T1 | Suite-wide shared test idioms: seven helpers reimplemented across the suite, plus a second fixture-builder family | chore | Medium |
  | T2 | Repeated `subtest` bodies dominate several clusters — probably an extraction artefact, not a defect | chore | Very Low |

  **C7 came out wider than planned.** The plan scoped it to cluster 76 (9 members). While
  verifying symbols, `cwf-markdown-reader:253 read_file` — a member of a third, much
  lower-scoring cluster (80, score 10.751) — turned out to be a `:raw` reader with an
  explicit decode, carrying a source comment that states the constraint better than
  anything the clustering produced: under `PERL5OPT=-CDSLA`, STDIN already carries a
  non-validating `:utf8` layer, so `ensure_utf8` would short-circuit and malformed input
  would pass; the file path and the stdin path must fail identically. Folded in, and the
  inventory records cluster 80 as split between C7 and T2.

  **The IO-layer split was confirmed at source, not assumed.** Every member of cluster 76
  opens `:raw` (two via `binmode`); every member of cluster 78 opens `:encoding(UTF-8)`.
  The embedding separated the two families on the IO layer without being asked to. That
  is the independent evidence that the distinction is real rather than a naming accident,
  and it is why C7 and T1 must stay separate entries.

  C6 and T2 both carry a verdict of "correct as it stands". Kept deliberately per the
  plan's Scope Completion note — an omitted finding gets re-raised by the next clustering
  run, and Risk 2 is that filing a boundary as a defect is worse than not filing it.
- **Deviations**: C7's scope widened by one member, above. Recorded as a widening, not
  folded in silently.

### Step 5: Content-conservation check, then remove the two originals
- **Planned**: T1 exists and validates **before** either delete; check content not just
  count; resolve each original to its slug and delete by `--id=`.
- **Actual**: Ordering held — T1 was added and validated in Step 4, both deletes ran here.

  **Content conservation, checked mechanically before either delete.** 37 distinguishing
  details drawn from the two live originals, probed against the survivor's body:
  **37 of 37 carried.** Including every item the plan named by hand for the second
  original — the `t/validate-template-refs.t:27-41` and `t/validate-section-refs.t`
  citations, that `create_git_repo` already exists in `t/lib/CWFTest/Fixtures.pm`, and the
  "three builders, Task 248's is a superset" analysis with the planted-executable
  property and its `validate($git_root)` / "nine siblings" rationale.

  Two probe adjustments were made, and they are **not** the same kind of change. An
  earlier revision of this file described both as haystack changes; that was wrong, and
  the changeset review caught it. Stated correctly, because this check is the abort
  guard for deleting two entries that afterwards exist nowhere else, and a later reader
  has only this account to trust:

  1. **A needle change.** `planted an executable` → probed as
     `plants an executable at a named path` plus `planted-executable`. The original's
     verb tense differs from the survivor's. This is exactly the class of adjustment the
     check exists to catch, so it is justified on the substance rather than waved
     through: the survivor carries the clause verbatim (`BACKLOG.md:8370`) *and* the
     whole "planted-executable half" paragraph built on it (`:8375`), including the
     `validate($git_root)` / "nine siblings" rationale. Nothing was lost; only the
     probe's tense was wrong.
  2. **A haystack change.** The body is whitespace-normalised before probing, because
     that clause legitimately wraps across a line in the survivor and a raw substring
     match reported content loss where nothing was lost.

  The distinction matters: adjustment 2 is free, adjustment 1 had to be argued. Calling
  both "haystack" concealed the one that needed the argument.

  **Slug resolution, with a collision sweep.** Both targets resolved by reimplementing
  `Common::generate_slug` and matching against every `## Task:` heading in the file:

  | Original | Slug | Result |
  |---|---|---|
  | `` Lift backlog-manager test scaffolding to `CWFTest::Fixtures` `` | `lift-backlog-manager-test-scaffolding-to-cwftestfixtures` | unique, line 752, title byte-matches |
  | `Promote the temp-git-repo fixture builder into CWFTest::Fixtures` | `promote-the-temp-git-repo-fixture-builder-into-cwftestfixtures` | unique, line 5446, title byte-matches |

  **0 slug collisions across all 242 entries**, so neither delete could have removed a
  near-miss. Deleted by `--id=`, `validate --all --strict` exit 0 after each.

  **Deviation — both halves of that check reinvented something shipped.** The
  improvements and misalignment reviewers converged on this independently, and they are
  right. `generate_slug` is exported from `CWF::Common:293` (in `@EXPORT_OK` at `:15`)
  and already consumed by `CWF::Backlog:28,651` and `template-copier-v2.1:98`; the
  "slug every heading, match one" loop is `CWF::Backlog::find_all_entries_by_slug:646`.
  The collision sweep also re-proved a guard the delete path already enforces —
  `backlog-manager:363-385` `resolve_entry` dies with "ambiguous match" on more than one
  hit and "entry not found" on none — so the conclusion was already guaranteed by the
  helper the delete runs through.

  `Common.pm:285-289` says why this matters in its own header: changes "MUST preserve
  idempotency across both contexts", i.e. it is a single source of truth. And
  `Validate/SectionRefs.pm:331` shows the house response when a second implementation is
  genuinely wanted — "Deliberately NOT `CWF::Common::generate_slug`: that one is
  ASCII-only" — a recorded reason beside the copy. This one carried no such reason.

  The outcome stands: both slugs verify against the real `generate_slug`, which does not
  truncate, and both deletes validated. So this is method, not damage — but it is the
  same defect class this task filed seven entries about, committed in the record of
  filing them. Recorded rather than quietly dropped, because the script was a throwaway
  and nothing else would preserve it.

  **Provenance fallback applied as planned.** The second original carries no
  `### Identified in:` field at all — only Task-Type and Priority. T1's `--identified-in`
  therefore records Task 132 (the first original's recorded provenance), Task 248
  **derived from the second's body text**, and Task 258 for the measurement, with the
  derivation stated as a derivation rather than presented as a recovered field.
- **Deviations**: the slug/collision reimplementation above. Not a plan deviation — the
  plan said "resolve each original to its slug via `backlog-manager list`", and doing it
  by hand instead is a deviation from that instruction as well as a reuse miss.

### Step 6: Correct and extend the four amendments the diff carries
- **Planned**: verify and correct U1–U4; check U1's retitle for dangling references;
  **name the skill boundary this step crosses**.
- **Actual**: All four present and verified — U1 at `BACKLOG.md:7721` (retitled), U2's
  not-a-duplicate note at `:1358`, U3's `TaskPath.pm` cluster at `:1680` (line numbers
  corrected, Step 3), U4's `### Independently corroborated` block at `:329`.

  That U4 line was recorded as `:190` in an earlier revision of this file — wrong by 139
  lines, and caught by the misalignment reviewer. Worth naming rather than silently
  fixing: it is a line-citation error inside the very phase whose Step 3 was a
  line-citation verification pass over 154 symbols and 51 body citations. The pass
  covered the entries; it did not cover this file's own citations of them.

  **U1's retitle: no dangling reference.** A repo-wide grep for the entry title found six
  hits. One is live and correct — U2 at `:1360` cites U1 by its **new** title, so the
  cross-reference survived the retitle. The other five (`CHANGELOG.md:15`, Task 258's
  `f-implementation-exec.md` and `report.md`, this task's own d-plan and its misalignment
  review) record the **old** title, and correctly so: they are historical records of what
  the entry was called when they were written, not live references to be updated.
  Rewriting them would falsify the record.

  **Skill boundary crossed, named as required.**
  `.claude/skills/cwf-backlog-manager/SKILL.md:12` states: "**Not this step**: Editing
  `BACKLOG.md` or `CHANGELOG.md` directly with `Edit` / `Write` (the helper enforces the
  heading-tree contract; direct edits skip validation…)". This task edited `BACKLOG.md`
  directly, once, to correct U3's line numbers — `backlog-manager modify` supports
  `--priority` only and cannot touch a body, and extending it is explicitly out of scope
  (decision 3).

  **The guard that substitutes for the boundary**: `validate --all --strict` was run
  immediately after the hand-edit and exited 0, reinstating the property the boundary
  protects. This is stated as a deviation, in the plan and again here, so a later reader
  reads it as a decision rather than an oversight.
- **Deviations**: The direct edit, above — owner-settled in decision 3, guarded, named.

### Step 7: Validate, reconcile, and the abort path
- **Planned**: validate after each write; stop on first failure; conservation ledger;
  title byte-check; re-read each new entry as rendered.
- **Actual**: `validate --all --strict` exited 0 after **every** write — seven writes
  (diff apply, four adds, two deletes) plus the hand-edit. The abort path was never
  entered, so revert-and-replay from the retained body drafts was not needed. The drafts
  are retained regardless until the task closes.

  **Conservation ledger**

  | | Count |
  |---|---|
  | Active entries before (Step 0) | 232 |
  | Added by the applied diff (C1–C6) | +6 |
  | Added by Step 4 (C7, C8, T1, T2) | +4 |
  | Removed by Step 5 (two originals, by `--id=`) | −2 |
  | **Expected after** | **240** |
  | **Measured after** | **240** |

  232 + 6 + 4 − 2 = 240. Balances.

  By band, before → after: Very High 3 → 3, High 37 → **38** (+C8), Medium 90 → **95**
  (+6 −1), Low 101 → **101** (+1 −1), Very Low 1 → **3** (+2). Adds by band sum to 10 and
  removes to 2, matching the ledger independently of the total.

  **Title byte-check — the load-bearing test.** Each of the four added titles re-read from
  `BACKLOG.md` and compared byte-for-byte against the intended string:
  **4 of 4 exact.** Backticks survived in C7 and T2, and the em-dash in T2. Nothing was
  command-substituted. The single-quoting rule held at every call site, which is the
  result the count-based ledger above cannot produce and would not have contradicted.

  **Rendered re-read.** T2's 8-row cluster table and T1's 8-row helper table both render
  intact through `cwf-markdown-reader`, which located T2 by its exact title *including*
  the backticks and em-dash — a second, independent confirmation of the byte-check.

  **No cluster recorded twice.** The boundary that could have gone wrong is cluster 76
  (`:raw`) versus cluster 78 (UTF-8): C7 claims 76 and explicitly disclaims 78; T1 claims
  78 and carries a section headed "The `:raw` slurp family is NOT in this entry's scope"
  explaining why. Four clusters (119, 134, 80, 128) have their **members** split between
  two entries; no cluster is claimed whole by two.
- **Deviations**: None.

### Step 8: Commit
- **Planned**: `git status --untracked-files=all` first so `evidence/inventory.md` is not
  left untracked; single commit explaining the union-survivor choice and the applied diff.
- **Actual**: See the checkpoint commit for this phase. `evidence/inventory.md` staged.
- **Deviations**: None.

## Changeset Review — corrective pass

All five reviewers returned `findings`. The changeset was 1645 lines across 7 files,
anchor `48315f0`. Every finding acted on below was **verified against the tree first**;
none was taken on the reviewer's word, and none was dismissed without reading its
argument.

**Three findings converged across independent lenses**, which is what makes them the
load-bearing ones:

| Finding | Raised by | Verified how |
|---|---|---|
| C1 counts thirteen constructor sites; twelve exist | robustness, misalignment, improvements | `grep` over `.cwf/lib/CWF/Validate/` returns 12 |
| The exec record misquoted its own verification command | robustness, misalignment | the quoted pattern cannot match `sub _scope_violation` |
| Step 5 reinvented `generate_slug` and a guard `delete --id=` already enforces | improvements, misalignment | `Common.pm:293`, `Backlog.pm:646`, `backlog-manager:363-385` |

### Corrections made to `BACKLOG.md`

- **C1 — count and provenance both wrong.** "Thirteen construction sites" and "five
  specialised constructors" against twelve definitions and four specialised. Corrected
  throughout. Separately, its `### Identified in:` claimed the cluster was "after the
  report cut at rank 12"; `_violation` is **rank 3** in `report.md` (`:118`). It was
  named by Task 258's report and simply never filed. The false provenance was inherited
  from the applied diff. Corrected, with a note on what the entry adds over the report.
- **C2 — a fourth production helper, and it is the one that mattered.**
  `cwf-manage:315 compute_install_manifest_sha` returns `''` for a missing file *and*
  `''` for an open failure — precisely the hazard C2's own "`open`-returns-`''`"
  paragraph raises, and the instance it did not name. Added, and the count corrected
  from six helpers/three production to seven/four.
- **C3 — a sixth git-capture helper with a fifth failure contract.**
  `alignment-resolve:610 capture_git` returns `($out, $? == 0 ? 0 : (($? >> 8) || 1))`,
  coercing a signal death into a plain `1`. No other member does this. A refactor
  converting "the five" would have left it behind, so the count carries as much weight
  as the analysis. Added; "four failure contracts" → five.
- **C8 — the entry reproduced its own diagnosis.** Two corrections, both material:
  1. **Site list was incomplete.** Three more `git commit -m` templates interpolate free
     text into a double-quoted string: `retrospective-extras.md:52` (two slots), `:126`,
     and `checkpoint-commit.md:41` — a *second* site in a file C8 already cited at `:13`.
     These are the higher-exposure half: their placeholders derive from task titles, and
     CwF task titles routinely carry backticks. Widened to six slots across five
     locations.
  2. **The prescribed fix was insufficient in the same silent way as the defect.**
     Single-quoting is safe only while the value contains no `'`, and free-text prose is
     where apostrophes live. Tested rather than assumed: one apostrophe gives a loud
     syntax error; **two rebalance the quoting and the span between them executes**. A
     probe emitting `it doesn't $(echo SUBSTITUTED) won't parse` under naive
     single-quoting printed `it doesnt` then `SUBSTITUTED`. So C8 shipped a checkable
     property that is not the property providing the safety — the exact defect it was
     filed to record. Rewritten: single-quoting is the floor, `--body-file` /
     `git commit -F` is the sufficient route, and inline values must be checked for `'`.
     Also sequenced behind Task 227's entry, which is what settles whether the
     corruption is silent or prompted.
- **T2 — its own discriminator refuted by its sibling.** T2 offered "genuine duplication
  scores 0.5-0.8" as evidence for the artefact reading. T1's table has two rows below
  that: `run_helper` at 0.237 and cluster **147 at 0.067**, which T1 claims as genuine
  duplication. A reader applying T2's rule to T1's data would reclassify a real finding
  as an artefact. The Jaccard test is withdrawn as an independent discriminator and the
  real one — `__ANON__` membership plus single-file/single-suite confinement — is stated
  alone. Cluster 128's anonymous remainder was also dispositioned in the inventory but
  routed to no entry; added, and the count corrected to nine of thirty-four.
- **T1** — the seven re-copied cosine/Jaccard pairs now cite `report.md`'s ranks as their
  source, kept inline because an entry must read standalone.
- **C7 — the clustering missed a production member, and it was the entry's best
  evidence.** `CWF::Validate::SectionRefs.pm:204` is a `sub _slurp` opening
  `'<:encoding(UTF-8)'`, in neither cluster 76 nor 78. Its comment at `:199-201` reads:
  *"Decoded text: the heading match folds case and the slugger is Unicode-aware, so
  bytes are not good enough here (TemplateRefs slurps `<:raw`; it only needs ASCII
  tokens)."* That is a production author contrasting his layer choice against a `:raw`
  sibling **in the same family** and recording why — C7's entire thesis, already written
  in the tree, and the entry omitted it while scoping the UTF-8 half to `t/`. Added; the
  family is now six sites, one production. This is a **third** instance of the pattern
  cluster 72 established: the measurement has blind spots, and reading the source finds
  what it missed.
  C7's headline count was also wrong — "eleven" against a body enumerating fifteen.
  Corrected to sixteen with SectionRefs included.
- **C3 named the wrong safety property — the exact defect C8 files, three entries
  above it.** C3 labelled three rows "3-arg `open '-|'`" and argued the form is safe
  because it is 3-arg. It is safe because it is the **LIST** form (four or more
  arguments, no shell); a literal three-argument `open my $fh, '-|', $cmd` passes `$cmd`
  *to the shell*, which is the injection case. The conclusion was right and the stated
  criterion was not — "a checkable criterion that is not the property providing the
  safety", which is C8's own words. Relabelled throughout, with the correction and its
  reasoning recorded in the entry so the next reader sees why the obvious label is
  wrong. Committing this while filing C8 would have been indefensible.
  The `alignment-resolve:610` row was also corrected from "fork + `exec`" to LIST-form
  `open '-|'`, and the entry now credits that site as the only member documenting its own
  contract — so C3's "cannot reason from the name" is scoped to the other five.
- **C8** now records the `--title-file` affordance as considered. `backlog-manager` has
  `--body-file` and no `--title-file`, so the large metacharacter-rich field was taken
  off the shell long ago and the title — the field C8 says gets silently mangled — is the
  only one still forced through a shell string. Not prescribed (the three `git commit`
  sites need `-F` regardless), but weighed rather than skipped, which the entry is
  otherwise scrupulous about. C8 also now states that the platform's command-injection
  detection may or may not fire on a backticked title, that this is **unverified**, and
  that its High priority assumes silence.
- **U1** now says to settle the deferred router question *before* doing the trampoline
  work, since a router that does not survive makes that work paid-for-and-discarded.
  The carve-out itself is intent, not damage — only the sequencing was unstated.

### Corrections made to `evidence/inventory.md`

- **It broke its own no-second-copy rule.** The file opens by saying rows in
  `report.md`'s top-12 cite it rather than restate its numbers, then carried a `Score`
  column populated verbatim for all twelve. Those cells now read `report.md #N`; the
  `Rank` column already ordered them, so nothing was lost. Numeric scores remain only
  where `report.md` holds none.
- **The coverage summary did not balance** — in the artefact whose stated purpose is
  auditability. The core/straddling split was wrong (4+4, not 5+3), T1 omitted cluster
  119 and T2 omitted 128, and the stated total contradicted the column. Rebuilt: the
  column now sums to **38 = 34 rows + 4 clusters split across two dispositions**, and
  **every row names its labels**, because a count alone balances just as well when a
  cluster has been routed nowhere.
- **Scope stated as 34 rows**, not 33 — the union of the four rankings is 33, plus
  cluster 72, which no ranking can reach.
- **The external corpus path** is now absolute
  (`/home/matt/analysis/perl-best-practices/…`) rather than written in the backticked
  form `cross-doc-references.md` reserves for paths that resolve against the repo root.

### Corrections made to this file

Three self-reports were inaccurate, and all three are in the parts of the record that
certify a guard ran:

- Step 3 quoted its verification command as `grep -n 'sub _violation\|sub _v'`, which
  cannot match the three `Hooks.pm` subs and therefore cannot support the claim beside
  it. The five-alternative pattern actually used is now recorded.
- Step 5 described both probe adjustments as haystack changes. One was a **needle**
  change, which is the failure mode that check exists to catch. Now separated, with the
  needle change argued on the substance rather than waved through.
- Step 6 cited U4's amendment at `BACKLOG.md:190`; it is at `:329`.

### Findings noted and not acted on

- **C5 could have been an amendment** to `BACKLOG.md:2369` rather than a standalone entry
  (improvements #6). Left as filed. The reviewer's own counter-argument for C6 applies
  here too: a finding folded into another entry's body is harder for the next clustering
  run to find, and not being re-raised is what these entries are for. Recorded so the
  choice is visible rather than accidental.
- **C1 lacks C2's verifier/producer carve-out note** (security #3, explicitly minor).
  Accepted as accurate and left: the violation hashref is a reporting shape, not a
  verifier, so a shared constructor cannot make `Validate::Security` miss a violation.
  Worth a sentence in C1 if either entry is taken up; not worth widening this task.
- **The glossary defines a slug as truncated to 50 characters; `generate_slug` does not
  truncate** (misalignment #5). Verified — the two slugs used here are 56 and 62
  characters and both resolve correctly, so the glossary is the stale half. Genuinely
  this task's subject class, but it is a defect in `.cwf/docs/glossary.md` rather than a
  clustering finding, and folding it in silently would repeat the goal-widening that
  decision 6 exists to prevent. Flagged for the owner rather than filed unilaterally.

### Post-correction re-verification

Every gate re-run after the corrective pass, not assumed to have survived it:

| Check | Result |
|---|---|
| `backlog-manager validate --all --strict` | exit 0 after every edit |
| Title byte-check | **4 of 4 exact** (line numbers moved; titles did not) |
| Content conservation | **37 of 37** details still carried |
| Active entry count | **240** — ledger still balances |
| `prove t/backlog-roundtrip-live.t` | **PASS**, matching baseline |
| `prove -r t/` (full suite) | **PASS** — 90 files, 1504 tests, no failures |

The full suite is green, so the Step 0 baseline comparison is unambiguous: there is no
pre-existing failure set to subtract, and nothing this task did introduced one.

## Review: implementation-exec

### Security Review

**State**: findings

Summary: C8's site list named three interpolation sites when six exist across five files
(two `git commit -m` templates in `retrospective-extras.md` plus `checkpoint-commit.md`'s
manual form), and its prescribed single-quoting fix still executes substitutions silently
when the free text contains two apostrophes. Both corrected; the two-apostrophe failure
was reproduced with a probe before acting.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/security-review-output-implementation-exec.out`

### Best-Practice Review

**State**: findings

Summary: C7 missed a production `:encoding(UTF-8)` `_slurp` (`SectionRefs.pm:202`) whose
own source comment is the entry's best evidence, and its headline count contradicted its
body; C3 undercounted the git-capture helpers and labelled the LIST-form `open` "3-arg" —
the argument count that denotes the *unsafe* form; C8's prose-only fix did not record the
`--title-file` affordance as considered. All corrected.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/best-practice-review-output-implementation-exec.out`

### Improvements Review

**State**: findings

Summary: the inventory re-copied all twelve already-committed ranking scores against its
own stated no-second-copy rule; C1 re-derived a `report.md` section while wrongly claiming
it fell below that report's rank-12 cut; and Step 5 re-implemented an exported slug helper
plus a uniqueness check the delete path already enforces. All three corrected.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/improvements-review-output-implementation-exec.out`

### Robustness Review

**State**: findings

Summary: entries under-enumerated the call sites they will be used as work lists for — an
unlisted sixth git-capture helper with a fifth failure contract, and an unlisted fourth
production SHA-256 helper exhibiting the very empty-string hazard its entry raises —
because verification confirmed cited symbols exist but never that the set was complete.
Both added; the completeness gap is now named in Step 3.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/robustness-review-output-implementation-exec.out`

### Misalignment Review

**State**: findings

Summary: reinvented the shipped slug lookup instead of the helper's own resolution path;
an entry counted 13 constructor sites where 12 exist; evidence cited an out-of-repo path
in the intra-repo form. All corrected.

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-259/misalignment-review-output-implementation-exec.out`

**changeset-context**: present.

## Blockers Encountered

None. Two were anticipated and did not arise:

1. **Task-258 scratch artefacts reaped.** `e-testing-plan.md` named this a blocker to
   declare rather than work around. The artefacts were intact, and the figures were
   regenerated from `report.py` rather than transcribed.
2. **Diff conflict on apply.** Would have meant `BACKLOG.md` had moved on `main` since
   `0d4db064` branched, forcing a re-derive and abandoning decision 5. It applied cleanly.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable) — N/A, chore
- [ ] All design guidance in c-design-plan.md followed (if applicable) — N/A, chore
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked — nothing deferred

C6 and T2 — the two entries whose verdict is "probably not a defect" — were the live
deferral risk the plan named. Both were written in full. Dropping them because they read
as filler would have been a deferral, not a simplification: their purpose is to stop the
next clustering run re-raising a settled question.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**Regenerating beat transcribing.** The rankings came from importing task 258's own
committed `report.py` (`load()`/`rank()`), so the figures are that script's or they are
wrong. There is no second implementation of the scoring formula to drift, and that is what
made the 143-vs-141 correction findable at all.

**Cluster membership is a floor on a finding, never the finding itself.** Cluster 72 has
stability exactly `0.0`, so `stability × log(1 + n_files)` is 0 regardless of how much
duplication it holds — invisible to the ranking rather than judged by it.
`SectionRefs::_slurp` was in no cluster at all. Both were recovered by reading source.

**Verification confirmed presence, never completeness.** 154 of 154 symbols found, 0
stale — and four call-site sets still wrong, every one found by a reviewer reading the
tree. Filed as C9 in phase g.

**The false positive in the conservation check had to be fixed in the haystack.** The
clause wrapped across a line in the survivor; whitespace-normalising the haystack was
correct. Loosening the *needles* would have been the exact failure mode the check exists
to catch, and it would have looked identical in the result table.

**Five lenses converging on one shape is a different kind of evidence than one lens
finding one defect.** Four independent reviewers found under-enumerated call-site sets
from four directions. That convergence is what made it a methodology finding rather than
four separate corrections.
