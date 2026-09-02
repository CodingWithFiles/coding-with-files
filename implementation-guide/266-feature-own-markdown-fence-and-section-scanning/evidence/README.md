# Task 266 — evidence

The blocking comparison for the fence/section convergence, the observation that
TC-47 was red before its fix, and the advisory NFR1 measurement.

**One prose file, deliberately.** An earlier version of this directory split the
method (here) from the result (`comparison.md`), and the split did not hold: the
axis table, the corpus count, the negative-control statement and the
twelve-document narrative all ended up in both, so a re-run that shifted a row
count had two documents to update and nothing to make the second one fail if it
was missed. That is the same "rival source of truth" argument this task applies
twice inside `.cwf/docs/reference/cwf-markdown-reader.md`, so it applies here.

## Files

| file | what it is |
|---|---|
| `compare-run.pl` | the orchestrator: scratch guard triad, baseline extraction, two passes, negative control, diff, blocking-class check |
| `compare-capture.pl` | one pass: six axes over a fixed corpus, `axis<TAB>key<TAB>value`, sorted |
| `observe-red.pl` | runs TC-1, TC-14a and TC-47 against an arbitrary `.cwf/lib`, so their red states can be observed against the baseline after the fixes have shipped |
| **`repair-nested-fences.pl`** | **rewrites tracked markdown IN PLACE.** Dry-run unless `--apply`. Its pairing heuristic recovers *intent* and **got one of twelve wrong**; always read the diff. Full caveats in its own header |
| `nfr1.md` | the advisory before/after medians and spreads |
| `nfr1-measure.pl` | the timing harness |

Reproduce, from the repository root:

    implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/compare-run.pl

It exits 1 on a blocking-class delta and prints the full delta list's path.

**These scripts are outside the integrity manifest — read the diff before running
one.** All five live under `implementation-guide/`, not `.cwf/`, so
`script-hashes.json` does not record them; and `cwf-manage validate` is
allowlist-based — it verifies files it already knows about and never scans for
unrecorded ones, so a modification to any of these is invisible to every
integrity gate CwF has. `compare-run.pl` in particular `use lib`s a tree
extracted from a git ref and executes helper scripts out of it. The residual is
bounded — the files are tracked, so a change is a reviewable diff — but that
bound is worth stating beside the instruction to run them rather than left to be
inferred.

## What the two passes are

`compare-run.pl` extracts `.cwf` at the task's baseline (`6a981088`,
v1.1.265) into a guarded scratch subdirectory and runs `compare-capture.pl`
twice: once with that tree on `@INC` and its helpers on the path, once with the
working tree's. **The corpus is the same in both passes** — the live
`git ls-files -- '*.md'` — because the code is the variable and the documents
are not.

The extraction is `git archive` plus `tar -xf -C <extract>`, not a checkout, so
`worktree-process.md` does not bind (an archive has no `.git` and no working
tree). The guarded `EnterWorktree` path could not be used here in any case: it
has one creation call with no per-call ref parameter, `worktree.baseRef: head`
is pinned in committed project settings, and the raw `git worktree add <commit>`
workaround is prohibited.

**Why the baseline is extracted rather than captured before the work started.**
Taking the "before" axes against the still-baseline tree would drop the
`git archive`, the dual `@INC`, the guard triad and the negative control — and
it does not work, because this task edits workflow files at every step,
including its own plan, so the two passes would compare different *content* as
well as different code. The extraction is what holds the corpus fixed.

## The negative control, which is the point

The failure mode of this run is a clean bill of health. Every plausible operator
error — tar not extracted, `@INC` ordered wrong, both passes in one process
where `%INC` caches the first `CWF::MarkdownParser` — produces zero deltas,
which the gate would read as a pass. So each capture records
`$INC{'CWF/MarkdownParser.pm'}` **and its sha256**, and the driver dies if the
two are equal. A gate that cannot tell "no difference" from "same library twice"
is not a gate.

```
negative control OK:
  before <extract>/.cwf/lib/CWF/MarkdownParser.pm
         a0d20efe2164896edb580be9248a332ef12ca8c113fcf60f119b8872b8817fea
  after  <repo>/.cwf/lib/CWF/MarkdownParser.pm
         b78d2892ec25193df18b88ae211d06599672c37cd891d0fbe8aaf0206f20fc82
```

Working tree unchanged across the extraction: `git status --porcelain --
.cwf/lib .cwf/scripts` identical before and after, and
`<extract>/.cwf/lib/CWF/MarkdownParser.pm` present. Both asserted by the driver
before either pass ran.

## Derived values only

Booleans, indices, counts, rule names, paths and sha256 digests. A value
extracted from a document is recorded as its digest — with one exception, the
literal sentinel `Unknown`, which is not document text and which the blocking
rule for axis 1 has to be able to see.

## The result

Corpus: **2511** tracked `.md` files, counted into the capture *and asserted
against a floor by the driver* — recording the count alone did not make an
empty corpus visible, because `0 == 0` across two passes is not a delta.

**The row counts below are valid only against the tree this ran on** — the
working tree of this task's **Pass 2** checkpoint commit (parent `393b17a6`),
2511 tracked `.md` files. The corpus is `git ls-files -- '*.md'`, which is
fixed *across the two passes of one run* — that is the property this section
establishes — and drifts across time with every later commit that adds or
removes a markdown file. A future reader who re-runs the driver and gets
different row counts is seeing corpus drift, not a regression, and nothing in
the numbers alone distinguishes the two. The **delta count** is the durable
result; the row counts are the evidence that the axes were populated when it
was taken.

The Pass 1 figures were 2501 files and 24561 rows at commit `8531b96a`; the
difference is ten markdown files added since, which is exactly the drift this
paragraph exists to warn about.

| axis | rows (before) | rows (after) |
|---|---|---|
| `1-field` | 10044 | 10044 |
| `2-section` | 10044 | 10044 |
| `3-review-complete` | 2017 | 2017 |
| `4-backlog` | 497 | 497 |
| `5-apply-artefacts` | 9 | 9 |
| `5-backlog-add` | 4 | 4 |
| `5-perlconventions` | 3 | 3 |
| `5-sectionrefs` | 4 | 4 |
| `5-templaterefs` | 7 | 7 |
| `5-write-positions` | 2017 | 2017 |
| **total** | **24646** | **24646** |

The `control`, `corpus` and `timing` rows (4 more) are excluded from the table
and from the diff — `load()` skips `control` and `timing`, and `corpus` is
asserted rather than compared.

**Deltas: 0.** No blocking-class delta and nothing to adjudicate — no
`review_complete` 0 → 1 (which D10 says can never be an intended fix, so an
explanation would not discharge one), and no field extraction whose "after"
value is `Unknown`.

That is only meaningful because of what happened *before* the run. The widened
rule found **twelve historical workflow documents** whose fences are malformed
in the way the roster describes, and each one's `**Status**` line had become
unreachable — exactly the class this gate blocks on. They were repaired first,
so the comparison is clean rather than uninformative; had they not been, this
run would have reported twelve blocking deltas.

See `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster` for what
the malformation is. **Not restated here**, for the reason that section itself
gives.

### The repair, and the one it got wrong

The repair lengthened outer delimiters and changed nothing else, asserted by
stripping every backtick/tilde run from both versions and requiring byte
equality: 12 files, 40 delimiter lines, 40 insertions and 40 deletions.

**Eleven were right and one was not**, and the reason is worth keeping. The
repair recovered the author's intent from the info string — a delimiter carrying
one is an opener, a bare one closes the innermost open block. In task 123's
`c-design-plan.md` the quoted document contained *its own* fenced prompt
template, so two bare delimiters were both openers and the heuristic paired the
wrong two. The byte-equality assertion could not catch it: stripping the runs
erases exactly the thing that changed. Corrected by hand, and
`t/markdown-fences.t` now gates the corpus so the class has a detector rather
than a one-off repair — while stating in the file what it can and cannot see.

### The two regions where the oracle cannot answer

Both are recorded as expected divergence rather than adjudicated:

- **inside frontmatter**, `cwf-markdown-reader` classifies nothing, so
  `fence_map`'s own classification is authoritative;
- **in a lone-CR file**, the reader splits on `/\r\n|\n|\r/a` while neither
  `readline` nor `split /^/` breaks on CR, so the two disagree about where lines
  are before any fence question is asked. Visible in the capture:
  `5-templaterefs planted|cr.md|line 1` against `crlf.md|line 4` and
  `lf.md|line 4`, for three files with identical content in three terminator
  families. The line-model convergence does **not** close this — `split /^/`
  does not break on CR either.

### Where FR6 is measured

`b-` FR6 asked for a lone-CR line-number axis. There is **no sixth axis**: a
reported line number is already a compared value on axis 5, so lone-CR inputs on
the `TemplateRefs` fixture side pin the property without asserting a reach the
code does not have. `SectionRefs` does *not* scan host markdown —
`_scoped_files` enumerates `.cwf/*.md`, `.cwf/*.md.template` and
`.claude/**/cwf-*.md` only — so FR4a's premise about renumbering host reports
does not survive checking. That is a deliberate scope boundary, not a gap.

### The alignment doc set (`b-` FR7)

Axis 2 records `## Index Entry` presence for every corpus file and shows **0
deltas**, so the widened rule adds and removes no index entry.
`alignment-resolve` resolves **18 entries** with no `dropped:` and no `skipped:`
line, before and after.

The new `unclosed fence` disposition therefore fires on nothing here, which is
the honest reading: it exists so a doc whose fence never closes stops leaving
the review set under `skipped:` — the count a reader takes to mean "ordinary
documentation" — and there is no such doc under the docs root today. The capture
is the measurement; no second rig was built for it.

### Two axes needed fixtures, and the reason is the finding

`PerlConventions::validate` and `TemplateRefs::validate` report **nothing** on a
clean tree, and an axis whose every row is empty measures nothing — which is the
precise shape this gate is supposed to refuse. Both therefore also run over a
planted tree:

- `PerlConventions` gets two files. One names the row-1 pattern **inside a
  comment**, which stripping must remove. The other is the **glue case**: a
  comment whose last word is `get_workflow` immediately above a line beginning
  `_files($x);`. If a blanked comment loses its terminator and the rejoin is
  `join ''`, those two lines fuse into `get_workflow_files($x);` and a violation
  appears that is not in the source. Both passes report exactly one violation
  (`state_metric_context`, the real one) and no `phase_set_contract` — so the
  sentinel-plus-rejoin half of the conversion is demonstrated, not assumed.
- `TemplateRefs` gets the three-terminator fixture described above.

The `cwf-apply-artefacts` axis needed two corrections of its own, both recorded
because each produced a *passing* axis that measured nothing:

1. without `CWF_UPGRADE_RESOLVE=new` the helper aborts at the `CLAUDE.md`
   conflict prompt with no tty, so the digest was of a file nothing wrote —
   equal across both passes for the worst possible reason. **Safe here because
   the apply runs against a throwaway `File::Temp` git root and the variable is
   `local`-scoped; audit any future use where that does not hold.** The variable
   converts an interactive conflict prompt over `CLAUDE.md` into an automatic
   "take the new artefact", and `CLAUDE.md` directs agent behaviour — so lifting
   this idiom into a real `cwf-apply-artefacts` upgrade would silently overwrite
   host-authored agent instructions with no gate;
2. handing the baseline helper the *live* manifest makes it exit 3, because
   `.gitattributes` is not in its dest allowlist. Each pass now runs its own
   code against its own artefact tree, which is the pairing that answers "did
   the line-model conversion change the bytes written".

### The `backlog-manager add` axis is weak, and says so

Both the with- and without-final-newline bodies produce the same `BACKLOG.md`
digest, in both passes. The property holds, but the fixture cannot distinguish
"the terminator was restored" from "the serialiser would have added one anyway".
It is recorded as a same-in-both-passes assertion, not as proof of the specific
mechanism; `t/backlog-manager.t` carries the unit-level assertion.

### Elapsed time, library-level

| pass | run 2 | run 3 |
|---|---|---|
| before (v1.1.265 baseline) | 2.220 s | 2.222 s |
| after (working tree) | 1.562 s | 1.554 s |

Both passes make the same two sweeps over the same 2511-file corpus in the same
process shape, so this isolates the library change from process startup — which
is what the concern about `has_section` becoming a slurp is actually about. The
user-visible numbers are in `nfr1.md`.

**Pass 1 recorded this the other way round — before 1.519 s, after 2.276 s — and
that figure does not reproduce.** Two consecutive Pass 2 runs agree to within
8 ms on both sides and both say the converged library is the *faster* one here.
A single unreplicated wall-clock sample was committed as a directional finding;
it was one measurement, and one measurement cannot distinguish a real effect
from noise or a transposed label. Recording the replication rather than quietly
correcting the number, because the lesson is the n=1, not the value.

**This does not contradict `nfr1.md`'s +30%, and the two together are the
interesting result.** They measure different callers. This sweep is dominated by
axes 1 and 2 — 10044 rows each, many field extractions per file — where the
convergence replaced several independent fence walks per file with one reused
map, so it is faster. `cwf-manage validate` is dominated by `has_section`, which
went from a streaming early-return scan to a whole-file slurp, so it is slower.
Re-measured at Pass 2, `validate` medians 1.050 s against the recorded 0.798 s
baseline — the breach reproduces and is not noise. The convergence made the
many-fields-per-file path faster and the does-this-section-exist path slower.

### The full captures are not committed

Each is ~24,500 lines of sha256 digests — not reviewable by a human, and
regenerated deterministically by `compare-run.pl` in a few seconds. What is
committed is the summary above, the delta count, the control block and the
driver that produces all three. The derived-values-only rule governs the
capture; the driver is committed precisely so a later reader can re-run it
rather than take these booleans on trust.

## TC-47 was observed red

`e-testing-plan.md` makes "TC-47 observed failing before the fix" a blocking
criterion, on the same reasoning as TC-1: a test written after a fix cannot show
the thing was ever broken. The fix shipped inside the Steps 1-8 commit, so the
window for observing it in place had closed by the time the criterion was
checked.

`observe-red.pl` takes a `.cwf/lib` directory, so the case can be run
against the extracted baseline. Result:

```
baseline (v1.1.265)          working tree
  FAIL no CR survives          ok
  ok   inserted line is LF     ok
  FAIL does not croak          ok
  FAIL does not die            ok
  ("No ## Task Reference section in …")
```

Three of four assertions fail against the baseline, including the exact croak
the design predicted for a lone-CR file that *has* the section. The criterion is
satisfied by observation, not by assertion. The case is now a standing test in
`t/fence-convergence.t`.
